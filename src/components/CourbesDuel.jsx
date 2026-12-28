import { useLargeur } from '../utils/useLargeur'
import { traceDuel } from '../utils/trajectoire'
import { DUEL_SOMBRE } from '../utils/theme'
import content, { fill } from '../utils/content'

/** Les deux courbes de vivants, sur fond sombre, et leur croisement. */
export default function CourbesDuel({ a, b, textes }) {
  const [ref, w] = useLargeur()
  const h = w > 450 ? 280 : 200
  const base = h - 26
  const t = traceDuel(a, b, textes.depassement)
  const x = (annee) => ((annee - t.debut) / (t.fin - t.debut)) * w
  const y = (v) => base - (v / t.maxi) * (base - 40)
  const pts = (serie) => serie.map((p) => `${x(p.annee)},${y(p.vivants)}`).join(' ')

  return (
    <div ref={ref}>
      {w > 0 && (
        <svg
          width={w} height={h} className="block" role="img"
          aria-label={fill(content.duel.verdict.resume, { a: textes.noms[0], b: textes.noms[1], verdict: textes.verdict })}
        >
          {t.series.map((s, i) => (
            <g key={i} fill="none" stroke={DUEL_SOMBRE[i]} strokeWidth="3.5" strokeLinejoin="round" strokeLinecap="round">
              <polyline points={pts(s.passe)} />
              <polyline points={pts(s.futur)} strokeDasharray="3 8" />
            </g>
          ))}
          {t.series.map((s, i) => (
            <text
              key={i} x={x(s.etiquette.annee) + { start: 8, middle: 0, end: -8 }[s.ancre]} y={y(s.etiquette.vivants) + (s.dessus ? -12 : 22)}
              fontSize="14" fontWeight="700" fill={DUEL_SOMBRE[i]} textAnchor={s.ancre}
            >
              {textes.noms[i]}
            </text>
          ))}
          {t.croisement && (
            <>
              <circle cx={x(t.croisement.annee)} cy={y(t.croisement.vivants)} r="7" className="fill-noir" stroke="#fff" strokeWidth="3" />
              <text x={x(t.croisement.annee)} y={y(t.croisement.vivants) - 16} fontSize="15" fontWeight="800" fill="#fff" textAnchor="middle" className="stroke-noir" strokeWidth="5" paintOrder="stroke">
                {t.croisement.annee}
              </text>
            </>
          )}
          {t.graduations.map((annee) => (
            <text key={annee} x={x(annee)} y={h - 6} fontSize="12" fill="#c3c7d1" textAnchor="middle">{annee}</text>
          ))}
        </svg>
      )}
    </div>
  )
}
