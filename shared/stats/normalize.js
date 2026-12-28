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

/**
 * Prénoms à h muet, par leur début : d'Hélène, d'Hugo, d'Honoré. Les autres (Hamza, Hassan,
 * Harry, Hanna…) viennent de langues où le h se prononce : de Hamza. Même liste en Swift
 * (CombienKit/Duel.swift), vérifiée par shared/fixtures/duel.json.
 */
const H_MUET = /^H(ADRI|ARMONIE|EBE|ECTOR|EDWIGE|ELEN|ELIAN|ELIE|ELIO|ELO|ENRI|ENRY|ERA|ERBERT|ERCUL|ERMANCE|ERMEL|ERMIN|ERMIO|ERV|ILAIR|ILAR|ILDE|IPPO|OMER|ONOR|ORACE|ORTEN|UBERT|UGO|UGU|UMBERT|YACIN)/

/** « de Kevin », « d'Yvette », « d'Hélène », « de Hamza », « de Yanis » : le y ne s'élide que devant une consonne. */
export function dePrenom(nom) {
  const cle = normalize(nom)
  return /^([AEIOU]|Y(?![AEIOU]))/.test(cle) || H_MUET.test(cle) ? `d'${nom}` : `de ${nom}`
}

/** 334679 → 335000 : trois chiffres significatifs. Pour l'affichage seulement, jamais pour un calcul. */
export function arrondi(n) {
  const u = 10 ** Math.max(0, Math.floor(Math.log10(Math.max(1, n))) - 2)
  return Math.round(n / u) * u
}
