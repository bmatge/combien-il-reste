/**
 * Normalise un prénom : sans accents, en majuscules, sans espaces autour.
 * Utilisé par le calcul, par l'API et par le front.
 */
export function normalize(str) {
  return str
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toUpperCase()
    .trim()
}

/** Échappe `%`, `_` et `\` pour un `LIKE … ESCAPE '\'`. */
export function escapeLike(str) {
  return str.replace(/[\\%_]/g, (c) => `\\${c}`)
}

/**
 * Display prenom in title case: JEAN-PIERRE → Jean-Pierre
 */
export function titleCase(str) {
  return str
    .toLowerCase()
    .replace(/(^|[-' ])(\w)/g, (_, sep, c) => sep + c.toUpperCase())
}

/** « de Kevin », « d'Yvette », « d'Hélène », « de Yanis » : le y ne s'élide que devant une consonne. */
export function dePrenom(nom) {
  const cle = normalize(nom)
  return /^([AEIOUH]|Y(?![AEIOU]))/.test(cle) ? `d'${nom}` : `de ${nom}`
}
