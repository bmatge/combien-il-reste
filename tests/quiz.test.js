/** Questions (shared/quiz.json) et règles du quiz (src/utils/quiz.js). */
import { test } from 'node:test'
import assert from 'node:assert/strict'
import fs from 'node:fs'
import content from '../src/utils/content.js'
import { cleDuJour, quizDuJour, quizLibre, scorer, serieEnCours, textePartage, verdict } from '../src/utils/quiz.js'

const lire = (nom) => JSON.parse(fs.readFileSync(new URL(`../shared/${nom}`, import.meta.url), 'utf8'))
const quiz = lire('quiz.json')
const fixtures = lire('fixtures/quiz.json')
const niveaux = (qs) => qs.map((q) => q.niveau)

test('questions : quatre réponses différentes, une explication', () => {
  assert.ok(quiz.questions.length > 1000)
  for (const q of quiz.questions) {
    assert.equal(new Set(q.choix).size, 4, q.texte)
    assert.ok(q.choix[q.bonne] && q.anecdote && [1, 2, 3].includes(q.niveau), q.texte)
    assert.doesNotMatch(JSON.stringify(q), /undefined|NaN|null| [?!:;»]/, q.texte)
    if (q.image) assert.ok(fs.existsSync(new URL(`../public/celebrites/${q.image}`, import.meta.url)), q.image)
  }
})

test('la place de la bonne réponse ne la trahit pas', () => {
  for (const [theme, qs] of Object.entries(Object.groupBy(quiz.questions, (q) => q.theme))) {
    for (let i = 0; i < 4; i++) {
      const part = qs.filter((q) => q.bonne === i).length / qs.length
      assert.ok(part < 0.45, `${theme} : réponse ${i + 1} dans ${Math.round(part * 100)} % des cas`)
    }
  }
})

test('quiz du jour : deux questions par niveau, thèmes et prénoms variés, aucune répétition', () => {
  assert.ok(quiz.jours.length >= 180)
  assert.equal(new Set(quiz.jours.flat()).size, quiz.jours.length * content.quiz.rounds)
  for (const jour of quiz.jours) {
    const qs = jour.map((i) => quiz.questions[i])
    assert.deepEqual(niveaux(qs), [1, 1, 2, 2, 3, 3])
    assert.equal(new Set(qs.map((q) => q.theme)).size, 6)
    assert.equal(new Set(qs.map((q) => q.prenom)).size, 6)
  }
})

test('même quiz pour tous un même jour, et la liste recommence', () => {
  for (const { cle, questions } of fixtures.jours) {
    assert.deepEqual(quizDuJour(quiz, cle), questions.map((i) => quiz.questions[i]), cle)
  }
  assert.deepEqual(quizDuJour(quiz, quiz.debut), quiz.jours[0].map((i) => quiz.questions[i]))
  assert.equal(cleDuJour(new Date(2027, 0, 5, 23, 59)), '2027-01-05')
})

test('partie libre : même construction', () => {
  for (let i = 0; i < 300; i++) {
    const qs = quizLibre(quiz)
    assert.deepEqual(niveaux(qs), [1, 1, 2, 2, 3, 3])
    assert.equal(new Set(qs.map((q) => q.theme)).size, 6)
    assert.equal(new Set(qs.map((q) => q.prenom)).size, 6)
  }
})

test('points et partage', () => {
  for (const { questions, reponses, justes, points, partage, verdict: attendu } of fixtures.parties) {
    const r = scorer(questions.map((i) => quiz.questions[i]), reponses)
    assert.deepEqual([r.justes, r.points], [justes, points])
    assert.equal(verdict(justes), attendu)
    assert.equal(textePartage(r, '2027-01-01'), partage)
  }
  // Attendus écrits à la main : 500 + 500 + 1000 + 1000 + 1500 + 1500, et 100 à 500 de série
  const qs = [1, 1, 2, 2, 3, 3].map((niveau) => ({ niveau, bonne: 0 }))
  assert.equal(scorer(qs, [0, 0, 0, 0, 0, 0]).points, 7500)
  assert.equal(scorer(qs, [0, 1, 0, 0, 1, 0]).points, 4100)
  assert.equal(textePartage(scorer(qs, [0, 1, 0, 0, 1, 0]), '2027-01-01').replace(/\s/g, ' '),
    'Combien il en reste ? Quiz du 1er janvier 🟩🟥🟩🟩🟥🟩 4 sur 6, 4 100 points')
})

test('série de jours : tient jusqu’au soir, traverse les mois', () => {
  const jours = ['2026-12-30', '2026-12-31', '2027-01-01']
  assert.equal(serieEnCours(jours, '2027-01-01'), 3)
  assert.equal(serieEnCours(jours, '2027-01-02'), 3)
  assert.equal(serieEnCours(jours, '2027-01-03'), 0)
  assert.equal(serieEnCours([], '2027-01-03'), 0)
})
