export { normalize, titleCase } from '../../shared/stats/normalize.js'

/**
 * Format a number with French locale (narrow no-break space U+202F as thousands separator)
 */
export function formatNumber(n) {
  if (n == null) return '—'
  return Math.round(n).toLocaleString('fr-FR')
}
