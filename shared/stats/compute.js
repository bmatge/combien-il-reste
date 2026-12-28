/**
 * Calcul des statistiques d'un prénom à partir de `data/prenoms.db`.
 *
 * C'est la SEULE implémentation des calculs : elle tourne au build
 * (`scripts/build_app_db.js`) et son résultat est stocké dans `data/stats.db`,
 * que lisent l'API web et l'app iOS. Module pur : la connexion est injectée.
 */

import { calculerJumeaux, redescendu } from './jumeaux.js'

const DEFAULT_CURRENT_YEAR = 2026

/** Décès par an : moyenne des dernières années complètes. */
const NB_ANNEES_DECES = 6
const AGE_MAX = 120

/**
 * Le fichier des prénoms vient du répertoire ouvert en 1946 : pour les générations
 * d'avant, il ne contient guère que les personnes encore en vie cette année-là.
 */
const DEBUT_REPERTOIRE = 1946

/**
 * Trajectoire des vivants : un point tous les 5 ans, jusqu'en 2080. Les personnes nées
 * avant 1900 manquent : la courbe part de 1900 si le prénom était alors presque inconnu
 * (naissances de 1900-1909 sous `connu_min` du sommet), de 1975 sinon.
 */
const TRAJECTOIRE = { debut: 1900, debut_ancien: 1975, fin: 2080, pas: 5, annees_test: 10, connu_min: 0.05 }

/**
 * Bascule : solde minimal, et durée du signe opposé juste avant, pour ignorer le bruit.
 * Avant 1986, le fichier des décès est trop incomplet pour dater quoi que ce soit.
 */
const BASCULE = { solde_min: 20, annees_avant: 5, annees_apres: 3, premiere: 1986 }

/** « Encore donné » : naissances par an, en moyenne sur les dix dernières années. */
const ENCORE_DONNE = { annees: 10, naissances_min: 5 }

// Années qui concentrent la moitié des naissances, et prénoms presque éteints
const VAGUE = { feu_max: 8, intemporel_min: 35, naissances_min: 2000, mohicans_part: 0.1, mohicans_naissances: 1000 }
// Porteurs nés à l'étranger, à signaler quand ils pèsent : part des décès récents, et leurs
// décès de l'année rapportés aux vivants (1,4 ‰ pour Michael ; 0,3 ‰ pour Laura, non signalée)
const NES_AILLEURS = { part_min: 0.3, deces_min: 10, poids_min: 0.001 }
/** « Pas de sitôt » : au moins ce nombre de naissances, et de naissances par décès. */
const EN_HAUSSE = { naissances_min: 100, ratio: 2 }
const NB_PALMARES = 10

/** Moins d'un vivant attendu : plus personne. */
const personnes = (v) => (v < 1 ? 0 : Math.round(v))

/** Rang de chaque clé, la plus grande valeur d'abord ; les ex æquo partagent leur rang. */
export function rangs(valeurs) {
  const out = new Map()
  let rang = 0
  let precedent
  ;[...valeurs].sort((a, b) => b[1] - a[1]).forEach(([cle, v], i) => {
    if (v !== precedent) rang = i + 1
    precedent = v
    out.set(cle, rang)
  })
  return out
}

/**
 * Début de la période actuelle de baisse ou de hausse, si elle suit une vraie période
 * inverse. `soldes` va jusqu'à la dernière année : [[annee, solde], …].
 */
export function trouverBascule(soldes) {
  const dernier = soldes.at(-1)
  if (!dernier || Math.abs(dernier[1]) < BASCULE.solde_min) return null
  const signe = Math.sign(dernier[1])
  let i = soldes.length - 1
  while (i > 0 && Math.sign(soldes[i - 1][1]) === signe) i--
  if (soldes.length - i < BASCULE.annees_apres || i < BASCULE.annees_avant) return null
  const avant = soldes.slice(i - BASCULE.annees_avant, i).reduce((t, [, v]) => t + v, 0)
  if (Math.sign(avant) !== -signe || soldes[i][0] < BASCULE.premiere) return null
  return { annee: soldes[i][0], sens: signe < 0 ? 'baisse' : 'hausse' }
}

/**
 * Table de survie, à partir des quotients de mortalité de l'Insee.
 * L'âge est celui atteint dans l'année : la génération née en B a l'âge A en B + A.
 *
 * @param rows [{ annee, sexe, age, quotient }], âges 0 à 100
 */
