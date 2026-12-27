import { compter } from '../utils/api'
import content from '../utils/content'
import { IconSkull } from './Icons'

const A = content.site.app_store

export default function AppStoreLink() {
  return (
    <a
      href={A.url}
      onClick={() => compter('app_store')}
      className="mt-8 mx-auto w-fit flex items-center gap-3 rounded-2xl border border-bordure bg-white px-4 py-3 shadow-sm hover:border-noir transition-colors"
    >
      <span className="flex items-center justify-center w-10 h-10 shrink-0 rounded-xl bg-noir text-creme">
        <IconSkull className="w-6 h-6" />
      </span>
      <span>
        <span className="block text-sm font-bold text-noir">{A.titre}</span>
        <span className="block text-xs text-gris">{A.detail}</span>
      </span>
    </a>
  )
}
