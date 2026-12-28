import { useEffect, useRef, useState } from 'react'
import Bouton from '../components/Bouton'
import Carte from '../components/Carte'
import Header from '../components/Header'
import { compter } from '../utils/api'
import content, { fill } from '../utils/content'
import { dePrenom, formatNumber, nomAffiche } from '../utils/prenomUtils'
import {
  cleDuJour, ecrireProgression, joursFinis, lireProgression, quizDuJour, quizLibre, scorer, serieEnCours, textePartage, verdict,
} from '../utils/quiz'

const Q = content.quiz
const T = Q.textes
const LIEN = `${window.location.origin}/quiz`
const MEDAILLES = ['🥇', '🥈', '🥉']

// Chargées à la demande : inutiles sur les autres pages
const chargerQuestions = () => import('../../shared/quiz.json').then((m) => m.default)

function BoutonPartage({ resultat, jour }) {
  const [copie, setCopie] = useState(false)
  async function partager() {
    const text = textePartage(resultat, jour)
    try {
      if (navigator.share) await navigator.share({ text, url: LIEN })
      else {
        await navigator.clipboard.writeText(`${text}\n${LIEN}`)
        setCopie(true)
      }
      compter('partage_quiz')
    } catch {
      // Partage annulé
    }
  }
  return <Bouton onClick={partager}><span aria-live="polite">{copie ? T.copie : T.partager}</span></Bouton>
}

/** Une case par question : verte si la réponse est juste. */
function Grille({ detail, restantes = 0 }) {
  return (
    <div className="flex gap-1.5" aria-hidden="true">
      {detail.map((d, i) => <span key={i} className={`h-2.5 flex-1 rounded-full ${d.juste ? 'bg-vert' : 'bg-rouge'}`} />)}
      {Array.from({ length: restantes }, (_, i) => <span key={`r${i}`} className="h-2.5 flex-1 rounded-full bg-gris-clair" />)}
    </div>
  )
}

function CarteDuJour({ donnees, progression, aujourdhui, onJouer }) {
  const reponses = progression.jours[aujourdhui] ?? []
  const serie = serieEnCours(joursFinis(progression), aujourdhui)
  const fini = reponses.length >= Q.rounds
  const resultat = fini && donnees ? scorer(quizDuJour(donnees, aujourdhui), reponses) : null
  return (
    <Carte>
      <div className="flex items-center justify-between gap-3">
        <h2 className="text-2xl font-black text-noir">{T.jour_titre}</h2>
        {serie > 0 && (
          <span className="bg-orange-clair text-orange text-xs font-semibold px-3 py-1 rounded-full">
            🔥 {serie === 1 ? T.serie_un : fill(T.serie, { n: serie })}
          </span>
        )}
      </div>
      {resultat ? (
        <>
          <Grille detail={resultat.detail} />
          <p className="text-noir font-bold">
            {fill(T.partage_score, { ...resultat, total: Q.rounds, points: formatNumber(resultat.points) })}
          </p>
          <p className="text-sm text-gris">{T.jour_revenir}</p>
          <BoutonPartage resultat={resultat} jour={aujourdhui} />
        </>
      ) : !fini && (
        <>
          <p className="text-sm text-gris">{fill(T.jour_detail, { total: Q.rounds })}</p>
          <Bouton onClick={onJouer}>{reponses.length ? T.jour_reprendre : T.jour_jouer}</Bouton>
        </>
      )}
    </Carte>
  )
}

