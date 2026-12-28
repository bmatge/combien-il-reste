/**
 * Règles du quiz, communes au web et à iOS (CombienKit/Quiz.swift) : résultats attendus dans
 * shared/fixtures/quiz.json. Les questions viennent de shared/quiz.json (scripts/build_quiz.js).
 */
import content, { fill } from './content.js'
import { formatNumber } from './prenomUtils.js'

const Q = content.quiz
const T = Q.textes
const JOUR = 86_400_000

/** Jour civil de l'appareil : « 2026-12-28 ». */
export function cleDuJour(date = new Date()) {
  const deux = (n) => String(n).padStart(2, '0')
  return `${date.getFullYear()}-${deux(date.getMonth() + 1)}-${deux(date.getDate())}`
}

const numero = (cle) => Math.round(Date.parse(`${cle}T00:00:00Z`) / JOUR)

/** Les questions d'un jour, les mêmes pour tous. La liste recommence quand elle est épuisée. */
export function quizDuJour({ debut, jours, questions }, cle) {
  const n = jours.length
  const i = (((numero(cle) - numero(debut)) % n) + n) % n
  return jours[i].map((q) => questions[q])
}

/** Six questions au hasard, de la plus facile à la plus difficile, thèmes et prénoms différents. */
export function quizLibre({ questions }, hasard = Math.random) {
  const choisies = []
  for (let k = 0; k < Q.rounds; k++) {
    const niveau = 1 + Math.floor((k * Q.points.length) / Q.rounds)
    const libres = questions.filter((q) => q.niveau === niveau
      && choisies.every((c) => c.theme !== q.theme && c.prenom !== q.prenom))
    // Le thème d'abord : sinon le plus fourni reviendrait sans cesse
    const themes = [...new Set(libres.map((q) => q.theme))]
    const theme = themes[Math.floor(hasard() * themes.length)]
    const parmi = libres.filter((q) => q.theme === theme)
    choisies.push(parmi[Math.floor(hasard() * parmi.length)])
  }
  return choisies
}

/** Points d'un joueur, question par question. `bonus` : une série de bonnes réponses rapporte plus. */
export function scorer(questions, reponses) {
  let serie = 0
  const detail = reponses.map((r, i) => {
    const juste = r === questions[i].bonne
    const bonus = juste ? serie * Q.bonus_serie : 0
    serie = juste ? serie + 1 : 0
    return { juste, bonus, points: juste ? Q.points[questions[i].niveau - 1] + bonus : 0 }
  })
  return {
    detail,
    justes: detail.filter((d) => d.juste).length,
    points: detail.reduce((s, d) => s + d.points, 0),
  }
}

export const verdict = (justes) => Q.verdicts.find((v) => justes >= v.min).text

/** Jours consécutifs jusqu'à aujourd'hui, ou jusqu'à hier si le quiz du jour n'est pas encore joué. */
export function serieEnCours(cles, aujourdhui) {
  const joues = new Set(cles.map(numero))
  let jour = numero(aujourdhui)
  if (!joues.has(jour)) jour--
  let n = 0
  while (joues.has(jour - n)) n++
  return n
}

/** Résultat à partager, sans dévoiler les réponses. `cle` : le jour, ou null en partie libre. */
export function textePartage({ detail, justes, points }, cle) {
  const titre = cle
    ? fill(T.partage_jour, {
        date: new Date(`${cle}T12:00:00Z`).toLocaleDateString('fr-FR', { day: 'numeric', month: 'long', timeZone: 'UTC' }).replace(/^1 /, '1er '),
      })
    : T.partage_libre
  return [
    titre,
    detail.map((d) => (d.juste ? '🟩' : '🟥')).join(''),
    fill(T.partage_score, { justes, total: detail.length, points: formatNumber(points) }),
  ].join('\n')
}

// ─── Mémoire de l'appareil ──────────────────────────

const CLE = 'quiz.v1'
const VIDE = { record: 0, jours: {} }

/** Record et quiz du jour déjà joués ; ils ne quittent pas l'appareil. */
export function lireProgression() {
  try {
    return { ...VIDE, ...JSON.parse(localStorage.getItem(CLE)) }
  } catch {
    return VIDE
  }
}

export function ecrireProgression(progression) {
  try {
    localStorage.setItem(CLE, JSON.stringify(progression))
  } catch {
    // Stockage refusé (navigation privée) : la partie continue, sans mémoire
  }
}

/** Jours dont le quiz est terminé. */
export const joursFinis = ({ jours }) => Object.keys(jours).filter((j) => jours[j].length >= Q.rounds)
