import { useEffect, useState } from 'react'
import { chargerSavoir } from './api'

/** L'état vit dans la fiche : il survit au passage d'une à deux colonnes (rotation d'une tablette). */
export function useSavoir(cle) {
  const [essai, setEssai] = useState(0)
  const [etat, setEtat] = useState(null)

  function charger() {
    setEtat({ type: 'chargement' })
    setEssai((n) => n + 1)
  }

  useEffect(() => {
    if (!essai) return
    const c = new AbortController()
    chargerSavoir(cle, c.signal).then(
      (savoir) => { if (!c.signal.aborted) setEtat({ type: 'pret', savoir }) },
      () => { if (!c.signal.aborted) setEtat({ type: 'panne' }) }
    )
    return () => c.abort()
  }, [cle, essai])

  return { etat, charger }
}
