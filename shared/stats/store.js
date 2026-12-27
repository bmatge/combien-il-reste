/**
 * Lecture de `data/stats.db` (statistiques pré-calculées).
 *
 * Schéma :
 *   stats(prenom TEXT PRIMARY KEY, total_naissances INTEGER, data BLOB)
 *   meta(key TEXT PRIMARY KEY, value TEXT)
 *
 * `data` est le JSON de la réponse `/api/prenom?q=`, compressé en DEFLATE brut
 * (RFC 1951, sans en-tête zlib ni gzip) : c'est le format que lit
 * `NSData.decompressed(using: .zlib)` côté iOS.
 */
import zlib from 'node:zlib'
import { normalize, escapeLike } from './normalize.js'

export const SCHEMA_VERSION = 1

export function packStats(obj) {
  return zlib.deflateRawSync(Buffer.from(JSON.stringify(obj), 'utf8'), { level: 9 })
}

export function unpackStats(blob) {
  return JSON.parse(zlib.inflateRawSync(blob).toString('utf8'))
}

/**
 * @param db connexion better-sqlite3 (lecture seule) sur stats.db
 */
export function createStore(db) {
  const getStmt = db.prepare('SELECT data FROM stats WHERE prenom = ?')
  const searchStmt = db.prepare(`
    SELECT prenom FROM stats
    WHERE prenom LIKE ? || '%' ESCAPE '\\'
    ORDER BY (prenom = ?) DESC, total_naissances DESC, prenom
    LIMIT ?
  `)

  /** Stats complètes d'un prénom (déjà normalisé ou non), ou null. */
  function getStats(prenom) {
    const row = getStmt.get(normalize(prenom))
    return row ? unpackStats(row.data) : null
  }

  /** Autocomplétion par préfixe, les prénoms les plus donnés d'abord. */
  function searchPrenoms(query, limit = 8) {
    const norm = normalize(query)
    if (norm.length < 1) return []
    return searchStmt.all(escapeLike(norm), norm, limit).map((r) => r.prenom)
  }

  /** Les prénoms les plus donnés depuis 1900. */
  function topPrenoms(limit) {
    return db.prepare('SELECT prenom FROM stats ORDER BY total_naissances DESC, prenom LIMIT ?')
      .all(limit).map((r) => r.prenom)
  }

  /** Deux prénoms différents, au hasard parmi les plus donnés. */
  function hasard(parmi = 300) {
    const liste = topPrenoms(parmi)
    const i = Math.floor(Math.random() * liste.length)
    const j = (i + 1 + Math.floor(Math.random() * (liste.length - 1))) % liste.length
    return [liste[i], liste[j]]
  }

  function getMeta() {
    const meta = {}
    for (const r of db.prepare('SELECT key, value FROM meta').all()) meta[r.key] = r.value
    return meta
  }

  /** Plus fortes hausses et pertes de la dernière année (calculées au build). */
  function getPalmares() {
    return JSON.parse(getMeta().palmares)
  }

  return { getStats, searchPrenoms, topPrenoms, hasard, getMeta, getPalmares }
}
