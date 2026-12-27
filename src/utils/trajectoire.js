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

/** Côté où écrire l'étiquette pour qu'une courbe en pente ne la traverse pas. */
function ancrage({ ecart, pente }, maxi) {
  if (Math.abs(pente) < maxi * 0.04) return 'middle'
  return pente > 0 === ecart >= 0 ? 'end' : 'start'
}

/**
 * Tracé des deux courbes d'un duel : fenêtre utile, étiquettes et croisement.
 * La fenêtre s'ouvre quand le plus ancien prénom devient visible, 1950 au plus tard.
 */
export function traceDuel(a, b, depassement) {
  const brutes = [a, b].map((s) => points(s.trajectoire, 'stable'))
  const maxi = Math.max(1, ...brutes.flatMap((s) => [...s.passe, ...s.futur].map((p) => p.vivants)))
  const { debut: origine, pas } = a.trajectoire
  const visible = brutes.map((s) => s.passe.find((p) => p.vivants > maxi * 0.03)?.annee ?? origine)
  const debut = Math.max(origine, Math.min(1950, Math.min(...visible) - pas))
  const fin = brutes[0].futur.at(-1).annee
  const series = brutes.map((s) => ({ ...s, passe: s.passe.filter((p) => p.annee >= debut) }))

  // Étiquette là où les deux courbes sont le plus éloignées, hors des bords
  const tout = series.map((s) => [...s.passe, ...s.futur.slice(1)])
  const marge = (fin - debut) * 0.12
  const etiquettes = [0, 1].map((i) => {
    const autre = tout[1 - i]
    const candidats = tout[i].map((p, k, serie) => ({
      ...p, ecart: p.vivants - autre[k].vivants, pente: (serie[k + 1]?.vivants ?? p.vivants) - (serie[k - 1]?.vivants ?? p.vivants),
    }))
      .filter((p) => p.annee >= debut + marge && p.annee <= fin - marge)
    return candidats.reduce((m, p) => (Math.abs(p.ecart) * p.vivants > Math.abs(m.ecart) * m.vivants ? p : m))
  })

  const { annee } = depassement
  const croisement = annee != null && annee >= debut && annee <= fin
    ? { annee, vivants: (vivantsEn(tout[0], annee) + vivantsEn(tout[1], annee)) / 2 } : null

  return {
    debut, fin, maxi, croisement,
    series: series.map((s, i) => ({ ...s, etiquette: etiquettes[i], ancre: ancrage(etiquettes[i], maxi), dessus: etiquettes[i].ecart >= 0 })),
    graduations: [1925, 1950, 1975, 2000, 2025, 2050, 2075].filter((x) => x >= debut + marge / 2 && x <= fin - marge / 3),
  }
}
