import test from 'node:test'
import assert from 'node:assert/strict'
import { cle, rapprocher } from '../scripts/build_variantes.js'

const p = (prenom, vivants, sexe = 'F') => ({ prenom, vivants, sexe })

test('même clé pour les orthographes d\'un même prénom', () => {
  for (const x of ['CHRISTEL', 'CHRISTELE', 'CHRYSTELLE', 'KRISTEL', 'KRISTELL']) {
    assert.equal(cle(x), cle('CHRISTELLE'), x)
  }
  assert.equal(cle('MATTHIEU'), cle('MATHIEU'))
  assert.notEqual(cle('ANNETTE'), cle('ANNE'))
  assert.notEqual(cle('JEANNETTE'), cle('JEANNE'))
  assert.notEqual(cle('MARIE-ANNE'), cle('MARIANNE'))
})

test('de la plus portée à la moins portée, cinq au plus, sans les rares', () => {
  const v = rapprocher([
    p('CHRISTELLE', 900), p('CHRISTEL', 800), p('KRISTEL', 300), p('CHRYSTEL', 400),
    p('CHRISTELE', 700), p('CHRYSTELE', 500), p('KRISTELL', 200), p('CRISTEL', 99),
  ])
  assert.deepEqual(v.CHRISTELLE, ['CHRISTEL', 'CHRISTELE', 'CHRYSTELE', 'CHRYSTEL', 'KRISTEL'])
  assert.equal(v.KRISTEL[0], 'CHRISTELLE')
  assert.equal(v.CRISTEL, undefined)
})

test('les sexes et les exceptions ne se mélangent pas', () => {
  assert.deepEqual(rapprocher([p('MICHEL', 900, 'M'), p('MICHELLE', 800)]), {})
  assert.deepEqual(rapprocher([p('GILLES', 900, 'M'), p('GHILES', 200, 'M')]), {})
})
