/**
 * Calcul des statistiques d'un prénom à partir de `data/prenoms.db`.
 *
 * C'est la SEULE implémentation des calculs : elle tourne au build
 * (`scripts/build_app_db.js`) et son résultat est stocké dans `data/stats.db`,
 * que lisent l'API web et l'app iOS. Module pur : la connexion est injectée.
 */

const DEFAULT_CURRENT_YEAR = 2026

/** Modèle de survie de Gompertz. */
export function gompertzSurvival(age, sexe) {
  if (age < 0) return 1
  if (age > 120) return 0
  const modal = sexe === '2' ? 85 : 82
  const B = 0.095
  return Math.max(0, Math.min(1, Math.exp(-Math.exp(B * (age - modal)) + Math.exp(-B * modal))))
}

/**
 * @param db connexion better-sqlite3 (lecture seule) sur prenoms.db
 * @returns {{ computeStats(prenom: string): object|null, listPrenoms(): string[], currentYear: number }}
 */
export function createCalculator(db) {
  // Données identiques pour tous les prénoms : lues une seule fois.
  const meta = {}
  for (const r of db.prepare('SELECT key, value FROM meta').all()) {
    meta[r.key] = r.value
  }
  const CURRENT_YEAR = parseInt(meta.current_year, 10) || DEFAULT_CURRENT_YEAR
  const totalElus = parseInt(meta.total_elus || '0')
  const popFrance = parseInt(meta.population_france || '68000000')

  const survieMap = {}
  for (const r of db.prepare('SELECT annee_naissance, sexe, taux_survie FROM survie').all()) {
    survieMap[`${r.annee_naissance}_${r.sexe}`] = r.taux_survie
  }

  const niveauTotals = {}
  for (const r of db.prepare('SELECT niveau, SUM(nombre) as total FROM elus GROUP BY niveau').all()) {
    niveauTotals[r.niveau] = r.total
  }

  const stmt = {
    naissances: db.prepare('SELECT sexe, annee, nombre FROM naissances WHERE prenom = ?'),
    decesRecent: db.prepare(
      'SELECT SUM(nombre) as total FROM deces_par_an WHERE prenom = ? AND annee_deces >= 2020'
    ),
    nbAnneesRecentes: db.prepare(
      'SELECT COUNT(DISTINCT annee_deces) as n FROM deces_par_an WHERE prenom = ? AND annee_deces >= 2020'
    ),
    ageMoyen: db.prepare(
      'SELECT SUM(somme_ages) as sa, SUM(nombre) as n FROM deces_par_an WHERE prenom = ?'
    ),
    ageDistrib: db.prepare(`
      SELECT
        CASE
          WHEN age_deces < 10 THEN '0-9'
          WHEN age_deces < 20 THEN '10-19'
          WHEN age_deces < 30 THEN '20-29'
          WHEN age_deces < 40 THEN '30-39'
          WHEN age_deces < 50 THEN '40-49'
          WHEN age_deces < 60 THEN '50-59'
          WHEN age_deces < 70 THEN '60-69'
          WHEN age_deces < 80 THEN '70-79'
          WHEN age_deces < 90 THEN '80-89'
          WHEN age_deces < 100 THEN '90-99'
          ELSE '100+'
        END as tranche,
        SUM(nombre) as total
      FROM deces_par_age
      WHERE prenom = ?
      GROUP BY tranche
      ORDER BY MIN(age_deces)
    `),
    elus: db.prepare('SELECT niveau, nombre FROM elus WHERE prenom = ?'),
    celebrites: db.prepare(`
      SELECT nom_complet, categorie, annee_naissance, annee_deces, age_deces, image
      FROM celebrites
      WHERE prenom = ?
      ORDER BY annee_deces DESC
      LIMIT 12
    `),
    prenoms: db.prepare('SELECT DISTINCT prenom FROM naissances ORDER BY prenom'),
  }

  function getCelebrites(prenom) {
    return stmt.celebrites.all(prenom)
  }

  function computeStats(prenom) {
    // 1. Naissances
    const naissances = stmt.naissances.all(prenom)
    if (naissances.length === 0) return null

    // 2-3. Vivants
    let vivants = 0
    let vivants_h = 0
    let vivants_f = 0
    let totalNaissances = 0
    let naissH = 0
    let naissF = 0
    const yearSums = {}

    for (const row of naissances) {
      totalNaissances += row.nombre
      if (row.sexe === '1') naissH += row.nombre
      else naissF += row.nombre
      yearSums[row.annee] = (yearSums[row.annee] || 0) + row.nombre

      const taux = survieMap[`${row.annee}_${row.sexe}`]
      const v = taux != null
        ? row.nombre * taux
        : row.nombre * gompertzSurvival(CURRENT_YEAR - row.annee, row.sexe)
      vivants += v
      if (row.sexe === '1') vivants_h += v
      else vivants_f += v
    }
    vivants = Math.round(vivants)
    vivants_h = Math.round(vivants_h)
    vivants_f = Math.round(vivants_f)

    // Pic
    let picAnnee = 0
    let picNaissances = 0
    for (const [y, n] of Object.entries(yearSums)) {
      if (n > picNaissances) {
        picNaissances = n
        picAnnee = parseInt(y)
      }
    }

    // Sexe majoritaire
    const sexeMaj = naissH >= naissF ? 'M' : 'F'
    const mixte = totalNaissances > 0 && Math.min(naissH, naissF) / totalNaissances > 0.1

    // 4. Décès
    const decesRecent = stmt.decesRecent.get(prenom)
    const nbAnneesRecentes = stmt.nbAnneesRecentes.get(prenom)
    const decesParAn = nbAnneesRecentes?.n > 0
      ? Math.round((decesRecent?.total || 0) / nbAnneesRecentes.n)
      : 0

    const anneeExtinction = decesParAn > 0 ? CURRENT_YEAR + Math.round(vivants / decesParAn) : null

    // Âge moyen au décès (toutes années)
    const ageMoyen = stmt.ageMoyen.get(prenom)
    const ageMoyenDeces = ageMoyen?.n > 0 ? Math.round(ageMoyen.sa / ageMoyen.n) : null

    // Distribution d'âge au décès (tranches de 10 ans)
    const ageDistrib = stmt.ageDistrib.all(prenom)

    // 5. Élus / Quotient de Pouvoir
    const elusRows = stmt.elus.all(prenom)
    const nbElusTotal = elusRows.reduce((s, r) => s + r.nombre, 0)

    let qp = null
    if (vivants > 0 && nbElusTotal > 0 && totalElus > 0) {
      qp = Math.round(((nbElusTotal / totalElus) / (vivants / popFrance)) * 100) / 100
    }

    const qpParNiveau = {}
    for (const r of elusRows) {
      const nt = niveauTotals[r.niveau] || 1
      if (vivants > 0) {
        qpParNiveau[r.niveau] = Math.round(((r.nombre / nt) / (vivants / popFrance)) * 100) / 100
      }
    }

    // 6. Courbe : naissances par décennie + population vivante à cette époque
    const courbe = []
    for (let d = 1900; d < 2030; d += 10) {
      const refYear = d + 5
      let naissDecennie = 0
      let naissDecennieH = 0
      let naissDecennieF = 0
      let popVivante = 0

      for (const row of naissances) {
        if (row.annee >= d && row.annee < d + 10) {
          naissDecennie += row.nombre
          if (row.sexe === '1') naissDecennieH += row.nombre
          else naissDecennieF += row.nombre
        }
        // Population vivante au milieu de la décennie
        if (row.annee <= refYear) {
          const age = refYear - row.annee
          popVivante += row.nombre * gompertzSurvival(age, row.sexe)
        }
      }

      courbe.push({
        decade: `${d}s`,
        naissances: naissDecennie,
        naissances_h: naissDecennieH,
        naissances_f: naissDecennieF,
        vivants: Math.round(popVivante),
      })
    }

    // 7. Statut : tient compte de la tendance et de la survie, pas seulement de l'effectif
    const recentYears = Object.entries(yearSums)
      .filter(([y]) => parseInt(y) >= CURRENT_YEAR - 10)
    const recentBirths = recentYears.reduce((s, [, n]) => s + n, 0)
    const avgRecentBirths = recentYears.length > 0 ? recentBirths / recentYears.length : 0
    const stillGiven = avgRecentBirths >= 5 // encore donné aux enfants
    const survivalRate = totalNaissances > 0 ? vivants / totalNaissances : 0

    let statut
    if (vivants < 1000) {
      if (survivalRate > 0.8 || stillGiven) statut = '🟡 Rare'        // jeune ou en croissance
      else if (survivalRate > 0.3) statut = '🟠 Menacé'               // en déclin, mais beaucoup encore en vie
      else statut = "🔴 En voie d'extinction"                          // ancien, peu de survivants, plus donné
    } else if (vivants < 10000) {
      if (!stillGiven && survivalRate < 0.3) statut = '🟠 Menacé'
      else statut = '🟡 Rare'
    } else if (vivants < 50000) {
      statut = '🟡 Rare'
    } else {
      statut = '🟢 Commun'
    }

    // 8. Âge médian
    const vivantsParAge = []
    for (const row of naissances) {
      const age = CURRENT_YEAR - row.annee
      const taux = survieMap[`${row.annee}_${row.sexe}`]
        ?? gompertzSurvival(age, row.sexe)
      vivantsParAge.push({ age, vivants: row.nombre * taux })
    }
    vivantsParAge.sort((a, b) => a.age - b.age)
    const totalVivEst = vivantsParAge.reduce((s, r) => s + r.vivants, 0)
    let cumul = 0
    let ageMedian = null
    for (const r of vivantsParAge) {
      cumul += r.vivants
      if (cumul >= totalVivEst / 2) {
        ageMedian = r.age
        break
      }
    }

    return {
      vivants,
      vivants_h,
      vivants_f,
      total_naissances: totalNaissances,
      deces_par_an: decesParAn,
      annee_extinction: anneeExtinction,
      statut,
      sexe_majoritaire: sexeMaj,
      mixte,
      pic_annee: picAnnee,
      pic_naissances: picNaissances,
      age_median: ageMedian,
      age_moyen_deces: ageMoyenDeces,
      age_distrib_deces: ageDistrib,
      quotient_pouvoir: qp,
      qp_par_niveau: qpParNiveau,
      nb_elus_total: nbElusTotal,
      courbe,
      celebrites: getCelebrites(prenom),
    }
  }

  function listPrenoms() {
    return stmt.prenoms.all().map((r) => r.prenom)
  }

  return { computeStats, listPrenoms, currentYear: CURRENT_YEAR }
}
