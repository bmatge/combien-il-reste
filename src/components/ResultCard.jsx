import { useState } from 'react'
import { formatNumber, nomAffiche } from '../utils/prenomUtils'
import { getEasterEgg } from '../utils/easterEggs'
import { survivalRate } from '../utils/rules'
import { ficheTextes } from '../utils/fiche'
import content, { fill } from '../utils/content'
import Bouton from './Bouton'
import Carte, { Cle, Ligne } from './Carte'
import StatusBadge from './StatusBadge'
import CourbeVivants from './CourbeVivants'
import Pouvoir from './Pouvoir'
import EasterEgg from './EasterEgg'
import Celebrites from './Celebrites'
import ShareCard from './ShareCard'
import { IconShare } from './Icons'

const { resultat: R, fiche: F, kpis: K, graphique: G } = content

const couleurSolde = (n) => (n < 0 ? 'text-rouge' : n > 0 ? 'text-vert' : 'text-noir')

export default function ResultCard({ prenom, data }) {
  const [partage, setPartage] = useState(false)
  const egg = getEasterEgg(prenom, data)
  const t = ficheTextes(data)
  const nom = nomAffiche(data.prenom)
  const taux = survivalRate(data)

  // Deux colonnes sur grand écran ; sur téléphone, `contents` et `order` remettent
  // les cartes dans l'ordre de lecture : l'essentiel d'abord.
  return (
    <div className="mt-6 flex flex-col gap-3.5 lg:gap-[18px] lg:grid lg:grid-cols-[5fr_3fr] lg:items-start">
      <div className="contents lg:flex lg:flex-col lg:gap-[18px] lg:min-w-0">
        <section className="order-1 relative bg-white border border-bordure rounded-3xl px-5 pt-6 pb-5 flex flex-col gap-5">
          <button
            onClick={() => setPartage(true)}
            className="absolute top-3 right-3 w-11 h-11 flex items-center justify-center rounded-full text-gris hover:text-noir hover:bg-gris-clair transition-colors cursor-pointer"
            aria-label={R.partager}
            title={R.partager}
          >
            <IconShare className="w-5 h-5" />
          </button>
          <div className="flex flex-col items-center gap-2 text-center">
            <h2 className="text-[46px] lg:text-6xl leading-none font-black text-noir tracking-tighter px-10 break-words max-w-full">{nom}</h2>
            <StatusBadge statut={data.statut} blink={egg?.blink} />
            <p className="text-[17px] text-gris">
              {R.encore}{' '}
              <strong className="text-[32px] lg:text-[38px] font-black tracking-tight text-noir tabular-nums">{formatNumber(data.vivants)}</strong>{' '}
              {t.en_france}
            </p>
          </div>
          <div className="flex gap-3.5 border-t border-bordure pt-4">
            <Cle {...t.solde} couleur={couleurSolde(data.annee.solde)} />
            <Cle {...t.dernier} />
            {taux != null && (
              <div className="hidden lg:flex flex-1">
                <Cle label={K.survie.label} valeur={`${taux}\u00a0%`} detail={fill(K.survie.detail, { n: formatNumber(data.total_naissances) })} />
              </div>
            )}
          </div>
          {egg && <EasterEgg egg={egg} />}
        </section>

        <Carte titre={data.en_hausse ? G.titre_en_hausse : G.titre} className="order-3">
          <CourbeVivants data={data} />
          {data.annee_extinction && (
            <p className="text-[13px] leading-relaxed text-gris">
              {fill(G.note, { moitie: data.annee_moitie, dernier: data.annee_extinction })}
            </p>
          )}
        </Carte>

        {data.celebrites?.length > 0 && (
          <Carte titre={content.celebrites.titre} className="order-9">
            <Celebrites celebrites={data.celebrites} ageMedian={data.age_median} />
          </Carte>
        )}
      </div>

      <div className="contents lg:flex lg:flex-col lg:gap-[18px] lg:min-w-0">
        <Bouton to={`/duel/${encodeURIComponent(data.prenom.toLowerCase())}`} className="order-2">
          {fill(content.duel.lancer_avec, { prenom: nom })}
        </Bouton>

        <Carte titre={t.annee.titre} className="order-4">
          <div className="flex gap-3.5">
            <Cle label={F.annee.rang_deces} {...t.annee.rang_deces} />
            <Cle label={F.annee.rang_naissances} {...t.annee.rang_naissances} />
          </div>
          {t.annee.phrases.length > 0 && (
            <div className="flex flex-col gap-1 text-sm leading-normal text-gris">
              {t.annee.phrases.map((p) => <p key={p}>{p}</p>)}
            </div>
          )}
        </Carte>

        <Carte titre={F.reperes} className="order-5">
          <dl>{t.reperes.map((r) => <Ligne key={r.label} {...r} />)}</dl>
        </Carte>

        {(data.quotient_pouvoir != null || data.nb_elus_total > 0) && (
          <Carte titre={content.pouvoir.titre} className="order-8"><Pouvoir data={data} /></Carte>
        )}
      </div>

      {partage && <ShareCard data={data} onClose={() => setPartage(false)} />}
    </div>
  )
}
