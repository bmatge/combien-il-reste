/**
 * Balises d'en-tête d'une page (`/api/entete?chemin=…`, appelé par nginx) et plan de site.
 */
import fs from 'node:fs'
import { entete, planDeSite } from '../shared/stats/seo.js'
import { getStore } from './prenom.js'

const lire = (nom) => JSON.parse(fs.readFileSync(new URL(`../shared/${nom}`, import.meta.url), 'utf8'))
const contenu = lire('content.fr.json')
const graphies = lire('graphies.json')

const NB_PRENOMS_PLAN = 2000

export function serveEntete(chemin, res) {
  res.setHeader('Content-Type', 'text/html; charset=utf-8')
  res.end(entete(chemin, { store: getStore(), textes: contenu.site, verdicts: contenu.duel.verdict, graphies }))
}

export function servePlan(res) {
  res.setHeader('Content-Type', 'application/xml; charset=utf-8')
  res.setHeader('Cache-Control', 'public, max-age=86400')
  res.end(planDeSite(getStore().topPrenoms(NB_PRENOMS_PLAN), contenu.duel.exemples))
}
