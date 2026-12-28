import { nomAffiche } from '../utils/prenomUtils'
import { dessinerFiche } from '../utils/dessin'
import { ficheTextes } from '../utils/fiche'
import content from '../utils/content'
import Partage from './Partage'

export default function ShareCard({ data, onClose }) {
  const prenom = nomAffiche(data.prenom)
  return (
    <Partage
      dessiner={(canvas, format) => dessinerFiche(canvas, data, format)}
      fichier={`${data.prenom.toLowerCase()}-combien-il-en-reste`}
      titre={`${prenom} — ${content.app.titre}`}
      texte={ficheTextes(data).partage}
      lien={`${window.location.origin}/prenom/${encodeURIComponent(data.prenom)}`}
      evenement="partage_fiche"
      onClose={onClose}
    />
  )
}
