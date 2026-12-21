import { useState } from 'react'
import { longevityLabel } from '../utils/rules'
import { TEXT } from '../utils/theme'
import content, { fill } from '../utils/content'

const { titre, compare, visibles } = content.celebrites

/**
 * Photo ronde, ou initiale si la personnalité n'a pas de photo.
 * `src` est null quand le fichier n'existe pas (cf. scripts/build_app_db.js).
 */
function CelebImage({ src, alt }) {
  const [hidden, setHidden] = useState(false)

  if (hidden || !src) {
    return (
      <div className="w-10 h-10 rounded-full bg-gris-clair flex items-center justify-center text-sm shrink-0">
        <span className="text-gris font-bold">{alt?.charAt(0) || '?'}</span>
      </div>
    )
  }

  return (
    <img
      src={src}
      alt={alt}
      onError={() => setHidden(true)}
      className="w-10 h-10 rounded-full object-cover bg-gris-clair shrink-0"
      loading="lazy"
    />
  )
}

export default function Celebrites({ celebrites, ageMedian }) {
  const [showAll, setShowAll] = useState(false)
  if (!celebrites || celebrites.length === 0) return null

  const visible = showAll ? celebrites : celebrites.slice(0, visibles)
  const hasMore = celebrites.length > visibles

  return (
    <div className="px-5 py-5">
      <h3 className="text-sm font-semibold text-gris uppercase tracking-wide mb-0.5">
        {titre}
      </h3>
      {ageMedian != null && (
        <p className="text-xs text-gris mb-3">
          {fill(compare, { age_median: ageMedian })}
        </p>
      )}
      <div className="space-y-2.5">
        {visible.map((c, i) => {
          const label = longevityLabel(c.age_deces, ageMedian)
          return (
            <div key={i} className="flex items-center gap-3">
              <CelebImage
                src={c.image ? `/celebrites/${c.image}` : null}
                alt={c.nom_complet}
              />
              <div className="min-w-0 flex-1">
                <p className="text-sm font-semibold text-noir leading-tight truncate">
                  {c.nom_complet}
                </p>
                <p className="text-xs text-gris leading-tight">
                  {c.categorie && <span>{c.categorie} · </span>}
                  {c.age_deces && <span>{c.age_deces} ans · </span>}
                  {c.annee_naissance}–{c.annee_deces}
                </p>
              </div>
              {label && (
                <span className={`text-xs font-medium whitespace-nowrap ${TEXT[label.couleur]}`}>
                  {label.text}
                </span>
              )}
            </div>
          )
        })}
      </div>
      {hasMore && !showAll && (
        <button
          onClick={() => setShowAll(true)}
          className="mt-3 text-xs text-bleu hover:underline cursor-pointer"
        >
          + {celebrites.length - visibles} autres
        </button>
      )}
    </div>
  )
}
