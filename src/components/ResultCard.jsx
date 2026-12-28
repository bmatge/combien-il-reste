import { useState, useSyncExternalStore } from 'react'
import { formatNumber, nomAffiche } from '../utils/prenomUtils'
import { getEasterEgg } from '../utils/easterEggs'
import { survivalRate } from '../utils/rules'
import { ficheTextes } from '../utils/fiche'
import content, { fill } from '../utils/content'
import Bouton from './Bouton'
import Carte, { Cle, Ligne } from './Carte'
import StatusBadge from './StatusBadge'
import CourbeVivants from './CourbeVivants'
import Jumeaux from './Jumeaux'
import Pouvoir from './Pouvoir'
import EasterEgg from './EasterEgg'
import Celebrites from './Celebrites'
import ShareCard from './ShareCard'
import ToutSavoir from './ToutSavoir'
import { useSavoir } from '../utils/useSavoir'
import { IconShare } from './Icons'

const { resultat: R, fiche: F, kpis: K } = content

const couleurSolde = (n) => (n < 0 ? 'text-rouge' : n > 0 ? 'text-vert' : 'text-noir')

function Etymologie({ prenom, etymologie, className }) {
  const E = F.etymologie
  return (
    <Carte titre={fill(E.titre, { prenom })} className={className}>
      {etymologie ? (
        <>
          <p className="text-[15px] leading-relaxed text-noir break-words">{etymologie.texte}</p>
          <a
            href={fill(E.lien, { article: encodeURIComponent(etymologie.article) })}
            className="w-fit text-xs leading-normal text-gris underline underline-offset-2 hover:text-noir"
          >
            {fill(E.source, { article: etymologie.article })}
          </a>
        </>
      ) : <p className="text-sm leading-normal text-gris">{E.aucune}</p>}
    </Carte>
  )
}

function Regions({ textes, className }) {
  return (
    <Carte titre={textes.titre} className={className}>
      <p className="text-[23px] leading-tight font-black tracking-tight text-noir">{textes.niveau}</p>
      <p className="text-sm leading-normal text-noir">{textes.phrase}</p>
      <p className="text-xs leading-normal text-gris">{textes.taux}</p>
    </Carte>
  )
}

const GRAND_ECRAN = window.matchMedia('(min-width: 64rem)') // `lg` de Tailwind
const suivreEcran = (f) => {
  GRAND_ECRAN.addEventListener('change', f)
  return () => GRAND_ECRAN.removeEventListener('change', f)
}

export default function ResultCard({ prenom, data }) {
  const [partage, setPartage] = useState(false)
  // Ici, et non dans les cartes : changer de mise en page les recrée
  const savoirDemande = useSavoir(data.prenom)
  const [tousDisparus, setTousDisparus] = useState(false)
  const [detailPouvoir, setDetailPouvoir] = useState(false)
  const grandEcran = useSyncExternalStore(suivreEcran, () => GRAND_ECRAN.matches)
  const egg = getEasterEgg(prenom, data)
  const t = ficheTextes(data)
  const nom = nomAffiche(data.prenom)
  const taux = survivalRate(data)

  const principal = (
    <section className="relative bg-white border border-bordure rounded-3xl px-5 pt-6 pb-5 flex flex-col gap-5">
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
        {t.statut && <StatusBadge statut={t.statut} blink={egg?.blink} />}
        <p className="text-[17px] text-gris">
          {t.vivants.avant}{' '}
          <strong className="text-[32px] lg:text-[38px] font-black tracking-tight text-noir tabular-nums">{t.vivants.valeur}</strong>{' '}
          {t.vivants.apres}
        </p>
        <p className="-mt-1 text-xs text-gris">{t.vivants.date}</p>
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
  )
  const courbe = (
    <Carte titre={t.courbe.titre}>
      <CourbeVivants data={data} resume={t.courbe.resume} />
      {t.courbe.note && <p className="text-[13px] leading-relaxed text-gris">{t.courbe.note}</p>}
    </Carte>
  )
  const duel = (
    <Bouton to={`/duel/${encodeURIComponent(data.prenom.toLowerCase())}`}>
      {fill(content.duel.lancer_avec, { prenom: nom })}
    </Bouton>
  )
  const annee = (
    <Carte titre={t.annee.titre}>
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
  )
  const reperes = (
    <Carte titre={F.reperes}>
      <dl>{t.reperes.map((r) => <Ligne key={r.label} {...r} />)}</dl>
    </Carte>
  )
  const jumeaux = t.jumeaux && <Jumeaux textes={t.jumeaux} />
  const etymologie = <Etymologie prenom={nom} etymologie={data.etymologie} className="lg:flex-1 lg:min-w-0" />
  const regions = t.regions && <Regions textes={t.regions} className="lg:flex-1 lg:min-w-0" />
  const pouvoir = (data.quotient_pouvoir != null || data.nb_elus_total > 0) && (
    <Carte titre={content.pouvoir.titre}><Pouvoir data={data} explication={t.pouvoir} detail={detailPouvoir} onDetail={setDetailPouvoir} /></Carte>
  )
  const savoir = <ToutSavoir savoir={savoirDemande} prenom={nom} />
  const celebrites = data.celebrites?.length > 0 && (
    <Carte titre={content.celebrites.titre}>
      <Celebrites celebrites={data.celebrites} ageMedian={data.age_median} longevite={t.longevite} showAll={tousDisparus} onShowAll={() => setTousDisparus(true)} />
    </Carte>
  )

  // L'ordre du document suit l'ordre affiché, pour le clavier et les lecteurs d'écran :
  // une seule colonne sur téléphone, deux colonnes indépendantes sur grand écran.
  return (
    <>
      {grandEcran ? (
        <div className="mt-6 grid grid-cols-[5fr_3fr] gap-[18px] items-start">
          <div className="flex flex-col gap-[18px] min-w-0">
            {principal}
            {courbe}
            <div className="flex gap-[18px] items-start">{etymologie}{regions}</div>
            {celebrites}
          </div>
          <div className="flex flex-col gap-[18px] min-w-0">
            {duel}
            {annee}
            {reperes}
            {jumeaux}
            {pouvoir}
            {savoir}
          </div>
        </div>
      ) : (
        <div className="mt-6 flex flex-col gap-3.5">
          {principal}
          {duel}
          {courbe}
          {annee}
          {reperes}
          {jumeaux}
          {etymologie}
          {regions}
          {savoir}
          {pouvoir}
          {celebrites}
        </div>
      )}
      {partage && <ShareCard data={data} onClose={() => setPartage(false)} />}
    </>
  )
}
