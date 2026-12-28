import content from './content.js'
import { formatNumber, formatVivants } from './prenomUtils.js'

const { prenoms, generiques } = content.easter_eggs

const OPS = {
  lt: (a, b) => a < b,
  lte: (a, b) => a <= b,
  gt: (a, b) => a > b,
  gte: (a, b) => a >= b,
  eq: (a, b) => a === b,
}

/** Toutes les conditions doivent être vraies. Un champ null ne valide rien. */
function matches(when, data) {
  return when.every(({ field, ...ops }) => {
    // Porteurs souvent nés à l'étranger : leur nombre de vivants n'est pas connu
    const value = field === 'vivants' && data.nes_ailleurs ? null : data[field]
    if (value == null) return false
    return Object.entries(ops).every(([op, ref]) => OPS[op](value, ref))
  })
}

/** Remplace les `{champ}` par la valeur formatée (fr-FR) du champ. */
function interpolate(message, data) {
  return message.replace(/\{(\w+)\}/g, (_, field) => (field === 'vivants' ? formatVivants : formatNumber)(data[field]))
}

export function getEasterEgg(prenom, data) {
  const egg = prenoms[prenom]
  if (!egg) {
    // Règles génériques, fondées sur les données
    if (data) {
      const rule = generiques.find((r) => matches(r.when, data))
      if (rule) return { message: interpolate(rule.message, data), icon: rule.icon }
    }
    return null
  }

  const result = { message: egg.message, icon: egg.icon }
  if (egg.blink) result.blink = true
  if (egg.si && data && matches(egg.si.when, data)) result.message = egg.si.message

  return result.message ? result : null
}
