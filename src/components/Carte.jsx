/** Carte blanche de la fiche et du duel. */
export default function Carte({ titre, children, className = '' }) {
  return (
    <section className={`bg-white border border-bordure rounded-3xl p-5 flex flex-col gap-3.5 ${className}`}>
      {titre && <h3 className="text-[17px] leading-snug font-extrabold text-noir">{titre}</h3>}
      {children}
    </section>
  )
}

/** Chiffre clé : étiquette, valeur, précision. Une longue valeur est écrite plus petit, sur la même hauteur. */
export function Cle({ label, valeur, detail, couleur = 'text-noir' }) {
  return (
    <div className="flex-1 min-w-0 flex flex-col gap-0.5">
      <span className="text-[13px] leading-tight text-gris">{label}</span>
      <span className={`${String(valeur).length > 14 ? 'text-base leading-[29px]' : 'text-[23px] leading-tight'} font-black tracking-tight tabular-nums ${couleur}`}>{valeur}</span>
      {detail && <span className="text-xs leading-snug text-gris">{detail}</span>}
    </div>
  )
}

/** Ligne « étiquette … valeur ». */
export function Ligne({ label, valeur, detail }) {
  return (
    <div className="flex justify-between items-baseline gap-3 py-2.5 border-t border-bordure">
      <dt className="text-sm text-gris">{label}</dt>
      <dd className="text-[15px] font-extrabold text-right text-noir tabular-nums">
        {valeur}
        {detail && <span className="block text-xs font-medium text-gris">{detail}</span>}
      </dd>
    </div>
  )
}
