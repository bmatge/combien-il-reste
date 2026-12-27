import { Link, useLocation } from 'react-router-dom'
import { IconSearch, IconSwords, IconTarget } from './Icons'
import content from '../utils/content'

const tabs = [
  { to: '/', label: content.app.onglets.consulter, Icon: IconSearch },
  { to: '/duel', label: content.app.onglets.duel, Icon: IconSwords },
  { to: '/quiz', label: content.app.onglets.quiz, Icon: IconTarget },
]

export default function NavTabs() {
  const { pathname } = useLocation()

  const isActive = (to) =>
    to === '/' ? pathname === '/' || pathname.startsWith('/prenom') : pathname.startsWith(to)

  return (
    <nav className="flex justify-center gap-1 bg-white/80 backdrop-blur-sm rounded-full p-1 border border-gris-clair shadow-sm w-fit mx-auto">
      {tabs.map((tab) => {
        const active = isActive(tab.to)
        return (
          <Link
            key={tab.to}
            to={tab.to}
            className={`flex items-center gap-1.5 px-4 sm:px-5 min-h-11 rounded-full text-sm font-semibold transition-all ${
              active
                ? 'bg-noir text-white shadow-md'
                : 'text-gris hover:text-noir'
            }`}
          >
            <tab.Icon className="w-4 h-4" />
            {tab.label}
          </Link>
        )
      })}
    </nav>
  )
}
