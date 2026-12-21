import { statusConfig } from '../utils/rules'
import { BG, TEXT } from '../utils/theme'

export default function StatusBadge({ statut, blink }) {
  const config = statusConfig(statut)

  return (
    <span
      className={`inline-flex items-center gap-1.5 px-3 py-1 rounded-full text-sm font-semibold ${BG[config.fond]} ${TEXT[config.texte]}`}
    >
      <span
        className={`w-2 h-2 rounded-full ${BG[config.point]} ${blink ? 'animate-pulse' : ''}`}
      />
      {config.label}
    </span>
  )
}
