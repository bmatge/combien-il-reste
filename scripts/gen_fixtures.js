/**
 * Génère les fixtures de référence partagées par les tests web et iOS.
 *
 *   data/stats.db + src/utils/*  →  shared/fixtures/
 *
 * Les résultats attendus sont produits par l'implémentation JS, qui fait foi :
 * les tests Swift (ios/CombienKit) vérifient qu'ils retrouvent les mêmes.
 * À relancer après un changement de données, de contenus ou de règles, puis
 * relire le diff avant de le valider.
 *
 * Usage : node scripts/gen_fixtures.js
 */
import Database from 'better-sqlite3'
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import { createStore } from '../shared/stats/index.js'
import { ficheTextes, formatRang, formatRapport, formatSolde, rythme } from '../src/utils/fiche.js'
import { duel } from '../shared/stats/duel.js'
import { adversaires, duelTextes, rythmeCourt } from '../src/utils/duel.js'
import { dePrenom, environ, formatNumber, formatVivants, titleCase } from '../src/utils/prenomUtils.js'
import { getEasterEgg } from '../src/utils/easterEggs.js'
import { quizDuJour, scorer, textePartage, verdict } from '../src/utils/quiz.js'
import {
  statusConfig, qpConfig, qpBarColor, longevityLabel,
  survivalRate, ageMedianSub, survivalSub,
} from '../src/utils/rules.js'

const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..')
const OUT = path.join(ROOT, 'shared', 'fixtures')

// Prénoms représentatifs : très communs, easter eggs, mixte, composé, rares,
// menacé, en voie d'extinction, sans élu, pic récent, sans décès récent, 0 vivant.
const PRENOMS = [
  'JEAN', 'MARIE', 'YVETTE', 'KEVIN', 'CLAUDE', 'JEAN-MARIE', 'MARINE', 'NAPOLEON',
  'JESUS', 'JADE', 'GERARD', 'CAMILLE', 'JEAN-PIERRE', 'CLAUDIUS', 'ADOLPHE',
  'ETHAN', 'GABRIEL', 'LEONTINE', 'NATHALIE', 'ALEXANE', 'LAURENCIE', 'TIMEO',
  'MOHAMED', 'FATIMA', 'MARIA', 'MICHAEL', // beaucoup de porteurs nés à l'étranger
  'AGNELLA', // un seul vivant : le dernier part avant la moitié
  'JOSEFA', // moins de 1 000 vivantes nées en France : pas d'annonce de rareté
  'GERMAINE', 'BERTHE', 'MARIE-THERESE', 'HUGO', 'HAMZA', 'LUCETTE',
]

const SEARCHES = [
  'je', 'JEAN', 'jean-', 'Gér', 'élo', 'yvette', ' luc ', 'ma', 'mar', 'k', "d'", 'anne-m',
  '%', '_', 'a%', 'zzzz', '',
]

const store = createStore(new Database(path.join(ROOT, 'data', 'stats.db'), { readonly: true }))

function write(rel, data) {
  const file = path.join(OUT, rel)
  fs.mkdirSync(path.dirname(file), { recursive: true })
  fs.writeFileSync(file, JSON.stringify(data, null, 2) + '\n')
}

// 1. Stats : la réponse complète, telle que stockée dans stats.db
fs.rmSync(path.join(OUT, 'stats'), { recursive: true, force: true })
const stats = {}
for (const prenom of PRENOMS) {
  const s = store.getStats(prenom)
  if (!s) throw new Error(`Prénom de fixture absent de stats.db : ${prenom}`)
  stats[prenom] = s
  write(`stats/${prenom}.json`, s)
}

// 2. Recherche
write('search.json', SEARCHES.map((query) => ({ query, expected: store.searchPrenoms(query) })))

