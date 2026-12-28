import { qpBarColor, qpConfig } from '../utils/rules'
import { BG } from '../utils/theme'
import { compte } from '../utils/fiche'
import content from '../utils/content'

const P = content.pouvoir
const decimal = (n) => n.toLocaleString('fr-FR')

/** Quotient de Pouvoir : valeur, commentaire et détail par mandat. */
export default function Pouvoir({ data, explication, detail, onDetail }) {
  const qp = data.quotient_pouvoir
  const niveaux = Object.entries(data.qp_par_niveau ?? {}).filter(([, v]) => v > 0).sort((a, b) => b[1] - a[1])
  const maxi = Math.max(P.barre_max, ...niveaux.map(([, v]) => v))

  return (
    <>
      {qp != null && (
        <p className="flex items-baseline flex-wrap gap-x-2">
          <span className="text-3xl font-black tabular-nums">{decimal(qp)}</span>
          <span className="text-sm text-gris">{qp >= 1 ? P.plus : P.moins}</span>
        </p>
      )}
      <p className="text-sm text-gris">{qpConfig(qp).label} {compte(P.elus, data.nb_elus_total)}.</p>
      {explication && <p className="text-[13px] leading-normal text-gris">{explication}</p>}
      {niveaux.length > 0 && (
        <details open={detail} onToggle={(e) => onDetail(e.currentTarget.open)}>
          <summary className="text-sm font-semibold text-noir cursor-pointer py-1">{P.detail}</summary>
          <div className="mt-2 space-y-2.5">
            {niveaux.map(([niveau, v]) => (
              <div key={niveau} className="text-sm">
                <div className="flex justify-between text-gris">
                  <span>{P.niveaux[niveau] || niveau}</span>
                  <span className="font-semibold text-noir tabular-nums">{decimal(v)}</span>
                </div>
                <div className="mt-1 bg-gris-clair rounded-full h-2 overflow-hidden">
                  <div className={`h-full ${BG[qpBarColor(v)]} rounded-full`} style={{ width: `${(v / maxi) * 100}%` }} />
                </div>
              </div>
            ))}
          </div>
        </details>
      )}
    </>
  )
}
