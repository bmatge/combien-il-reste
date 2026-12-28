import graphies from '../../shared/graphies.json' with { type: 'json' }
import { titleCase } from '../../shared/stats/normalize.js'

export { dePrenom, normalize, titleCase } from '../../shared/stats/normalize.js'

/** Prénom de la base tel qu'on l'affiche : GERARD → Gérard. */
export function nomAffiche(cle) {
  return graphies[cle] ?? titleCase(cle)
}

/**
 * Format a number with French locale (narrow no-break space U+202F as thousands separator)
 */
export function formatNumber(n) {
  if (n == null) return '—'
  return Math.round(n).toLocaleString('fr-FR')
}
