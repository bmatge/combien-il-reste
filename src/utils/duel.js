/**
 * Textes d'un duel, communs au web et à iOS (ios/CombienKit/Duel.swift) :
 * résultats attendus dans shared/fixtures/duel.json.
 */
import { decesDuRythme, duel } from '../../shared/stats/duel.js'
import { verdict as verdictTexte } from '../../shared/stats/verdict.js'
import content, { fill } from './content.js'
import { formatSolde } from './fiche.js'
import { arrondi, dePrenom, environ, formatVivants, nomAffiche } from './prenomUtils.js'

const D = content.duel
const MINUTES_PAR_AN = 365 * 24 * 60
const HEURE = 60
const JOUR = 24 * HEURE

/** Temps moyen entre deux décès, en abrégé : « 79 min », « 6 h », « 3 jours ». */
export function rythmeCourt(deces) {
  const R = D.rythme
  if (deces === 0) return R.aucun
  if (deces === 1) return R.an
  const min = Math.round(MINUTES_PAR_AN / deces)
  if (min < 2 * HEURE) return fill(R.minutes, { n: min })
  if (min < 2 * JOUR) return fill(R.heures, { h: Math.round(min / HEURE) })
  if (min < 60 * JOUR) return fill(R.jours_ronds, { j: Math.round(min / JOUR) })
  return fill(R.mois, { n: Math.round(12 / deces) })
}

/** « Il y aura plus de Kevin que de Gérard à partir de 2030 » */
export function verdict(a, b, depassement) {
  return verdictTexte(D.verdict, nomAffiche, a, b, depassement)
}

/** Adversaires suggérés d'un prénom : son jumeau ou sa jumelle, son aîné, son opposé. */
export function adversaires(s) {
  const [j] = s.jumeaux
  return [
    j && [j.prenom, j.feminin ? D.adversaire_jumeau_f : D.adversaire_jumeau],
    s.decale && [s.decale.prenom, D.adversaire_decale],
    s.oppose && [s.oppose, s.oppose_feminin ? D.adversaire_oppose_f : D.adversaire_oppose],
  ].filter(Boolean).map(([cle, texte]) => ({ cle, texte: fill(texte, { prenom: nomAffiche(cle), ans: s.decale?.ans }) }))
}

/** Tout ce que l'écran du duel affiche, déjà mis en forme. */
export function duelTextes(a, b) {
  const r = duel(a, b)
  const noms = [nomAffiche(a.prenom), nomAffiche(b.prenom)]
  const { annee } = a.annee
  const valeurs = {
    vivants: (s) => formatVivants(s.vivants),
    solde: (s) => formatSolde(s.annee.solde),
    rythme: (s) => rythmeCourt(decesDuRythme(s)),
    moitie: (s) => (s.annee_moitie == null ? D.moitie_aucune : String(s.annee_moitie)),
  }
  const ailleurs = [a, b].some((s) => s.nes_ailleurs)
  // Écart des valeurs affichées, pour que la soustraction tombe juste sous les yeux du lecteur
  const ecart = Math.abs(arrondi(a.vivants) - arrondi(b.vivants))
  const approche = Math.max(a.vivants, b.vivants) >= 1000
  const enMots = approche && ecart < 1000 ? `environ ${formatVivants(ecart)}` : environ(ecart)
  const manches = r.manches.map((m) => {
    const t = D.manches[m.cle]
    let { note } = t
    if (m.cle === 'vivants' && ecart < 2) note = ecart ? t.note_un : approche ? t.note_proche : t.note_egalite
    if (ailleurs && t.nes_ailleurs) note += ` ${t.nes_ailleurs}`
    return {
      cle: m.cle,
      titre: fill(t.titre, { annee }),
      valeurs: [a, b].map(valeurs[m.cle]),
      gagnant: m.gagnant,
      part: m.part,
      note: fill(note, { annee, prenom: noms[m.gagnant ?? 0], n: enMots }),
    }
  })

  const R = D.ressemblance
  let ressemblance = null
  if (r.ressemblance) {
    const { score, decalage } = r.ressemblance
    const phrases = []
    if (decalage) {
      phrases.push(fill(R.decalage, {
        ans: decalage.ans, score: decalage.score, de_avant: dePrenom(nomAffiche(decalage.avant)), apres: nomAffiche(decalage.apres),
      }))
    }
    for (const [i, s] of [a, b].entries()) {
      const [j] = s.jumeaux
      if (j) phrases.push(fill(j.feminin ? R.jumeau_f : R.jumeau, { de_prenom: dePrenom(noms[i]), jumeau: nomAffiche(j.prenom), score: j.score }))
    }
    ressemblance = { valeur: fill(R.valeur, { n: score }), phrases }
  }

  const v = verdict(a, b, r.depassement)
  const score = `${r.score[0]}\u00a0–\u00a0${r.score[1]}`
  return {
    noms,
    score,
    manches,
    verdict: v,
    depassement: r.depassement,
    ressemblance,
    partage: fill(D.partage.texte, { a: noms[0], b: noms[1], score, verdict: v }),
  }
}
