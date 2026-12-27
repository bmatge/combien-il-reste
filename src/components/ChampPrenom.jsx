import { useEffect, useId, useRef, useState } from 'react'
import { nomAffiche } from '../utils/prenomUtils'
import { chercherPrenoms } from '../utils/api'

/** Champ de saisie d'un prénom, avec suggestions, aux couleurs d'un camp du duel. */
export default function ChampPrenom({ label, valeur, onChange, onValider, bord, texte }) {
  const id = useId()
  const [suggestions, setSuggestions] = useState([])
  const [ouvert, setOuvert] = useState(false)
  const [actif, setActif] = useState(-1)
  const requete = useRef(null)
  const visible = ouvert && suggestions.length > 0

  useEffect(() => () => requete.current?.abort(), [])

  async function saisir(v) {
    onChange(v)
    setActif(-1)
    requete.current?.abort()
    const c = (requete.current = new AbortController())
    await new Promise((r) => setTimeout(r, 150))
    if (c.signal.aborted) return
    const trouves = await chercherPrenoms(v, c.signal)
    if (!c.signal.aborted) {
      setSuggestions(trouves.slice(0, 6))
      setOuvert(true)
    }
  }

  function choisir(cle) {
    requete.current?.abort()
    onChange(nomAffiche(cle))
    setOuvert(false)
  }

  function clavier(e) {
    if (e.key === 'Escape') setOuvert(false)
    else if (e.key === 'Enter') {
      e.preventDefault()
      if (visible && actif >= 0) choisir(suggestions[actif])
      else {
        setOuvert(false)
        onValider()
      }
    } else if (visible && (e.key === 'ArrowDown' || e.key === 'ArrowUp')) {
      e.preventDefault()
      const pas = e.key === 'ArrowDown' ? 1 : -1
      setActif((i) => Math.max(0, Math.min(suggestions.length - 1, i + pas)))
    }
  }

  return (
    <div className="relative">
      <label className={`block bg-white rounded-2xl border-2 ${bord} px-4 py-3 focus-within:ring-2 focus-within:ring-noir`}>
        <span className="block text-[13px] font-semibold text-gris">{label}</span>
        <input
          value={valeur} onChange={(e) => saisir(e.target.value)} onKeyDown={clavier}
          onBlur={() => setOuvert(false)}
          role="combobox" aria-expanded={visible} aria-controls={id} aria-autocomplete="list"
          aria-activedescendant={visible && actif >= 0 ? `${id}-${actif}` : undefined}
          autoComplete="off" autoCapitalize="words" spellCheck="false"
          className={`w-full bg-transparent outline-none text-3xl font-black tracking-tight ${texte}`}
        />
      </label>
      {visible && (
        <ul id={id} role="listbox" className="absolute z-40 w-full mt-1 bg-white border border-bordure rounded-xl shadow-lg overflow-hidden">
          {suggestions.map((s, i) => (
            <li
              key={s} id={`${id}-${i}`} role="option" aria-selected={i === actif}
              onMouseDown={(e) => { e.preventDefault(); choisir(s) }}
              className={`px-4 py-3 text-lg cursor-pointer ${i === actif ? 'bg-bleu-clair' : 'hover:bg-gris-clair'}`}
            >
              {nomAffiche(s)}
            </li>
          ))}
        </ul>
      )}
    </div>
  )
}
