/**
 * Tests web sur les fixtures partagées (shared/fixtures).
 * Les tests iOS (ios/CombienKit) vérifient les MÊMES fixtures.
 *
 *   npm test
 */
import { test } from 'node:test'
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import Database from 'better-sqlite3'
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import {
  ageMedian, createCalculator, createStore, createSurvie, debutTrajectoire, encoreDonne, normalize, rangs, trouverBascule, vague,
} from '../shared/stats/index.js'
import { environ, formatNumber, formatVivants, titleCase } from '../src/utils/prenomUtils.js'
import { ficheTextes, formatRang, formatRapport, formatSolde, rythme } from '../src/utils/fiche.js'
import { arrondi, graduations, points, sommet, vivantsEn } from '../src/utils/trajectoire.js'
import { getEasterEgg } from '../src/utils/easterEggs.js'
import {
  statusConfig, qpConfig, qpBarColor, longevityLabel,
  survivalRate, ageMedianSub, survivalSub, statutAffiche, computeScore, scoreLabel,
} from '../src/utils/rules.js'

const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..')
const FIX = path.join(ROOT, 'shared', 'fixtures')
const json = (rel) => JSON.parse(fs.readFileSync(path.join(FIX, rel), 'utf8'))
const statsFiles = fs.readdirSync(path.join(FIX, 'stats')).filter((f) => f.endsWith('.json'))
const statsOf = (prenom) => json(`stats/${prenom}.json`)

const dbPath = (name) => path.join(ROOT, 'data', name)
const isRealDb = (name) => fs.existsSync(dbPath(name)) && fs.statSync(dbPath(name)).size > 1e6
const skipDb = (name) => (isRealDb(name) ? false : `${name} absente ou pointeur LFS (git lfs pull)`)

test('stats.db contient exactement les fixtures', { skip: skipDb('stats.db') }, () => {
  const store = createStore(new Database(dbPath('stats.db'), { readonly: true }))
  assert.ok(statsFiles.length >= 20)
  for (const f of statsFiles) {
    const expected = json(`stats/${f}`)
    assert.deepEqual(store.getStats(expected.prenom), expected, expected.prenom)
  }
  assert.equal(store.getStats('PRENOM-QUI-N-EXISTE-PAS'), null)
  assert.deepEqual(store.getStats('yvette'), statsOf('YVETTE'), 'la casse est normalisée')
})

test('stats.db est à jour par rapport à prenoms.db et au calcul', { skip: skipDb('stats.db') || skipDb('prenoms.db') }, () => {
  const variantes = JSON.parse(fs.readFileSync(path.join(ROOT, 'shared', 'variantes.json'), 'utf8'))
  const calc = createCalculator(new Database(dbPath('prenoms.db'), { readonly: true }), variantes)
  const images = new Set(fs.readdirSync(path.join(ROOT, 'public', 'celebrites')))
  for (const f of statsFiles) {
    const expected = json(`stats/${f}`)
    const computed = { prenom: expected.prenom, ...calc.computeStats(expected.prenom) }
    for (const c of computed.celebrites) if (c.image && !images.has(c.image)) c.image = null
    assert.deepEqual(computed, expected, `${expected.prenom} : relancer npm run build:appdb && npm run gen:fixtures`)
  }
})

test('table de survie', () => {
  const rows = []
  for (const annee of [2023, 2024, 2025]) {
    for (const sexe of ['1', '2']) {
      for (let age = 0; age <= 100; age++) rows.push({ annee, sexe, age, quotient: age === 1 ? 0.5 : 0.1 })
    }
  }
  const { survie, quotient } = createSurvie(rows)
  const proche = (a, b) => assert.ok(Math.abs(a - b) < 1e-9, `${a} ≠ ${b}`)
  proche(survie(2024, '1', 2024), 0.9) // l'année de naissance compte
  proche(survie(2024, '1', 2025), 0.45)
  proche(survie(2024, '1', 2026), 0.405) // au-delà des données : mortalité stable
  assert.equal(survie(2025, '1', 2024), 0, 'pas encore né')
  assert.equal(quotient(2025, '1', 120), 1, 'personne après 120 ans')
  // Avant 1946, le fichier ne contient que les personnes en vie cette année-là
  assert.equal(survie(1920, '1', 1945), 1)
  proche(survie(1920, '1', 1946), 0.9)
  proche(survie(1945, '1', 1946), 0.5)
  proche(survie(1946, '1', 1946), 0.9)
})

