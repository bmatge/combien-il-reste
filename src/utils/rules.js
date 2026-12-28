/**
 * Règles de présentation partagées avec iOS : seuils et libellés viennent de
 * shared/content.fr.json, et les résultats attendus de shared/fixtures/.
 */
import content from './content.js'

/** « 🟡 Rare » → « Rare » */
export function statusLabel(statut) {
  return statut.replace(/^[^\w\s]*\s*/, '').replace(/^(🔴|🟠|🟡|🟢)\s*/, '')
}

/** Couleurs (noms de jetons) du badge de statut. */
export function statusConfig(statut) {
  const label = statusLabel(statut)
  const found = content.statuts.find((s) => s.label === label)
    ?? content.statuts.find((s) => s.label === content.statut_defaut)
  return { ...found, label }
}

/** Libellé, couleur et largeur (0–1) de la jauge du Quotient de Pouvoir. */
export function qpConfig(qp) {
  const { aucun, paliers, defaut, barre_max, largeur_min } = content.pouvoir
  if (qp === null || qp === undefined) return { ...aucun, width: 0 }
  const palier = paliers.find((p) => qp > p.gt)
  if (palier) return { label: palier.label, couleur: palier.couleur, width: Math.min(qp / barre_max, 1) }
  return { ...defaut, width: Math.max(qp / barre_max, largeur_min) }
}

/** Couleur d'une barre du détail par niveau de mandat. */
export function qpBarColor(qp) {
  const palier = content.pouvoir.paliers.find((p) => qp > p.gt)
  return (palier ?? content.pouvoir.defaut).couleur
}

/** Statut à afficher, ou null : sans les porteurs nés à l'étranger, Fatima serait « Rare ». */
export function statutAffiche(s) {
  return s.nes_ailleurs ? null : s.statut
}

/** Comparer un âge au décès à celui des vivants n'a de sens que pour un prénom âgé. */
export function compareLongevite(ageMedian) {
  return ageMedian != null && ageMedian > content.celebrites.longevite.age_median_gt
}

/** Longévité d'une personnalité par rapport à l'âge médian du prénom ; null si celui-ci est trop jeune. */
export function longevityLabel(ageDeces, ageMedian) {
  if (!compareLongevite(ageMedian) || ageDeces == null) return null
  const diff = ageDeces - ageMedian
  const { paliers, defaut } = content.celebrites.longevite
  const palier = paliers.find((p) => (p.lte != null ? diff <= p.lte : diff >= p.gte))
  return palier ? { text: palier.text, couleur: palier.couleur } : defaut
}

/** Taux de survie en %, arrondi, ou null. */
export function survivalRate(data) {
  return data.total_naissances > 0
    ? Math.round((data.vivants / data.total_naissances) * 100)
    : null
}

export function ageMedianSub(ageMedian) {
  const k = content.kpis.age_median
  if (ageMedian < k.jeune_lt) return k.jeune
  if (ageMedian > k.vieillissant_gt) return k.vieillissant
  return null
}

export function survivalSub(rate) {
  const k = content.kpis.survie
  if (rate > k.haut_gt) return k.haut
  if (rate < k.bas_lt) return k.bas
  return null
}

/**
 * Score du quiz : proximité logarithmique, jamais 0.
 * error = |log10(estimation / réel)| → 0 = parfait, 1 = facteur 10
 * score = max(1, round(score_max · e^(−2·error)))
 */
export function computeScore(guess, actual) {
  if (actual <= 0 || guess <= 0) return 1
  const error = Math.abs(Math.log10(guess / actual))
  return Math.max(1, Math.round(content.quiz.score_max * Math.exp(-2 * error)))
}

export function scoreLabel(score) {
  const palier = content.quiz.paliers_score.find((p) => score >= p.gte)
  return palier ? { text: palier.text, couleur: palier.couleur } : content.quiz.score_defaut
}
