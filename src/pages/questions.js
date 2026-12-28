/** Questions du quiz : énoncé, bonne réponse et choix proposés. */
import content, { fill } from '../utils/content.js'
import { dePrenom, nomAffiche } from '../utils/prenomUtils.js'

const Q = content.quiz
const T = Q.textes
const ECART_AGE_MAX = 12

export function melanger(liste) {
  const a = [...liste]
  for (let i = a.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1))
    ;[a[i], a[j]] = [a[j], a[i]]
  }
  return a
}

/** 4 nombres distincts entre `min` et `max`, dont le bon, à `ecart` près. */
export function choixProches(correct, { ecart, min = 0, max = Infinity }) {
  const autres = []
  for (let n = correct - ecart; n <= correct + ecart; n++) {
    if (n !== correct && n >= min && n <= max) autres.push(n)
  }
  return melanger([correct, ...melanger(autres).slice(0, 3)])
}

export function questionVivants({ prenom, vivants }) {
  const nom = nomAffiche(prenom)
  return {
    type: 'estimate',
    question: fill(T.question_combien_de, { de_prenom: dePrenom(nom) }),
    prenom: nom,
    actual: vivants,
  }
}

/** `anneeCourante` : une année de décès future se repère sans rien savoir. */
export function questionAnnee(celeb, anneeCourante = new Date().getFullYear()) {
  const { nom_complet: nom, annee_deces: annee, age_deces: age } = celeb
  return {
    type: 'qcm',
    question: fill(T.question_annee, { nom }),
    subtitle: celeb.categorie,
    image: celeb.image ? `/celebrites/${celeb.image}` : null,
    correct: annee,
    choices: choixProches(annee, { ecart: Q.ecart_annee_max, max: anneeCourante }),
    format: String,
    explanation: fill(T.explication_annee, { nom, annee, age }),
  }
}

/** Les années de naissance et de décès donneraient la réponse : elles attendent l'explication. */
export function questionAge(celeb) {
  const { nom_complet: nom, annee_deces: deces, annee_naissance: naissance, age_deces: age } = celeb
  return {
    type: 'qcm',
    question: fill(T.question_age, { nom }),
    subtitle: celeb.categorie,
    image: celeb.image ? `/celebrites/${celeb.image}` : null,
    correct: age,
    choices: choixProches(age, { ecart: ECART_AGE_MAX, min: 1 }),
    format: (v) => `${v} ans`,
    explanation: fill(T.explication_age, { nom, age, naissance, deces }),
  }
}
