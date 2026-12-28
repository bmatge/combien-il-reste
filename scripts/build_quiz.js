/**
 * Prépare les questions du quiz, communes au site et à l'app iOS.
 *
 *   data/{prenoms.db,stats.db,savoir.json,annuaires.json}, shared/etymologies.json  →  shared/quiz.json
 *
 * Tout est décidé ici : quatre réponses, une seule bonne, une explication. Une question n'est
 * gardée que si l'écart entre la bonne réponse et les autres est net. Le tirage est reproductible :
 * mêmes données, même fichier. Régénérer change les quiz du jour à venir.
 *
 * Usage : node scripts/build_quiz.js
 */
import Database from 'better-sqlite3'
import { execFileSync } from 'node:child_process'
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import { createStore } from '../shared/stats/index.js'
import content from '../src/utils/content.js'
import { estFeminin, formatRapport } from '../src/utils/fiche.js'
import { arrondi, dePrenom, environ, formatNumber, formatVivants, nomAffiche } from '../src/utils/prenomUtils.js'

const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..')
const lire = (f) => JSON.parse(fs.readFileSync(path.join(ROOT, f), 'utf8'))
const ouvrir = (f) => new Database(path.join(ROOT, f), { readonly: true, fileMustExist: true })

/** Premier quiz du jour. */
const DEBUT = '2026-12-28'
const PAR_NIVEAU = 2 // deux questions faciles, deux moyennes, deux difficiles
/** Prénoms assez connus pour être une bonne réponse ou une fausse piste. */
const NB_CONNUS = 320
const MAX_PAR_THEME = 130

// ─── Hasard reproductible ───────────────────────────

let graine = 20261228
function hasard() {
  graine = (graine + 0x6d2b79f5) | 0
  let t = Math.imul(graine ^ (graine >>> 15), 1 | graine)
  t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t
  return ((t ^ (t >>> 14)) >>> 0) / 2 ** 32
}
function melanger(liste) {
  const a = [...liste]
  for (let i = a.length - 1; i > 0; i--) {
    const j = Math.floor(hasard() * (i + 1))
    ;[a[i], a[j]] = [a[j], a[i]]
  }
  return a
}

// ─── Données ────────────────────────────────────────

const store = createStore(ouvrir('data/stats.db'))
const source = ouvrir('data/prenoms.db')
const savoir = lire('data/savoir.json').prenoms
const annuaires = lire('data/annuaires.json').prenoms
const etymologies = lire('shared/etymologies.json').prenoms
const variantes = lire('shared/variantes.json')

const connus = store.topPrenoms(NB_CONNUS).map((cle) => ({
  ...store.getStats(cle), cle, nom: nomAffiche(cle), ...savoir[cle], ...annuaires[cle],
}))
const parCle = new Map(connus.map((p) => [p.cle, p]))
/** Sans les prénoms dont beaucoup de porteurs sont nés à l'étranger : leurs effectifs sont partiels. */
const comptes = connus.filter((p) => !p.nes_ailleurs)
const DERNIERE_ANNEE = connus[0].annee.annee

const naissances = new Map(connus.map((p) => [p.cle, new Map()]))
for (const { prenom, annee, n } of source.prepare('SELECT prenom, annee, SUM(nombre) n FROM naissances GROUP BY prenom, annee').all()) {
  naissances.get(prenom)?.set(annee, n)
}

