import { formatNumber } from '../utils/prenomUtils'
import { qpConfig } from '../utils/rules'
import { BG } from '../utils/theme'
import content from '../utils/content'
import { IconLandmark } from './Icons'

export default function PouvoirMeter({ qp, nbElus }) {
  const config = qpConfig(qp)
  const { titre, description, barre_max } = content.pouvoir

  return (
    <div>
      <h3 className="text-sm font-semibold text-gris uppercase tracking-wide mb-0.5 flex items-center gap-2">
        <IconLandmark className="w-4 h-4" />
        {titre}
      </h3>
      <p className="text-xs text-gris mb-2.5 leading-snug">
        {description}
      </p>

      <p className="text-noir font-medium italic text-sm mb-2">
        "{config.label}"
      </p>

      {qp != null && (
        <>
          <div className="w-full bg-gris-clair rounded-full h-3 overflow-hidden">
            <div
              className={`h-full ${BG[config.couleur]} rounded-full transition-all duration-700`}
              style={{ width: `${config.width * 100}%` }}
            />
          </div>
          <div className="flex justify-between mt-1 text-xs text-gris">
            <span>0x</span>
            <span className="font-bold text-noir">{qp}x</span>
            <span>{barre_max}x</span>
          </div>
        </>
      )}

      <p className="text-xs text-gris mt-1.5">
        {formatNumber(nbElus)} élu{nbElus > 1 ? 's' : ''} recensé{nbElus > 1 ? 's' : ''}
      </p>
    </div>
  )
}
