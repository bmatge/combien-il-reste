import { useState, useEffect, useCallback } from 'react'
import { Routes, Route, useLocation, useNavigate, useParams } from 'react-router-dom'
import SearchBar from './components/SearchBar'
import ResultCard from './components/ResultCard'
import Methode from './components/Methode'
import Header from './components/Header'
import Duel from './pages/Duel'
import Quiz from './pages/Quiz'
import Palmares from './components/Palmares'
import { compter } from './utils/api'
import AppStoreLink from './components/AppStoreLink'
import { normalize, nomAffiche } from './utils/prenomUtils'
import content, { fill } from './utils/content'

const A = content.app

const API_BASE = '/api/prenom'

function Home() {
  const { prenom: urlPrenom } = useParams()
  const { key: cleNavigation } = useLocation()
  const navigate = useNavigate()
  const [prenomData, setPrenomData] = useState(null)
  const [loading, setLoading] = useState(false)
  const [erreur, setErreur] = useState(null) // 'introuvable' ou 'indisponible'
  const [showMethode, setShowMethode] = useState(false)

  // Chaque navigation relance la recherche, même vers la même adresse (nouvel essai après une panne)
  useEffect(() => {
    if (!urlPrenom) return
    const c = new AbortController()
    async function charger() {
      setLoading(true)
      setErreur(null)
      setPrenomData(null)
      try {
        const res = await fetch(`${API_BASE}?q=${encodeURIComponent(normalize(urlPrenom))}`, { signal: c.signal })
        const json = res.ok ? await res.json() : null
        if (c.signal.aborted) return
        setPrenomData(json)
        if (!json) setErreur([400, 404].includes(res.status) ? 'introuvable' : 'indisponible')
      } catch {
        if (c.signal.aborted) return
        setErreur('indisponible')
      }
      setLoading(false)
    }
    charger()
    return () => c.abort()
  }, [urlPrenom, cleNavigation])

  useEffect(() => compter(urlPrenom ? 'page_fiche' : 'page_accueil'), [urlPrenom])

  // Titre de l'onglet pendant la navigation ; au chargement, il vient du serveur
  useEffect(() => {
    if (prenomData) document.title = fill(content.site.prenom.titre, { prenom: nomAffiche(prenomData.prenom) })
    else if (!urlPrenom) document.title = content.site.accueil.titre
  }, [prenomData, urlPrenom])

  const handleSelect = useCallback((prenom) => {
    const cible = normalize(prenom)
    // Même prénom : on relance la recherche sans empiler une page de plus dans l'historique
    navigate(`/prenom/${cible}`, { replace: cible === normalize(urlPrenom ?? '') })
  }, [navigate, urlPrenom])

  // Search function for autocomplete — calls API
  const searchFn = useCallback(async (query) => {
    if (!query || query.length < 1) return []
    try {
      const res = await fetch(`${API_BASE}?search=${encodeURIComponent(query)}`)
      if (!res.ok) return []
      return await res.json()
    } catch {
      return []
    }
  }, [])

  return (
    <div className="min-h-screen bg-creme">
      <Header />

      <main className="max-w-2xl lg:max-w-4xl xl:max-w-6xl 2xl:max-w-7xl mx-auto px-4 pb-16">
        {/* Clés préfixées : la fiche porte le même prénom, et deux voisins de même clé s'affichent en double */}
        <SearchBar
          key={`recherche-${urlPrenom}`}
          onSelect={handleSelect}
          searchFn={searchFn}
          initialValue={urlPrenom}
        />

        {loading && (
          <div className="mt-12 text-center text-gris">
            <p className="text-lg animate-pulse">{A.chargement}</p>
          </div>
        )}

        {prenomData && !loading && (
          <ResultCard
            key={`fiche-${prenomData.prenom}`}
            prenom={normalize(urlPrenom)}
            data={prenomData}
          />
        )}

        {erreur && !loading && (
          <div role="alert" className="mt-8 text-center text-gris">
            <p className="text-xl">{erreur === 'introuvable' ? A.introuvable_titre : A.indisponible}</p>
            {erreur === 'introuvable' && <p className="text-sm mt-1">{A.introuvable_detail}</p>}
          </div>
        )}

        {!urlPrenom && !loading && (
          <div className="mt-12 text-center text-gris">
            <p className="text-lg">{A.vide_titre}</p>
            <p className="text-sm mt-4 opacity-60">
              {A.vide_lignes[0]}<br />
              {A.vide_lignes[1]}
            </p>
          </div>
        )}

        {!urlPrenom && !loading && <Palmares />}

        {!loading && !erreur && <AppStoreLink />}
      </main>

      <footer className="text-center py-8 border-t border-gris-clair">
        <button
          onClick={() => setShowMethode(true)}
          className="text-sm text-gris hover:text-noir transition-colors cursor-pointer"
        >
          {A.pied_methode}
        </button>
        <p className="text-xs text-gris mt-2 opacity-60">
          {A.pied_sources}
        </p>
      </footer>

      {showMethode && <Methode onClose={() => setShowMethode(false)} />}
    </div>
  )
}

export default function App() {
  return (
    <Routes>
      {/* Des clés distinctes : revenir à l'accueil efface la fiche affichée */}
      <Route path="/" element={<Home key="accueil" />} />
      <Route path="/prenom/:prenom" element={<Home key="fiche" />} />
      <Route path="/duel" element={<Duel />} />
      <Route path="/duel/:a" element={<Duel />} />
      <Route path="/duel/:a/:b" element={<Duel />} />
      <Route path="/quiz" element={<Quiz />} />
    </Routes>
  )
}
