/** Dessin des images à partager (canvas), pour la fiche et le duel. */
import { COLORS } from '../tokens.generated.js'
import { arrondi, points, sommet, vivantsEn } from './trajectoire.js'
import { formatNumber, nomAffiche } from './prenomUtils.js'
import { ficheTextes } from './fiche.js'
import content, { fill } from './content.js'

const police = (graisse, taille) => `${graisse} ${taille}px Inter, system-ui, sans-serif`
const PIED = content.partage.pied

/** Écrit un texte, réduit au besoin pour tenir dans `max` ; renvoie sa largeur. */
export function ecrire(ctx, texte, x, y, { graisse = 500, taille, couleur = COLORS.noir, align = 'left', max }) {
  ctx.fillStyle = couleur
  ctx.textAlign = align
  let t = taille
  do {
    ctx.font = police(graisse, t)
    t -= 4
  } while (max && t > 12 && ctx.measureText(texte).width > max)
  ctx.fillText(texte, x, y)
  return ctx.measureText(texte).width
}

export function ligneBrisee(ctx, pts, { couleur, epaisseur, pointilles = [] }) {
  ctx.beginPath()
  pts.forEach(([x, y], i) => (i ? ctx.lineTo(x, y) : ctx.moveTo(x, y)))
  ctx.strokeStyle = couleur
  ctx.lineWidth = epaisseur
  ctx.lineJoin = 'round'
  ctx.lineCap = 'round'
  ctx.setLineDash(pointilles)
  ctx.stroke()
  ctx.setLineDash([])
}

export function rond(ctx, x, y, r, fond, trait) {
  ctx.beginPath()
  ctx.arc(x, y, r, 0, Math.PI * 2)
  ctx.fillStyle = fond
  ctx.fill()
  if (trait) {
    ctx.strokeStyle = trait
    ctx.lineWidth = r / 2
    ctx.stroke()
  }
}

/** Logo (tête de mort) et adresse du site. */
export function pied(ctx, x, y, couleur) {
  const s = 44 / 24
  ctx.save()
  ctx.translate(x, y - 34)
  ctx.scale(s, s)
  ctx.strokeStyle = couleur
  ctx.lineWidth = 2
  ctx.lineCap = 'round'
  ctx.lineJoin = 'round'
  for (const d of [
    'm12.5 17-.5-1-.5 1h1z',
    'M15 22a1 1 0 0 0 1-1v-1a2 2 0 0 0 1.56-3.25 8 8 0 1 0-11.12 0A2 2 0 0 0 8 20v1a1 1 0 0 0 1 1z',
    'M14 12a1 1 0 1 0 2 0a1 1 0 1 0-2 0', 'M8 12a1 1 0 1 0 2 0a1 1 0 1 0-2 0',
  ]) ctx.stroke(new Path2D(d))
  ctx.restore()
  ecrire(ctx, PIED, x + 60, y, { graisse: 700, taille: 30, couleur })
}

