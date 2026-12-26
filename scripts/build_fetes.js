/**
 * Construit les fêtes embarquées dans l'app iOS.
 *
 *   shared/fetes/calendrier.txt  date usuelle de chaque prénom (saisie à la main)
 *   shared/fetes/alias.txt       variantes et diminutifs (saisis à la main)
 *   shared/fetes/saints.json     data.gouv.fr « Les saints et fêtes du calendrier »
 *                          →  shared/fetes.json
 *
 * saints.json ne sert qu'à recouper le calendrier et à proposer les autres dates :
 * il lui manque trop de prénoms courants pour donner la date principale.
 *
 * Usage : node scripts/build_fetes.js [--verifier]
 *   --verifier liste les prénoms dont la date n'est pas confirmée par saints.json
 */
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import { normalize } from '../shared/stats/normalize.js'

const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..')
const SRC = path.join(ROOT, 'shared', 'fetes')

const lignes = (nom) =>
  fs.readFileSync(path.join(SRC, nom), 'utf8').split('\n').filter((l) => l.trim() && !l.startsWith('#'))
const liste = (s) => s.split(',').map((p) => p.trim()).filter(Boolean)

/** 366 jours possibles, 29 février compris. */
export function joursPossibles() {
  const jours = []
  for (let d = new Date(Date.UTC(2024, 0, 1)); d.getUTCFullYear() === 2024; d.setUTCDate(d.getUTCDate() + 1)) {
    jours.push(d.toISOString().slice(5, 10))
  }
  return jours
}

/** Prénom d'un libellé « St-Philippe de Néri », ou null (fêtes, groupes). */
export function prenomDuSaint(libelle) {
  const m = libelle.trim().match(/^Ste?[-\s]+([^\s,(]+)/)
  return m ? normalize(m[1]) : null
}

export function construire() {
  const jours = joursPossibles()
  const fetes = {}
  const date = new Map()
  const autres = {} // autres dates possibles, avec le nom du saint pour que l'utilisateur choisisse
  const ajouterAutre = (cle, jour, saint) => {
    if (!autres[cle]?.some((a) => a.jour === jour)) (autres[cle] ??= []).push({ jour, saint })
  }
  for (const l of lignes('calendrier.txt')) {
    const jour = l.slice(0, 5)
    if (!jours.includes(jour) || fetes[jour]) throw new Error(`Jour invalide ou en double : ${l}`)
    fetes[jour] = []
    for (const p of liste(l.slice(5))) {
      const m = p.match(/^\((.+) = (.+)\)$/)
      if (m) ajouterAutre(normalize(m[1]), jour, m[2])
      else fetes[jour].push(p)
    }
    for (const p of fetes[jour]) {
      if (date.has(normalize(p))) throw new Error(`${p} a deux dates principales`)
      date.set(normalize(p), jour)
    }
  }
  const absents = jours.filter((j) => !fetes[j])
  if (absents.length) throw new Error(`Jours absents : ${absents}`)

  const alias = {}
  for (const l of lignes('alias.txt')) {
    const [cible, noms] = l.split(':')
    const cle = normalize(cible)
    if (!date.has(cle)) throw new Error(`Alias vers un prénom sans fête : ${cible}`)
    for (const nom of liste(noms).map(normalize)) {
      if (date.has(nom)) throw new Error(`${nom} a sa propre fête, l'alias est inutile`)
      if (alias[nom] && alias[nom] !== cle) throw new Error(`${nom} a deux alias`)
      alias[nom] = cle
    }
  }

  const confirmes = new Set()
  const saints = JSON.parse(fs.readFileSync(path.join(SRC, 'saints.json'), 'utf8'))
  // Le fichier a interverti mai et juin (Kévin y est le 3 mai) et compte un 31 juin.
  ;[saints[5], saints[6]] = [saints[6], saints[5]]
  delete saints[6][31]
  for (const [mois, parJour] of Object.entries(saints)) {
    for (const [j, libelles] of Object.entries(parJour)) {
      const jour = `${mois.padStart(2, '0')}-${j.padStart(2, '0')}`
      if (!jours.includes(jour)) throw new Error(`Jour inconnu dans saints.json : ${jour}`)
      for (const brut of libelles) {
        const libelle = brut.replaceAll('à«', 'ë').replace(/\s+/g, ' ').trim()
        const cle = prenomDuSaint(libelle)
        if (!date.has(cle)) continue
        if (date.get(cle) === jour) confirmes.add(cle)
        else ajouterAutre(cle, jour, libelle.replace(/^(Ste?)[-\s]+/, (_, s) => (s === 'St' ? 'Saint ' : 'Sainte ')))
      }
    }
  }
  for (const a of Object.values(autres)) a.sort((x, y) => x.jour.localeCompare(y.jour))

  const tri = (o) => Object.fromEntries(Object.entries(o).sort(([a], [b]) => (a < b ? -1 : 1)))
  return {
    sortie: { fetes: tri(fetes), alias: tri(alias), autres: tri(autres) },
    nonConfirmes: [...date].filter(([p]) => !confirmes.has(p)),
  }
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const { sortie, nonConfirmes } = construire()
  const out = path.join(ROOT, 'shared', 'fetes.json')
  const bloc = (o) => Object.entries(o).map(([k, v]) => `    ${JSON.stringify(k)}: ${JSON.stringify(v)}`).join(',\n')
  fs.writeFileSync(out, `{\n${Object.entries(sortie).map(([k, v]) => `  "${k}": {\n${bloc(v)}\n  }`).join(',\n')}\n}\n`)
  const nb = Object.values(sortie.fetes).flat().length
  console.log(`✓ shared/fetes.json : ${nb} prénoms fêtés, ${Object.keys(sortie.alias).length} alias, ${nb - nonConfirmes.length} dates confirmées par saints.json`)
  if (process.argv.includes('--verifier')) for (const [p, j] of nonConfirmes) console.log(`  ${j} ${p}`)
}
