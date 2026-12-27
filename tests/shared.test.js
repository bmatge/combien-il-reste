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
import { createCalculator, createStore, createSurvie, normalize } from '../shared/stats/index.js'
import { formatNumber, titleCase } from '../src/utils/prenomUtils.js'
import { getEasterEgg } from '../src/utils/easterEggs.js'
import {
  statusConfig, qpConfig, qpBarColor, longevityLabel,
  survivalRate, ageMedianSub, survivalSub, computeScore, scoreLabel,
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
  const calc = createCalculator(new Database(dbPath('prenoms.db'), { readonly: true }))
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
  for (const { input, expected } of f.titleCase) assert.equal(titleCase(input), expected)
  assert.equal(formatNumber(86347), '86\u202f347', 'espace fine insécable')
  assert.equal(titleCase('JEAN-PIERRE'), 'Jean-Pierre')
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
    '150\u202f000+ vivants, 0 élu. La République ne vous a pas encore trouvés.'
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
  assert.equal(scoreLabel(900).text, 'Incroyable !')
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
})

test('les fichiers de couleurs générés sont à jour', () => {
  execFileSync(process.execPath, [path.join(ROOT, 'scripts', 'gen_tokens.js'), '--check'], { stdio: 'pipe' })
})
