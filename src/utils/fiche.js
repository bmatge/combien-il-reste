/**
 * Textes de la fiche d'un prénom, communs au web et à iOS (ios/CombienKit/Fiche.swift) :
 * mêmes règles, résultats attendus dans shared/fixtures/fiche.json.
 */
import content, { fill } from './content.js'
import { dePrenom, environ, formatNumber, formatVivants, nomAffiche } from './prenomUtils.js'
import { compareLongevite, statutAffiche, survivalRate } from './rules.js'
import { points, sommet } from './trajectoire.js'
import { decesDuRythme } from '../../shared/stats/duel.js'

const F = content.fiche
const G = content.graphique
/** Première année du fichier des naissances. */
const ORIGINE = 1900
const MINUTES_PAR_AN = 365 * 24 * 60
const HEURE = 60
const JOUR = 24 * HEURE
const MOIS = MINUTES_PAR_AN / 12

/** 3931 → « +3 931 », -67 → « −67 » */
export function formatSolde(n) {
  if (n === 0) return '0'
  return (n > 0 ? '+' : '\u2212') + formatNumber(Math.abs(n))
}

/** 1 → « 1er », 12 → « 12e », 6002 → « Au-delà du 1 000e » : plus loin, des milliers d'ex æquo. */
export function formatRang(n) {
  if (n > F.rang_max) return fill(F.annee.au_dela, { rang: `${formatNumber(F.rang_max)}e` })
  return n === 1 ? '1er' : `${formatNumber(n)}e`
}

/** 1,53 → « 1,5 », 12,4 → « 12 » : une décimale sous 10. */
export function formatRapport(x) {
  return x < 10 ? (Math.round(x * 10) / 10).toLocaleString('fr-FR') : formatNumber(x)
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
  if (Math.round(min) < 2 * HEURE) return fill(F.rythme.minutes, { n: Math.round(min) })
  if (min < 2 * JOUR) return fill(F.rythme.heures, { h: Math.round(min / HEURE) })
  if (min < 2 * MOIS) return fill(F.rythme.jours, { n: Math.round(min / JOUR) })
  return fill(F.rythme.mois, { n: Math.round(min / MOIS) })
}

export const estFeminin = (s) => s.sexe_majoritaire === 'F' && !s.mixte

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
      s.oppose && fill(s.oppose_feminin ? J.oppose_f : J.oppose, { prenom: nomAffiche(s.oppose) }),
    ].filter(Boolean),
  }
}

function regionsTextes(s, prenom, feminin) {
  if (!s.regionalite) return null
  const R = F.regions
  const { taux, departement, rapport } = s.regionalite
  const rang = R.niveaux.findIndex((n) => taux <= n.max)
  // « Partout en France », puis « 2 fois plus fréquent en Corse » : la phrase fait le lien
  const phare = rang === 0 ? R.phare_partout : R.phare
  return {
    titre: fill(feminin ? R.titre_f : R.titre, { prenom }),
    niveau: R.niveaux[rang].label,
    phrase: rapport >= R.rapport_min
      ? fill(phare, { n: formatRapport(rapport), ou: R.departements[departement] })
      : rang === 0 ? R.aucun : R.aucun_ancrage,
    taux: fill(R.taux, { n: taux }),
  }
}

