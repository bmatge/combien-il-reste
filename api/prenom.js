/**
 * API `/api/prenom` : lit les statistiques pré-calculées dans `data/stats.db`.
 * Aucun calcul ici : tout est fait au build par `scripts/build_app_db.js`
 * (logique dans `shared/stats/compute.js`).
 */
import Database from 'better-sqlite3'
import path from 'path'
import { fileURLToPath } from 'url'
import { lireJson } from './_fichiers.js'
import { createStore } from '../shared/stats/store.js'
import { normalize } from '../shared/stats/normalize.js'

const __dirname = path.dirname(fileURLToPath(import.meta.url))
const DB_PATH = process.env.DB_PATH || path.join(__dirname, '..', 'data', 'stats.db')

let store
export function getStore() {
  if (!store) {
    console.log(`Opening database: ${DB_PATH}`)
    const db = new Database(DB_PATH, { readonly: true, fileMustExist: true })
    store = createStore(db)
    console.log(`Database opened successfully`)
  }
  return store
}

/** `{ article, texte }` tiré du Wiktionnaire, ou null (scripts/build_etymologies.py). */
export function etymologieDe(prenom) {
  const prenoms = lireJson('shared/etymologies.json')?.prenoms
  return prenoms && Object.hasOwn(prenoms, prenom) ? prenoms[prenom] : null
}

export default function handler(req, res) {
  const { q, search } = req.query

  // CORS
  res.setHeader('Access-Control-Allow-Origin', '*')
  res.setHeader('Cache-Control', 's-maxage=3600, stale-while-revalidate')

  try {
    if (search) {
      return res.status(200).json(getStore().searchPrenoms(search))
    }

    if (!q) {
      return res.status(400).json({ error: 'Missing ?q=PRENOM parameter' })
    }

    const prenom = normalize(q)
    const stats = getStore().getStats(prenom)

    if (!stats) {
      return res.status(404).json({ error: 'Prénom non trouvé', prenom })
    }

    return res.status(200).json({ ...stats, etymologie: etymologieDe(prenom) })
  } catch (err) {
    console.error(err)
    return res.status(500).json({ error: 'Internal error', message: err.message })
  }
}

export function servePalmares(req, res) {
  res.setHeader('Cache-Control', 'public, max-age=3600')
  res.status(200).json(getStore().getPalmares())
}

export function serveHasard(req, res) {
  res.setHeader('Cache-Control', 'no-store')
  res.status(200).json(getStore().hasard())
}
