/**
 * Production API server (no external dependencies).
 * Uses Node.js built-in http module with Express-compatible shims
 * so the Vercel handler works unchanged.
 */
import { createServer } from 'node:http'
import { URL } from 'node:url'
import handler, { serveHasard, servePalmares } from '../api/prenom.js'
import serveSavoir from '../api/savoir.js'
import { serveCompteur } from '../api/compteur.js'
import { serveEntete, servePlan } from '../api/page.js'

const PORT = process.env.PORT || 3001

/**
 * Add Express-like .status(), .json(), .setHeader() to native res.
 */
function shimResponse(res) {
  const _setHeader = res.setHeader.bind(res)

  res.status = (code) => {
    res.statusCode = code
    return res
  }

  res.json = (data) => {
    const body = JSON.stringify(data)
    if (!res.headersSent) {
      _setHeader('Content-Type', 'application/json')
    }
    res.end(body)
    return res
  }

  return res
}

const ROUTES = {
  '/api/prenom': handler,
  '/api/palmares': servePalmares,
  '/api/hasard': serveHasard,
  '/api/savoir': serveSavoir,
}

const server = createServer((req, res) => {
  const base = `http://localhost:${PORT}`
  if (!URL.canParse(req.url, base)) return res.writeHead(400).end()
  const url = new URL(req.url, base)

  const route = ROUTES[url.pathname]
  if (route) {
    req.query = Object.fromEntries(url.searchParams)
    shimResponse(res)
    try {
      route(req, res)
    } catch (err) {
      console.error('Handler error:', err)
      if (!res.headersSent) {
        res.status(500).json({ error: 'Internal error', message: err.message })
      }
    }
  } else if (url.pathname === '/api/entete' || url.pathname === '/api/plan') {
    try {
      // Le chemin arrive tel quel, sans ré-encodage : on prend tout ce qui suit « chemin= »
      if (url.pathname === '/api/plan') servePlan(res)
      else serveEntete(req.url.split('chemin=')[1], res)
    } catch (err) {
      console.error('Page error:', err)
      if (!res.headersSent) res.writeHead(500)
      res.end() // réponse vide : nginx garde les balises par défaut
    }
  } else if (url.pathname === '/api/compteur') {
    serveCompteur(req, res)
  } else if (url.pathname === '/health') {
    res.writeHead(200)
    res.end('ok')
  } else {
    res.writeHead(404)
    res.end('Not found')
  }
})

server.listen(PORT, () => {
  console.log(`API server running on port ${PORT}`)
})