function CarteLibre({ noms, setNoms, record, onJouer }) {
  const plusieurs = noms.length > 1
  const changer = (i, nom) => setNoms(noms.map((n, k) => (k === i ? nom : n)))
  const lien = 'min-h-11 text-sm font-semibold text-bleu hover:underline cursor-pointer'
  return (
    <Carte>
      <h2 className="text-xl font-extrabold text-noir">{T.libre_titre}</h2>
      <p className="text-sm text-gris">{plusieurs ? T.consigne : fill(T.libre_detail, { total: Q.rounds })}</p>
      <form className="flex flex-col gap-3" onSubmit={(e) => { e.preventDefault(); onJouer() }}>
        {plusieurs && noms.map((nom, i) => (
          <div key={i} className="flex gap-2">
            <input
              type="text" value={nom} maxLength={20} autoComplete="off"
              onChange={(e) => changer(i, e.target.value)}
              aria-label={fill(T.joueur, { n: i + 1 })} placeholder={fill(T.joueur, { n: i + 1 })}
              className="flex-1 min-w-0 px-4 min-h-11 rounded-xl border border-gris-clair bg-creme text-noir focus:outline-none focus:ring-2 focus:ring-bleu"
            />
            <button
              type="button" onClick={() => setNoms(noms.filter((_, k) => k !== i))} aria-label={fill(T.retirer, { n: i + 1 })}
              className="w-11 text-gris hover:text-rouge cursor-pointer"
            >✕</button>
          </div>
        ))}
        {plusieurs && <button type="button" className={`${lien} self-start`} onClick={() => setNoms([...noms, ''])}>{T.ajouter}</button>}
        <Bouton type="submit" plein={plusieurs}>{T.jouer}</Bouton>
      </form>
      <button type="button" className={lien} onClick={() => setNoms(plusieurs ? [''] : ['', ''])}>
        {plusieurs ? T.seul : T.a_plusieurs}
      </button>
      {record > 0 && <p className="text-center text-xs text-gris">🏆 {fill(T.record, { score: formatNumber(record) })}</p>}
    </Carte>
  )
}

function Question({ partie, onRepondre, onSuite, onQuitter }) {
  const { joueurs, questions, reponses, manche } = partie
  const q = questions[manche]
  const revelee = reponses.every((r) => r.length > manche)
  const joueur = reponses.findIndex((r) => r.length <= manche)
  const seul = joueurs.length === 1
  const scores = reponses.map((r) => scorer(questions, r))
  const titre = useRef(null)
  const suite = useRef(null)

  // Le clavier et les lecteurs d'écran suivent la partie
  useEffect(() => { titre.current?.focus() }, [manche])
  useEffect(() => { if (revelee) suite.current?.focus() }, [revelee])

  const style = (i) => {
    if (!revelee) return 'bg-white border-gris-clair hover:border-bleu cursor-pointer'
    if (i === q.bonne) return 'bg-vert-clair border-vert text-vert'
    if (seul && reponses[0][manche] === i) return 'bg-rouge-clair border-rouge text-rouge'
    return 'bg-white border-gris-clair opacity-50'
  }

  return (
    <Carte>
      <Grille detail={seul ? scores[0].detail : []} restantes={seul ? questions.length - reponses[0].length : questions.length - manche} />
      <div className="flex justify-between text-sm text-gris font-medium">
        <span>{fill(T.round, { n: manche + 1, total: questions.length })}</span>
        <span>{fill(T.valeur, { n: formatNumber(Q.points[q.niveau - 1]) })}</span>
      </div>
      {q.image && <img src={`/celebrites/${q.image}`} alt="" className="w-24 h-24 rounded-full object-cover mx-auto bg-gris-clair" />}
      <h2 ref={titre} tabIndex={-1} className="text-xl font-bold text-noir text-center outline-none">{q.texte}</h2>
      {!seul && !revelee && (
        <p className="self-center bg-bleu-clair text-bleu font-bold px-4 py-1 rounded-full text-sm" aria-live="polite">
          {fill(T.au_tour_de, { joueur: joueurs[joueur] })}
        </p>
      )}
      <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
        {q.choix.map((choix, i) => (
          <button
            key={choix} type="button" disabled={revelee} onClick={() => onRepondre(joueur, i)}
            className={`min-h-14 px-4 py-2 rounded-2xl border-2 font-semibold text-base leading-snug transition-colors ${style(i)}`}
          >
            {choix}
          </button>
        ))}
      </div>
      {revelee && (
        <div className="flex flex-col gap-3.5">
          <div aria-live="polite" className="flex flex-col gap-2">
            {seul ? <Verdict {...scores[0].detail[manche]} /> : joueurs.map((nom, k) => {
              const { juste, points } = scores[k].detail[manche]
              return (
                <div key={k} className={`flex items-center justify-between gap-3 px-3 py-2 rounded-xl ${juste ? 'bg-vert-clair' : 'bg-gris-clair'}`}>
                  <span className="min-w-0">
                    <span className="font-bold text-noir">{nom}</span>{' '}
                    <span className="text-sm text-gris">{juste ? '✓' : '✗'} {q.choix[reponses[k][manche]]}</span>
                  </span>
                  <span className="font-black tabular-nums text-noir whitespace-nowrap">{juste ? `+${formatNumber(points)}` : '0'}</span>
                </div>
              )
            })}
            <p className="text-sm text-noir leading-relaxed">{q.anecdote}</p>
          </div>
          {q.prenom && (
            // Nouvel onglet : la partie reste ouverte
            <a href={`/prenom/${encodeURIComponent(q.prenom)}`} target="_blank" rel="noreferrer" className="text-sm font-semibold text-bleu hover:underline">
              {fill(T.voir_fiche, { de_prenom: dePrenom(nomAffiche(q.prenom)) })} ↗
            </a>
          )}
          <button
            ref={suite} type="button" onClick={onSuite}
            className="min-h-12 px-5 rounded-full text-base font-bold bg-noir text-white hover:bg-noir/85 cursor-pointer"
          >
            {manche + 1 < questions.length ? T.suivante : T.voir_resultat}
          </button>
        </div>
      )}
      {!seul && (
        <div className="flex flex-wrap justify-center gap-2 text-sm">
          {joueurs.map((nom, k) => (
            // Pendant la question, le score affiché ne doit pas trahir une réponse
            <span key={k} className="px-3 py-1 rounded-full border border-gris-clair">
              <span className="font-medium text-noir">{nom}</span>{' '}
              <span className="text-gris">{formatNumber(scorer(questions, reponses[k].slice(0, revelee ? manche + 1 : manche)).points)}</span>
            </span>
          ))}
        </div>
      )}
      <button type="button" onClick={onQuitter} className="min-h-11 text-sm text-gris hover:underline cursor-pointer">{T.quitter}</button>
    </Carte>
  )
}

