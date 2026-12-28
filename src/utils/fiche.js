/**
 * Textes de la fiche d'un prénom, communs au web et à iOS (ios/CombienKit/Fiche.swift) :
 * mêmes règles, résultats attendus dans shared/fixtures/fiche.json.
 */
import content, { fill } from './content.js'
import { dePrenom, formatNumber, nomAffiche } from './prenomUtils.js'
import { survivalRate } from './rules.js'

const F = content.fiche
const MINUTES_PAR_AN = 365 * 24 * 60
const JOUR = 24 * 60
const MOIS = MINUTES_PAR_AN / 12

/** 3931 → « +3 931 », -67 → « −67 » */
export function formatSolde(n) {
  if (n === 0) return '0'
  return (n > 0 ? '+' : '\u2212') + formatNumber(Math.abs(n))
}

/** 1 → « 1er », 12 → « 12e » */
export function formatRang(n) {
  return n === 1 ? '1er' : `${formatNumber(n)}e`
}

/** « 1 naissance », « 6 629 décès » : espace insécable entre le nombre et le mot. */
export function compte(textes, n) {
  if (n === 0) return textes.zero
  return n === 1 ? textes.un : fill(textes.plusieurs, { n: formatNumber(n) })
}

/** Temps moyen entre deux décès, ou null s'ils sont trop peu nombreux pour parler de rythme. */
export function rythme(deces) {
  if (deces < 4) return null
  const min = MINUTES_PAR_AN / deces
  if (Math.round(min) < 60) return fill(F.rythme.minutes, { n: Math.round(min) })
  if (min < 2 * JOUR) {
    const m = Math.round(min)
    return fill(F.rythme.heures, { h: Math.floor(m / 60), m: String(m % 60).padStart(2, '0') })
  }
  if (min < 2 * MOIS) return fill(F.rythme.jours, { n: Math.round(min / JOUR) })
  return fill(F.rythme.mois, { n: Math.round(min / MOIS) })
}

const estFeminin = (s) => s.sexe_majoritaire === 'F' && !s.mixte

/** « en France », ou « nés en France » quand beaucoup de porteurs sont nés ailleurs. */
export function enFrance(s) {
  const R = content.resultat
  if (!s.nes_ailleurs) return R.en_france
  return estFeminin(s) ? R.nes_en_france_f : R.nes_en_france
}

/** Jumeaux, même courbe à une autre époque et opposé ; null s'il n'y a rien à en dire. */
function jumeauxTextes(s, prenom) {
  const J = F.jumeaux
  if (s.jumeaux.length === 0 && !s.decale && !s.oppose) return null
  return {
    intro: s.jumeaux.length > 0 ? J.intro : J.aucun,
    liste: s.jumeaux.map((j) => ({ cle: j.prenom, nom: nomAffiche(j.prenom), score: j.score, valeur: fill(J.score, { n: j.score }) })),
    phrases: [
      s.decale && fill(J.decale, { prenom, de_modele: dePrenom(nomAffiche(s.decale.prenom)), ans: s.decale.ans }),
      s.oppose && fill(J.oppose, { prenom: nomAffiche(s.oppose) }),
    ].filter(Boolean),
  }
}

function regionsTextes(s, prenom) {
  if (!s.regionalite) return null
  const R = F.regions
  const { taux, departement, rapport } = s.regionalite
  return {
    titre: fill(R.titre, { prenom }),
    niveau: R.niveaux.find((n) => taux <= n.max).label,
    phrase: rapport >= R.rapport_min
      ? fill(R.phare, { n: formatNumber(rapport), ou: R.departements[departement] }) : R.aucun,
    taux: fill(R.taux, { n: taux }),
  }
}

