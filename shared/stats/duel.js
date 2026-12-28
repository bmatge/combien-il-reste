/**
 * Duel de deux prénoms, à partir de leurs statistiques (stats.db) : quatre manches,
 * année de dépassement et ressemblance. Aucun texte ici. Porté en Swift dans
 * ios/CombienKit/Duel.swift ; résultats attendus dans shared/fixtures/duel.json.
 */
import { arrondi } from './normalize.js'
import { JUMEAUX, correlation, redescendu, sommet } from './jumeaux.js'

const SIMULTANE_MAX = 50

/** Première année connue des deux courbes : elles ne partent pas toutes de 1900. */
export const debutCommun = (a, b) => Math.max(a.trajectoire.debut, b.trajectoire.debut)

/** Vivants tous les `pas` ans depuis `debut` : passé, puis projection à naissances stables. */
const serie = ({ trajectoire: t }, debut) => [...t.passe.slice((debut - t.debut) / t.pas), ...t.stable]

/**
 * Décès de l'année, pour en donner le rythme : tous les décès quand beaucoup de porteurs
 * sont nés à l'étranger, sinon on annoncerait un rythme bien trop lent.
 */
export const decesDuRythme = (s) => s.nes_ailleurs?.deces ?? s.annee.deces

/**
 * Qui passe devant l'autre, et quand ?
 * `futur` : le second d'aujourd'hui passera devant. `passe` : le premier l'est devenu.
 * `jamais` : aucun croisement, passé ou à venir d'ici la fin de la projection.
 * `eteints`, `rejoints` : idem, mais plus personne, ou autant de chaque, à la fin.
 */
export function depassement(a, b) {
  if (a.vivants === b.vivants) return { type: 'egalite', prenom: null, annee: null }
  const { pas, stable } = a.trajectoire
  const debut = debutCommun(a, b)
  const [sa, sb] = [serie(a, debut), serie(b, debut)]
  const present = sa.length - stable.length - 1
  const signe = Math.sign(a.vivants - b.vivants)
  const ecart = (i) => (sa[i] - sb[i]) * signe // positif quand le premier d'aujourd'hui est devant
  const [premier, second] = signe > 0 ? [a.prenom, b.prenom] : [b.prenom, a.prenom]
  /** Croisement entre deux points, par interpolation. */
  const annee = (i) => debut + (i - 1) * pas + (pas * ecart(i - 1)) / (ecart(i - 1) - ecart(i))

  for (let i = present + 1; i < sa.length; i++) {
    if (ecart(i) < 0) return { type: 'futur', prenom: second, annee: Math.ceil(annee(i)) }
  }
  for (let i = present; i > 0; i--) {
    if (ecart(i - 1) < 0) return { type: 'passe', prenom: premier, annee: Math.ceil(annee(i)) }
  }
  const fin = ecart(sa.length - 1) > 0 ? 'jamais' : sa.at(-1) === 0 ? 'eteints' : 'rejoints'
  return { type: fin, prenom: premier, annee: null }
}

/** Ressemblance des courbes de naissances, de 0 à 100, et meilleur décalage s'il est parlant. */
export function ressemblance(a, b) {
  if (!a.profil || !b.profil) return null
  const score = Math.max(0, Math.round(correlation(a.profil, b.profil) * 100))
  let decalage = null
  if (score < SIMULTANE_MAX) {
    const n = a.profil.length
    for (const [avant, apres] of [[a, b], [b, a]]) {
      if (!redescendu(apres.profil)) continue
      const entreSommets = sommet(apres.profil) - sommet(avant.profil)
      for (let ans = JUMEAUX.decalage[0]; ans <= JUMEAUX.decalage[1]; ans++) {
        if (Math.abs(entreSommets - ans) > JUMEAUX.ecart_sommets) continue
        const r = Math.round(correlation(avant.profil.slice(0, n - ans), apres.profil.slice(ans)) * 100)
        if (r >= JUMEAUX.score_decale_min && r > (decalage?.score ?? 0)) {
          decalage = { avant: avant.prenom, apres: apres.prenom, ans, score: r }
        }
      }
    }
  }
  return { score, decalage }
}

/** Part de la barre, de 5 à 95 %. */
const part = (x, y) => (x + y > 0 ? Math.min(95, Math.max(5, Math.round((x / (x + y)) * 100))) : 50)

function partSolde(x, y) {
  if (x >= 0 && y >= 0) return part(x, y)
  if (x <= 0 && y <= 0) return part(-y, -x)
  return x > y ? 95 : 5
}

/**
 * Les quatre manches. `gagnant` : 0, 1, ou null à égalité ; `part` : largeur de la barre
 * du premier prénom, en %.
 */
export function manches(a, b) {
  const annee = a.annee.annee
  const manche = (cle, va, vb, p) => ({ cle, gagnant: va === vb ? null : va > vb ? 0 : 1, part: p })
  const [da, db] = [decesDuRythme(a), decesDuRythme(b)]
  const [ma, mb] = [a.annee_moitie ?? annee, b.annee_moitie ?? annee]
  return [
    // À l'arrondi affiché : deux « 121 000 » sont à égalité
    manche('vivants', arrondi(a.vivants), arrondi(b.vivants), part(a.vivants, b.vivants)),
    manche('solde', a.annee.solde, b.annee.solde, partSolde(a.annee.solde, b.annee.solde)),
    // Moins de décès : un rythme plus lent
    manche('rythme', -da, -db, part(db, da)),
    manche('moitie', ma, mb, part(ma - annee, mb - annee)),
  ]
}

export function duel(a, b) {
  const m = manches(a, b)
  return {
    manches: m,
    score: [0, 1].map((i) => m.filter((x) => x.gagnant === i).length),
    depassement: depassement(a, b),
    ressemblance: ressemblance(a, b),
  }
}