function Verdict({ juste, bonus, points }) {
  return (
    <p className={`font-extrabold ${juste ? 'text-vert' : 'text-rouge'}`}>
      {juste ? T.juste : T.faux}
      {juste && <span className="font-semibold text-sm"> {fill(bonus ? T.gain_serie : T.gain, { n: formatNumber(points), bonus: formatNumber(bonus) })}</span>}
    </p>
  )
}

function Fin({ partie, nouveauRecord, onRejouer, onRetour }) {
  const { joueurs, questions, reponses, jour } = partie
  const resultats = reponses.map((r) => scorer(questions, r))
  const [premier] = resultats
  const total = questions.length
  return (
    <Carte className="text-center">
      {joueurs.length === 1 ? (
        <>
          <h2 className="text-sm font-bold text-gris">{jour ? T.jour_titre : T.resultat}</h2>
          <p className="text-5xl font-black text-noir">{fill(T.bilan, { justes: premier.justes, total })}</p>
          <p className="text-lg font-bold text-noir">{verdict(premier.justes)}</p>
          <Grille detail={premier.detail} />
          <p className="text-gris tabular-nums">{fill(T.total, { n: formatNumber(premier.points) })}</p>
          {nouveauRecord && <p className="self-center bg-ambre-clair text-ambre font-bold text-sm px-4 py-1 rounded-full">🏆 {T.nouveau_record}</p>}
          {jour && <p className="text-sm text-gris">{T.jour_revenir}</p>}
          <BoutonPartage resultat={premier} jour={jour} />
        </>
      ) : (
        <>
          <h2 className="text-3xl font-black text-noir">{T.classement}</h2>
          {joueurs.map((nom, k) => ({ nom, k, ...resultats[k] })).sort((a, b) => b.points - a.points).map((j, i, tous) => {
            const rang = tous.findIndex((x) => x.points === j.points) // ex æquo : même médaille
            return (
              <div key={j.k} className={`flex items-center justify-between gap-3 p-4 rounded-xl ${rang === 0 ? 'bg-vert-clair' : 'bg-gris-clair'}`}>
                <span className="font-bold text-noir min-w-0">{MEDAILLES[rang] ?? `${rang + 1}.`} {j.nom}</span>
                <span className="text-right whitespace-nowrap">
                  <span className="font-black text-xl text-noir tabular-nums">{formatNumber(j.points)}</span>
                  <span className="block text-xs text-gris">{fill(T.bilan, { justes: j.justes, total })}</span>
                </span>
              </div>
            )
          })}
        </>
      )}
      {!jour && <Bouton plein={joueurs.length > 1} onClick={onRejouer}>{T.rejouer}</Bouton>}
      <button type="button" onClick={onRetour} className="min-h-11 text-sm font-semibold text-bleu hover:underline cursor-pointer">{T.retour}</button>
    </Carte>
  )
}

