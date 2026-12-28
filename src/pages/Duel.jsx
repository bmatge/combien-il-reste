import { useEffect, useState } from 'react'
import { Link, useLocation, useNavigate, useParams } from 'react-router-dom'
import Header from '../components/Header'
import Bouton from '../components/Bouton'
import Carte from '../components/Carte'
import ChampPrenom from '../components/ChampPrenom'
import CourbesDuel from '../components/CourbesDuel'
import Partage from '../components/Partage'
import AppStoreLink from '../components/AppStoreLink'
import { chargerPrenom, compter, deuxAuHasard } from '../utils/api'
import { duelTextes } from '../utils/duel'
import { dessinerDuel } from '../utils/dessin'
import { dePrenom, nomAffiche, normalize } from '../utils/prenomUtils'
import { DUEL_BORD, DUEL_FOND, DUEL_TEXTE } from '../utils/theme'
import content, { fill } from '../utils/content'

const D = content.duel
const adresse = (a, b) => `/duel/${encodeURIComponent(a.toLowerCase())}/${encodeURIComponent(b.toLowerCase())}`

function Page({ children, large }) {
  return (
    <div className="min-h-screen bg-creme">
      <Header />
      <main className={`mx-auto px-4 pb-16 ${large ? 'max-w-xl lg:max-w-6xl' : 'max-w-md'}`}>{children}</main>
    </div>
  )
}

const puce = 'min-h-11 px-4 flex items-center rounded-full border border-bordure bg-white text-sm font-semibold text-noir hover:border-noir transition-colors'

/** Adversaires suggérés d'un prénom : son jumeau, son aîné, son opposé. */
function Adversaires({ prenom }) {
  const [s, setS] = useState(null)
  useEffect(() => {
    const c = new AbortController()
    chargerPrenom(prenom, c.signal).then(setS, () => {})
    return () => c.abort()
  }, [prenom])
  if (!s) return null
  const choix = [
    s.jumeaux[0] && [s.jumeaux[0].prenom, D.adversaire_jumeau],
    s.decale && [s.decale.prenom, D.adversaire_decale],
    s.oppose && [s.oppose, D.adversaire_oppose],
  ].filter(Boolean)
  if (choix.length === 0) return null
  return (
    <Suggestions
      titre={D.adversaires_titre}
      liens={choix.map(([p, t]) => ({ to: adresse(s.prenom, p), texte: fill(t, { prenom: nomAffiche(p), ans: s.decale?.ans }) }))}
    />
  )
}

function Suggestions({ titre, liens }) {
  return (
    <div className="pt-4">
      <h2 className="text-sm font-semibold text-gris mb-2.5">{titre}</h2>
      <div className="flex flex-wrap gap-2">
        {liens.map((l) => <Link key={l.to} to={l.to} className={puce}>{l.texte}</Link>)}
      </div>
    </div>
  )
}

function Choix({ premier = '', second = '', erreur }) {
  const navigate = useNavigate()
  const [noms, setNoms] = useState([premier, second])
  const [message, setMessage] = useState(erreur)
  const cles = noms.map(normalize)
  const complet = cles.every(Boolean)

  function lancer() {
    if (!complet) return
    if (cles[0] === cles[1]) setMessage(D.identiques)
    else navigate(adresse(...cles))
  }

  async function hasard() {
    try {
      navigate(adresse(...(await deuxAuHasard())))
    } catch {
      setMessage(content.app.indisponible)
    }
  }

  const champ = (i, label) => (
    <ChampPrenom
      label={label} valeur={noms[i]} onValider={lancer} bord={DUEL_BORD[i]} texte={DUEL_TEXTE[i]}
      onChange={(v) => { setNoms((n) => n.map((x, k) => (k === i ? v : x))); setMessage(null) }}
    />
  )

  return (
    <div className="flex flex-col gap-3.5">
      <h1 className="mt-4 mb-2 text-[34px] leading-tight font-black tracking-tighter text-center text-balance">{D.titre}</h1>
      {champ(0, D.premier)}
      <p className="text-center text-lg font-black text-gris">{D.contre}</p>
      {champ(1, D.second)}
      <p role="alert" className="text-sm text-rouge text-center empty:hidden">{message}</p>
      <Bouton onClick={lancer} disabled={!complet}>{D.lancer}</Bouton>
      <Bouton onClick={hasard} plein={false}>{D.hasard}</Bouton>
      {premier && <Adversaires prenom={normalize(premier)} />}
      <Suggestions
        titre={D.exemples_titre}
        liens={D.exemples.map(([a, b]) => ({ to: adresse(a, b), texte: fill(D.exemple, { a: nomAffiche(a), b: nomAffiche(b) }) }))}
      />
    </div>
  )
}

function Manche({ m, noms }) {
  return (
    <Carte titre={m.titre} className="!p-[18px] !gap-2.5">
      <div className="flex gap-3">
        {m.valeurs.map((v, i) => (
          <div key={i} className={`flex-1 min-w-0 ${i ? 'text-right' : ''}`}>
            <p className={`text-[23px] leading-tight font-black tracking-tight tabular-nums ${m.gagnant === i ? DUEL_TEXTE[i] : 'text-gris'}`}>
              <span className="sr-only">{noms[i]} : </span>{v}
            </p>
            <p className={`text-[13px] font-bold min-h-5 ${DUEL_TEXTE[i]}`}>{m.gagnant === i && D.point}</p>
          </div>
        ))}
      </div>
      <div aria-hidden="true" className="flex gap-1">
        {[m.part, 100 - m.part].map((p, i) => (
          <span key={i} className={`h-2 rounded ${DUEL_FOND[i]} ${m.gagnant === i ? '' : 'opacity-30'}`} style={{ flex: `${p} 1 0` }} />
        ))}
      </div>
      <p className="text-[13px] leading-normal text-gris">{m.gagnant === null && <strong>{D.egalite}. </strong>}{m.note}</p>
    </Carte>
  )
}

