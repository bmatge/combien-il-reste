/**
 * Titre, description et balises d'aperçu propres à chaque page, et plan de site.
 * Insérés dans le HTML par nginx (SSI, voir nginx.conf) : les robots et les
 * messageries ne lisent pas ce qu'ajoute JavaScript.
 */
import { titleCase } from './normalize.js'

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
 * @param graphies prénoms accentués ({ GERARD: 'Gérard' })
 */
export function entete(chemin, { store, textes, graphies }) {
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
      prenom: graphies[s.prenom] ?? titleCase(s.prenom),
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
  if (/^\/quiz\/?$/.test(page)) return balises({ ...textes.quiz, chemin: '/quiz' })
  if (page === '/' || page === '/index.html') return balises({ ...textes.accueil, chemin: '/' })
  return introuvable
}

/** Plan de site : les pages fixes, puis les prénoms les plus donnés. */
export function planDeSite(prenoms) {
  const urls = ['/', '/quiz', ...prenoms.map((p) => `/prenom/${encodeURIComponent(p)}`)]
  return '<?xml version="1.0" encoding="UTF-8"?>\n'
    + '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n'
    + urls.map((u) => `  <url><loc>${escapeHtml(SITE + u)}</loc></url>\n`).join('')
    + '</urlset>\n'
}
