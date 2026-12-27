/** Points d'une trajectoire (shared/stats/compute.js) pour les courbes de la fiche et du duel. */

/** @param suite 'sans_naissances' (fiche) ou 'stable' (duel) */
export function points(trajectoire, suite) {
  const { debut, pas, passe } = trajectoire
  const annee = (i) => debut + i * pas
  return {
    passe: passe.map((vivants, i) => ({ annee: annee(i), vivants })),
    futur: [passe.at(-1), ...trajectoire[suite]]
      .map((vivants, i) => ({ annee: annee(passe.length - 1 + i), vivants })),
  }
}

/** Vivants une année donnée, entre deux points. */
export function vivantsEn(serie, annee) {
  const i = serie.findIndex((p) => p.annee >= annee)
  if (i < 0) return null
  if (serie[i].annee === annee || i === 0) return serie[i].vivants
  const [a, b] = [serie[i - 1], serie[i]]
  return a.vivants + ((b.vivants - a.vivants) * (annee - a.annee)) / (b.annee - a.annee)
}

/** Point le plus haut du passé, ou null si c'est aujourd'hui. */
export function sommet(serie) {
  const haut = serie.reduce((m, p) => (p.vivants > m.vivants ? p : m))
  return haut === serie.at(-1) ? null : haut
}

/** 334679 → 335000 : trois chiffres significatifs, pour les étiquettes. */
export function arrondi(n) {
  const u = 10 ** Math.max(0, Math.floor(Math.log10(Math.max(1, n))) - 2)
  return Math.round(n / u) * u
}