function Resultat({ a, b }) {
  const [partage, setPartage] = useState(false)
  const t = duelTextes(a, b)
  const [na, nb] = t.noms
  const long = Math.max(na.length, nb.length) > 8

  return (
    <>
      <h1 className="flex items-center justify-between gap-2.5 px-1 py-4 font-black tracking-tighter">
        {[na, t.score, nb].map((x, i) => (
          <span
            key={i}
            className={i === 1
              ? 'text-[32px] lg:text-6xl whitespace-nowrap'
              : `flex-1 min-w-0 break-words leading-none ${long ? 'text-xl sm:text-3xl' : 'text-[32px]'} lg:text-6xl ${DUEL_TEXTE[i / 2]} ${i ? 'text-right' : ''}`}
          >
            {x}
          </span>
        ))}
      </h1>
      <div className="grid gap-3.5 lg:gap-[18px] lg:grid-cols-2 lg:items-start">
        <div className="flex flex-col gap-3.5">{t.manches.map((m) => <Manche key={m.cle} m={m} noms={t.noms} />)}</div>
        <div className="flex flex-col gap-3.5 min-w-0">
          <section className="bg-noir text-white rounded-3xl px-5 py-6 flex flex-col gap-4">
            <h2 className="text-[27px] lg:text-4xl leading-[1.12] font-black tracking-tight">{t.verdict}</h2>
            <CourbesDuel a={a} b={b} textes={t} />
            <p className="text-xs text-white/70">{D.verdict.note}</p>
          </section>
          <Carte titre={D.ressemblance.titre}>
            {t.ressemblance ? (
              <>
                <p className="flex items-baseline gap-2.5">
                  <span className="text-3xl font-black">{t.ressemblance.valeur}</span>
                  <span className="text-sm text-gris">{D.ressemblance.detail}</span>
                </p>
                {t.ressemblance.phrases.map((p) => <p key={p} className="text-sm leading-normal text-gris">{p}</p>)}
              </>
            ) : <p className="text-sm text-gris">{D.ressemblance.trop_rare}</p>}
          </Carte>
          <Bouton onClick={() => setPartage(true)}>{D.partager}</Bouton>
          <Bouton to="/duel" plein={false}>{D.autre}</Bouton>
          <div className="flex flex-wrap justify-center gap-2 pt-1">
            {[a, b].map((s, i) => (
              <Link key={s.prenom} to={`/prenom/${encodeURIComponent(s.prenom)}`} className={puce}>
                {fill(D.voir_fiche, { de_prenom: dePrenom(t.noms[i]) })}
              </Link>
            ))}
          </div>
        </div>
      </div>
      {partage && (
        <Partage
          dessiner={(canvas, format) => dessinerDuel(canvas, a, b, t, format)}
          fichier={`${a.prenom}-${b.prenom}`.toLowerCase()}
          titre={fill(D.exemple, { a: na, b: nb })}
          texte={t.partage}
          lien={window.location.origin + adresse(a.prenom, b.prenom)}
          evenement="partage_duel"
          onClose={() => setPartage(false)}
        />
      )}
    </>
  )
}

/** Charge les deux prénoms, puis montre le duel, ou le choix s'il en manque un. */
function Affrontement({ cles }) {
  const [etat, setEtat] = useState({ type: 'chargement' })
  const [a, b] = cles

  useEffect(() => {
    const c = new AbortController()
    Promise.all([a, b].map((p) => chargerPrenom(p, c.signal))).then(
      (stats) => {
        const manquant = stats.findIndex((s) => !s)
        setEtat(manquant < 0 ? { type: 'pret', stats } : { type: 'inconnu', prenom: [a, b][manquant] })
        if (manquant < 0) document.title = fill(content.site.duel_resultat.titre, { a: nomAffiche(a), b: nomAffiche(b) })
      },
      () => { if (!c.signal.aborted) setEtat({ type: 'panne' }) }
    )
    return () => c.abort()
  }, [a, b])

  if (etat.type === 'chargement') return <Page><p className="mt-12 text-center text-lg text-gris animate-pulse">{content.app.chargement}</p></Page>
  if (etat.type === 'pret') return <Page large><Resultat a={etat.stats[0]} b={etat.stats[1]} /><AppStoreLink /></Page>
  const erreur = etat.type === 'inconnu' ? fill(D.inconnu, { prenom: nomAffiche(etat.prenom) }) : content.app.indisponible
  return <Page><Choix premier={nomAffiche(a)} second={nomAffiche(b)} erreur={erreur} /></Page>
}

export default function Duel() {
  const { a, b } = useParams()
  const { key: cleNavigation } = useLocation()
  const cles = [a, b].map((p) => (p ? normalize(p) : ''))
  const complet = cles[0] && cles[1]
  const cle = cles.join('/')

  useEffect(() => {
    compter(complet ? 'page_duel' : 'page_duel_choix')
    if (!complet) document.title = content.site.duel.titre
  }, [cle, complet])

  if (complet && cles[0] !== cles[1]) return <Affrontement key={`${cle} ${cleNavigation}`} cles={cles} />
  return (
    <Page>
      <Choix key={cle} premier={cles[0] && nomAffiche(cles[0])} erreur={complet ? D.identiques : null} />
      <AppStoreLink />
    </Page>
  )
}
