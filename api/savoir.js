/**
 * API `/api/savoir` : ce qu'un prénom a laissé ailleurs que dans l'état civil.
 * Lit `data/savoir.json` (scripts/build_savoir.py) et `data/annuaires.json` (scripts/build_annuaires.py), et les met en forme : une nouvelle
 * source n'exige pas de nouvelle version de l'app.
 */
import { lireJson } from './_fichiers.js'
import { getStore } from './prenom.js'
import { normalize } from '../shared/stats/normalize.js'

const GEO = 'geo.api.gouv.fr (Licence Ouverte)'
const WIKIDATA = 'Wikidata (CC0)'
const BAN = 'Base Adresse Nationale (Licence Ouverte)'
const SIRENE = 'Insee, Sirene au {sirene}, noms publics seulement (Licence Ouverte)'

// Comme `formatNumber` du front, absent du conteneur de l'API
const nombre = (n) => Math.round(n).toLocaleString('fr-FR')
const remplir = (gabarit, valeurs) => gabarit.replace(/\{(\w+)\}/g, (_, k) => valeurs[k])

/** « 2026-12-28 » → « 28 décembre 2026 ». */
const enLettres = (date) => new Date(`${date}T12:00:00Z`)
  .toLocaleDateString('fr-FR', { day: 'numeric', month: 'long', year: 'numeric', timeZone: 'UTC' })
  .replace(/^1 /, '1er ')

/** Lignes à afficher, dans l'ordre. Chaque clé de `fait` a son libellé dans `textes`. */
const LIGNES = [
  { cle: 'rues', source: BAN, detail: ({ nom }, textes) => nom ? remplir(textes.rues_detail, { nom }) : null },
  // « dont » n'a de sens que si la liste est incomplète
  { cle: 'communes', source: GEO, detail: ({ n, exemples }, textes) => {
    const liste = exemples.join(', ')
    return n > exemples.length ? remplir(textes.communes_detail, { exemples: liste }) : liste
  } },
  { cle: 'personnes', source: WIKIDATA, detail: ({ metier }, textes) =>
    metier ? remplir(textes.personnes_detail, { metier }) : null },
  { cle: 'entrepreneurs', source: SIRENE, detail: () => null },
  { cle: 'personnages', source: WIKIDATA, detail: () => null },
]

export function mettreEnForme(prenom, fait, { date, sirene }, textes) {
  const presentes = LIGNES.filter(({ cle }) => fait?.[cle]?.n > 0)
  const sources = [...new Set(presentes.map((l) => l.source))].join(', ')
  return {
    prenom,
    lignes: presentes.map(({ cle, detail }) => ({
      cle,
      label: textes[cle],
      valeur: nombre(fait[cle].n),
      detail: detail(fait[cle], textes) || null,
    })),
    source: presentes.length
      ? remplir(remplir(textes.source, { sources, date: enLettres(date) }), { sirene: sirene && enLettres(sirene) })
      : '',
  }
}

export default function serveSavoir(req, res) {
  res.setHeader('Access-Control-Allow-Origin', '*')
  res.setHeader('Cache-Control', 's-maxage=3600, stale-while-revalidate')
  try {
    if (!req.query.q) return res.status(400).json({ error: 'Missing ?q=PRENOM parameter' })
    const prenom = normalize(String(req.query.q))
    if (!getStore().getStats(prenom)) return res.status(404).json({ error: 'Prénom non trouvé', prenom })

    const fichiers = ['data/savoir.json', 'data/annuaires.json'].map((chemin) => {
      const contenu = lireJson(chemin)
      if (!contenu) throw new Error(`${chemin} illisible`) // une panne, pas « aucun chiffre »
      return contenu
    })
    const fait = Object.assign({}, ...fichiers.map(({ prenoms }) => Object.hasOwn(prenoms, prenom) ? prenoms[prenom] : null))
    const date = fichiers.map((f) => f.date).sort()[0] // la plus ancienne
    return res.status(200).json(mettreEnForme(prenom, fait, { date, sirene: fichiers[1].sirene }, lireJson('shared/content.fr.json').fiche.savoir))
  } catch (err) {
    console.error(err)
    return res.status(500).json({ error: 'Internal error', message: err.message })
  }
}
