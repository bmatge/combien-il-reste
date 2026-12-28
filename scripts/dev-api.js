/**
 * Local dev server for the API.
 * Run: node scripts/dev-api.js
 * Then Vite proxies /api/* to this server.
 */
import express from 'express'
import handler, { serveHasard, servePalmares } from '../api/prenom.js'
import serveSavoir from '../api/savoir.js'

const app = express()
const PORT = process.env.PORT || 3001

app.get('/api/prenom', (req, res) => {
  handler(req, res)
})

app.get('/api/palmares', servePalmares)
app.get('/api/hasard', serveHasard)
app.get('/api/savoir', serveSavoir)

app.listen(PORT, () => {
  console.log(`API dev server running on http://localhost:${PORT}`)
})
