import test from 'node:test'
import assert from 'node:assert/strict'
import fs from 'node:fs'
import serveSavoir, { mettreEnForme } from '../api/savoir.js'
import servePrenom from '../api/prenom.js'

const textes = JSON.parse(fs.readFileSync(new URL('../shared/content.fr.json', import.meta.url), 'utf8')).fiche.savoir

// La typographie (espace insécable avant « : ») appartient aux textes, pas à ces tests
const simple = (r) => JSON.parse(JSON.stringify(r).replaceAll('\u00a0', ' '))

function appeler(route, query) {
  const r = { code: null, corps: null }
  route({ query }, {
    setHeader() {},
    status(code) { r.code = code; return this },
    json(corps) { r.corps = corps; return this },
  })
  return r
}

test('les lignes sont prêtes à afficher, avec leurs seules sources', () => {
  const r = mettreEnForme('MARTIN', {
    communes: { n: 1250, exemples: ['Saint-Martin-d\'Hères', 'Saint-Martin'] },
    personnes: { n: 8234, metier: 'acteur ou actrice' },
    personnages: { n: 12 },
  }, { date: '2026-12-28' }, textes)
  assert.deepEqual(simple(r), {
    prenom: 'MARTIN',
    lignes: [
      { cle: 'communes', label: 'Communes', valeur: '1\u202f250', detail: 'dont Saint-Martin-d\'Hères, Saint-Martin' },
      { cle: 'personnes', label: 'Personnalités, dans le monde', valeur: '8\u202f234', detail: 'le plus souvent : acteur ou actrice' },
      { cle: 'personnages', label: 'Personnages de fiction', valeur: '12', detail: null },
    ],
    source: 'Sources : geo.api.gouv.fr (Licence Ouverte), Wikidata (CC0). Données du 28 décembre 2026.',
  })
})

test('liste de communes complète : pas de « dont », et seulement geo.api.gouv.fr en source', () => {
  const r = mettreEnForme('X', { communes: { n: 1, exemples: ['Saint-X'] } }, { date: '2027-01-01' }, textes)
  assert.equal(r.lignes[0].detail, 'Saint-X')
  assert.equal(simple(r).source, 'Sources : geo.api.gouv.fr (Licence Ouverte). Données du 1er janvier 2027.')
})

test('rues et entrepreneurs, avec la voie la plus courante si elle est connue', () => {
  const r = simple(mettreEnForme('VICTOR', { entrepreneurs: { n: 5797 }, rues: { n: 4073, nom: 'Victor Hugo' } }, { date: '2026-12-28', sirene: '2026-12-01' }, textes))
  assert.deepEqual(r.lignes.map((l) => [l.cle, l.detail]), [['rues', 'le plus souvent : Victor Hugo'], ['entrepreneurs', null]])
  assert.match(r.source, /Base Adresse Nationale.*Sirene au 1er décembre 2026,.*Données du 28 décembre 2026/)
  assert.equal(mettreEnForme('X', { rues: { n: 3, nom: null } }, { date: '2026-12-28' }, textes).lignes[0].detail, null)
})

test('/api/savoir réunit les deux fichiers', () => {
  const cles = appeler(serveSavoir, { q: 'Martin' }).corps.lignes.map((l) => l.cle)
  assert.deepEqual(cles, ['rues', 'communes', 'personnes', 'entrepreneurs', 'personnages'])
})

test('métier inconnu : pas de détail', () => {
  const r = mettreEnForme('X', { personnes: { n: 10, metier: null } }, { date: '2026-12-28' }, textes)
  assert.equal(r.lignes[0].detail, null)
})

test('prénom sans rien : 200 et aucune ligne', () => {
  assert.deepEqual(mettreEnForme('X', null, {}, textes), { prenom: 'X', lignes: [], source: '' })
})

test('/api/savoir : prénom avec accent, inconnu, absent', () => {
  const ok = appeler(serveSavoir, { q: 'étienne' })
  assert.equal(ok.code, 200)
  assert.equal(ok.corps.prenom, 'ETIENNE')
  for (const l of ok.corps.lignes) {
    assert.deepEqual(Object.keys(l), ['cle', 'label', 'valeur', 'detail'])
    assert.equal(typeof l.valeur, 'string')
  }
  assert.equal(appeler(serveSavoir, { q: 'ZZZZ' }).code, 404)
  assert.equal(appeler(serveSavoir, { q: 'constructor' }).code, 404)
  assert.equal(appeler(serveSavoir, {}).code, 400)
})

test('/api/prenom : étymologie avec article et texte, ou null', () => {
  const { corps } = appeler(servePrenom, { q: 'Yvette' })
  assert.ok('etymologie' in corps)
  if (corps.etymologie) assert.deepEqual(Object.keys(corps.etymologie), ['article', 'texte'])
  assert.equal(appeler(servePrenom, { q: 'ZZZZ' }).code, 404)
})
