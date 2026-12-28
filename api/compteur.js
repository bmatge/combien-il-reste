/**
 * Compteur d'usage : un total par jour et par événement, rien d'autre. Ni cookie, ni
 * identifiant, ni adresse IP, ni prénom consulté. Chiffres : `npm run usage` (non publics).
 */
import Database from 'better-sqlite3'
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'

const DEFAUT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..', 'data', 'usage', 'usage.db')

export const EVENEMENTS = [
  'page_accueil', 'page_fiche', 'page_duel_choix', 'page_duel', 'page_quiz',
  'partage_fiche', 'partage_duel', 'partage_quiz', 'tout_savoir', 'app_store',
]
const TAILLE_MAX = Math.max(...EVENEMENTS.map((e) => e.length))

/** Jour civil en France, « 2026-12-28 ». */
const jourFrancais = (date) => date.toLocaleDateString('sv-SE', { timeZone: 'Europe/Paris' })

export function ouvrirCompteur(fichier = process.env.USAGE_DB || DEFAUT) {
  if (fichier !== ':memory:') fs.mkdirSync(path.dirname(fichier), { recursive: true })
  const db = new Database(fichier)
  db.exec('CREATE TABLE IF NOT EXISTS usage (jour TEXT, evenement TEXT, total INTEGER NOT NULL, PRIMARY KEY (jour, evenement)) WITHOUT ROWID')
  const ajout = db.prepare(`INSERT INTO usage VALUES (?, ?, ?)
    ON CONFLICT (jour, evenement) DO UPDATE SET total = total + excluded.total`)
  let attente = new Map() // totaux pas encore écrits
  return {
    /** false si l'événement n'est pas dans la liste. */
    compter(evenement, date = new Date()) {
      if (!EVENEMENTS.includes(evenement)) return false
      const cle = `${jourFrancais(date)} ${evenement}`
      attente.set(cle, (attente.get(cle) || 0) + 1)
      return true
    },
    ecrire() {
      db.transaction(() => attente.forEach((n, cle) => ajout.run(...cle.split(' '), n)))()
      attente = new Map()
    },
    lire(jours) {
      this.ecrire()
      return db.prepare(`SELECT * FROM usage
        WHERE jour IN (SELECT DISTINCT jour FROM usage ORDER BY jour DESC LIMIT ?) ORDER BY jour`).all(jours)
    },
  }
}

let compteur
/** Écrit par paquets : une rafale d'appels ne ralentit pas les pages. */
function demarrer() {
  compteur = ouvrirCompteur()
  const ecrire = () => {
    try {
      compteur.ecrire()
    } catch (err) {
      console.error('Compteur :', err.message)
    }
  }
  setInterval(ecrire, 10_000).unref()
  for (const signal of ['SIGTERM', 'SIGINT']) process.once(signal, () => { ecrire(); process.exit(0) })
}

export function serveCompteur(req, res) {
  const repondre = (code) => {
    if (res.headersSent) return
    res.writeHead(code)
    res.end()
  }
  if (req.method !== 'POST') return repondre(405)
  let corps = ''
  req.on('data', (d) => {
    corps += d
    if (corps.length > TAILLE_MAX) {
      repondre(413)
      req.destroy()
    }
  })
  req.on('end', () => {
    try {
      if (!compteur) demarrer()
      repondre(compteur.compter(corps) ? 204 : 400)
    } catch (err) {
      console.error('Compteur :', err.message)
      repondre(204) // un compteur en panne ne gêne personne
    }
  })
}