/** Titre, note et description de la courbe des vivants. */
function courbeTextes(s, prenom, feminin) {
  const { debut } = s.trajectoire
  const { passe } = points(s.trajectoire, 'sans_naissances')
  const haut = sommet(passe)
  const { annee_moitie: moitie, annee_extinction: dernier } = s
  const notes = [
    dernier && moitie < dernier && fill(feminin ? G.note_f : G.note, { moitie, dernier }),
    dernier && moitie === dernier && fill(feminin ? G.note_dernier_f : G.note_dernier, { dernier }),
    debut > ORIGINE && fill(G.note_debut, { debut }),
  ].filter(Boolean)
  const valeurs = { prenom, vivants: environ(s.vivants), annee: s.annee.annee }
  return {
    titre: fill(s.en_hausse || !dernier ? G.titre_depuis : G.titre_disparition, { debut }),
    note: notes.length ? notes.join(' ') : null,
    resume: haut
      ? fill(G.resume_sommet, { ...valeurs, max: environ(haut.vivants), annee_max: haut.annee })
      // 1900 : les seules naissances de l'année, pas les porteurs plus âgés
      : fill(debut === ORIGINE ? G.resume_seul : G.resume_debut, { ...valeurs, depart: environ(passe[0].vivants), debut }),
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
      detail: s.annee_moitie < s.annee_extinction ? fill(D.moitie, { annee: s.annee_moitie }) : D.condition,
    }
  }

  const phrases = []
  const r = rythme(decesDuRythme(s))
  const phraseRythme = r && fill(feminin ? A.rythme_f : A.rythme_m, { prenom, rythme: r })
  if (s.nes_ailleurs) {
    phrases.push(fill(A.nes_ailleurs, {
      n: formatNumber(s.nes_ailleurs.deces), prenom, annee, morts: feminin ? A.mortes : A.morts,
    }))
  }
  // Tous lieux de naissance ici ; les phrases suivantes ne parlent que des nés en France
  if (s.nes_ailleurs && r) phrases.push(phraseRythme)
  // Moins de 3 naissances, non publiées : avec 1 ou 2 décès, le sens du solde est inconnu
  if (solde !== 0 && (naissances != null || deces > 2)) {
    const sens = solde < 0 ? 'perte' : 'gain'
    const champ = !s.nes_ailleurs ? '' : feminin ? '_nes_en_france_f' : '_nes_en_france'
    phrases.push(fill(A[sens + champ], { annee, n: formatNumber(Math.abs(solde)), prenom }))
  }
  if (!s.nes_ailleurs && r) phrases.push(phraseRythme)
  if (naissances >= F.annee.tension_naissances_min && deces >= 2 * naissances) {
    phrases.push(fill(A.tension, { n: formatNumber(deces / naissances) }))
  }
  if (s.bascule) {
    phrases.push(fill(A[s.bascule.sens], { annee: s.bascule.annee }))
  }

  const K = content.kpis
  const taux = survivalRate(s)
  const reperes = []
  if (s.age_median != null) {
    const n = s.age_median
    const age = n > 1 ? fill(K.age_median.ans, { n }) : K.age_median.un_an
    reperes.push({
      label: K.age_median.label,
      valeur: n ? age : K.age_median.moins_un_an,
      detail: n ? fill(K.age_median.detail, { age }) : null,
    })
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
        ? fill(C.detail_mohicans, { n: environ(s.vivants), naissances: formatNumber(s.total_naissances) })
        : fill(C.detail, { n: duree }),
    })
  }
  if (s.mixte && s.vivants_h > 0 && s.vivants_f > 0) {
    reperes.push({
      label: K.repartition.label,
      valeur: `${formatVivants(s.vivants_h)} / ${formatVivants(s.vivants_f)}`,
      detail: null,
    })
  }

  const V = content.resultat
  const P = content.pouvoir
  const lieu = enFrance(s)
  let partage = fill(content.partage.texte, { vivants: environ(s.vivants), prenom, en_france: lieu })
  if (!s.vivants) partage = fill(feminin ? content.partage.aucun_f : content.partage.aucun, { prenom, en_france: lieu })

  return {
    statut: statutAffiche(s), // null : pas de pastille
    en_france: lieu,
    vivants: {
      avant: s.vivants === 0 ? V.aucun : s.vivants < 1000 ? V.encore : V.environ,
      valeur: formatVivants(s.vivants),
      apres: lieu,
      date: fill(V.date, { annee }),
    },
    partage,
    solde: {
      label: s.nes_ailleurs
        ? fill(F.solde.label_nes_en_france, { annee, nes_en_france: lieu }) : fill(F.solde.label, { annee }),
      valeur: formatSolde(solde),
      detail: naissances == null
        ? fill(F.solde.detail_non_publie, { deces: compte(F.deces, deces) })
        : fill(F.solde.detail, { naissances: compte(F.naissances, naissances), deces: compte(F.deces, deces) }),
    },
    dernier,
    courbe: courbeTextes(s, prenom, feminin),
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
    regions: regionsTextes(s, prenom, feminin),
    pouvoir: s.quotient_pouvoir == null ? null : [P.generation, s.nes_ailleurs && P.nes_ailleurs].filter(Boolean).join(' '),
    longevite: compareLongevite(s.age_median) ? fill(content.celebrites.compare, { age_median: s.age_median }) : null,
  }
}
