/** Questions du quiz du site (src/pages/questions.js). */
import { test } from 'node:test'
import assert from 'node:assert/strict'
import { choixProches, questionAge, questionAnnee, questionVivants } from '../src/pages/questions.js'

const celeb = {
  nom_complet: 'Gérard Exemple', categorie: 'Cinéma', image: null, annee_naissance: 1950, annee_deces: 2026, age_deces: 75,
}

test('quatre réponses distinctes, dont la bonne', () => {
  for (let i = 0; i < 200; i++) {
    const choix = choixProches(2010, { ecart: 8 })
    assert.equal(new Set(choix).size, 4)
    assert.ok(choix.includes(2010))
    assert.ok(choix.every((n) => Math.abs(n - 2010) <= 8))
  }
})

test("jamais d'année future", () => {
  for (let i = 0; i < 200; i++) {
    for (const annee of [2026, 2025, 2020]) {
      const { choices, correct } = questionAnnee({ ...celeb, annee_deces: annee }, 2026)
      assert.equal(new Set(choices).size, 4)
      assert.ok(choices.includes(correct))
      assert.ok(choices.every((a) => a <= 2026), String(choices))
    }
  }
})

test("âge : l'énoncé ne donne pas les années, les choix restent plausibles", () => {
  const q = questionAge(celeb)
  assert.match(q.question, /^Quel âge avait Gérard Exemple à sa mort\s\?$/)
  assert.doesNotMatch(q.question + q.subtitle, /\d/)
  assert.match(q.explanation, /75\sans \(1950–2026\)/)
  for (let i = 0; i < 200; i++) {
    const { choices } = questionAge({ ...celeb, age_deces: 4 })
    assert.equal(new Set(choices).size, 4)
    assert.ok(choices.every((a) => a >= 1))
  }
})

test("énoncé : élision devant une voyelle", () => {
  assert.match(questionVivants({ prenom: 'YVETTE', vivants: 72000 }).question, /^Combien d'Yvette sont/)
  assert.match(questionVivants({ prenom: 'GERARD', vivants: 198000 }).question, /^Combien de Gérard sont/)
})
