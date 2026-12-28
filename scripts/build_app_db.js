/**
 * Pré-calcule les statistiques de tous les prénoms.
 *
 *   data/prenoms.db  →  data/stats.db     (tous les prénoms)
 *                    →  data/widget.json  (prénoms du widget iOS « Prénom du jour »)
 *
 * `stats.db` est la base que lisent l'API web et l'app iOS : elles ne font
 * aucun calcul. À relancer après chaque `build_db.py` ou changement dans
 * `shared/stats/compute.js`.
 *
 * Usage : node scripts/build_app_db.js [--src data/prenoms.db] [--out data/stats.db]
 */
import Database from 'better-sqlite3'
import crypto from 'node:crypto'
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import { createCalculator, packStats, SCHEMA_VERSION } from '../shared/stats/index.js'
import { enFrance, estFeminin } from '../src/utils/fiche.js'

const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..')

function arg(name, fallback) {
  const i = process.argv.indexOf(name)
  return i > -1 ? process.argv[i + 1] : fallback
}

const SRC = path.resolve(arg('--src', path.join(ROOT, 'data', 'prenoms.db')))
const OUT = path.resolve(arg('--out', path.join(ROOT, 'data', 'stats.db')))
const IMAGES_DIR = path.join(ROOT, 'public', 'celebrites')
const WIDGET_OUT = path.join(path.dirname(OUT), 'widget.json')
const WIDGET_SIZE = 366 // un prénom par jour de l'année

function sha256(file) {
  const hash = crypto.createHash('sha256')
  const fd = fs.openSync(file, 'r')
  const buf = Buffer.alloc(1 << 20)
  let n
  while ((n = fs.readSync(fd, buf, 0, buf.length)) > 0) hash.update(buf.subarray(0, n))
  fs.closeSync(fd)
  return hash.digest('hex')
}

const t0 = Date.now()
const src = new Database(SRC, { readonly: true, fileMustExist: true })
src.pragma('cache_size = -64000')
const variantes = JSON.parse(fs.readFileSync(path.join(ROOT, 'shared', 'variantes.json'), 'utf8'))
const calc = createCalculator(src, variantes)

// Photos réellement présentes : une image référencée mais absente devient null,
// pour que ni le web ni iOS n'aient à gérer un fichier manquant.
const images = new Set(fs.existsSync(IMAGES_DIR) ? fs.readdirSync(IMAGES_DIR) : [])
if (images.size === 0) {
  console.warn(`⚠️  ${IMAGES_DIR} est vide ou absent : toutes les photos seront à null.`)
}

const tmp = `${OUT}.tmp`
fs.rmSync(tmp, { force: true })
const out = new Database(tmp)
out.pragma('journal_mode = OFF')
out.pragma('synchronous = OFF')
out.exec(`
  CREATE TABLE stats (
    prenom TEXT PRIMARY KEY,
    total_naissances INTEGER NOT NULL,
    data BLOB NOT NULL
  );
  CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT);
`)

const insert = out.prepare('INSERT INTO stats (prenom, total_naissances, data) VALUES (?, ?, ?)')
const prenoms = calc.listPrenoms()
let imagesManquantes = 0
const widget = []

out.exec('BEGIN')
prenoms.forEach((prenom, i) => {
  const stats = calc.computeStats(prenom)
  for (const c of stats.celebrites) {
    if (c.image && !images.has(c.image)) {
      c.image = null
      imagesManquantes++
    }
  }
  insert.run(prenom, stats.total_naissances, packStats({ prenom, ...stats }))
  widget.push({
    prenom,
    vivants: stats.vivants,
    statut: stats.statut,
    deces_par_an: stats.deces_par_an,
    annee_extinction: stats.annee_extinction,
    total_naissances: stats.total_naissances,
    ...(stats.nes_ailleurs && { nes_en_france: enFrance(stats) }),
    ...(stats.en_hausse && { en_hausse: true }),
    ...(estFeminin(stats) && { feminin: true }),
  })
  if ((i + 1) % 5000 === 0) console.log(`  ${i + 1} / ${prenoms.length}`)
})

const setMeta = out.prepare('INSERT INTO meta (key, value) VALUES (?, ?)')
setMeta.run('schema_version', String(SCHEMA_VERSION))
setMeta.run('build_date', new Date().toISOString())
setMeta.run('current_year', String(calc.currentYear))
setMeta.run('source_sha256', sha256(SRC))
setMeta.run('palmares', JSON.stringify(calc.palmares()))
setMeta.run('nb_prenoms', String(prenoms.length))
out.exec('COMMIT')
out.exec('VACUUM')
out.close()
src.close()

fs.renameSync(tmp, OUT)

// Widget : les prénoms les plus donnés, sans embarquer la base dans l'extension.
// Ordre alphabétique : le choix du jour reste stable d'un build à l'autre.
const top = widget
  .sort((a, b) => b.total_naissances - a.total_naissances || a.prenom.localeCompare(b.prenom))
  .slice(0, WIDGET_SIZE)
  .map((w) => ({
    prenom: w.prenom,
    vivants: w.vivants,
    statut: w.statut,
    deces_par_an: w.deces_par_an,
    annee_extinction: w.annee_extinction,
    // Absents dans la plupart des cas
    nes_en_france: w.nes_en_france,
    en_hausse: w.en_hausse,
    feminin: w.feminin,
  }))
  .sort((a, b) => a.prenom.localeCompare(b.prenom))
fs.writeFileSync(WIDGET_OUT, JSON.stringify({ current_year: calc.currentYear, prenoms: top }) + '\n')
const mo = (fs.statSync(OUT).size / 1e6).toFixed(1)
console.log(
  `✓ ${path.relative(ROOT, OUT)} : ${prenoms.length} prénoms, ${mo} Mo, ` +
  `${imagesManquantes} photo(s) absente(s) mise(s) à null, ${((Date.now() - t0) / 1000).toFixed(0)} s`
)
console.log(`✓ ${path.relative(ROOT, WIDGET_OUT)} : ${top.length} prénoms`)