/** Part commune de deux courbes de naissances : 1, mêmes années ; 0, jamais en même temps. */
function recouvrement(a, b) {
  const [x, y] = [naissances.get(a), naissances.get(b)]
  const total = (m) => [...m.values()].reduce((s, n) => s + n, 0)
  const [tx, ty] = [total(x), total(y)]
  return [...x].reduce((s, [annee, n]) => s + Math.min(n / tx, (y.get(annee) ?? 0) / ty), 0)
}
/** « que Kevin », « qu'Emma » */
const que = (nom) => dePrenom(nom).replace(/^d(e |')/, (_, s) => `qu${s}`)
const proches = (a, b) => variantes[a]?.includes(b) || variantes[b]?.includes(a)

// ─── Fabrique de questions ──────────────────────────

const questions = []
/** Espaces insécables devant la ponctuation double et dans les guillemets. */
const typo = (s) => s.replace(/ ([?!:;»%])/g, '\u00a0$1').replace(/« /g, '«\u00a0')

function ajouter({ theme, niveau, texte, bonne, fausses, ordre = melanger, anecdote, prenom, image }) {
  const choix = ordre([bonne, ...fausses])
  if (new Set(choix).size !== 4) throw new Error(`${texte} : ${choix}`)
  questions.push({
    theme, niveau, texte: typo(texte), choix: choix.map(typo), bonne: choix.indexOf(bonne),
    anecdote: typo(anecdote), ...(prenom && { prenom }), ...(image && { image }),
  })
}

/** Trois nombres autour du bon, dont la place est tirée au sort. `suivant(k)` : valeur à k crans, ou null. */
function nombres(suivant) {
  for (const place of melanger([0, 1, 2, 3])) {
    const v = [0, 1, 2, 3].filter((i) => i !== place).map((i) => suivant(i - place))
    if (v.every((x) => x != null)) return v
  }
  return null
}
const croissant = (valeur) => (choix) => [...choix].sort((a, b) => valeur(a) - valeur(b))

/** « Lequel a le plus de… » : `mesure` du premier au moins `ecart` fois celle du deuxième. */
function comparer({ theme, niveau, texte, parmi, mesure, ecart, max, valeur, note = '' }) {
  const vus = new Set()
  for (const p of melanger(parmi).slice(0, max)) {
    const autres = melanger(parmi.filter((a) => a !== p && !proches(a.cle, p.cle) && mesure(a) * ecart <= mesure(p) && mesure(a) * ecart * 12 >= mesure(p)))
    if (autres.length < 3) continue
    const tous = [p, ...autres.slice(0, 3)].sort((a, b) => mesure(b) - mesure(a))
    const cle = tous.map((x) => x.cle).join()
    if (vus.has(cle)) continue
    vus.add(cle)
    ajouter({
      theme, niveau, texte, prenom: p.cle, bonne: p.nom, fausses: autres.slice(0, 3).map((a) => a.nom),
      anecdote: `${tous.map((x) => `${x.nom} : ${valeur(x)}`).join(' ; ')}.${note}`,
    })
  }
}

// ─── Thèmes ─────────────────────────────────────────

/** 197948 → 200000 : aucun chiffre plus précis qu'un autre, il trahirait la réponse. */
const rond = (n) => {
  const u = 10 ** Math.max(0, Math.floor(Math.log10(n)) - 1)
  return Math.round(n / u) * u
}

function vivants() {
  melanger(comptes.filter((p) => p.vivants >= 2000)).slice(0, MAX_PAR_THEME).forEach((p, i) => {
    const difficile = i % 2 === 1
    const pas = difficile ? 2.2 : 4
    const fausses = nombres((k) => {
      const n = rond(p.vivants * pas ** k)
      return n >= 100 && n <= 1_500_000 ? formatNumber(n) : null
    })
    if (!fausses) return
    ajouter({
      theme: 'vivants', niveau: difficile ? 3 : 2, prenom: p.cle,
      texte: `Combien ${dePrenom(p.nom)} sont encore en vie, parmi les personnes nées en France ?`,
      bonne: formatNumber(rond(p.vivants)), fausses, ordre: croissant((c) => Number(c.replace(/\D/g, ''))),
      anecdote: `Il en reste ${environ(p.vivants)}, pour ${formatNumber(arrondi(p.total_naissances))} naissances publiées depuis 1900.`,
    })
  })
}

function epoque() {
  for (const p of melanger(connus.filter((x) => x.vague.duree <= 20)).slice(0, MAX_PAR_THEME)) {
    const n = naissances.get(p.cle)
    const pas = 9 + Math.floor(hasard() * 5)
    const fausses = nombres((k) => {
      const a = p.pic_annee + k * pas
      return a >= 1900 && a <= DERNIERE_ANNEE && (n.get(a) ?? 0) < 0.8 * p.pic_naissances ? String(a) : null
    })
    if (!fausses) continue
    ajouter({
      theme: 'epoque', niveau: p.vague.duree <= 12 ? 1 : 2, prenom: p.cle,
      texte: `En quelle année est-il né le plus ${dePrenom(p.nom)} ?`,
      bonne: String(p.pic_annee), fausses, ordre: croissant(Number),
      anecdote: `${formatNumber(p.pic_naissances)} naissances en ${p.pic_annee}, contre ${p.annee.naissances ? formatNumber(p.annee.naissances) : 'moins de 3'} en ${DERNIERE_ANNEE}.`,
    })
  }
}

function age() {
  for (const p of melanger(comptes.filter((x) => x.age_median >= 6)).slice(0, MAX_PAR_THEME)) {
    const pas = 14 + Math.floor(hasard() * 5)
    const fausses = nombres((k) => {
      const a = p.age_median + k * pas
      return a >= 3 && a <= 92 ? `${a} ans` : null
    })
    if (!fausses) continue
    ajouter({
      theme: 'age', niveau: 2, prenom: p.cle,
      texte: `La moitié des ${p.nom} en vie ont plus de… quel âge ?`,
      bonne: `${p.age_median} ans`, fausses, ordre: croissant(parseFloat),
      anecdote: `Leur grande année : ${p.pic_annee}, avec ${formatNumber(p.pic_naissances)} naissances.`,
    })
  }
}

function comparaisons() {
  const max = MAX_PAR_THEME
  const enVie = (p) => (p.vivants >= 1000 ? formatVivants(p.vivants) : String(p.vivants))
  comparer({
    theme: 'effectif', niveau: 1, texte: 'Lequel de ces prénoms compte le plus de vivants ?',
    parmi: comptes, mesure: (p) => p.vivants, ecart: 2.5, max, valeur: enVie, note: ' Parmi les personnes nées en France.',
  })
  comparer({
    theme: 'mode', niveau: 1, texte: `Lequel de ces prénoms a été le plus donné en ${DERNIERE_ANNEE} ?`,
    parmi: connus.filter((p) => p.annee.naissances >= 60), mesure: (p) => p.annee.naissances, ecart: 2, max,
    valeur: (p) => formatNumber(p.annee.naissances), note: ` Naissances en ${DERNIERE_ANNEE}.`,
  })
  comparer({
    theme: 'elus', niveau: 2, texte: 'Quel prénom compte le plus d\'élus ?',
    parmi: connus.filter((p) => p.nb_elus_total >= 30), mesure: (p) => p.nb_elus_total, ecart: 1.8, max: 90,
    valeur: (p) => formatNumber(p.nb_elus_total), note: ' Tous mandats confondus, du conseil municipal au Parlement.',
  })
  comparer({
    theme: 'rues', niveau: 3, texte: 'Quel prénom trouve-t-on dans le plus de noms de rues et de places ?',
    parmi: connus.filter((p) => p.rues?.n >= 20), mesure: (p) => p.rues.n, ecart: 2, max,
    valeur: (p) => formatNumber(p.rues.n) + (p.rues.nom ? ` (${p.rues.nom} surtout)` : ''),
  })
  comparer({
    theme: 'entrepreneurs', niveau: 2, texte: 'Quel prénom compte le plus d\'entrepreneurs individuels ?',
    parmi: connus.filter((p) => p.entrepreneurs?.n >= 300), mesure: (p) => p.entrepreneurs.n, ecart: 2, max: 70,
    valeur: (p) => formatNumber(p.entrepreneurs.n), note: ' Répertoire Sirene, noms publics seulement.',
  })
  comparer({
    theme: 'survie', niveau: 3, texte: 'De quel prénom reste-t-il la plus petite part en vie ?',
    parmi: comptes, mesure: (p) => p.total_naissances / p.vivants, ecart: 1.3, max,
    valeur: (p) => `${Math.max(1, Math.round(p.vivants / p.total_naissances * 100))} % encore en vie`,
  })
}

function oublies() {
  const donnes = connus.filter((p) => p.annee.naissances >= 200)
  for (const p of melanger(connus.filter((x) => x.annee.naissances <= 15 && x.pic_naissances >= 1000))) {
    const n = p.annee.naissances
    ajouter({
      theme: 'oublie', niveau: 1, prenom: p.cle, texte: "Un seul de ces prénoms n'est presque plus donné. Lequel ?",
      bonne: p.nom, fausses: melanger(donnes).slice(0, 3).map((a) => a.nom),
      anecdote: `${p.nom} : ${n ? formatNumber(n) : 'moins de 3'} naissances en ${DERNIERE_ANNEE}, contre ${formatNumber(p.pic_naissances)} en ${p.pic_annee}.`,
    })
  }
}

function jumeaux() {
  for (const p of melanger(connus)) {
    const jumeau = p.jumeaux.find((j) => parCle.has(j.prenom))
    const loin = (modele) => melanger(connus.filter((a) => a !== p && recouvrement(a.cle, modele) < 0.35)).slice(0, 3)
    if (jumeau && questions.filter((q) => q.theme === 'jumeau').length < MAX_PAR_THEME) {
      const fausses = loin(p.cle)
      if (fausses.length === 3) {
        ajouter({
          theme: 'jumeau', niveau: 2, prenom: p.cle, texte: `Quel prénom a été à la mode les mêmes années ${que(p.nom)} ?`,
          bonne: nomAffiche(jumeau.prenom), fausses: fausses.map((a) => a.nom),
          anecdote: `Leurs courbes de naissances se ressemblent à ${jumeau.score} %. L'année record ${dePrenom(p.nom)} : ${p.pic_annee}.`,
        })
      }
    }
    // Avant 1905, le sommet de la courbe est peut-être antérieur au fichier
    if (p.decale?.ans >= 15 && parCle.get(p.decale.prenom)?.pic_annee > 1905 && questions.filter((q) => q.theme === 'decale').length < MAX_PAR_THEME) {
      const modele = parCle.get(p.decale.prenom)
      const fausses = loin(modele.cle)
      if (fausses.length === 3) {
        ajouter({
          theme: 'decale', niveau: 3, prenom: p.cle, texte: `Quel prénom a connu le même destin ${que(p.nom)}, ${p.decale.ans} ans plus tôt ?`,
          bonne: modele.nom, fausses: fausses.map((a) => a.nom),
          anecdote: `Année record : ${modele.pic_annee} pour ${modele.nom}, ${p.pic_annee} pour ${p.nom}. Même courbe, autre génération.`,
        })
      }
    }
  }
}

function regions() {
  const fichier = fs.readdirSync(path.join(ROOT, 'data')).filter((f) => /^prenoms-\d+-dpt\.zip$/.test(f)).sort().at(-1)
  const ancres = store.topPrenoms(700).map((cle) => ({ ...store.getStats(cle), cle, nom: nomAffiche(cle) }))
    // La Seine-Saint-Denis ne ressortait que pour des prénoms arabes : un cliché, pas une question
    .filter((p) => p.regionalite?.rapport >= 2.5 && p.regionalite.departement !== '93')
  const rapports = JSON.parse(execFileSync('python3', ['-B', path.join(ROOT, 'scripts/regions.py'), path.join(ROOT, 'data', fichier), ...ancres.map((p) => p.cle)], { maxBuffer: 1e8 }))
  const ou = content.fiche.regions.departements
  const nom = (d) => ou[d][0].toUpperCase() + ou[d].slice(1)
  // Fausses pistes : des départements qui sont eux-mêmes la bonne réponse d'un autre prénom
  const phares = [...new Set(ancres.map((p) => p.regionalite.departement))]
  for (const p of melanger(ancres).slice(0, MAX_PAR_THEME)) {
    const { departement, rapport } = p.regionalite
    const autres = melanger(phares.filter((d) => d !== departement && ou[d] && rapports[p.cle][d] < 1.2)).slice(0, 3)
    if (autres.length < 3 || !ou[departement]) continue
    ajouter({
      theme: 'region', niveau: 3, prenom: p.cle, texte: `Où a-t-on surtout choisi ${p.nom}, par rapport au reste du pays ?`,
      bonne: nom(departement), fausses: autres.map(nom),
      anecdote: `${p.nom} y est ${formatRapport(rapport)} fois plus fréquent que dans l'ensemble du pays.`,
    })
  }
}

function communes() {
  for (const p of connus.filter((x) => x.communes?.n >= 8)) {
    const { n, exemples } = p.communes
    const saint = estFeminin(p) ? 'Sainte' : 'Saint'
    if (!exemples[0]?.startsWith(`${saint}-`)) continue
    const fausses = nombres((k) => {
      const v = Math.round(n * 2.3 ** k)
      return v >= 2 && v <= 400 ? String(v) : null
    })
    if (!fausses) continue
    ajouter({
      theme: 'communes', niveau: 3, prenom: p.cle, texte: `Combien de communes portent le nom « ${saint}-${p.nom} », seul ou suivi d'autre chose ?`,
      bonne: String(n), fausses, ordre: croissant(Number),
      anecdote: exemples.length > 1 ? `Par exemple ${exemples.slice(0, -1).join(', ')} et ${exemples.at(-1)}.` : `Par exemple ${exemples[0]}.`,
    })
  }
}

/**
 * Sens des prénoms, relus un par un dans shared/etymologies.json. `famille` : sens voisins,
 * jamais proposés ensemble.
 */
const SENS = [
  ['PHILIPPE', 'qui aime les chevaux'], ['MARGUERITE', 'perle'], ['MELISSA', 'abeille'], ['LEON', 'lion'],
  ['ZOE', 'vie'], ['ESTELLE', 'étoile'], ['SOPHIE', 'sagesse'], ['THOMAS', 'jumeau'], ['CLAUDE', 'boiteux'],
  ['RENE', 'né une nouvelle fois', 'naissance'], ['EUGENE', 'bien né', 'naissance'], ['JEROME', 'nom sacré', 'sacre'],
  ['GEORGES', 'celui qui travaille la terre', 'terre'], ['ADAM', 'terre', 'terre'], ['FELIX', 'heureux', 'joie'],
  ['LAETITIA', 'joie', 'joie'], ['VICTOR', 'le vainqueur', 'victoire'], ['VERONIQUE', 'celle qui apporte la victoire', 'victoire'],
  ['PAUL', 'petit'], ['IRENE', 'paix', 'paix'], ['FREDERIC', 'roi pacifique', 'paix'], ['REGIS', 'du roi', 'paix'],
  ['LAURENT', 'celui qui porte le laurier', 'victoire'], ['MAEVA', 'bienvenue'], ['CHLOE', 'la verte'],
  ['MORGANE', 'née de la mer', 'mer'], ['DYLAN', 'grande mer', 'mer'], ['DIDIER', 'désir'], ['NADEGE', 'espérance'],
  ['GISELE', 'otage'], ['BENOIT', 'béni', 'sacre'], ['SEBASTIEN', 'vénéré', 'sacre'], ['QUENTIN', 'cinquième'],
  ['SYLVAIN', 'divinité des forêts'], ['MELANIE', 'de couleur noire'], ['ANAIS', 'innocent'], ['FRANCK', 'libre'],
  ['BERTRAND', 'corbeau brillant'], ['CHANTAL', 'lieu pierreux'], ['ERNEST', 'sérieux'], ['ARMAND', 'homme fort'],
  ['MOHAMED', 'digne de louanges', 'sacre'], ['LUCIE', 'lumière'], ['SARAH', 'princesse', 'paix'], ['MAEL', 'prince', 'paix'],
].map(([cle, sens, famille = cle]) => ({ cle, sens, famille, nom: nomAffiche(cle) }))

function origines() {
  for (const p of SENS) {
    if (!etymologies[p.cle]) throw new Error(`${p.cle} : absent des étymologies`)
    const autres = () => {
      const familles = new Set([p.famille])
      return melanger(SENS).filter((a) => !familles.has(a.famille) && familles.add(a.famille)).slice(0, 3)
    }
    const { article, texte } = etymologies[p.cle]
    const anecdote = `${texte.length > 170 ? '' : `${texte} `}Source : Wiktionnaire, article « ${article} », CC BY-SA 4.0.`
    const commun = { theme: 'origine', niveau: 2, prenom: p.cle, anecdote }
    ajouter({ ...commun, texte: `Quel prénom vient de mots qui veulent dire « ${p.sens} » ?`, bonne: p.nom, fausses: autres().map((a) => a.nom) })
    ajouter({ ...commun, texte: `Que veut dire ${p.nom}, à l'origine ?`, bonne: `« ${p.sens} »`, fausses: autres().map((a) => `« ${a.sens} »`) })
  }
}

function personnalites() {
  // Une mort jeune ou récente n'est pas un jeu
  const vues = new Set()
  const liste = connus.flatMap((p) => p.celebrites.map((c) => ({ ...c, cle: p.cle })))
    .filter((c) => c.image && c.age_deces >= 70 && c.annee_deces <= DERNIERE_ANNEE - 1 && !vues.has(c.nom_complet) && vues.add(c.nom_complet))
  melanger(liste).slice(0, 100).forEach((c, i) => {
    const commun = {
      theme: 'personnalite', niveau: 2, prenom: c.cle, image: c.image,
      anecdote: `${c.nom_complet} (${c.annee_naissance}–${c.annee_deces}), ${c.categorie.toLowerCase()} : ${c.age_deces} ans.`,
    }
    if (i % 2) {
      const fausses = nombres((k) => (c.annee_deces + 4 * k <= DERNIERE_ANNEE ? String(c.annee_deces + 4 * k) : null))
      ajouter({ ...commun, texte: `En quelle année ${c.nom_complet} nous a quittés ?`, bonne: String(c.annee_deces), fausses, ordre: croissant(Number) })
    } else {
      const fausses = nombres((k) => `${c.age_deces + 7 * k} ans`)
      ajouter({ ...commun, texte: `Quel âge avait ${c.nom_complet} à sa mort ?`, bonne: `${c.age_deces} ans`, fausses, ordre: croissant(parseFloat) })
    }
  })
}

// ─── Quiz du jour ───────────────────────────────────

/** Deux questions par niveau, six thèmes et six prénoms différents ; chaque question sert une fois. */
function composerJours() {
  const reste = [1, 2, 3].map((n) => melanger(questions.map((q, i) => ({ ...q, i })).filter((q) => q.niveau === n)))
  const jours = []
  for (;;) {
    const jour = []
    for (const pile of reste) {
      for (let k = 0; k < PAR_NIVEAU; k++) {
        // Le thème le plus fourni d'abord, pour ne pas finir avec un seul thème
        const libres = pile.filter((q) => jour.every((d) => d.theme !== q.theme && d.prenom !== q.prenom))
        if (!libres.length) return jours
        const stock = Map.groupBy(pile, (q) => q.theme)
        const theme = [...new Set(libres.map((q) => q.theme))]
          .map((t) => [t, stock.get(t).length * (0.5 + hasard())]).sort((a, b) => b[1] - a[1])[0][0]
        const q = libres.find((x) => x.theme === theme)
        pile.splice(pile.indexOf(q), 1)
        jour.push(q)
      }
    }
    jours.push(jour.map((q) => q.i))
  }
}

for (const theme of [vivants, epoque, age, comparaisons, oublies, jumeaux, regions, communes, origines, personnalites]) theme()
const jours = composerJours()
fs.writeFileSync(path.join(ROOT, 'shared/quiz.json'),
  `{"debut":"${DEBUT}","jours":${JSON.stringify(jours)},"questions":[\n${questions.map((q) => JSON.stringify(q)).join(',\n')}\n]}\n`)

const compte = {}
for (const q of questions) compte[`${q.niveau} ${q.theme}`] = (compte[`${q.niveau} ${q.theme}`] ?? 0) + 1
console.table(compte)
console.log(`✓ shared/quiz.json : ${questions.length} questions, ${jours.length} quiz du jour`)
