import { useState, useEffect, useCallback } from 'react'
import { useLocation } from 'react-router-dom'
import NavTabs from './NavTabs'
import { IconSkull } from './Icons'
import { nomAffiche } from '../utils/prenomUtils'
import content from '../utils/content'

const SAMPLE_PRENOMS = content.sample_prenoms

function RotatingPrenom() {
  const [index, setIndex] = useState(() => Math.floor(Math.random() * SAMPLE_PRENOMS.length))
  const [visible, setVisible] = useState(true)

  const cycle = useCallback(() => {
    setVisible(false)
    setTimeout(() => {
      setIndex((i) => (i + 1) % SAMPLE_PRENOMS.length)
      setVisible(true)
    }, 300)
  }, [])

  useEffect(() => {
    const id = setInterval(cycle, 2500)
    return () => clearInterval(id)
  }, [cycle])

  return (
    <span
      className={`inline-block font-semibold text-noir transition-all duration-300 ${
        visible ? 'opacity-100 translate-y-0' : 'opacity-0 -translate-y-1'
      }`}
    >
      {nomAffiche(SAMPLE_PRENOMS[index])}
    </span>
  )
}

export default function Header() {
  const accueil = useLocation().pathname === '/'
  return (
    <header className="pt-5 pb-4 px-4 flex flex-col items-center gap-3">
      <div className="flex items-center gap-4 flex-wrap justify-center">
        <h1 className="text-3xl md:text-4xl font-black text-noir tracking-tight flex items-center gap-2">
          <IconSkull className="w-7 h-7 md:w-8 md:h-8" />
          {content.app.titre}
        </h1>
        <NavTabs />
      </div>
      {accueil && (
        <p className="text-gris text-sm italic">
          {content.app.accroche_avant} <RotatingPrenom /> {content.app.accroche_apres}
        </p>
      )}
    </header>
  )
}