export function createSurvie(rows) {
  const table = { 1: {}, 2: {} }
  let premiere = Infinity
  let derniere = -Infinity
  for (const { annee, sexe, age, quotient } of rows) {
    ;(table[sexe][annee] ??= [])[age] = quotient
    premiere = Math.min(premiere, annee)
    derniere = Math.max(derniere, annee)
  }
  // Au-delà de la dernière année, mortalité supposée stable : moyenne des 3 dernières.
  const futur = { 1: [], 2: [] }
  for (const sexe of ['1', '2']) {
    for (let age = 0; age <= 100; age++) {
      futur[sexe][age] = [0, 1, 2].reduce((s, i) => s + table[sexe][derniere - i][age], 0) / 3
    }
  }

  /** Part des vivants de cet âge qui meurent dans l'année. */
  function quotient(annee, sexe, age) {
    if (age >= AGE_MAX) return 1
    const ligne = annee > derniere ? futur[sexe] : table[sexe][Math.max(annee, premiere)]
    if (age <= 100) return ligne[age]
    // Au-delà de 100 ans, l'Insee ne publie pas : hausse régulière, plafonnée.
    return Math.max(futur[sexe][100], Math.min(0.6, futur[sexe][100] + (age - 100) * 0.02))
  }

  const memo = new Map()
  /**
   * Part de la génération encore en vie au 31 décembre de l'année. Pour les générations
   * d'avant 1946, part des personnes en vie en 1946 : retirer aussi les décès antérieurs
   * les compterait deux fois.
   */
  function survie(naissance, sexe, annee) {
    if (annee < naissance) return 0
    if (annee < DEBUT_REPERTOIRE) return 1
    const cle = ((annee - 1800) * 1000 + naissance - 1800) * 2 + (sexe === '1' ? 0 : 1)
    let v = memo.get(cle)
    if (v === undefined) {
      const avant = annee === naissance ? 1 : survie(naissance, sexe, annee - 1)
      v = avant * (1 - quotient(annee, sexe, annee - naissance))
      memo.set(cle, v)
    }
    return v
  }

  return { quotient, survie }
}

/** Première année de la courbe des vivants, d'après les naissances par année. */
export function debutTrajectoire(yearSums) {
  const { debut, debut_ancien, annees_test, connu_min } = TRAJECTOIRE
  const premieres = Array.from({ length: annees_test }, (_, i) => yearSums[debut + i] ?? 0)
  const moyenne = premieres.reduce((s, n) => s + n, 0) / annees_test
  return moyenne < connu_min * Math.max(...Object.values(yearSums)) ? debut : debut_ancien
}

/** Le prénom est-il encore donné ? Une année non publiée compte pour 0. */
export function encoreDonne(yearSums, derniere) {
  let total = 0
  for (let a = derniere - ENCORE_DONNE.annees + 1; a <= derniere; a++) total += yearSums[a] ?? 0
  return total / ENCORE_DONNE.annees >= ENCORE_DONNE.naissances_min
}

/** Âge médian des vivants au 31 décembre de `annee`, ou null s'il en reste moins d'un. */
export function ageMedian(vivantsParNaissance, annee) {
  const lignes = [...vivantsParNaissance].sort((a, b) => b[0] - a[0])
  const total = lignes.reduce((s, [, v]) => s + v, 0)
  if (total < 1) return null
  let cumul = 0
  for (const [naissance, v] of lignes) {
    cumul += v
    if (cumul >= total / 2) return annee - naissance
  }
  return null
}

/** Plus courte période qui réunit la moitié des naissances : { duree, debut }. */
export function vague(yearSums) {
  const annees = Object.entries(yearSums).map(([a, n]) => [Number(a), n]).sort((x, y) => x[0] - y[0])
  const moitie = annees.reduce((s, [, n]) => s + n, 0) / 2
  let [i, cumul, best] = [0, 0, null]
  for (const [annee, n] of annees) {
    cumul += n
    while (cumul - annees[i][1] >= moitie) cumul -= annees[i++][1]
    const duree = annee - annees[i][0] + 1
    if (cumul >= moitie && (!best || duree < best.duree)) best = { duree, debut: annees[i][0] }
  }
  return best
}

/**
 * @param db connexion better-sqlite3 (lecture seule) sur prenoms.db
 * @param variantes orthographes proches (shared/variantes.json), écartées des jumeaux
 * @returns {{ computeStats(prenom: string): object|null, listPrenoms(): string[], currentYear: number }}
 */