function courbe(ctx, data, { x0, y0, w, h }) {
  const { passe, futur } = points(data.trajectoire, 'sans_naissances')
  const fin = futur.at(-1).annee
  const maxi = Math.max(1, ...passe.map((p) => p.vivants))
  const base = y0 + h
  const X = (a) => x0 + ((a - passe[0].annee) / (fin - passe[0].annee)) * w
  const Y = (v) => base - (v / maxi) * (h - 50)
  const pts = (serie) => serie.map((p) => [X(p.annee), Y(p.vivants)])
  const auj = passe.at(-1)

  ctx.beginPath()
  ctx.moveTo(x0, base)
  for (const [x, y] of pts(passe)) ctx.lineTo(x, y)
  ctx.lineTo(X(auj.annee), base)
  ctx.fillStyle = COLORS.vivantsFond
  ctx.globalAlpha = 0.65
  ctx.fill()
  ctx.globalAlpha = 1
  ligneBrisee(ctx, [[x0, base], [x0 + w, base]], { couleur: COLORS.bordure, epaisseur: 2 })
  ligneBrisee(ctx, pts(passe), { couleur: COLORS.vert, epaisseur: 6 })
  ligneBrisee(ctx, pts(futur), { couleur: COLORS.vert, epaisseur: 6, pointilles: [4, 14] })

  const haut = sommet(passe)
  if (haut) {
    ecrire(ctx, formatNumber(arrondi(haut.vivants)), Math.max(x0 + 60, X(haut.annee)), Y(haut.vivants) - 18,
      { graisse: 600, taille: 28, couleur: COLORS.gris, align: 'center' })
  }
  rond(ctx, X(auj.annee), Y(auj.vivants), 11, COLORS.noir)
  ecrire(ctx, content.graphique.aujourdhui, X(auj.annee) + 20, Y(auj.vivants) - 8, { graisse: 800, taille: 30 })
  if (data.annee_moitie && data.annee_moitie < fin) {
    const [x, y] = [X(data.annee_moitie), Y(vivantsEn(futur, data.annee_moitie))]
    const droite = x > x0 + w - (w > 600 ? 200 : 90)
    rond(ctx, x, y, 10, COLORS.creme, COLORS.vert)
    ecrire(ctx, w > 600 ? fill(content.graphique.moitie, { annee: data.annee_moitie }) : String(data.annee_moitie), x + (droite ? -22 : 22), y + (droite ? 34 : 8),
      { graisse: 600, taille: 28, couleur: COLORS.gris, align: droite ? 'right' : 'left' })
  }
  for (const a of [1900, 1950, 2000, 2050]) {
    ecrire(ctx, String(a), X(a), base + 38, { taille: 26, couleur: COLORS.gris, align: a === 1900 ? 'left' : 'center' })
  }
}

/** Image d'une fiche : carrée (1080 × 1080) ou paysage (1200 × 630). */
export function dessinerFiche(canvas, data, format) {
  const carre = format === 'square'
  const [W, H, M] = carre ? [1080, 1080, 80] : [1200, 630, 60]
  canvas.width = W
  canvas.height = H
  const ctx = canvas.getContext('2d')
  ctx.fillStyle = COLORS.creme
  ctx.fillRect(0, 0, W, H)

  const t = ficheTextes(data)
  const { encore, en_france: enFrance } = content.resultat
  const L = carre ? W - 2 * M : 480
  const tailles = carre
    ? { nom: 150, y: 190, phrase: 44, nombre: 110, yNombre: 320, cles: 420, cle: 32, valeur: 76 }
    : { nom: 100, y: 140, phrase: 28, nombre: 76, yNombre: 235, cles: 320, cle: 26, valeur: 52 }

  ecrire(ctx, nomAffiche(data.prenom), M - 4, tailles.y, { graisse: 900, taille: tailles.nom, max: L })
  let x = M + ecrire(ctx, `${encore} `, M, tailles.yNombre, { taille: tailles.phrase, couleur: COLORS.gris })
  x += ecrire(ctx, formatNumber(data.vivants), x, tailles.yNombre, { graisse: 900, taille: tailles.nombre })
  ecrire(ctx, ` ${enFrance}`, x, tailles.yNombre, { taille: tailles.phrase, couleur: COLORS.gris })

  const { solde } = data.annee
  const cles = [
    { ...t.solde, couleur: solde < 0 ? COLORS.rouge : solde > 0 ? COLORS.vert : COLORS.noir },
    { ...t.dernier, couleur: COLORS.noir },
  ]
  const pas = carre ? 400 : 250
  cles.forEach((c, i) => {
    ecrire(ctx, c.label, M + i * pas, tailles.cles, { taille: tailles.cle, couleur: COLORS.gris, max: pas - 20 })
    ecrire(ctx, c.valeur, M + i * pas, tailles.cles + tailles.valeur, {
      graisse: 900, taille: tailles.valeur, couleur: c.couleur, max: pas - 20,
    })
  })

  courbe(ctx, data, carre ? { x0: M, y0: 570, w: W - 2 * M, h: 270 } : { x0: 600, y0: 110, w: 540, h: 340 })
  pied(ctx, M, H - M, COLORS.noir)
}

