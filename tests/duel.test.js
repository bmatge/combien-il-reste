/** Calculs et textes du duel, et compteur d'usage. */
import { test } from 'node:test'
import assert from 'node:assert/strict'
import fs from 'node:fs'
import { calculerJumeaux, duel } from '../shared/stats/index.js'
import { depassement, ressemblance } from '../shared/stats/duel.js'
import { duelTextes, rythmeCourt } from '../src/utils/duel.js'
import { dePrenom } from '../src/utils/prenomUtils.js'
import { ouvrirCompteur } from '../api/compteur.js'

const lire = (nom) => JSON.parse(fs.readFileSync(new URL(`../shared/fixtures/${nom}`, import.meta.url), 'utf8'))
const stats = (p) => lire(`stats/${p}.json`)

test('manche des vivants : jugée et commentée sur les valeurs affichées', () => {
  const [a, b] = [stats('KEVIN'), stats('GERARD')]
  const m = (x, y) => duelTextes({ ...a, vivants: x }, { ...b, vivants: y }).manches[0]
  const proche = m(121_430, 120_600)
  assert.deepEqual([proche.gagnant, proche.valeurs[0]], [null, proche.valeurs[1]])
  assert.match(proche.note, /^Presque autant/)
  assert.match(m(163_457, 197_948).note.replace(/\s/g, ' '), /environ 35 000 personnes/)
  assert.match(m(10_100, 10_000).note, /environ 100 personnes/)
  assert.match(m(5, 4).note, /1 personne d'écart/)
  assert.match(m(5, 5).note, /^Autant/)
})

test('duels de référence', () => {
  const f = lire('duel.json')
  for (const { input, expected } of f.rythme) assert.equal(rythmeCourt(input), expected)
  for (const { a, b, calcul, textes } of f.duels) {
    assert.deepEqual(duel(stats(a), stats(b)), calcul, `${a} / ${b}`)
    assert.deepEqual(duelTextes(stats(a), stats(b)), textes, `${a} / ${b}`)
    assert.ok(!JSON.stringify(textes).match(/\{\w+\}|null que|undefined|NaN/), `${a} / ${b} : gabarit rempli`)
  }
  // Attendus écrits à la main
  assert.equal(rythmeCourt(157), '2 jours')
  assert.equal(duelTextes(stats('KEVIN'), stats('GERARD')).verdict, 'Il y aura plus de Kevin que de Gérard à partir de 2030')
  assert.match(duelTextes(stats('MOHAMED'), stats('GERARD')).verdict, /, parmi les personnes nées en France$/)
  assert.equal(duelTextes(stats('AGNELLA'), stats('LAURENCIE')).manches[3].valeurs[0], '2027', 'encore une en vie')
})

test('inverser les prénoms inverse le score, pas le verdict', () => {
  for (const [a, b] of [['KEVIN', 'GERARD'], ['JEAN', 'MARIE'], ['JADE', 'NATHALIE'], ['LAURENCIE', 'ADOLPHE']]) {
    const [x, y] = [duel(stats(a), stats(b)), duel(stats(b), stats(a))]
    assert.deepEqual(x.score, [...y.score].reverse())
    assert.deepEqual(x.depassement, y.depassement)
    assert.equal(x.ressemblance?.score, y.ressemblance?.score)
  }
})

test('dépassement', () => {
  // Trois points passés (1900, 1905, 1910), deux projetés
  const p = (prenom, passe, stable) => ({ prenom, vivants: passe.at(-1), trajectoire: { debut: 1900, pas: 5, passe, stable } })
  const A = p('A', [0, 10, 100], [80, 60])
  assert.deepEqual(depassement(A, p('B', [0, 0, 50], [70, 90])), { type: 'futur', prenom: 'B', annee: 1917 })
  assert.deepEqual(depassement(A, p('B', [50, 30, 20], [10, 5])), { type: 'passe', prenom: 'A', annee: 1906 })
  assert.deepEqual(depassement(A, p('B', [0, 5, 20], [10, 5])), { type: 'jamais', prenom: 'A', annee: null })
  assert.equal(depassement(A, p('B', [0, 5, 100], [10, 5])).type, 'egalite')
  assert.equal(depassement(p('A', [0, 5, 9], [3, 0]), p('B', [0, 2, 4], [2, 0])).type, 'eteints')
  assert.equal(depassement(p('A', [0, 5, 9], [5, 3]), p('B', [0, 2, 4], [4, 3])).type, 'rejoints')
  // B n'est connu que depuis 1905 : on ne compare rien avant
  const tardif = { prenom: 'B', vivants: 20, trajectoire: { debut: 1905, pas: 5, passe: [30, 20], stable: [10, 5] } }
  assert.deepEqual(depassement(A, tardif), { type: 'passe', prenom: 'A', annee: 1906 })
})

test('élision', () => {
  for (const [nom, attendu] of [
    ['Kevin', 'de Kevin'], ['Yvette', "d'Yvette"], ['Yanis', 'de Yanis'], ['Hélène', "d'Hélène"], ['Élodie', "d'Élodie"],
    ['Hugo', "d'Hugo"], ['Honoré', "d'Honoré"], ['Hamza', 'de Hamza'], ['Hassan', 'de Hassan'], ['Hanna', 'de Hanna'],
  ]) assert.equal(dePrenom(nom), attendu)
})

test('jumeaux, jumeau décalé, opposé et variantes', () => {
  // Courbes en cloche : A et B ensemble, C trente ans plus tôt, V variante de A, X trop rare
  const cloche = (centre, taille) => Array.from({ length: 126 }, (_, i) => Math.round(taille * Math.exp(-(((i - centre) / 8) ** 2))))
  const series = {
    A: cloche(80, 5000), B: cloche(80, 4000), C: cloche(50, 5000), V: cloche(80, 4500), X: cloche(80, 20),
    FOND: new Array(126).fill(200000),
  }
  const lignes = Object.entries(series).flatMap(([prenom, s]) => s.map((nombre, i) => ({ prenom, annee: 1900 + i, nombre })))
  const j = calculerJumeaux(lignes, 2025, (a, b) => a + b === 'AV' || a + b === 'VA')
  assert.deepEqual(j.get('A').jumeaux, [{ prenom: 'B', score: 100 }], 'ni la variante, ni le prénom rare')
  assert.equal(j.get('A').decale.prenom, 'C')
  assert.ok(Math.abs(j.get('A').decale.ans - 30) <= 1)
  assert.equal(j.get('C').decale, null)
  assert.equal(j.has('X'), false)
  assert.equal(ressemblance({ profil: null }, { profil: [1] }), null)
})

test('compteur : totaux par jour, événements connus seulement', () => {
  const c = ouvrirCompteur(':memory:')
  const jour = new Date('2026-12-28T23:30:00Z') // déjà le 29 à Paris
  assert.equal(c.compter('page_duel', jour), true)
  assert.equal(c.compter('page_duel', jour), true)
  assert.equal(c.compter("x'); DROP TABLE usage;--", jour), false)
  assert.deepEqual(c.lire(7), [{ jour: '2026-12-29', evenement: 'page_duel', total: 2 }])
})
