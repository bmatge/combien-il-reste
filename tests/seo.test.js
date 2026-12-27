/** Balises d'en-tête et plan de site (shared/stats/seo.js). */
import { test } from 'node:test'
import assert from 'node:assert/strict'
import fs from 'node:fs'
import { entete, planDeSite } from '../shared/stats/seo.js'
import { normalize } from '../shared/stats/normalize.js'

const textes = JSON.parse(fs.readFileSync(new URL('../shared/content.fr.json', import.meta.url), 'utf8')).site
const store = {
  getStats: (p) => (normalize(p) === 'GERARD' ? { prenom: 'GERARD', vivants: 1234, total_naissances: 5678 } : null),
}
const page = (chemin) => entete(chemin, { store, textes, graphies: { GERARD: 'Gérard' } })

test('fiche : titre accentué, adresse unique quelle que soit la graphie', () => {
  for (const chemin of ['/prenom/GERARD', '/prenom/g%C3%A9rard?utm=x&y=1', '/prenom/Gerard/']) {
    const html = page(chemin)
    assert.match(html, /<title>Gérard : combien en reste-t-il en France \?<\/title>/)
    assert.match(html, /canonical" href="https:\/\/combien\.matge\.com\/prenom\/GERARD"/)
    assert.match(html, /1\u202f234/)
    assert.match(html, /app-argument=combien:\/\/prenom\/GERARD/)
  }
})

test("prénom inconnu ou adresse piégée : rien de la demande n'est recopié", () => {
  for (const chemin of ['/prenom/%3Cscript%3Ealert(1)%3C%2Fscript%3E', '/prenom/zzz"><img>', '/%E0%A4%A', '/nimporte/quoi']) {
    const html = page(chemin)
    assert.match(html, /noindex/)
    assert.doesNotMatch(html, /<script|<img|zzz/)
  }
})

test('autres pages', () => {
  assert.match(page('/quiz'), /<title>Le quiz/)
  for (const chemin of ['/', undefined, '/?utm=x']) assert.match(page(chemin), /<title>Combien il en reste/)
})

test('plan de site', () => {
  const xml = planDeSite(['JEAN', "ABD'ALLAH"])
  assert.equal(xml.match(/<url>/g).length, 4)
  assert.match(xml, /\/prenom\/JEAN<\/loc>/)
})
