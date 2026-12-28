import { useEffect, useRef, useState } from 'react'
import { chargerSavoir, compter } from '../utils/api'
import content, { fill } from '../utils/content'
import Bouton from './Bouton'
import Carte, { Ligne } from './Carte'

const S = content.fiche.savoir

function Chargement() {
  return (
    <div className="flex flex-col gap-3">
      <span className="sr-only">{S.chargement}</span>
      {['w-[90%]', 'w-[70%]', 'w-[80%]'].map((l) => (
        <span key={l} aria-hidden="true" className={`h-3.5 rounded-full bg-bordure motion-safe:animate-pulse ${l}`} />
      ))}
    </div>
  )
}

/** Ce que d'autres sources disent du prénom, demandé seulement à l'appui sur le bouton. */
export default function ToutSavoir({ cle, prenom, className }) {
  const [essai, setEssai] = useState(0)
  const [etat, setEtat] = useState(null)
  const zone = useRef(null)

  function charger() {
    setEtat({ type: 'chargement' })
    setEssai((n) => n + 1)
  }

  useEffect(() => {
    if (!essai) return
    // Le bouton pressé vient de disparaître : le focus passe à la zone qui le remplace.
    zone.current?.focus({ preventScroll: true })
    const c = new AbortController()
    chargerSavoir(cle, c.signal).then(
      (savoir) => { if (!c.signal.aborted) setEtat({ type: 'pret', savoir }) },
      () => { if (!c.signal.aborted) setEtat({ type: 'panne' }) }
    )
    return () => c.abort()
  }, [cle, essai])

  return (
    <Carte titre={fill(S.titre, { prenom })} className={className}>
      {!etat && (
        <>
          <p className="text-sm leading-normal text-gris">{S.accroche}</p>
          <Bouton plein={false} onClick={() => { compter('tout_savoir'); charger() }}>{S.bouton}</Bouton>
        </>
      )}
      {etat && (
        <div ref={zone} tabIndex={-1} role="status" className="flex flex-col gap-3.5 outline-none">
          {etat.type === 'chargement' && <Chargement />}
          {etat.type === 'panne' && (
            <>
              <p className="text-sm leading-normal text-gris">{S.hors_ligne}</p>
              <Bouton plein={false} onClick={charger}>{S.reessayer}</Bouton>
            </>
          )}
          {etat.type === 'pret' && (etat.savoir.lignes.length > 0 ? (
            <>
              <dl>{etat.savoir.lignes.map(({ cle: id, ...l }) => <Ligne key={id} {...l} />)}</dl>
              <p className="text-xs leading-normal text-gris">{etat.savoir.source}</p>
            </>
          ) : <p className="text-sm leading-normal text-gris">{S.rien}</p>)}
        </div>
      )}
    </Carte>
  )
}