test('courbe : départ en 1900 si le prénom était presque inconnu avant, en 1975 sinon', () => {
  const premieres = (n) => Object.fromEntries(Array.from({ length: 10 }, (_, i) => [1900 + i, n]))
  assert.equal(debutTrajectoire({ ...premieres(49), 1950: 1000 }), 1900)
  assert.equal(debutTrajectoire({ ...premieres(50), 1950: 1000 }), 1975)
  assert.equal(debutTrajectoire({ 1900: 400, 1950: 1000 }), 1900, 'moyenne sur dix ans')
  for (const [prenom, debut] of [['GERARD', 1900], ['YVETTE', 1900], ['KEVIN', 1900], ['MARIE', 1975], ['GERMAINE', 1975]]) {
    assert.equal(statsOf(prenom).trajectoire.debut, debut, prenom)
  }
})

test('encore donné : moyenne sur dix ans, année non publiée comptée 0', () => {
  assert.equal(encoreDonne({ 2016: 25, 2025: 25 }, 2025), true)
  assert.equal(encoreDonne({ 2016: 25, 2025: 20 }, 2025), false)
  assert.equal(encoreDonne({ 2015: 500, 2025: 20 }, 2025), false, 'onze ans : hors période')
})

test('âge médian : au 31 décembre, null sans vivant', () => {
  assert.equal(ageMedian([[1950, 10], [2000, 11]], 2025), 25)
  assert.equal(ageMedian([[1950, 0.6], [1951, 0.3]], 2025), null)
  assert.equal(statsOf('LAURENCIE').age_median, null)
})

test('moitié : jamais null quand il reste quelqu’un', { skip: skipDb('stats.db') }, () => {
  assert.equal(statsOf('AGNELLA').vivants, 1)
  assert.equal(statsOf('AGNELLA').annee_moitie, statsOf('AGNELLA').annee_extinction)
  const store = createStore(new Database(dbPath('stats.db'), { readonly: true }))
  assert.equal(store.getStats('NA').prenom, 'NA', 'un prénom, pas une valeur manquante')
})

test('élus : des personnes, pas des mandats', () => {
  const s = statsOf('GERARD')
  const mandats = 4800
  assert.ok(s.nb_elus_total < mandats, 'un maire est aussi conseiller municipal')
  assert.equal(s.nb_elus_total, 3494)
})

test('les décès prévus sont proches des décès réels', { skip: skipDb('prenoms.db') }, () => {
  const db = new Database(dbPath('prenoms.db'), { readonly: true })
  const calc = createCalculator(db)
  const annee = calc.currentYear - 1
  const reels = db.prepare('SELECT nombre FROM deces_par_an WHERE prenom = ? AND annee_deces = ?')
  // Générations dont les naissances sont complètes (après 1946) ou presque. MOHAMED échoue
  // si l'on compte les personnes nées à l'étranger ou en Algérie avant 1962.
  for (const prenom of ['GERARD', 'JEAN', 'MARIE', 'MICHEL', 'JEAN-PIERRE', 'ANNE-MARIE', 'KEVIN', 'MOHAMED']) {
    const rapport = reels.get(prenom, annee).nombre / calc.decesPrevus(prenom, annee)
    assert.ok(rapport > 0.9 && rapport < 1.1, `${prenom} : ${rapport.toFixed(2)}`)
  }
})

test('dates d\'extinction', { skip: skipDb('stats.db') }, () => {
  for (const f of statsFiles) {
    const s = json(`stats/${f}`)
    if (s.annee_extinction === null) continue
    assert.ok(s.annee_moitie >= 2026 && s.annee_moitie <= s.annee_extinction && s.annee_extinction <= 2146, s.prenom)
  }
})

test('rangs : les ex æquo partagent leur rang', () => {
  assert.deepEqual([...rangs(new Map([['A', 5], ['B', 9], ['C', 5], ['D', 1]]))], [['B', 1], ['A', 2], ['C', 2], ['D', 4]])
})

