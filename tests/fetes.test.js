import test from 'node:test'
import assert from 'node:assert/strict'
import fs from 'node:fs'
import { construire, joursPossibles, prenomDuSaint } from '../scripts/build_fetes.js'

const publie = JSON.parse(fs.readFileSync(new URL('../shared/fetes.json', import.meta.url), 'utf8'))

test('shared/fetes.json est à jour avec ses sources', () => {
  assert.deepEqual(publie, JSON.parse(JSON.stringify(construire().sortie)))
})

test('les 366 jours sont présents, 29 février compris', () => {
  assert.equal(joursPossibles().length, 366)
  assert.deepEqual(Object.keys(publie.fetes), joursPossibles())
})

test('mai et juin de saints.json sont remis à l’endroit', () => {
  const { nonConfirmes } = construire()
  const cles = nonConfirmes.map(([p]) => p)
  for (const p of ['KEVIN', 'PHILIPPE', 'PIERRE', 'YVES']) assert.ok(!cles.includes(p), p)
})

test('prénom d’un libellé', () => {
  assert.equal(prenomDuSaint('Ste-Catherine de Sienne'), 'CATHERINE')
  assert.equal(prenomDuSaint('St-Adélard (ou Adalhard)'), 'ADELARD')
  assert.equal(prenomDuSaint('Sts-Innocents'), null)
  assert.equal(prenomDuSaint('Chandeleur'), null)
})
