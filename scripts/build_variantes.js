/**
 * Orthographes proches d'un prénom, affichées sous le chiffre de la fiche iOS.
 *
 *   data/stats.db  →  shared/variantes.json   { "CHRISTELLE": ["CHRISTEL", …] }
 *
 * Deux prénoms sont proches s'ils ont le même sexe majoritaire et la même clé :
 * lettres doublées, y/i, ph/f, k/c/ch, h muet, finales -el/-elle. Aucun total n'est
 * calculé : un rapprochement discutable se voit et ne fausse aucun chiffre.
 *
 * Usage : npm run build:variantes   (après build:appdb)
 */
import Database from 'better-sqlite3'
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import { unpackStats } from '../shared/stats/index.js'

const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..')
const MAXIMUM = 5
const VIVANTS_MIN = 100

/** Même clé, mais prénoms différents : vus en relisant les plus portés. */
const EXCEPTIONS = [
  ['ADAM', 'ADHAM'],
  ['ANNA', 'HANAA'],
  ['CECILE', 'SECIL'],
  ['CELINE', 'SELIN'],
  ['GILLES', 'GHILES'],
  ['HELENE', 'ELLEN'],
  ['JOSE', 'JOSSE'],
]

export function cle(prenom) {
  return prenom
    .replace(/[- ']/g, '-')
    .replace(/PH/g, 'F')
    .replace(/CH(?=[RL])/g, 'K')
    .replace(/CH/g, '#')
    .replace(/C(?=[EIY])/g, 'S')
    .replace(/CK|QU|[CQ]/g, 'K')
    .replace(/Y/g, 'I')
    .replace(/H/g, '')
    .replace(/(.)\1+/g, '$1')
    .replace(/(L|N)E(?=-|$)/g, '$1')
}

const exclus = (a, b) => EXCEPTIONS.some((e) => e.includes(a) && e.includes(b))

/** `prenoms` : [{ prenom, vivants, sexe }] → { PRENOM: [variantes, de la plus portée à la moins portée] } */
export function rapprocher(prenoms) {
  const groupes = new Map()
  for (const p of prenoms) {
    if (p.vivants < VIVANTS_MIN) continue
    const k = `${cle(p.prenom)}|${p.sexe}`
    if (!groupes.has(k)) groupes.set(k, [])
    groupes.get(k).push(p)
  }
  const variantes = {}
  for (const g of groupes.values()) {
    g.sort((a, b) => b.vivants - a.vivants || (a.prenom < b.prenom ? -1 : 1))
    for (const { prenom } of g) {
      const v = g.map((x) => x.prenom).filter((x) => x !== prenom && !exclus(prenom, x)).slice(0, MAXIMUM)
      if (v.length) variantes[prenom] = v
    }
  }
  return Object.fromEntries(Object.entries(variantes).sort(([a], [b]) => (a < b ? -1 : 1)))
}

export function lire(fichier = path.join(ROOT, 'data', 'stats.db')) {
  return new Database(fichier, { readonly: true, fileMustExist: true })
    .prepare('SELECT prenom, data FROM stats')
    .all()
    .map(({ prenom, data }) => {
      const s = unpackStats(data)
      return { prenom, vivants: s.vivants, sexe: s.sexe_majoritaire }
    })
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const variantes = rapprocher(lire())
  const sortie = path.join(ROOT, 'shared', 'variantes.json')
  fs.writeFileSync(sortie, `${JSON.stringify(variantes, null, 0).replace(/\],/g, '],\n')}\n`)
  console.log(`✓ shared/variantes.json : ${Object.keys(variantes).length} prénoms, ${fs.statSync(sortie).size >> 10} Ko`)
}