test('bascule', () => {
  const soldes = (valeurs) => valeurs.map((v, i) => [2000 + i, v])
  const b = (...v) => trouverBascule(soldes(v))
  assert.deepEqual(b(50, 50, 50, 50, 50, -10, -30, -40), { annee: 2005, sens: 'baisse' })
  assert.deepEqual(b(-50, -50, -50, -50, -50, 10, 30, 40), { annee: 2005, sens: 'hausse' })
  assert.equal(b(50, 50, 50, 50, 50, -10, -30), null, 'trop récent')
  assert.equal(b(50, 50, 50, 50, 50, -10, -30, -5), null, 'solde trop faible')
  assert.equal(b(-90, -90, -90, -90, 5, -30, -30, -30), null, 'une seule bonne année ne fait pas une période')
  assert.equal(b(-90, -90, -90), null, 'toujours en baisse')
  const depuis1980 = [50, 50, 50, 50, 50, -30, -30, -30].map((v, i) => [1980 + i, v])
  assert.equal(trouverBascule(depuis1980), null, 'avant 1986, trop peu de décès enregistrés')
  assert.equal(trouverBascule(depuis1980.map(([a, v]) => [a + 1, v])).annee, 1986)
  // Repères connus
  assert.deepEqual(statsOf('KEVIN').bascule, { annee: 2022, sens: 'baisse' })
  assert.deepEqual(statsOf('NATHALIE').bascule, { annee: 1997, sens: 'baisse' })
})

test('solde et trajectoire cohérents', () => {
  for (const f of statsFiles) {
    const s = json(`stats/${f}`)
    assert.equal(s.annee.solde, (s.annee.naissances ?? 0) - s.annee.deces, s.prenom)
    const t = s.trajectoire
    assert.equal(t.passe.at(-1), s.vivants, `${s.prenom} : la courbe finit aux vivants affichés`)
    assert.ok(t.stable.every((v, i) => v >= t.sans_naissances[i]), s.prenom)
    if (s.annee_moitie && s.annee_moitie < 2080) {
      const v = vivantsEn(points(t, 'sans_naissances').futur, s.annee_moitie)
      // L'année de la moitié est la première sous le seuil : au plus un an d'écart
      assert.ok(Math.abs(v / s.vivants - 0.5) < 0.08 || s.vivants < 50, `${s.prenom} ${v / s.vivants}`)
    }
  }
})

test('palmarès', { skip: skipDb('stats.db') }, () => {
  const p = createStore(new Database(dbPath('stats.db'), { readonly: true })).getPalmares()
  assert.equal(p.pertes[0].prenom, 'JEAN')
  assert.ok(p.pertes.every((l, i) => l.solde < 0 && (!i || l.solde >= p.pertes[i - 1].solde)))
  assert.ok(p.hausses.every((l, i) => l.solde > 0 && (!i || l.solde <= p.hausses[i - 1].solde)))
})

test('textes de la fiche', () => {
  const f = json('fiche.json')
  for (const { input, expected } of f.solde) assert.equal(formatSolde(input), expected)
  for (const { input, expected } of f.rang) assert.equal(formatRang(input), expected)
  for (const { input, expected } of f.rythme) assert.equal(rythme(input), expected)
  for (const { input, expected } of f.rapport) assert.equal(formatRapport(input), expected)
  for (const { prenom, expected } of f.prenoms) assert.deepEqual(ficheTextes(statsOf(prenom)), expected, prenom)
  // Attendus écrits à la main
  assert.equal(rythme(6629), 'toutes les 79 minutes')
  assert.equal(rythme(4398), 'toutes les 2 heures')
  assert.equal(rythme(1344), 'toutes les 7 heures')
  assert.equal(rythme(157), 'tous les 2 jours')
  assert.equal(ficheTextes(statsOf('GERARD')).annee.phrases[0], 'En 2025, 6\u202f624 Gérard de moins\u00a0: les décès dépassent les naissances.')
  assert.equal(ficheTextes(statsOf('GABRIEL')).dernier.valeur, 'Pas de sitôt')
  assert.match(ficheTextes(statsOf('YVETTE')).solde.detail, /^Moins de 3 naissances, /)
  assert.equal(arrondi(334679), 335000)
  assert.equal(sommet([{ vivants: 1 }, { vivants: 2 }]), null)
  assert.equal(sommet([{ vivants: 3 }, { vivants: 2 }]), null, 'le vrai sommet est peut-être plus ancien')
  assert.equal(sommet([{ vivants: 1 }, { vivants: 3 }, { vivants: 2 }]).vivants, 3)
  assert.deepEqual(graduations(1900, 2121), [1900, 1950, 2000, 2050, 2121])
  assert.deepEqual(graduations(1975, 2133), [1975, 2000, 2050, 2133])
  assert.equal(formatRang(1000), '1\u202f000e')
  assert.equal(formatRang(6002), 'Au-delà du 1\u202f000e')
  assert.equal(formatRapport(1.53), '1,5')
  assert.equal(formatRapport(12.4), '12')
  const gerard = ficheTextes(statsOf('GERARD'))
  assert.deepEqual(gerard.vivants, {
    avant: 'Environ', valeur: '198\u202f000', apres: 'en France', date: 'Estimation au 31 décembre 2025',
  })
  assert.equal(gerard.dernier.valeur, 'vers 2121')
  assert.match(gerard.dernier.detail, /^Si on ne le donne plus/)
  assert.equal(ficheTextes(statsOf('LAURENCIE')).partage, 'Plus aucune Laurencie en France\u00a0!')
  assert.doesNotMatch(JSON.stringify(f), /\{\w+\}|vers null|undefined|NaN/, 'gabarits remplis')
})

