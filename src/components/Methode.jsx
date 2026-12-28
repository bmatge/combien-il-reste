import { useId, useLayoutEffect, useRef } from 'react'
import content from '../utils/content'

const { titre, fermer, sections, conclusion_titre, conclusion_texte } = content.methode

export default function Methode({ onClose }) {
  const fenetre = useRef(null)
  const id = useId()

  // Avant le retrait du DOM : close() rend le focus au bouton qui a ouvert la fenêtre
  useLayoutEffect(() => {
    const d = fenetre.current
    d.showModal()
    return () => d.close()
  }, [])

  return (
    <dialog
      ref={fenetre} aria-labelledby={id}
      onCancel={(e) => { e.preventDefault(); onClose() }}
      onClick={(e) => e.target === fenetre.current && onClose()}
      className="m-auto bg-white rounded-2xl max-w-xl lg:max-w-2xl w-[calc(100%-2rem)] max-h-[80vh] overflow-y-auto backdrop:bg-black/50"
    >
      <div className="p-6 lg:p-8">
        <div className="flex items-center justify-between mb-4">
          <h2 id={id} className="text-xl font-bold text-noir">{titre}</h2>
          <button
            onClick={onClose} aria-label={fermer}
            className="w-11 h-11 -my-2 -mr-3 text-gris hover:text-noir text-2xl leading-none cursor-pointer"
          >
            ×
          </button>
        </div>

        <div className="text-sm text-gris space-y-4 leading-relaxed">
          {sections.map((s) => (
            <div key={s.titre}>
              <h3 className="font-semibold text-noir mb-1">{s.titre}</h3>
              {s.texte && <p>{s.texte}</p>}
              {s.liste && (
                <ul className="list-disc ml-4 space-y-1">
                  {s.liste.map((item) => <li key={item}>{item}</li>)}
                </ul>
              )}
            </div>
          ))}

          <div className="border-t border-gris-clair pt-4">
            <p className="font-semibold text-noir">{conclusion_titre}</p>
            <p>{conclusion_texte}</p>
          </div>
        </div>
      </div>
    </dialog>
  )
}
