/** Appels à l'API du site. */

/** Statistiques d'un prénom ; null s'il est inconnu. Lève une erreur si le serveur ne répond pas. */
export async function chargerPrenom(cle, signal) {
  const r = await fetch(`/api/prenom?q=${encodeURIComponent(cle)}`, { signal })
  if (r.status === 404) return null
  if (!r.ok) throw new Error(`API ${r.status}`)
  return r.json()
}

/** Rues, communes, personnalités, entrepreneurs et personnages d'un prénom. Lève une erreur si rien ne répond. */
export async function chargerSavoir(cle, signal) {
  const r = await fetch(`/api/savoir?q=${encodeURIComponent(cle)}`, { signal })
  if (!r.ok) throw new Error(`API ${r.status}`)
  return r.json()
}

/** Prénoms qui commencent par la saisie ; liste vide en cas d'échec. */
export async function chercherPrenoms(saisie, signal) {
  if (!saisie.trim()) return []
  try {
    const r = await fetch(`/api/prenom?search=${encodeURIComponent(saisie)}`, { signal })
    return r.ok ? await r.json() : []
  } catch {
    return []
  }
}

/** Deux prénoms différents, parmi les plus donnés. */
export async function deuxAuHasard() {
  const r = await fetch('/api/hasard', { cache: 'no-store' })
  if (!r.ok) throw new Error(`API ${r.status}`)
  return r.json()
}

/**
 * Compte un événement (liste dans api/compteur.js) : un total par jour, sans cookie ni
 * identifiant. L'échec est sans conséquence.
 */
export function compter(evenement) {
  if (import.meta.env?.PROD) navigator.sendBeacon?.('/api/compteur', evenement)
}
