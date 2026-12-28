import { debutCommun } from '../../shared/stats/duel.js'

export { arrondi } from './prenomUtils.js'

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

/**
 * Point le plus haut du passé. Null si c'est aujourd'hui, ou le premier point : le vrai
 * sommet est alors peut-être plus ancien que la courbe.
 */
export function sommet(serie) {
  const haut = serie.reduce((m, p) => (p.vivants > m.vivants ? p : m))
  return haut === serie[0] || haut === serie.at(-1) ? null : haut
}

/** Années à écrire sous la courbe d'une fiche, de la première à la dernière. */
export function graduations(debut, fin) {
  return [debut, ...[1950, 2000, 2050].filter((a) => a > debut), fin]
}

/** Côté où écrire l'étiquette pour qu'une courbe en pente ne la traverse pas. */
function ancrage({ ecart, pente }, maxi) {
  if (Math.abs(pente) < maxi * 0.04) return 'middle'
  return pente > 0 === ecart >= 0 ? 'end' : 'start'
}

/**
 * Tracé des deux courbes d'un duel : fenêtre utile, étiquettes et croisement.
 * La fenêtre s'ouvre quand le plus ancien prénom devient visible, 1950 au plus tard, ou
 * dès que les deux courbes sont connues.
 */
export function traceDuel(a, b, depassement) {
  const origine = debutCommun(a, b)
  const brutes = [a, b].map((s) => points(s.trajectoire, 'stable'))
    .map((s) => ({ ...s, passe: s.passe.filter((p) => p.annee >= origine) }))
  const maxi = Math.max(1, ...brutes.flatMap((s) => [...s.passe, ...s.futur].map((p) => p.vivants)))
  const { pas } = a.trajectoire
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
