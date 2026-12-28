/**
 * Verdict d'un duel en une phrase, pour la page, l'image et l'aperçu des liens.
 * Les gabarits viennent de `duel.verdict` (content.fr.json).
 */
import { dePrenom } from './normalize.js'

/**
 * @param nom (cle) => prénom tel qu'on l'affiche
 * @param d   résultat de `depassement(a, b)`
 */
export function verdict(gabarits, nom, a, b, d) {
  const [devant, derriere] = d.prenom === b.prenom ? [b, a] : [a, b]
  const valeurs = {
    de_devant: dePrenom(nom(devant.prenom)), de_derriere: dePrenom(nom(derriere.prenom)), annee: d.annee,
  }
  const phrase = gabarits[d.type].replace(/\{(\w+)\}/g, (_, k) => valeurs[k])
  return a.nes_ailleurs || b.nes_ailleurs ? phrase + gabarits.nes_en_france : phrase
}