test('aucune photo référencée ne manque', () => {
  const images = new Set(fs.readdirSync(path.join(ROOT, 'public', 'celebrites')))
  for (const f of statsFiles) {
    for (const c of json(`stats/${f}`).celebrites) {
      if (c.image != null) assert.ok(images.has(c.image), `${c.nom_complet} : ${c.image}`)
    }
  }
})

test('recherche', { skip: skipDb('stats.db') }, () => {
  const store = createStore(new Database(dbPath('stats.db'), { readonly: true }))
  for (const { query, expected } of json('search.json')) {
    assert.deepEqual(store.searchPrenoms(query), expected, `« ${query} »`)
  }
  // Attendus écrits à la main
  assert.equal(store.searchPrenoms('jean')[0], 'JEAN', "correspondance exacte d'abord")
  assert.deepEqual(store.searchPrenoms('%'), [], '% est échappé')
  assert.deepEqual(store.searchPrenoms('_'), [], '_ est échappé')
  assert.deepEqual(store.searchPrenoms(''), [])
  assert.ok(store.searchPrenoms('é').every((p) => p.startsWith('E')), 'accents ignorés')
})

test('normalize', () => {
  assert.equal(normalize('  Gérard '), 'GERARD')
  assert.equal(normalize('anne-élise'), 'ANNE-ELISE')
})

test('formatNumber et titleCase', () => {
  const f = json('format.json')
  for (const { input, expected } of f.formatNumber) assert.equal(formatNumber(input), expected)
  for (const { input, expected, phrase } of f.formatVivants) {
    assert.equal(formatVivants(input), expected)
    if (input != null) assert.equal(environ(input), phrase)
  }
  for (const { input, expected } of f.titleCase) assert.equal(titleCase(input), expected)
  assert.equal(formatNumber(86347), '86\u202f347', 'espace fine insécable')
  assert.equal(titleCase('JEAN-PIERRE'), 'Jean-Pierre')
  assert.equal(formatVivants(197948), '198\u202f000')
  assert.equal(formatVivants(962), '962')
  assert.equal(environ(4832), 'environ 4\u202f830')
})

test('easter eggs', () => {
  for (const c of json('easter_eggs.json')) {
    const data = c.stats ? statsOf(c.stats) : c.data
    assert.deepEqual(getEasterEgg(c.prenom, data), c.expected, `${c.prenom} ${JSON.stringify(c.data ?? '')}`)
  }
  // Attendus écrits à la main
  assert.equal(getEasterEgg('YVETTE', statsOf('YVETTE')).blink, true)
  assert.equal(getEasterEgg('MARINE', statsOf('MARINE')), null)
  assert.equal(getEasterEgg('JEAN-MARIE', { quotient_pouvoir: 3.5 }).message, 'Le Sénat apprécie ce prénom.')
  assert.equal(getEasterEgg('JEAN-MARIE', { quotient_pouvoir: 2 }), null)
  assert.equal(
    getEasterEgg('X', { vivants: 150000, nb_elus_total: 0, pic_annee: 1990 }).message,
    '150\u202f000 vivants, aucun élu. La République ne les a pas encore trouvés.'
  )
  assert.equal(getEasterEgg('X', null), null)
})

