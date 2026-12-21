import {
  BarChart, Bar, XAxis, YAxis, CartesianGrid, Tooltip,
  ResponsiveContainer, Area, ComposedChart, Legend,
} from 'recharts'
import { formatNumber } from '../utils/prenomUtils'
import { isExtinctionLointaine } from '../utils/rules'
import { COLORS } from '../tokens.generated'
import content from '../utils/content'

const G = content.graphique
const LABEL_MAP = {
  naissances: G.naissances,
  naissances_h: G.naissances_h,
  naissances_f: G.naissances_f,
  vivants: G.vivants,
}

function CustomTooltip({ active, payload, label }) {
  if (!active || !payload?.length) return null
  return (
    <div className="bg-white border border-gris-clair rounded-lg shadow-lg p-3 text-sm">
      <p className="font-semibold text-noir">{label}</p>
      {payload.map((entry) => (
        <p key={entry.dataKey} style={{ color: entry.color }}>
          {LABEL_MAP[entry.dataKey] || entry.dataKey} : {formatNumber(entry.value)}
        </p>
      ))}
    </div>
  )
}

export default function ExtinctionChart({ courbe, picAnnee, anneeExtinction, mixte }) {
  if (!courbe || courbe.length === 0) return null

  const hasGenderData = mixte && courbe.some(d => d.naissances_h > 0 && d.naissances_f > 0)

  return (
    <div className="mt-3">
      <h3 className="text-sm font-semibold text-gris uppercase tracking-wide mb-3">
        {G.titre}
      </h3>
      <div className="h-[220px] lg:h-[260px]">
        <ResponsiveContainer width="100%" height="100%">
          <ComposedChart data={courbe} margin={{ top: 5, right: 5, left: -10, bottom: 5 }}>
            <CartesianGrid strokeDasharray="3 3" stroke={COLORS.bordure} />
            <XAxis
              dataKey="decade"
              tick={{ fontSize: 12, fill: COLORS.gris }}
            />
            <YAxis
              tick={{ fontSize: 12, fill: COLORS.gris }}
              tickFormatter={(v) => v >= 1000 ? `${Math.round(v / 1000)}k` : v}
            />
            <Tooltip content={<CustomTooltip />} />
            {hasGenderData ? (
              <>
                <Bar
                  dataKey="naissances_h"
                  stackId="naissances"
                  fill={COLORS.naissancesH}
                  name={G.naissances_h}
                />
                <Bar
                  dataKey="naissances_f"
                  stackId="naissances"
                  fill={COLORS.naissancesF}
                  radius={[4, 4, 0, 0]}
                  name={G.naissances_f}
                />
              </>
            ) : (
              <Bar
                dataKey="naissances"
                fill={COLORS.naissancesH}
                radius={[4, 4, 0, 0]}
                name={G.naissances}
              />
            )}
            <Area
              type="monotone"
              dataKey="vivants"
              fill={COLORS.vivantsFond}
              stroke={COLORS.vert}
              strokeWidth={2}
              fillOpacity={0.5}
              name={G.vivants}
            />
            {hasGenderData && (
              <Legend
                wrapperStyle={{ fontSize: 12 }}
                iconType="square"
                formatter={(value) => LABEL_MAP[value] || value}
              />
            )}
          </ComposedChart>
        </ResponsiveContainer>
      </div>
      <p className="text-xs text-gris text-center mt-2">
        {G.pic} : {picAnnee}
        {anneeExtinction && !isExtinctionLointaine(anneeExtinction) && ` · ${G.extinction_estimee} : ~${anneeExtinction}`}
        {isExtinctionLointaine(anneeExtinction) && ` · ${G.extinction_lointaine}`}
      </p>
    </div>
  )
}