// 3. Easter eggs : prénoms réels + données synthétiques pour les règles
//    qu'aucun prénom réel ne déclenche aujourd'hui.
const synthetic = [
  { prenom: 'INCONNU', data: { vivants: 150000, nb_elus_total: 0, pic_annee: 1990, quotient_pouvoir: null } },
  { prenom: 'INCONNU', data: { vivants: 1234567, nb_elus_total: 0, pic_annee: 2020, quotient_pouvoir: null } },
  { prenom: 'INCONNU', data: { vivants: 150000, nb_elus_total: 3, pic_annee: 1990, quotient_pouvoir: 0.1 } },
  { prenom: 'INCONNU', data: { vivants: 999, nb_elus_total: 0, pic_annee: 2020, quotient_pouvoir: null } },
  { prenom: 'INCONNU', data: { vivants: 1000, nb_elus_total: 2, pic_annee: 2015, quotient_pouvoir: 0.2 } },
  { prenom: 'INCONNU', data: { vivants: 0, nb_elus_total: 0, pic_annee: 1910, quotient_pouvoir: null } },
  { prenom: 'INCONNU', data: { vivants: 5000, nb_elus_total: 1, pic_annee: 2014, quotient_pouvoir: 0.2 } },
  { prenom: 'JEAN-MARIE', data: { vivants: 64045, nb_elus_total: 100, pic_annee: 1950, quotient_pouvoir: 3 } },
  { prenom: 'JEAN-MARIE', data: { vivants: 64045, nb_elus_total: 100, pic_annee: 1950, quotient_pouvoir: 3.01 } },
  { prenom: 'YVETTE', data: { vivants: 500, nb_elus_total: 0, pic_annee: 1930, quotient_pouvoir: null } },
  { prenom: 'MARINE', data: { vivants: 500, nb_elus_total: 0, pic_annee: 2020, quotient_pouvoir: null } },
]
write('easter_eggs.json', [
  ...PRENOMS.map((prenom) => ({ prenom, stats: prenom, expected: getEasterEgg(prenom, stats[prenom]) })),
  ...synthetic.map(({ prenom, data }) => ({ prenom, data, expected: getEasterEgg(prenom, data) })),
])

// 4. Quiz : jours, points et texte à partager, sur les vraies questions
const quiz = JSON.parse(fs.readFileSync(path.join(ROOT, 'shared', 'quiz.json'), 'utf8'))
const [, deuxieme] = quiz.jours
const questions = quizDuJour(quiz, '2026-12-29')
/** « 1 » : bonne réponse, « 0 » : mauvaise. */
const PARTIES = ['', '1', '0', '101101', '111111', '000000', '011110', '110']
write('quiz.json', {
  jours: ['2026-12-28', '2026-12-29', '2027-01-01', '2026-12-27', '2027-03-28', '2027-10-31', '2030-02-28'].map((cle) => ({
    cle, questions: quizDuJour(quiz, cle).map((q) => quiz.questions.indexOf(q)),
  })),
  parties: PARTIES.map((p) => {
    const reponses = [...p].map((c, i) => (c === '1' ? questions[i].bonne : (questions[i].bonne + 1) % 4))
    const { justes, points, detail } = scorer(questions, reponses)
    return { questions: deuxieme, reponses, justes, points, bonus: detail.map((d) => d.bonus), verdict: verdict(justes),
      partage: textePartage({ justes, points, detail }, '2027-01-01') }
  }),
})

// 5. Formatage
write('format.json', {
  formatNumber: [0, 7, 999, 1000, 86347, 1234567, 906883, 1234.5, 1234.4, null]
    .map((input) => ({ input, expected: formatNumber(input) })),
  formatVivants: [0, 1, 999, 1000, 1005, 4832, 9995, 197948, 818056, 999500, 1234567, null]
    .map((input) => ({ input, expected: formatVivants(input), phrase: input == null ? null : environ(input) })),
  titleCase: ['JEAN', 'JEAN-PIERRE', "ABD'ALLAH", 'MARIE ANGE', 'jean-marie', 'ÉLODIE', 'ANNE-ÉLISE', 'X']
    .map((input) => ({ input, expected: titleCase(input) })),
})