test('score du quiz', () => {
  for (const { guess, actual, score, label } of json('quiz_score.json')) {
    assert.equal(computeScore(guess, actual), score, `${guess} / ${actual}`)
    assert.deepEqual(scoreLabel(score), label)
  }
  // Attendus écrits à la main
  assert.equal(computeScore(100, 100), 1000)
  assert.equal(computeScore(0, 100), 1)
  assert.equal(computeScore(100, 0), 1)
  assert.equal(computeScore(1000, 100), 135) // facteur 10 : 1000·e⁻²
  assert.equal(computeScore(10, 100), 135)
  assert.equal(computeScore(10000, 100), 18) // facteur 100 : 1000·e⁻⁴
  assert.equal(scoreLabel(900).text, 'Incroyable\u00a0!')
  assert.equal(scoreLabel(149).text, 'Aïe')
})

test('règles de présentation', () => {
  const r = json('rules.json')
  for (const { input, expected } of r.statut) assert.deepEqual(statusConfig(input), expected)
  for (const { input, expected, barre } of r.qp) {
    assert.deepEqual(qpConfig(input), expected, `qp ${input}`)
    if (input != null) assert.equal(qpBarColor(input), barre)
  }
  for (const { age_deces, age_median, expected } of r.longevite) {
    assert.deepEqual(longevityLabel(age_deces, age_median), expected, `${age_deces} / ${age_median}`)
  }
  for (const k of r.kpis) {
    const s = statsOf(k.prenom)
    assert.equal(survivalRate(s), k.taux_survie)
    if (k.taux_survie != null) assert.equal(survivalSub(k.taux_survie), k.taux_survie_sous_titre)
    if (s.age_median != null) assert.equal(ageMedianSub(s.age_median), k.age_median_sous_titre)
  }
  // Attendus écrits à la main
  assert.equal(statusConfig('🟡 Rare').label, 'Rare')
  assert.equal(statusConfig("🔴 En voie d'extinction").texte, 'rouge')
  assert.equal(qpConfig(null).label, 'La démocratie vous boude.')
  assert.equal(qpConfig(3.89).couleur, 'rouge')
  assert.equal(qpConfig(7.2).width, 1)
  assert.equal(qpConfig(0.1).width, 0.04)
  assert.equal(longevityLabel(50, 70).text, 'Parti trop tôt')
  assert.equal(longevityLabel(85, 70).text, 'Doyen')
  assert.equal(longevityLabel(70, 70).text, 'Dans la moyenne')
  assert.equal(longevityLabel(90, 60), null, 'prénom trop jeune pour comparer')
  assert.equal(longevityLabel(90, 61).text, 'Doyen')
})

test('les fichiers de couleurs générés sont à jour', () => {
  execFileSync(process.execPath, [path.join(ROOT, 'scripts', 'gen_tokens.js'), '--check'], { stdio: 'pipe' })
})

test('prénoms portés par beaucoup de personnes nées à l’étranger', () => {
  const lire = (p) => JSON.parse(fs.readFileSync(new URL(`../shared/fixtures/stats/${p}.json`, import.meta.url), 'utf8'))
  const mohamed = ficheTextes(lire('MOHAMED'))
  assert.equal(mohamed.en_france, 'nés en France')
  assert.match(mohamed.annee.phrases[0], /nées à l'étranger, 1\u202f\d{3} Mohamed sont morts en 2025/)
  assert.equal(ficheTextes(lire('FATIMA')).en_france, 'nées en France')
  assert.equal(ficheTextes(lire('GERARD')).en_france, 'en France')
  assert.equal(lire('GERARD').nes_ailleurs, null)
  // Signalés, donc sans pastille de statut ; Laura, Robin et Kevin ne le sont pas
  for (const p of ['MOHAMED', 'FATIMA', 'MARIA', 'MICHAEL']) assert.equal(statutAffiche(lire(p)), null, p)
  assert.equal(statutAffiche(lire('KEVIN')), '🟢 Commun')
  assert.equal(mohamed.statut, null)
  assert.match(mohamed.partage, /Mohamed nés en France/)
  assert.match(mohamed.solde.label, /nés en France$/)
  assert.match(mohamed.pouvoir, /nés à l'étranger/)
  assert.match(mohamed.annee.phrases[1], /toutes les 7 heures/, 'rythme sur tous les décès')
})

test('vague : plus courte période réunissant la moitié des naissances', () => {
  assert.deepEqual(vague({ 1950: 5, 1951: 30, 1952: 35, 1953: 20 }), { duree: 2, debut: 1951 })
  assert.deepEqual(vague({ 1900: 5, 1950: 5 }), { duree: 1, debut: 1900 })
  assert.deepEqual(vague({ 1900: 1, 1910: 1, 1920: 1 }), { duree: 11, debut: 1900 }) // années sans naissance comptées
})
