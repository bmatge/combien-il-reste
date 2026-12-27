import { Link } from 'react-router-dom'

/** Bouton arrondi, plein ou en contour ; un lien si `to` est donné. */
export default function Bouton({ to, plein = true, className = '', ...props }) {
  const style = `flex items-center justify-center min-h-12 px-5 rounded-full text-base font-bold text-center cursor-pointer transition-colors disabled:opacity-50 ${
    plein ? 'bg-noir text-white hover:bg-noir/85' : 'bg-white text-noir border-[1.5px] border-noir hover:bg-gris-clair'
  } ${className}`
  return to ? <Link to={to} className={style} {...props} /> : <button type="button" className={style} {...props} />
}