export function createCalculator(db, variantes = {}) {
  // Données identiques pour tous les prénoms : lues une seule fois.
  const meta = {}
  for (const r of db.prepare('SELECT key, value FROM meta').all()) {
    meta[r.key] = r.value
  }
  const CURRENT_YEAR = parseInt(meta.current_year, 10) || DEFAULT_CURRENT_YEAR
  // Personnes, et non mandats : un maire est aussi conseiller municipal.
  const totalElus = parseInt(meta.total_elus || '0')
  const DERNIERE_ANNEE = CURRENT_YEAR - 1

  const { survie } = createSurvie(db.prepare('SELECT annee, sexe, age, quotient FROM mortalite').all())

  /** Porteurs en vie au 31 décembre de l'année, sans naissances après la dernière connue. */
  function enVie(naissances, annee) {
    return naissances.reduce((s, r) => s + r.nombre * survie(r.annee, r.sexe, annee), 0)
  }

  // Population de référence du Quotient de Pouvoir : même champ que les vivants d'un prénom.
  const population = enVie(
    db.prepare('SELECT sexe, annee, SUM(nombre) AS nombre FROM naissances GROUP BY sexe, annee').all(),
    DERNIERE_ANNEE
  )

  const niveauTotals = {}
  for (const r of db.prepare('SELECT niveau, SUM(nombre) as total FROM elus GROUP BY niveau').all()) {
    niveauTotals[r.niveau] = r.total
  }

  // Solde de la dernière année complète : naissances et décès de tous les prénoms, pour les rangs.
  // L'Insee ne publie pas un prénom donné moins de 3 fois dans l'année.
  const parPrenom = (sql) => new Map(db.prepare(sql).all(DERNIERE_ANNEE).map((r) => [r.prenom, r.nombre]))
  const naissancesAnnee = parPrenom('SELECT prenom, SUM(nombre) AS nombre FROM naissances WHERE annee = ? GROUP BY prenom')
  const decesAnnee = parPrenom(`SELECT prenom, SUM(nombre) AS nombre FROM deces_par_an
    WHERE annee_deces = ? AND prenom IN (SELECT prenom FROM naissances) GROUP BY prenom`)
  const rangNaissances = rangs(naissancesAnnee)
  const rangDeces = rangs(decesAnnee)
  // Personnes nées à l'étranger : absentes du fichier des naissances, donc des vivants.
  // Quand elles sont nombreuses, la fiche le dit et donne le total des décès.
  const decesTous = new Map(db.prepare(`SELECT prenom, SUM(nombre) AS tous,
    SUM(CASE WHEN annee_deces = @fin THEN nombre ELSE 0 END) AS annee FROM deces_tous
    WHERE annee_deces BETWEEN @debut AND @fin GROUP BY prenom`)
    .all({ debut: CURRENT_YEAR - NB_ANNEES_DECES, fin: DERNIERE_ANNEE }).map((r) => [r.prenom, r]))
  const regions = new Map(db.prepare('SELECT * FROM regions').all()
    .map(({ prenom, ...r }) => [prenom, r]))
  const premiereAnneeDeces = db.prepare('SELECT MIN(annee_deces) AS a FROM deces_par_an').get().a

  function solde(prenom) {
    return (naissancesAnnee.get(prenom) ?? 0) - (decesAnnee.get(prenom) ?? 0)
  }

  /** Part encore en vie, à chaque année, d'une naissance par an depuis la dernière année connue. */
  const cumulFutur = { 1: new Map(), 2: new Map() }
  for (const sexe of ['1', '2']) {
    for (let annee = CURRENT_YEAR; annee <= TRAJECTOIRE.fin; annee++) {
      let t = 0
      for (let n = CURRENT_YEAR; n <= annee; n++) t += survie(n, sexe, annee)
      cumulFutur[sexe].set(annee, t)
    }
  }

  /**
   * Vivants tous les 5 ans : `passe` jusqu'à la dernière année connue, puis deux suites,
   * si le prénom n'est plus donné et s'il l'est autant que la dernière année.
   */
  function trajectoire(naissances, debut) {
    const { fin, pas } = TRAJECTOIRE
    const derniere = { 1: 0, 2: 0 }
    for (const r of naissances) if (r.annee === DERNIERE_ANNEE) derniere[r.sexe] += r.nombre
    const passe = []
    const sans_naissances = []
    const stable = []
    for (let annee = debut; annee <= fin; annee += pas) {
      const v = enVie(naissances, annee)
      if (annee <= DERNIERE_ANNEE) {
        passe.push(personnes(v))
      } else {
        sans_naissances.push(personnes(v))
        stable.push(personnes(v + derniere[1] * cumulFutur[1].get(annee) + derniere[2] * cumulFutur[2].get(annee)))
      }
    }
    return { debut, pas, passe, sans_naissances, stable }
  }

  const jumeaux = calculerJumeaux(
    db.prepare('SELECT prenom, annee, nombre FROM naissances').all(),
    DERNIERE_ANNEE,
    (a, b) => Boolean(variantes[a]?.includes(b) || variantes[b]?.includes(a))
  )

  // Pour accorder « jumelle » et « opposée »
  const feminins = new Set(db.prepare(`SELECT prenom FROM naissances GROUP BY prenom
    HAVING SUM(CASE sexe WHEN '2' THEN nombre ELSE 0 END) > SUM(nombre) / 2.0`).all().map((r) => r.prenom))

  /** Solde de chaque année depuis le début du fichier des décès. */
  function bascule(prenom, naissances) {
    const parAn = new Map()
    for (let a = premiereAnneeDeces; a <= DERNIERE_ANNEE; a++) parAn.set(a, 0)
    for (const r of naissances) if (parAn.has(r.annee)) parAn.set(r.annee, parAn.get(r.annee) + r.nombre)
    for (const r of stmt.decesParAn.all(prenom)) parAn.set(r.annee, parAn.get(r.annee) - r.nombre)
    return trouverBascule([...parAn])
  }

  /** Les plus fortes hausses et les plus fortes pertes de la dernière année. */
  function palmares() {
    const soldes = [...new Set([...naissancesAnnee.keys(), ...decesAnnee.keys()])]
      .map((prenom) => ({ prenom, solde: solde(prenom) }))
      .sort((a, b) => b.solde - a.solde || a.prenom.localeCompare(b.prenom))
    return {
      annee: DERNIERE_ANNEE,
      hausses: soldes.slice(0, NB_PALMARES),
      pertes: soldes.slice(-NB_PALMARES).reverse(),
    }
  }

  const stmt = {
    decesParAn: db.prepare('SELECT annee_deces AS annee, nombre FROM deces_par_an WHERE prenom = ?'),
    naissances: db.prepare('SELECT sexe, annee, nombre FROM naissances WHERE prenom = ?'),
    decesRecent: db.prepare(
      'SELECT SUM(nombre) as total FROM deces_par_an WHERE prenom = ? AND annee_deces BETWEEN ? AND ?'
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
    elusPersonnes: db.prepare('SELECT nombre FROM elus_personnes WHERE prenom = ?'),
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

  /**
   * Années où la moitié des porteurs actuels, puis le dernier, auront disparu,
   * si le prénom n'est plus donné. Le dernier : quand il en reste moins d'un.
   */
  function projeter(naissances) {
    const depart = enVie(naissances, DERNIERE_ANNEE)
    if (depart < 1) return { moitie: null, dernier: null }
    let moitie = null
    for (let annee = CURRENT_YEAR; ; annee++) {
      const reste = enVie(naissances, annee)
      if (moitie === null && reste <= depart / 2) moitie = annee
      // Un ou deux porteurs : le dernier peut disparaître avant que la moitié soit franchie
      if (reste < 1) return { moitie: moitie ?? annee, dernier: annee }
    }
  }

  /** Décès prévus par la table de survie : sert à la contrôler contre les décès réels. */
  function decesPrevus(prenom, annee) {
    const naissances = stmt.naissances.all(prenom).filter((r) => r.annee < annee)
    return enVie(naissances, annee - 1) - enVie(naissances, annee)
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
    const vivantsParNaissance = []

    for (const row of naissances) {
      totalNaissances += row.nombre
      if (row.sexe === '1') naissH += row.nombre
      else naissF += row.nombre
      yearSums[row.annee] = (yearSums[row.annee] || 0) + row.nombre

      const v = row.nombre * survie(row.annee, row.sexe, DERNIERE_ANNEE)
      vivantsParNaissance.push([row.annee, v])
      vivants += v
      if (row.sexe === '1') vivants_h += v
      else vivants_f += v
    }
    vivants = personnes(vivants)
    vivants_h = personnes(vivants_h)
    vivants_f = personnes(vivants_f)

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
    const decesRecent = stmt.decesRecent.get(prenom, CURRENT_YEAR - NB_ANNEES_DECES, DERNIERE_ANNEE)
    const decesParAn = Math.round((decesRecent.total || 0) / NB_ANNEES_DECES)

    const { moitie, dernier } = projeter(naissances)

    // Âge moyen au décès (toutes années)
    const ageMoyen = stmt.ageMoyen.get(prenom)
    const ageMoyenDeces = ageMoyen?.n > 0 ? Math.round(ageMoyen.sa / ageMoyen.n) : null

    // Distribution d'âge au décès (tranches de 10 ans)
    const ageDistrib = stmt.ageDistrib.all(prenom)

    // 5. Élus / Quotient de Pouvoir
    const elusRows = stmt.elus.all(prenom)
    const nbElusTotal = stmt.elusPersonnes.get(prenom)?.nombre ?? 0

    let qp = null
    if (vivants > 0 && nbElusTotal > 0 && totalElus > 0) {
      qp = Math.round(((nbElusTotal / totalElus) / (vivants / population)) * 100) / 100
    }

    const qpParNiveau = {}
    for (const r of elusRows) {
      const nt = niveauTotals[r.niveau] || 1
      if (vivants > 0) {
        qpParNiveau[r.niveau] = Math.round(((r.nombre / nt) / (vivants / population)) * 100) / 100
      }
    }

    // 6. Dernière année complète, sens de l'évolution et trajectoire
    const nes = naissancesAnnee.get(prenom) ?? null
    const morts = decesAnnee.get(prenom) ?? 0
    const annee = {
      annee: DERNIERE_ANNEE,
      naissances: nes, // null : moins de 3, non publié
      deces: morts,
      solde: solde(prenom),
      rang_naissances: rangNaissances.get(prenom) ?? null,
      rang_deces: rangDeces.get(prenom) ?? null,
    }
    const tous = decesTous.get(prenom)
    const nesAilleurs = tous && tous.annee >= NES_AILLEURS.deces_min
      && 1 - (decesRecent.total || 0) / tous.tous >= NES_AILLEURS.part_min
      && tous.annee - morts >= NES_AILLEURS.poids_min * vivants ? { deces: tous.annee } : null
    // Feu de paille, intemporel, ou presque éteint : le trait le plus parlant, s'il y en a un
    const j = jumeaux.get(prenom)
    const periode = vague(yearSums)
    let caractere = null
    if (totalNaissances >= VAGUE.mohicans_naissances && vivants > 0 && vivants <= VAGUE.mohicans_part * totalNaissances) {
      caractere = 'mohicans'
    } else if (totalNaissances >= VAGUE.naissances_min) {
      if (periode.duree >= VAGUE.intemporel_min) caractere = 'intemporel'
      // Un prénom encore à la mode n'a pas fini de brûler
      else if (periode.duree <= VAGUE.feu_max && j && redescendu(j.profil)) caractere = 'feu'
    }
    const enHausse = nes >= EN_HAUSSE.naissances_min && nes >= EN_HAUSSE.ratio * morts

    // 7. Statut : tient compte de la tendance et de la survie, pas seulement de l'effectif
    const stillGiven = encoreDonne(yearSums, DERNIERE_ANNEE)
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

    return {
      vivants,
      vivants_h,
      vivants_f,
      total_naissances: totalNaissances,
      deces_par_an: decesParAn,
      annee_extinction: dernier,
      annee_moitie: moitie,
      statut,
      sexe_majoritaire: sexeMaj,
      mixte,
      pic_annee: picAnnee,
      pic_naissances: picNaissances,
      age_median: ageMedian(vivantsParNaissance, DERNIERE_ANNEE),
      age_moyen_deces: ageMoyenDeces,
      age_distrib_deces: ageDistrib,
      quotient_pouvoir: qp,
      qp_par_niveau: qpParNiveau,
      nb_elus_total: nbElusTotal,
      annee,
      nes_ailleurs: nesAilleurs, // décès de l'année, tous lieux de naissance confondus
      en_hausse: enHausse,
      bascule: bascule(prenom, naissances),
      trajectoire: trajectoire(naissances, debutTrajectoire(yearSums)),
      profil: null, // courbe des naissances ; null si le prénom est trop rare pour être comparé
      jumeaux: [],
      decale: null,
      oppose: null,
      oppose_feminin: false,
      ...j,
      ...(j && {
        jumeaux: j.jumeaux.map((x) => ({ ...x, feminin: feminins.has(x.prenom) })),
        oppose_feminin: j.oppose != null && feminins.has(j.oppose),
      }),
      vague: { ...periode, caractere },
      regionalite: regions.get(prenom) ?? null, // null : trop rare ou trop peu publié
      celebrites: getCelebrites(prenom),
    }
  }

  function listPrenoms() {
    return stmt.prenoms.all().map((r) => r.prenom)
  }

  return { computeStats, palmares, decesPrevus, listPrenoms, currentYear: CURRENT_YEAR }
}