/** Tout ce que la fiche affiche, déjà mis en forme. */
export function ficheTextes(s) {
  const prenom = nomAffiche(s.prenom)
  const feminin = estFeminin(s)
  const { annee, naissances, deces, solde, rang_naissances, rang_deces } = s.annee
  const A = F.annee
  const D = F.dernier

  let dernier
  if (s.annee_extinction == null) {
    dernier = {
      label: fill(feminin ? D.label_f : D.label_m, { prenom }),
      valeur: feminin ? D.aucun_f : D.aucun,
      detail: feminin ? D.aucun_detail_f : D.aucun_detail,
    }
  } else if (s.en_hausse) {
    const rang = rang_naissances != null && rang_naissances <= F.rang_affiche_max
      ? fill(D.en_hausse_rang, { rang: formatRang(rang_naissances), annee }) : ''
    dernier = {
      label: D.en_hausse_label,
      valeur: D.en_hausse,
      detail: rang + fill(D.en_hausse_detail, { annee: s.annee_extinction }),
    }
  } else {
    dernier = {
      label: fill(feminin ? D.label_f : D.label_m, { prenom }),
      valeur: fill(D.valeur, { annee: s.annee_extinction }),
      detail: fill(D.moitie, { annee: s.annee_moitie }),
    }
  }

  const phrases = []
  if (s.nes_ailleurs) {
    phrases.push(fill(A.nes_ailleurs, {
      n: formatNumber(s.nes_ailleurs.deces), prenom, annee, morts: feminin ? A.mortes : A.morts,
    }))
  }
  if (solde !== 0) {
    phrases.push(fill(solde < 0 ? A.perte : A.gain, { annee, n: formatNumber(Math.abs(solde)), prenom }))
  }
  const r = rythme(deces)
  if (r) phrases.push(fill(feminin ? A.rythme_f : A.rythme_m, { prenom, rythme: r }))
  if (naissances >= F.annee.tension_naissances_min && deces >= 2 * naissances) {
    phrases.push(fill(A.tension, { n: formatNumber(deces / naissances) }))
  }
  if (s.bascule) {
    phrases.push(fill(A[s.bascule.sens + (feminin ? '_f' : '')], { annee: s.bascule.annee }))
  }

  const K = content.kpis
  const taux = survivalRate(s)
  const reperes = []
  if (s.age_median != null) {
    reperes.push({ label: K.age_median.label, valeur: fill(K.age_median.ans, { n: s.age_median }), detail: null })
  }
  reperes.push({
    label: K.pic.label,
    valeur: String(s.pic_annee),
    detail: fill(K.pic.detail, { n: formatNumber(s.pic_naissances) }),
  })
  reperes.push({ label: K.naissances.label, valeur: formatNumber(s.total_naissances), detail: null })
  if (taux != null) reperes.push({ label: K.survie.label, valeur: `${taux}\u00a0%`, detail: null })
  const { caractere, duree } = s.vague
  if (caractere) {
    const C = F.caractere
    reperes.push({
      label: C.label,
      valeur: C[caractere],
      detail: caractere === 'mohicans'
        ? fill(C.detail_mohicans, { n: formatNumber(s.vivants), naissances: formatNumber(s.total_naissances) })
        : fill(C.detail, { n: duree }),
    })
  }
  if (s.mixte && s.vivants_h > 0 && s.vivants_f > 0) {
    reperes.push({
      label: K.repartition.label,
      valeur: `${formatNumber(s.vivants_h)} / ${formatNumber(s.vivants_f)}`,
      detail: null,
    })
  }

  return {
    en_france: enFrance(s),
    solde: {
      label: fill(F.solde.label, { annee }),
      valeur: formatSolde(solde),
      detail: naissances == null
        ? fill(F.solde.detail_non_publie, { deces: compte(F.deces, deces) })
        : fill(F.solde.detail, { naissances: compte(F.naissances, naissances), deces: compte(F.deces, deces) }),
    },
    dernier,
    annee: {
      titre: fill(A.titre, { prenom, annee }),
      rang_deces: { valeur: rang_deces == null ? A.non_classe : formatRang(rang_deces), detail: compte(F.deces, deces) },
      rang_naissances: {
        valeur: rang_naissances == null ? A.non_classe : formatRang(rang_naissances),
        detail: naissances == null ? A.non_publie : compte(F.naissances, naissances),
      },
      phrases,
    },
    reperes,
    jumeaux: jumeauxTextes(s, prenom),
    regions: regionsTextes(s, prenom),
  }
}
