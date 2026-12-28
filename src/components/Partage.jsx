import { useCallback, useEffect, useLayoutEffect, useRef, useState } from 'react'
import { compter } from '../utils/api'
import content from '../utils/content'

const FORMATS = [
  { cle: 'square', label: 'Carré', taille: '1080×1080' },
  { cle: 'landscape', label: 'Paysage', taille: '1200×630' },
]

/**
 * Fenêtre de partage d'une image : aperçu, copie, téléchargement, partage natif.
 * @param dessiner (canvas, format) => void
 * @param lien     adresse jointe au partage
 */
export default function Partage({ dessiner, fichier, titre, texte, lien, evenement, onClose }) {
  const fenetre = useRef(null)
  const canvasRef = useRef(null)
  const [format, setFormat] = useState('square')
  const [copie, setCopie] = useState(null)

  useEffect(() => {
    let actif = true
    // Inter peut arriver après l'ouverture : on redessine quand la police est prête
    const tracer = () => actif && canvasRef.current && dessiner(canvasRef.current, format)
    tracer()
    Promise.all([900, 800, 700, 600, 500].map((g) => document.fonts.load(`${g} 40px Inter`))).then(tracer, () => {})
    return () => { actif = false }
  }, [dessiner, format])

  // Avant le retrait du DOM : close() rend le focus au bouton qui a ouvert la fenêtre
  useLayoutEffect(() => {
    const d = fenetre.current
    d.showModal()
    return () => d.close()
  }, [])

  const image = useCallback(() => new Promise((res) => canvasRef.current.toBlob(res, 'image/png')), [])

  function telecharger() {
    compter(evenement)
    const a = document.createElement('a')
    a.download = `${fichier}.png`
    a.href = canvasRef.current.toDataURL('image/png')
    a.click()
  }

  async function copier(quoi, contenu) {
    try {
      await contenu()
      compter(evenement)
      setCopie(quoi)
      setTimeout(() => setCopie(null), 2000)
    } catch {
      if (quoi === 'image') telecharger()
    }
  }

  async function partager() {
    try {
      const files = [new File([await image()], `${fichier}.png`, { type: 'image/png' })]
      const donnees = { title: titre, text: texte, url: lien }
      await navigator.share(navigator.canShare?.({ ...donnees, files }) ? { ...donnees, files } : donnees)
      compter(evenement)
    } catch {
      // Partage annulé
    }
  }

  const bouton = 'flex-1 min-h-11 px-3 font-semibold rounded-xl transition-colors cursor-pointer'
  const second = `${bouton} bg-gris-clair text-noir hover:bg-noir hover:text-white`

  return (
    <dialog
      ref={fenetre} aria-label={content.resultat.partager}
      onCancel={(e) => { e.preventDefault(); onClose() }}
      onClick={(e) => e.target === fenetre.current && onClose()}
      className="m-auto bg-white rounded-2xl shadow-2xl max-w-2xl w-[calc(100%-2rem)] max-h-[90vh] overflow-auto backdrop:bg-noir/60 backdrop:backdrop-blur-sm"
    >
      <div className="p-5">
        <div className="flex items-center justify-between mb-3">
          <h3 className="text-lg font-bold text-noir">{content.resultat.partager}</h3>
          <button onClick={onClose} aria-label="Fermer" className="w-11 h-11 text-gris hover:text-noir text-xl cursor-pointer">✕</button>
        </div>
        <div className="flex gap-2 mb-4">
          {FORMATS.map((f) => (
            <button
              key={f.cle} onClick={() => setFormat(f.cle)} aria-pressed={format === f.cle}
              className={`${bouton} text-sm ${format === f.cle ? 'bg-noir text-white' : 'bg-gris-clair text-gris hover:text-noir'}`}
            >
              {f.label} <span className="opacity-70 text-xs">{f.taille}</span>
            </button>
          ))}
        </div>
        <div className="bg-gris-clair rounded-xl p-3 flex justify-center">
          <canvas
            ref={canvasRef} role="img" aria-label={texte}
            className={`w-full rounded-lg shadow-md ${format === 'square' ? 'max-w-sm' : ''}`}
          />
        </div>
        <div className="flex flex-wrap gap-3 mt-4">
          <button onClick={() => copier('lien', () => navigator.clipboard.writeText(lien))} className={second}>
            {copie === 'lien' ? 'Copié !' : 'Copier le lien'}
          </button>
          <button
            onClick={() => copier('image', async () => navigator.clipboard.write([new ClipboardItem({ 'image/png': await image() })]))}
            className={second}
          >
            {copie === 'image' ? 'Copié !' : "Copier l'image"}
          </button>
          <button onClick={telecharger} className={second}>Télécharger</button>
          {typeof navigator !== 'undefined' && navigator.share && (
            <button onClick={partager} className={`${bouton} bg-noir text-white hover:bg-noir/90`}>{content.resultat.partager}</button>
          )}
        </div>
      </div>
    </dialog>
  )
}
