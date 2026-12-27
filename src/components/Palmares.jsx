import { useEffect, useState } from 'react'
import { Link } from 'react-router-dom'
import { nomAffiche } from '../utils/prenomUtils'
import { formatSolde } from '../utils/fiche'
import content, { fill } from '../utils/content'
import Carte from './Carte'

const P = content.palmares
const VISIBLES = 5

function Liste({ titre, lignes, couleur }) {
  return (
    <div className="flex-1 min-w-0">
      <h4 className="text-sm font-semibold text-gris mb-1">{titre}</h4>
      <ol>
        {lignes.slice(0, VISIBLES).map((l) => (
          <li key={l.prenom} className="border-t border-bordure">
            <Link to={`/prenom/${l.prenom}`} className="flex justify-between gap-2 py-2.5 text-[15px] hover:underline">
              <span className="font-bold text-noir truncate">{nomAffiche(l.prenom)}</span>
              <span className={`font-extrabold tabular-nums whitespace-nowrap ${couleur}`}>{formatSolde(l.solde)}</span>
            </Link>
          </li>
        ))}
      </ol>
    </div>
  )
}

/** Plus fortes pertes et plus fortes hausses de l'année, sur l'accueil. */
export default function Palmares() {
  const [data, setData] = useState(null)
  useEffect(() => {
    const c = new AbortController()
    fetch('/api/palmares', { signal: c.signal })
      .then((r) => (r.ok ? r.json() : null)).then(setData).catch(() => {})
    return () => c.abort()
  }, [])
  if (!data) return null

  return (
    <Carte titre={fill(P.titre, { annee: data.annee })} className="mt-10 max-w-xl mx-auto">
      <div className="flex gap-6">
        <Liste titre={P.pertes} lignes={data.pertes} couleur="text-rouge" />
        <Liste titre={P.hausses} lignes={data.hausses} couleur="text-vert" />
      </div>
      <p className="text-xs text-gris">{P.note}</p>
    </Carte>
  )
}
