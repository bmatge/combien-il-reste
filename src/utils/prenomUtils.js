import graphies from '../../shared/graphies.json' with { type: 'json' }
import { arrondi, titleCase } from '../../shared/stats/normalize.js'

export { arrondi, dePrenom, normalize, titleCase } from '../../shared/stats/normalize.js'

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

/** Nombre de vivants affiché : 197948 → « 198 000 », 962 → « 962 ». C'est une estimation. */
export function formatVivants(n) {
  return n == null ? formatNumber(n) : formatNumber(arrondi(n))
}

/** Dans une phrase : « environ 198 000 », mais « 962 ». */
export function environ(n) {
  return n < 1000 ? formatVivants(n) : `environ ${formatVivants(n)}`
}
