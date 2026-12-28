/**
 * Usage du site, en totaux par jour (api/compteur.js).
 *
 *   npm run usage -- 30          30 derniers jours, en local
 *   docker compose exec api node scripts/usage.js 30     sur le serveur
 */
import { EVENEMENTS, ouvrirCompteur } from '../api/compteur.js'

const lignes = ouvrirCompteur().lire(Number(process.argv[2]) || 14)
const jours = [...new Set(lignes.map((l) => l.jour))]
const total = (filtre) => Object.fromEntries(EVENEMENTS.map((e) => [
  e, lignes.filter((l) => l.evenement === e && filtre(l)).reduce((s, l) => s + l.total, 0),
]))

if (jours.length === 0) console.log('Aucun événement compté.')
else console.table({ ...Object.fromEntries(jours.map((j) => [j, total((l) => l.jour === j)])), Total: total(() => true) })