export default function Quiz() {
  const [donnees, setDonnees] = useState(null)
  const [panne, setPanne] = useState(false)
  const [progression, setProgression] = useState(lireProgression)
  const [noms, setNoms] = useState([''])
  const [partie, setPartie] = useState(null)
  const [nouveauRecord, setNouveauRecord] = useState(false)
  const aujourdhui = cleDuJour()

  useEffect(() => compter('page_quiz'), [])
  useEffect(() => { chargerQuestions().then(setDonnees, () => {}) }, [])

  function memoriser(suite) {
    setProgression(suite)
    ecrireProgression(suite)
  }

  async function commencer(jour) {
    let d = donnees
    try {
      d ??= await chargerQuestions()
    } catch {
      setPanne(true)
      return
    }
    setDonnees(d)
    setPanne(false)
    setNouveauRecord(false)
    // Un quiz du jour interrompu reprend où il en était
    const dejaDites = jour ? progression.jours[jour] ?? [] : []
    setPartie({
      jour,
      joueurs: jour ? [''] : noms.map((n, i) => n.trim() || fill(T.joueur, { n: i + 1 })),
      questions: jour ? quizDuJour(d, jour) : quizLibre(d),
      reponses: jour ? [dejaDites] : noms.map(() => []),
      manche: dejaDites.length,
      finie: false,
    })
  }

  function repondre(joueur, choix) {
    const reponses = partie.reponses.map((r, k) => (k === joueur ? [...r, choix] : r))
    setPartie({ ...partie, reponses })
    if (partie.jour) memoriser({ ...progression, jours: { ...progression.jours, [partie.jour]: reponses[0] } })
  }

  function suite() {
    if (partie.manche + 1 < partie.questions.length) {
      setPartie({ ...partie, manche: partie.manche + 1 })
      return
    }
    const { points } = scorer(partie.questions, partie.reponses[0])
    if (!partie.jour && partie.joueurs.length === 1 && points > progression.record) {
      setNouveauRecord(true)
      memoriser({ ...progression, record: points })
    }
    setPartie({ ...partie, finie: true })
  }

  const quitter = () => setPartie(null)

  return (
    <div className="min-h-screen bg-creme">
      <Header />
      <main className="max-w-lg mx-auto px-4 pb-16 flex flex-col gap-4">
        {!partie && (
          <>
            <CarteDuJour donnees={donnees} progression={progression} aujourdhui={aujourdhui} onJouer={() => commencer(aujourdhui)} />
            <CarteLibre noms={noms} setNoms={setNoms} record={progression.record} onJouer={() => commencer(null)} />
            {panne && <p role="alert" className="text-center text-sm text-rouge">{content.app.indisponible}</p>}
          </>
        )}
        {partie && !partie.finie && <Question partie={partie} onRepondre={repondre} onSuite={suite} onQuitter={quitter} />}
        {partie?.finie && <Fin partie={partie} nouveauRecord={nouveauRecord} onRejouer={() => commencer(null)} onRetour={quitter} />}
      </main>
    </div>
  )
}