// 6. Règles de présentation
write('rules.json', {
  statut: ["🔴 En voie d'extinction", '🟠 Menacé', '🟡 Rare', '🟢 Commun', 'Inconnu']
    .map((input) => ({ input, expected: statusConfig(input) })),
  qp: [null, 0, 0.1, 0.5, 0.51, 1.5, 1.51, 3, 3.01, 4.15, 5, 7.2]
    .map((input) => ({ input, expected: qpConfig(input), barre: input == null ? null : qpBarColor(input) })),
  longevite: [[50, 70], [55, 70], [64, 70], [65, 70], [66, 70], [70, 70], [74, 70], [75, 70], [84, 70], [85, 70], [101, 70], [80, null], [null, 70], [49, 32], [90, 60], [90, 61]]
    .map(([age_deces, age_median]) => ({ age_deces, age_median, expected: longevityLabel(age_deces, age_median) })),
  kpis: PRENOMS.map((prenom) => {
    const s = stats[prenom]
    const taux = survivalRate(s)
    return {
      prenom,
      taux_survie: taux,
      taux_survie_sous_titre: taux == null ? null : survivalSub(taux),
      age_median_sous_titre: s.age_median == null ? null : ageMedianSub(s.age_median),
    }
  }),
})

// 7. Textes de la fiche
write('fiche.json', {
  solde: [0, 5, -67, 3931, -23450].map((input) => ({ input, expected: formatSolde(input) })),
  rang: [1, 2, 12, 1000, 1001, 6002].map((input) => ({ input, expected: formatRang(input) })),
  rapport: [1.5, 2, 3.8, 9.9, 9.96, 10, 12.4, 24.6].map((input) => ({ input, expected: formatRapport(input) })),
  rythme: [0, 3, 4, 11, 12, 88, 157, 182, 183, 1003, 1344, 4380, 4398, 4399, 6629, 8760, 24030]
    .map((input) => ({ input, expected: rythme(input) })),
  prenoms: PRENOMS.map((prenom) => ({ prenom, expected: ficheTextes(stats[prenom]) })),
})

// 8. Duels : dépassement à venir, passé, jamais ; air de famille ; prénoms rares ; aucun décès
const DUELS = [
  ['KEVIN', 'GERARD'], ['GERARD', 'KEVIN'], ['JEAN', 'MARIE'], ['LEONTINE', 'YVETTE'], ['GABRIEL', 'KEVIN'],
  ['JADE', 'NATHALIE'], ['LAURENCIE', 'ADOLPHE'], ['ALEXANE', 'NAPOLEON'], ['ETHAN', 'TIMEO'], ['CLAUDE', 'CAMILLE'],
  ['MOHAMED', 'GERARD'], ['AGNELLA', 'LAURENCIE'], ['FATIMA', 'MARIA'], ['GERMAINE', 'BERTHE'], ['HUGO', 'HAMZA'],
]
write('duel.json', {
  de: ['Kevin', 'Yvette', 'Yanis', 'Hélène', 'Élodie', 'Yves', 'Ambre', 'Hugo', 'Hugues', 'Honoré', 'Henri', 'Hector',
    'Héloïse', 'Hyacinthe', 'Hamza', 'Hassan', 'Hanna', 'Harry', 'Hugh', 'Heidi', 'Hélin', 'Héliane', 'Hermione', 'Hilarion'].map((input) => ({ input, expected: dePrenom(input) })),
  rythme: [0, 1, 2, 3, 12, 13, 30, 52, 53, 88, 157, 182, 183, 365, 366, 4398, 4399, 6629, 8760, 24030]
    .map((input) => ({ input, expected: rythmeCourt(input) })),
  adversaires: PRENOMS.map((prenom) => ({ prenom, expected: adversaires(stats[prenom]) })),
  duels: DUELS.map(([a, b]) => ({
    a, b, calcul: duel(stats[a], stats[b]), textes: duelTextes(stats[a], stats[b]),
  })),
})

console.log(`✓ shared/fixtures : ${PRENOMS.length} prénoms, ${SEARCHES.length} recherches`)
