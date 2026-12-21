/**
 * Textes, seuils et listes partagés avec l'app iOS (shared/content.fr.json).
 */
import content from '../../shared/content.fr.json' with { type: 'json' }

export default content

/** Remplace les `{cle}` d'un gabarit : fill("Round {n}", { n: 2 }) → "Round 2". */
export function fill(template, vars) {
  return template.replace(/\{(\w+)\}/g, (m, k) => (k in vars ? String(vars[k]) : m))
}
