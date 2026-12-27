import { useCallback, useRef, useState } from 'react'

/** Largeur d'un élément, suivie à chaque redimensionnement : [ref, largeur]. */
export function useLargeur() {
  const [largeur, setLargeur] = useState(0)
  const observateur = useRef(null)
  const ref = useCallback((el) => {
    observateur.current?.disconnect()
    if (!el) return
    setLargeur(Math.round(el.getBoundingClientRect().width))
    observateur.current = new ResizeObserver(([e]) => setLargeur(Math.round(e.contentRect.width)))
    observateur.current.observe(el)
  }, [])
  return [ref, largeur]
}
