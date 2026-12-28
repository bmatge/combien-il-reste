import { useState } from 'react'
import { formatVivants } from '../utils/prenomUtils'
import { graduations, points, sommet, vivantsEn } from '../utils/trajectoire'
import { useLargeur } from '../utils/useLargeur'
import { COLORS } from '../tokens.generated'
import content, { fill } from '../utils/content'

const G = content.graphique

/** Vivants depuis 1900 ou 1975, puis en pointillés si le prénom n'était plus donné. */
export default function CourbeVivants({ data, resume }) {
  const [ref, w] = useLargeur()
  const [survol, setSurvol] = useState(null)
  const h = w > 500 ? 250 : 190
  const { passe, futur } = points(data.trajectoire, 'sans_naissances')
  const debut = passe[0].annee
  const fin = futur.at(-1).annee
  const maxi = Math.max(1, ...passe.map((p) => p.vivants))
  const base = h - 24
  const x = (annee) => ((annee - debut) / (fin - debut)) * w
  const y = (v) => base - (v / maxi) * (base - 24)
  const trace = (serie) => serie.map((p) => `${x(p.annee)},${y(p.vivants)}`).join(' ')

  const auj = passe.at(-1)
  const haut = sommet(passe)
  const hautPresDAuj = haut && x(auj.annee) - x(haut.annee) < 25
  const moitie = data.annee_moitie && data.annee_moitie < Math.min(fin, data.annee_extinction ?? fin)
    ? { annee: data.annee_moitie, vivants: vivantsEn(futur, data.annee_moitie) } : null
  // Étiquette de la moitié : au-dessus de la courbe, sauf si « Aujourd'hui » occupe déjà la place
  const aGauche = moitie && x(moitie.annee) > w - (w > 400 ? 110 : 45)
  const libre = moitie && (y(moitie.vivants) - y(auj.vivants) > 16 || x(moitie.annee) - x(auj.annee) > 90)
  const serie = [...passe, ...futur.slice(1)]

  function suivre(e) {
    const cadre = e.currentTarget.getBoundingClientRect()
    const annee = debut + ((e.clientX - cadre.left) / cadre.width) * (fin - debut)
    setSurvol(serie.reduce((m, p) => (Math.abs(p.annee - annee) < Math.abs(m.annee - annee) ? p : m)))
  }

  return (
    <div ref={ref} className="relative">
      {w > 0 && (
        <svg
          width={w} height={h} role="img" aria-label={resume} className="block touch-pan-y"
          onPointerMove={suivre} onPointerDown={suivre} onPointerLeave={() => setSurvol(null)}
        >
          <polygon points={`${x(debut)},${base} ${trace(passe)} ${x(auj.annee)},${base}`} fill={COLORS.vivantsFond} opacity="0.65" />
          <line x1="0" x2={w} y1={base} y2={base} stroke={COLORS.bordure} />
          <polyline points={trace(passe)} fill="none" stroke={COLORS.vert} strokeWidth="2.5" strokeLinejoin="round" />
          <polyline points={trace(futur)} fill="none" stroke={COLORS.vert} strokeWidth="2.5" strokeDasharray="2 6" strokeLinecap="round" />
          {haut && !survol && (
            <text
              x={hautPresDAuj ? x(auj.annee) + 4 : Math.max(4, x(haut.annee))} y={y(haut.vivants) - 9}
              textAnchor={hautPresDAuj ? 'end' : x(haut.annee) < 40 ? 'start' : 'middle'} fontSize="12" fontWeight="600" fill={COLORS.gris}
            >
              {formatVivants(haut.vivants)}
            </text>
          )}
          <circle cx={x(auj.annee)} cy={y(auj.vivants)} r="5" fill={COLORS.noir} />
          {!survol && (
            <text x={x(auj.annee) + 9} y={y(auj.vivants) - 4} fontSize="13" fontWeight="800" fill={COLORS.noir}>
              {G.aujourdhui}
            </text>
          )}
          {moitie && (
            <>
              <circle cx={x(moitie.annee)} cy={y(moitie.vivants)} r="4" fill={COLORS.blanc} stroke={COLORS.vert} strokeWidth="2.5" />
              {!survol && (
                <text
                  x={x(moitie.annee) + (aGauche ? -9 : 9)} y={y(moitie.vivants) + (aGauche ? 16 : libre ? -7 : 3)}
                  textAnchor={aGauche ? 'end' : 'start'} fontSize="12" fontWeight="600" fill={COLORS.gris}
                >
                  {w > 400 ? fill(G.moitie, { annee: moitie.annee }) : moitie.annee}
                </text>
              )}
            </>
          )}
          {survol && (
            <>
              <line x1={x(survol.annee)} x2={x(survol.annee)} y1="0" y2={base} stroke={COLORS.gris} strokeOpacity="0.4" />
              <circle cx={x(survol.annee)} cy={y(survol.vivants)} r="4" fill={COLORS.vert} />
            </>
          )}
          {graduations(debut, fin).filter((a) => w > 260 || a !== 2050).map((a) => (
            <text key={a} x={x(a)} y={h - 6} fontSize="12" fill={COLORS.gris} textAnchor={a === debut ? 'start' : a === fin ? 'end' : 'middle'}>
              {a}
            </text>
          ))}
        </svg>
      )}
      {survol && (
        <div
          className="absolute top-0 -translate-x-1/2 bg-white border border-bordure rounded-lg shadow-md px-3 py-1.5 text-xs text-gris whitespace-nowrap pointer-events-none"
          style={{ left: Math.min(w - 100, Math.max(100, x(survol.annee))) }}
        >
          <strong className="text-noir">{survol.annee}</strong>{' '}
          {fill(survol.annee > auj.annee ? G.point_projete : G.point, { n: formatVivants(survol.vivants) })}
        </div>
      )}
    </div>
  )
}
