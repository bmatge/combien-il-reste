// Généré par scripts/gen_tokens.js depuis shared/tokens.json — ne pas modifier à la main.
export const COLORS = {
  noir: '#1a1a2e',
  creme: '#faf9f6',
  blanc: '#ffffff',
  bleu: '#2563eb',
  bleuClair: '#dbeafe',
  rouge: '#dc2626',
  rougeClair: '#fee2e2',
  orange: '#ea580c',
  orangeClair: '#fff7ed',
  vert: '#16a34a',
  vertClair: '#dcfce7',
  ambre: '#d97706',
  ambreVif: '#f59e0b',
  ambreClair: '#fffbeb',
  ambreBordure: '#fde68a',
  ambreFonce: '#92400e',
  duel: '#b45309',
  gris: '#6b7280',
  grisClair: '#f3f4f6',
  bordure: '#e5e7eb',
  naissancesH: '#93c5fd',
  naissancesF: '#f9a8d4',
  vivantsFond: '#bbf7d0',
}

/** Couleur par nom de jeton (« rouge-clair »), tel qu'utilisé dans shared/content.fr.json. */
export function color(token) {
  return COLORS[token.replace(/-(\w)/g, (_, c) => c.toUpperCase())]
}
