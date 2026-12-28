/**
 * Classes Tailwind par nom de jeton de couleur (shared/tokens.json).
 * Les noms de classes doivent être écrits en entier pour que Tailwind les détecte.
 */
export const BG = {
  rouge: 'bg-rouge',
  'rouge-clair': 'bg-rouge-clair',
  orange: 'bg-orange',
  'orange-clair': 'bg-orange-clair',
  ambre: 'bg-ambre',
  'ambre-vif': 'bg-ambre-vif',
  'ambre-clair': 'bg-ambre-clair',
  vert: 'bg-vert',
  'vert-clair': 'bg-vert-clair',
  bleu: 'bg-bleu',
  'bleu-clair': 'bg-bleu-clair',
  gris: 'bg-gris',
  'gris-clair': 'bg-gris-clair',
}

export const TEXT = {
  rouge: 'text-rouge',
  orange: 'text-orange',
  ambre: 'text-ambre',
  vert: 'text-vert',
  bleu: 'text-bleu',
  gris: 'text-gris',
  noir: 'text-noir',
}

/** Couleurs des deux camps du duel, sur fond clair puis sur fond sombre. */
export const DUEL_TEXTE = ['text-bleu', 'text-duel']
export const DUEL_FOND = ['bg-bleu', 'bg-duel']
export const DUEL_BORD = ['border-bleu', 'border-duel']
export const DUEL_SOMBRE = ['#7aa5ff', '#fbbf24']
