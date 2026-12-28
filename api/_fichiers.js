/** Fichiers JSON lus une seule fois. Un fichier absent vaut null : la fiche s'en passe. */
import fs from 'node:fs'

const lus = new Map()

export function lireJson(chemin) {
  if (!lus.has(chemin)) {
    let contenu = null
    try {
      contenu = JSON.parse(fs.readFileSync(new URL(`../${chemin}`, import.meta.url), 'utf8'))
    } catch (err) {
      console.error(`${chemin} :`, err.message)
    }
    lus.set(chemin, contenu)
  }
  return lus.get(chemin)
}
