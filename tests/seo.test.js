/** Balises d'en-tête et plan de site (shared/stats/seo.js). */
import { test } from 'node:test'
import assert from 'node:assert/strict'
import fs from 'node:fs'
import { entete, planDeSite } from '../shared/stats/seo.js'
import { normalize } from '../shared/stats/normalize.js'

const lire = (nom) => JSON.parse(fs.readFileSync(new URL(`../shared/${nom}`, import.meta.url), 'utf8'))
const { site: textes, duel: { verdict: verdicts } } = lire('content.fr.json')
const duellistes = { GERARD: lire('fixtures/stats/GERARD.json'), KEVIN: lire('fixtures/stats/KEVIN.json') }
const store = {
  getStats: (p) => (normalize(p) in duellistes ? duellistes[normalize(p)] : null),
}
// Espaces insécables ramenées à des espaces, pour des attendus lisibles
const page = (chemin) => entete(chemin, { store, textes, verdicts, graphies: { GERARD: 'Gérard' } }).replaceAll('\u00a0', ' ')

test('fiche : titre accentué, adresse unique quelle que soit la graphie', () => {
  for (const chemin of ['/prenom/GERARD', '/prenom/g%C3%A9rard?utm=x&y=1', '/prenom/Gerard/']) {
    const html = page(chemin)
    assert.match(html, /<title>Gérard : combien en reste-t-il en France \?<\/title>/)
    assert.match(html, /canonical" href="https:\/\/combien\.matge\.com\/prenom\/GERARD"/)
    assert.match(html, /environ 198\u202f000/)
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
  for (const chemin of ['/duel', '/duel/kevin']) assert.match(page(chemin), /<title>Le duel des prénoms/)
  assert.match(page('/duel/zzz'), /noindex/)
  for (const chemin of ['/', undefined, '/?utm=x']) assert.match(page(chemin), /<title>Combien il en reste/)
})

test('duel : verdict dans la description, une seule adresse dans les deux sens', () => {
  for (const [chemin, titre] of [['/duel/kevin/gerard', 'Kevin contre Gérard'], ['/duel/G%C3%A9rard/KEVIN?utm=1', 'Gérard contre Kevin']]) {
    const html = page(chemin)
    assert.ok(html.includes(`<title>${titre} : lequel survivra ?</title>`), html)
    assert.match(html, /Il y aura plus de Kevin que de Gérard à partir de 2030/)
    assert.match(html, /canonical" href="https:\/\/combien\.matge\.com\/duel\/gerard\/kevin"/)
    assert.match(html, /app-argument=combien:\/\/duel\/gerard\/kevin"/)
  }
  for (const chemin of ['/duel/kevin/kevin', '/duel/kevin/zzz', '/duel/a/b/c']) assert.match(page(chemin), /noindex/)
})

test('plan de site', () => {
  const xml = planDeSite(['JEAN', "ABD'ALLAH"])
  assert.equal(xml.match(/<url>/g).length, 5)
  assert.match(xml, /\/prenom\/JEAN<\/loc>/)
})
