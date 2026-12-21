/**
 * Non-régression : compare deux handlers `/api/prenom` sur TOUS les prénoms.
 *
 *   node scripts/check_parity.js <ancien_handler.js> [nouveau_handler.js]
 *
 * L'ancien handler lit `data/prenoms.db` et calcule à la volée ; le nouveau
 * lit `data/stats.db`. Les réponses doivent être identiques octet pour octet,
 * à une exception près : `celebrites[].image` vaut null dans la nouvelle
 * réponse quand le fichier n'existe pas dans `public/celebrites`.
 *
 * Pour rejouer la comparaison avec le code d'avant la mutualisation :
 *   git show 247faa7:api/prenom.js > api/_ancien.tmp.js
 *   DB_PATH_ANCIEN=data/prenoms.db node scripts/check_parity.js api/_ancien.tmp.js
 */
import Database from 'better-sqlite3'
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath, pathToFileURL } from 'node:url'

const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..')
const [oldPath, newPath = 'api/prenom.js'] = process.argv.slice(2)
if (!oldPath) {
  console.error('Usage : node scripts/check_parity.js <ancien_handler.js> [nouveau_handler.js]')
  process.exit(2)
}

async function load(file, dbPath) {
  process.env.DB_PATH = dbPath
  const mod = await import(pathToFileURL(path.resolve(file)).href)
  // Les handlers lisent DB_PATH à l'import : on force l'ouverture tout de suite.
  call(mod.default, { search: 'A' })
  return mod.default
}

function call(handler, query) {
  let status = 0
  let body
  const res = {
    setHeader() {},
    status(c) { status = c; return res },
    json(d) { body = d; return res },
  }
  handler({ query }, res)
  return { status, body }
}

const log = console.log
console.log = () => {} // les handlers journalisent l'ouverture de la base
const oldHandler = await load(oldPath, path.join(ROOT, process.env.DB_PATH_ANCIEN || 'data/prenoms.db'))
const newHandler = await load(newPath, path.join(ROOT, 'data', 'stats.db'))
console.log = log

const images = new Set(fs.readdirSync(path.join(ROOT, 'public', 'celebrites')))
const src = new Database(path.join(ROOT, 'data', 'prenoms.db'), { readonly: true })
const prenoms = src.prepare('SELECT DISTINCT prenom FROM naissances ORDER BY prenom').all().map((r) => r.prenom)

let diffs = 0
let imagesNull = 0
for (const prenom of prenoms) {
  const a = call(oldHandler, { q: prenom })
  const b = call(newHandler, { q: prenom })
  // Seule différence admise : image absente → null
  for (const c of a.body.celebrites ?? []) {
    if (c.image && !images.has(c.image)) {
      c.image = null
      imagesNull++
    }
  }
  if (a.status !== b.status || JSON.stringify(a.body) !== JSON.stringify(b.body)) {
    if (diffs++ < 5) log(`✗ ${prenom}\n  ancien : ${JSON.stringify(a.body).slice(0, 300)}\n  nouveau: ${JSON.stringify(b.body).slice(0, 300)}`)
  }
}

// Recherche : mêmes résultats, à l'ordre près entre prénoms ex æquo
// (le nouveau tri départage par ordre alphabétique, l'ancien ne départageait pas).
const totals = new Map(
  src.prepare('SELECT prenom, SUM(nombre) t FROM naissances GROUP BY prenom').all().map((r) => [r.prenom, r.t])
)
const queries = ['a', 'JE', 'jean', 'Jean-', 'gér', 'YVETTE', 'é', 'ma', 'mar', 'marie', 'x', 'zz', 'k', 'KEV',
  "D'", 'o', 'lou', 'ÉLO', 'anne-', 'b', 'ch', 'fran', 'nath', 'th', 'w', 'q', 'inconnuxyz', ' luc ']
let searchDiffs = 0
for (const q of queries) {
  const a = call(oldHandler, { search: q }).body
  const b = call(newHandler, { search: q }).body
  const key = (list) => JSON.stringify(list.map((p) => totals.get(p)))
  const sameSet = a.length === b.length && key(a) === key(b)
  if (!sameSet) {
    searchDiffs++
    log(`✗ recherche « ${q} »\n  ancien : ${a}\n  nouveau: ${b}`)
  }
}

log(`Prénoms comparés : ${prenoms.length} — différences : ${diffs} (images absentes mises à null : ${imagesNull})`)
log(`Recherches comparées : ${queries.length} — différences : ${searchDiffs}`)
process.exit(diffs || searchDiffs ? 1 : 0)
