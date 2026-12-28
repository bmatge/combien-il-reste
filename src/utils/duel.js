/**
 * Textes d'un duel, communs au web et à iOS (ios/CombienKit/Duel.swift) :
 * résultats attendus dans shared/fixtures/duel.json.
 */
import { duel } from '../../shared/stats/duel.js'
import content, { fill } from './content.js'
import { formatSolde } from './fiche.js'
import { dePrenom, formatNumber, nomAffiche } from './prenomUtils.js'

const D = content.duel
const MINUTES_PAR_AN = 365 * 24 * 60
const HEURE = 60
const JOUR = 24 * HEURE

/** Temps moyen entre deux décès, en abrégé : « 1 h 19 », « 2 j 8 h ». */
export function rythmeCourt(deces) {
  const R = D.rythme
  if (deces === 0) return R.aucun
  if (deces === 1) return R.an
  const min = Math.round(MINUTES_PAR_AN / deces)
  if (min < HEURE) return fill(R.minutes, { n: min })
  if (min < JOUR) return fill(R.heures, { h: Math.floor(min / HEURE), m: String(min % HEURE).padStart(2, '0') })
  if (min < 10 * JOUR) {
    const heures = Math.round(min / HEURE)
    const [j, h] = [Math.floor(heures / 24), heures % 24]
    if (h) return fill(R.jours, { j, h })
    return j === 1 ? R.jour : fill(R.jours_ronds, { j })
  }
  if (min < 60 * JOUR) return fill(R.jours_ronds, { j: Math.round(min / JOUR) })
  return fill(R.mois, { n: Math.round(12 / deces) })
}

/** « Il y aura plus de Kevin que de Gérard en 2030 » */
export function verdict(a, b, depassement) {
  const [na, nb] = [nomAffiche(a.prenom), nomAffiche(b.prenom)]
  const devant = depassement.prenom === b.prenom ? nb : na
  return fill(D.verdict[depassement.type], {
    de_devant: dePrenom(devant), de_derriere: dePrenom(devant === na ? nb : na), annee: depassement.annee,
  })
}

/** Tout ce que l'écran du duel affiche, déjà mis en forme. */
export function duelTextes(a, b) {
  const r = duel(a, b)
  const noms = [nomAffiche(a.prenom), nomAffiche(b.prenom)]
  const { annee } = a.annee
  const valeurs = {
    vivants: (s) => formatNumber(s.vivants),
    solde: (s) => formatSolde(s.annee.solde),
    rythme: (s) => rythmeCourt(s.annee.deces),
    moitie: (s) => (s.annee_moitie == null ? D.moitie_aucune : String(s.annee_moitie)),
  }
  const manches = r.manches.map((m) => {
    const t = D.manches[m.cle]
    const ailleurs = m.cle === 'vivants' && (a.nes_ailleurs || b.nes_ailleurs) ? ` ${t.nes_en_france}` : ''
    const note = m.cle === 'vivants' && m.gagnant === null ? t.note_egalite : t.note
    return {
      cle: m.cle,
      titre: fill(t.titre, { annee }),
      valeurs: [a, b].map(valeurs[m.cle]),
      gagnant: m.gagnant,
      part: m.part,
      note: fill(note, { annee, prenom: noms[m.gagnant ?? 0], n: formatNumber(Math.abs(a.vivants - b.vivants)) }) + ailleurs,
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
      if (j) phrases.push(fill(R.jumeau, { de_prenom: dePrenom(noms[i]), jumeau: nomAffiche(j.prenom), score: j.score }))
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
