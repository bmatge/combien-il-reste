/**
 * Ressemblance entre prénoms : corrélation de leurs parts de naissances, année après
 * année. Un clin d'œil, pas une prévision. Calculé au build pour tous les couples.
 */
const DEBUT = 1900

export const JUMEAUX = {
  naissances_min: 2000, // en dessous, la courbe n'est que du bruit
  nb: 3,
  score_min: 80,
  rapport_max: 3, // jumeaux d'ampleur comparable
  // Jumeau décalé : modèle connu, sommets alignés, prénom qui n'est plus en hausse
  modele_min: 20000,
  decalage: [15, 60],
  ecart_sommets: 4,
  recul: 0.6, // part du sommet sous laquelle un prénom est redescendu
  score_decale_min: 90,
  tolerance: 2, // à deux points près, le modèle le plus donné est le plus parlant
  // Opposé
  oppose_min: 50000,
  score_oppose_max: -0.5,
}

/** Centre et réduit : la corrélation devient un produit scalaire. */
function norme(serie) {
  const m = serie.reduce((s, v) => s + v, 0) / serie.length
  const out = serie.map((v) => v - m)
  const n = Math.sqrt(out.reduce((s, v) => s + v * v, 0)) || 1
  return out.map((v) => v / n)
}

function produit(a, b) {
  let s = 0
  for (let i = 0; i < a.length; i++) s += a[i] * b[i]
  return s
}

const pourcent = (r) => Math.round(r * 100)

/** Le plus ressemblant ; à score égal, le plus donné, donc le plus parlant. */
const meilleur = (a, b) => b.score - a.score || b.total - a.total || a.prenom.localeCompare(b.prenom)

/** De -1 à 1. */
export function correlation(a, b) {
  return produit(norme(a), norme(b))
}

/** Parts annuelles lissées sur 3 ans, ramenées à 0–255 : la corrélation n'en dépend pas. */
export function profil(naissances, totaux) {
  const parts = totaux.map((t, i) => (t ? naissances[i] / t : 0))
  const lisse = parts.map((_, i) => (parts[Math.max(0, i - 1)] + parts[i] + parts[Math.min(parts.length - 1, i + 1)]) / 3)
  const max = Math.max(...lisse)
  return lisse.map((v) => Math.round((v / max) * 255))
}

export const sommet = (p) => p.indexOf(Math.max(...p))

/** La vague est passée : sans cela, on ne comparerait que deux débuts de courbe. */
export const redescendu = (p) => p.at(-1) <= JUMEAUX.recul * Math.max(...p)

/**
 * @param lignes   [{ prenom, annee, nombre }] : toutes les naissances
 * @param derniere dernière année connue
 * @param memeNom  (a, b) => true si b n'est qu'une autre orthographe de a
 * @returns Map prénom → { profil, jumeaux, decale, oppose }
 */
export function calculerJumeaux(lignes, derniere, memeNom = () => false) {
  const nb = derniere - DEBUT + 1
  const parPrenom = new Map()
  const totaux = new Array(nb).fill(0)
  for (const { prenom, annee, nombre } of lignes) {
    if (!parPrenom.has(prenom)) parPrenom.set(prenom, new Array(nb).fill(0))
    parPrenom.get(prenom)[annee - DEBUT] += nombre
    totaux[annee - DEBUT] += nombre
  }

  const P = []
  for (const [prenom, serie] of parPrenom) {
    const total = serie.reduce((s, v) => s + v, 0)
    if (total < JUMEAUX.naissances_min) continue
    const p = profil(serie, totaux)
    P.push({ prenom, total, profil: p, z: Float64Array.from(norme(p)), sommet: sommet(p) })
  }

  const [lagMin, lagMax] = JUMEAUX.decalage
  const modeles = P.filter((q) => q.total >= JUMEAUX.modele_min)
  // Un même modèle est comparé à beaucoup de prénoms : ses fenêtres ne sont réduites qu'une fois.
  const fenetres = new Map()
  const fenetre = (q, ans) => {
    const cle = q.prenom + ans
    if (!fenetres.has(cle)) fenetres.set(cle, norme(q.profil.slice(0, nb - ans)))
    return fenetres.get(cle)
  }

  const out = new Map()
  for (const p of P) {
    const proches = []
    const opposes = []
    for (const q of P) {
      if (q === p) continue
      const r = produit(p.z, q.z)
      if (q.total >= JUMEAUX.oppose_min && r <= JUMEAUX.score_oppose_max) opposes.push({ prenom: q.prenom, r })
      const rapport = q.total / p.total
      if (pourcent(r) >= JUMEAUX.score_min && rapport <= JUMEAUX.rapport_max && rapport >= 1 / JUMEAUX.rapport_max && !memeNom(p.prenom, q.prenom)) {
        proches.push({ prenom: q.prenom, total: q.total, score: pourcent(r) })
      }
    }
    proches.sort(meilleur)

    const decales = []
    if (redescendu(p.profil)) {
      for (let ans = lagMin; ans <= Math.min(lagMax, p.sommet); ans++) {
        let z
        for (const q of modeles) {
          if (q === p || Math.abs(q.sommet + ans - p.sommet) > JUMEAUX.ecart_sommets) continue
          z ??= norme(p.profil.slice(ans))
          const score = pourcent(produit(z, fenetre(q, ans)))
          if (score >= JUMEAUX.score_decale_min) decales.push({ prenom: q.prenom, total: q.total, ans, score })
        }
      }
    }

    const seuil = Math.max(0, ...decales.map((d) => d.score)) - JUMEAUX.tolerance
    const [decale = null] = decales.filter((d) => d.score >= seuil).sort((a, b) => b.total - a.total || meilleur(a, b))

    // Un même prénom ne peut pas être à la fois le modèle suivi et l'opposé
    const oppose = opposes.filter((o) => o.prenom !== decale?.prenom)
      .reduce((min, o) => (!min || o.r < min.r ? o : min), null)

    out.set(p.prenom, {
      profil: p.profil,
      jumeaux: proches.slice(0, JUMEAUX.nb).map((j) => ({ prenom: j.prenom, score: j.score })),
      decale: decale && { prenom: decale.prenom, ans: decale.ans, score: decale.score },
      oppose: oppose?.prenom ?? null,
    })
  }
  return out
}
