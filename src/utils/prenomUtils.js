export { normalize } from '../../shared/stats/normalize.js'

/**
 * Format a number with French locale (narrow no-break space U+202F as thousands separator)
 */
export function formatNumber(n) {
  if (n == null) return '—'
  return Math.round(n).toLocaleString('fr-FR')
}

/**
 * Display prenom in title case: JEAN-PIERRE → Jean-Pierre
 */
export function titleCase(str) {
  return str
    .toLowerCase()
    .replace(/(^|[-' ])(\w)/g, (_, sep, c) => sep + c.toUpperCase())
}
