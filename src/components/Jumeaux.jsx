import { Link } from 'react-router-dom'
import content from '../utils/content'
import Carte from './Carte'

/** Prénoms donnés aux mêmes années : trois barres, chacune mène à la fiche du prénom. */
export default function Jumeaux({ textes, className }) {
  return (
    <Carte titre={content.fiche.jumeaux.titre} className={className}>
      <p className="text-sm leading-normal text-gris">{textes.intro}</p>
      {textes.liste.length > 0 && (
        <ul className="-my-2 grid grid-cols-[minmax(92px,auto)_1fr_auto] gap-x-3">
          {textes.liste.map((j) => (
            <li key={j.cle} className="col-span-3 grid grid-cols-subgrid">
              <Link
                to={`/prenom/${encodeURIComponent(j.cle)}`}
                onClick={() => window.scrollTo(0, 0)}
                className="group col-span-3 grid grid-cols-subgrid items-center min-h-11 rounded-lg text-[15px] font-bold text-noir"
              >
                <span className="group-hover:underline">{j.nom}</span>
                <span aria-hidden="true" className="h-2 rounded-full bg-gris-clair overflow-hidden">
                  <span className="block h-full rounded-full bg-noir" style={{ width: `${j.score}%` }} />
                </span>
                <span className="text-sm font-extrabold tabular-nums">{j.valeur}</span>
              </Link>
            </li>
          ))}
        </ul>
      )}
      {textes.phrases.length > 0 && (
        <div className="flex flex-col gap-1 text-sm leading-normal text-gris">
          {textes.phrases.map((p) => <p key={p}>{p}</p>)}
        </div>
      )}
    </Carte>
  )
}
