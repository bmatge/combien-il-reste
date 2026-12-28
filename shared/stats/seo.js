/**
 * Titre, description et balises d'aperçu propres à chaque page, et plan de site.
 * Insérés dans le HTML par nginx (SSI, voir nginx.conf) : les robots et les
 * messageries ne lisent pas ce qu'ajoute JavaScript.
 */
import { depassement } from './duel.js'
import { dePrenom, normalize, titleCase } from './normalize.js'

const SITE = 'https://combien.matge.com'
const APP_ID = '6850277836'

const escapeHtml = (s) => String(s)
  .replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;')
const nombre = (n) => n.toLocaleString('fr-FR')
const fill = (texte, valeurs) => texte.replace(/\{(\w+)\}/g, (_, k) => valeurs[k])

/** Balises d'une page. `noindex` : page à ne pas proposer aux moteurs de recherche. */
function balises({ titre, description, chemin, app, noindex }) {
  const [t, d] = [escapeHtml(titre), escapeHtml(description)]
  const url = escapeHtml(SITE + chemin)
  return [
    `<title>${t}</title>`,
    `<meta name="description" content="${d}" />`,
    noindex ? '<meta name="robots" content="noindex" />' : `<link rel="canonical" href="${url}" />`,
    `<meta name="apple-itunes-app" content="app-id=${APP_ID}${app ? `, app-argument=${escapeHtml(app)}` : ''}" />`,
    '<meta property="og:type" content="website" />',
    '<meta property="og:locale" content="fr_FR" />',
    `<meta property="og:url" content="${url}" />`,
    `<meta property="og:title" content="${t}" />`,
    `<meta property="og:description" content="${d}" />`,
    `<meta property="og:image" content="${SITE}/apercu.png" />`,
    '<meta property="og:image:width" content="1200" />',
    '<meta property="og:image:height" content="630" />',
    '<meta name="twitter:card" content="summary_large_image" />',
  ].join('\n    ')
}

/**
 * @param chemin  chemin demandé, tel que reçu (« /prenom/G%C3%A9rard?x=1 »)
 * @param store   lecture de stats.db
 * @param textes  bloc `site` de content.fr.json
 * @param verdicts gabarits `duel.verdict` de content.fr.json
 * @param graphies prénoms accentués ({ GERARD: 'Gérard' })
 */
export function entete(chemin, { store, textes, verdicts, graphies }) {
  const nom = (cle) => graphies[cle] ?? titleCase(cle)
  const introuvable = balises({ ...textes.introuvable, chemin: '/', noindex: true })
  let page
  try {
    page = decodeURIComponent(String(chemin || '/').split(/[?#]/)[0])
  } catch {
    page = ''
  }
  const demande = page.match(/^\/prenom\/([^/]+)\/?$/)
  if (demande) {
    const s = store.getStats(demande[1])
    if (!s) return introuvable
    const valeurs = {
      prenom: nom(s.prenom),
      vivants: nombre(s.vivants),
      naissances: nombre(s.total_naissances),
    }
    const code = encodeURIComponent(s.prenom)
    return balises({
      titre: fill(textes.prenom.titre, valeurs),
      description: fill(textes.prenom.description, valeurs),
      chemin: `/prenom/${code}`,
      app: `combien://prenom/${code}`,
    })
  }
  const duel = page.match(/^\/duel\/([^/]+)\/([^/]+)\/?$/)
  if (duel) {
    const [a, b] = [duel[1], duel[2]].map((p) => store.getStats(p))
    if (!a || !b || a.prenom === b.prenom) return introuvable
    const d = depassement(a, b)
    const [devant, derriere] = d.prenom === b.prenom ? [b, a] : [a, b]
    const verdict = fill(verdicts[d.type], {
      de_devant: dePrenom(nom(devant.prenom)), de_derriere: dePrenom(nom(derriere.prenom)), annee: d.annee,
    })
    const valeurs = { a: nom(a.prenom), b: nom(b.prenom), verdict }
    // Kevin contre Gérard et Gérard contre Kevin : une seule page pour les moteurs
    const canonique = `/duel/${[a, b].map((s) => encodeURIComponent(s.prenom.toLowerCase())).sort().join('/')}`
    return balises({
      titre: fill(textes.duel_resultat.titre, valeurs),
      description: fill(textes.duel_resultat.description, valeurs),
      chemin: canonique,
      app: `combien:/${canonique}`,
    })
  }
  const choix = page.match(/^\/duel(?:\/([^/]+))?\/?$/)
  if (choix) return choix[1] && !store.getStats(normalize(choix[1])) ? introuvable : balises({ ...textes.duel, chemin: '/duel' })
  if (/^\/quiz\/?$/.test(page)) return balises({ ...textes.quiz, chemin: '/quiz' })
  if (page === '/' || page === '/index.html') return balises({ ...textes.accueil, chemin: '/' })
  return introuvable
}

/** Plan de site : les pages fixes, puis les prénoms les plus donnés. */
export function planDeSite(prenoms, duels = []) {
  const adresse = (d) => `/duel/${d.map((p) => encodeURIComponent(p.toLowerCase())).sort().join('/')}`
  const urls = ['/', '/duel', '/quiz', ...duels.map(adresse), ...prenoms.map((p) => `/prenom/${encodeURIComponent(p)}`)]
  return '<?xml version="1.0" encoding="UTF-8"?>\n'
    + '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n'
    + urls.map((u) => `  <url><loc>${escapeHtml(SITE + u)}</loc></url>\n`).join('')
    + '</urlset>\n'
}
