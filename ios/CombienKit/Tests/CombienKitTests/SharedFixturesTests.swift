import XCTest
@testable import CombienKit

/// Tests sur les fixtures partagées avec le web (`shared/fixtures`, générées par
/// `scripts/gen_fixtures.js`). `npm test` vérifie les MÊMES fichiers côté JS.
final class SharedFixturesTests: XCTestCase {
  // ios/CombienKit/Tests/CombienKitTests/ → racine du dépôt
  static let root = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
  static let fixtures = root.appendingPathComponent("shared/fixtures")
  static let statsDB = root.appendingPathComponent("data/stats.db")

  static let content = try! Content.load(from: root.appendingPathComponent("shared/content.fr.json"))
  let rules = Rules(content: SharedFixturesTests.content)

  func data(_ rel: String) throws -> Data {
    try Data(contentsOf: Self.fixtures.appendingPathComponent(rel))
  }

  func fixture<T: Decodable>(_ rel: String, as type: T.Type = T.self) throws -> T {
    try JSONDecoder.combien.decode(T.self, from: data(rel))
  }

  func statsFixture(_ prenom: String) throws -> PrenomStats {
    try fixture("stats/\(prenom).json")
  }

  var statsFixtureNames: [String] {
    let dir = Self.fixtures.appendingPathComponent("stats")
    return ((try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? [])
      .filter { $0.hasSuffix(".json") }
      .map { String($0.dropLast(5)) }
      .sorted()
  }

  func store() throws -> StatsStore {
    let size = (try? FileManager.default.attributesOfItem(atPath: Self.statsDB.path)[.size] as? Int) ?? 0
    try XCTSkipIf(size < 1_000_000, "data/stats.db absente ou pointeur LFS (git lfs pull)")
    return try StatsStore(url: Self.statsDB)
  }

  /// Compare la valeur ré-encodée au JSON d'origine : un champ absent de Swift se voit aussi.
  func verifier<T: Encodable>(_ valeur: T, _ attendu: Any?, _ message: String) throws {
    func sansNull(_ x: Any) -> Any {
      if let d = x as? [String: Any] { return d.filter { !($0.value is NSNull) }.mapValues(sansNull) }
      return (x as? [Any])?.map(sansNull) ?? x
    }
    let encodeur = JSONEncoder()
    encodeur.keyEncodingStrategy = .convertToSnakeCase
    let obtenu = try JSONSerialization.jsonObject(with: encodeur.encode(valeur))
    XCTAssertEqual(sansNull(obtenu) as? NSDictionary, sansNull(try XCTUnwrap(attendu)) as? NSDictionary, message)
  }

  // MARK: Stats

  func testDecodeAllStatsFixtures() throws {
    XCTAssertGreaterThanOrEqual(statsFixtureNames.count, 20)
    for name in statsFixtureNames {
      let s = try statsFixture(name)
      XCTAssertEqual(s.prenom, name)
      try verifier(s, JSONSerialization.jsonObject(with: data("stats/\(name).json")), name)
      XCTAssertEqual(s.trajectoire.passe.count, s.trajectoire.debut == 1900 ? 26 : 11, name)
      XCTAssertEqual(s.trajectoire.suite(stable: false).last?.annee, 2080, name)
    }
    let yvette = try statsFixture("YVETTE")
    XCTAssertEqual(yvette.vivants, 75405)
    XCTAssertEqual(yvette.anneeExtinction, 2122)
    XCTAssertEqual(yvette.anneeMoitie, 2035)
    XCTAssertEqual(yvette.sexeMajoritaire, "F")
    let jm = try statsFixture("JEAN-MARIE")
    XCTAssertEqual(jm.quotientPouvoir, 3.46)
    XCTAssertNotNil(jm.qpParNiveau["municipal"], "les clés de qp_par_niveau ne sont pas transformées")
    XCTAssertNil(try statsFixture("ETHAN").quotientPouvoir)
    XCTAssertEqual(try statsFixture("ALEXANE").anneeExtinction, 2127, "prénom sans décès récent")
  }

  /// Les textes de la fiche sont les mêmes que sur le web.
  func testFiche() throws {
    struct Cas<I: Decodable, O: Decodable>: Decodable { let input: I; let expected: O }
    struct Prenom: Decodable { let prenom: String; let expected: Fiche }
    struct Tout: Decodable {
      let solde, rang: [Cas<Int, String>]
      let rythme: [Cas<Int, String?>]
      let rapport: [Cas<Double, String>]
      let prenoms: [Prenom]
    }
    let graphies = try JSONDecoder().decode(
      [String: String].self, from: Data(contentsOf: Self.root.appendingPathComponent("shared/graphies.json")))
    let t: Tout = try fixture("fiche.json")
    for c in t.solde { XCTAssertEqual(Format.solde(c.input), c.expected) }
    for c in t.rang { XCTAssertEqual(rules.rang(c.input), c.expected) }
    for c in t.rapport { XCTAssertEqual(Format.rapport(c.input), c.expected) }
    for c in t.rythme { XCTAssertEqual(rules.rythme(c.input), c.expected, "\(c.input)") }
    XCTAssertGreaterThanOrEqual(t.prenoms.count, 20)
    let brut = try JSONSerialization.jsonObject(with: data("fiche.json")) as? [String: Any]
    let attendus = try XCTUnwrap(brut?["prenoms"] as? [[String: Any]])
    for (p, attendu) in zip(t.prenoms, attendus) {
      let fiche = rules.fiche(try statsFixture(p.prenom)) { Format.prenom($0, graphies: graphies) }
      XCTAssertEqual(fiche, p.expected, p.prenom)
      try verifier(fiche, attendu["expected"], p.prenom)
    }
  }

  /// Chaque département de la base a son nom, « 2A » et « 971 » compris.
  func testDepartements() async throws {
    let noms = Self.content.fiche.regions.departements
    XCTAssertEqual(noms["2A"], "en Corse-du-Sud")
    XCTAssertEqual(noms["2B"], "en Haute-Corse")
    XCTAssertEqual(noms["01"], "dans l'Ain")
    XCTAssertEqual(noms["971"], "en Guadeloupe")
    try await store().forEach { s in
      if let r = s.regionalite { XCTAssertNotNil(noms[r.departement], "\(s.prenom) \(r.departement)") }
    }
  }

  func testEtymologies() throws {
    let e = try JSONDecoder().decode(Etymologies.self, from: Data(
      #"{"source":"","licence":"","extraction":"","prenoms":{"GERARD":{"article":"Gérard","texte":"t"}}}"#.utf8))
    let gabarit = Self.content.fiche.etymologie.lien
    XCTAssertEqual(e.prenoms["GERARD"]?.lien(gabarit)?.absoluteString, "https://fr.wiktionary.org/wiki/G%C3%A9rard")
    XCTAssertEqual(Etymologies.Origine(article: "A/b ?", texte: "").lien(gabarit)?.absoluteString,
                   "https://fr.wiktionary.org/wiki/A%2Fb%20%3F")
    let fichier = Self.root.appendingPathComponent("shared/etymologies.json")
    guard let data = try? Data(contentsOf: fichier) else { return }
    for (cle, o) in try JSONDecoder().decode(Etymologies.self, from: data).prenoms {
      XCTAssertNotNil(o.lien(gabarit), cle)
      XCTAssertFalse(o.texte.isEmpty, cle)
    }
  }

  func testSavoir() throws {
    let s = try JSONDecoder.combien.decode(Savoir.self, from: Data("""
      {"prenom":"GERARD","lignes":[{"cle":"personnages","label":"Personnages","valeur":"12","detail":null}],"source":"S"}
      """.utf8))
    XCTAssertEqual(s, Savoir(lignes: [.init(cle: "personnages", label: "Personnages", valeur: "12", detail: nil)], source: "S"))
    XCTAssertEqual(Savoir.adresse("JEAN-PIERRE").absoluteString, "https://combien.matge.com/api/savoir?q=JEAN-PIERRE")
  }

  /// Calculs et textes du duel, identiques au web.
  func testDuel() throws {
    struct Cas<I: Decodable>: Decodable { let input: I; let expected: String }
    struct Un: Decodable { let a, b: String; let calcul: Attendu; let textes: DuelTextes }
    struct Attendu: Decodable {
      let manches: [Duel.Manche]; let score: [Int]; let depassement: Duel.Depassement; let ressemblance: Duel.Ressemblance?
    }
    struct Rivaux: Decodable { let prenom: String; let expected: [Adversaire] }
    struct Tout: Decodable { let de: [Cas<String>]; let rythme: [Cas<Int>]; let adversaires: [Rivaux]; let duels: [Un] }
    let graphies = try JSONDecoder().decode(
      [String: String].self, from: Data(contentsOf: Self.root.appendingPathComponent("shared/graphies.json")))
    let t: Tout = try fixture("duel.json")
    for c in t.de { XCTAssertEqual(Format.de(c.input), c.expected) }
    for c in t.rythme { XCTAssertEqual(rules.rythmeCourt(c.input), c.expected, "\(c.input)") }
    for c in t.adversaires {
      XCTAssertEqual(rules.adversaires(try statsFixture(c.prenom)) { Format.prenom($0, graphies: graphies) }, c.expected, c.prenom)
    }
    XCTAssertGreaterThanOrEqual(t.duels.count, 10)
    for d in t.duels {
      let (a, b) = (try statsFixture(d.a), try statsFixture(d.b))
      let calcul = Duel(a, b)
      XCTAssertEqual(calcul.manches, d.calcul.manches, "\(d.a) / \(d.b)")
      XCTAssertEqual(calcul.score, d.calcul.score)
      XCTAssertEqual(calcul.depassement, d.calcul.depassement)
      XCTAssertEqual(calcul.ressemblance, d.calcul.ressemblance)
      XCTAssertEqual(rules.duel(a, b) { Format.prenom($0, graphies: graphies) }, d.textes, "\(d.a) / \(d.b)")
    }
  }

  func testPalmares() async throws {
    let p = try await store().palmares()
    XCTAssertEqual(p?.pertes.count, 10)
    XCTAssertEqual(p?.pertes.first?.prenom, "JEAN")
    XCTAssertLessThan(p?.pertes.first?.solde ?? 0, 0)
    XCTAssertGreaterThan(p?.hausses.first?.solde ?? 0, 0)
  }

  func testStoreMatchesFixtures() async throws {
    let store = try store()
    for name in statsFixtureNames {
      let fromDB = try await store.stats(for: name)
      XCTAssertEqual(fromDB, try statsFixture(name), name)
    }
    let lower = try await store.stats(for: " yvette ")
    XCTAssertEqual(lower?.prenom, "YVETTE", "la saisie est normalisée")
    let unknown = try await store.stats(for: "PRENOM-QUI-N-EXISTE-PAS")
    XCTAssertNil(unknown)
  }

  /// Le JSON décompressé par Swift est celui qu'a écrit Node (DEFLATE brut).
  func testRawJSONMatchesFixture() async throws {
    let store = try store()
    let raw = try await store.rawJSON(for: "JEAN-PIERRE")
    let a = try JSONSerialization.jsonObject(with: XCTUnwrap(raw)) as? NSDictionary
    let b = try JSONSerialization.jsonObject(with: data("stats/JEAN-PIERRE.json")) as? NSDictionary
    XCTAssertEqual(a, b)
  }

  /// Tous les prénoms de la base se décodent, sans exception.
  func testDecodeWholeDatabase() async throws {
    let store = try store()
    var count = 0
    try await store.forEach { s in
      count += 1
      XCTAssertFalse(s.prenom.isEmpty)
    }
    let meta = await store.meta()
    XCTAssertEqual(String(count), meta["nb_prenoms"])
    XCTAssertGreaterThan(count, 40_000)
    XCTAssertEqual(meta["schema_version"], "1")
  }

  // MARK: Recherche

  struct SearchCase: Decodable {
    let query: String
    let expected: [String]
  }

  func testSearch() async throws {
    let store = try store()
    for c in try fixture("search.json", as: [SearchCase].self) {
      let found = await store.search(c.query)
      XCTAssertEqual(found, c.expected, "« \(c.query) »")
    }
    let jean = await store.search("jean")
    XCTAssertEqual(jean.first, "JEAN", "correspondance exacte d'abord")
    let percent = await store.search("%")
    XCTAssertEqual(percent, [], "% est échappé")
  }

  // MARK: Formatage

  struct FormatFixture: Decodable {
    struct NumberCase: Decodable {
      let input: Double?
      let expected: String
    }
    struct TitleCase: Decodable {
      let input: String
      let expected: String
    }
    let formatNumber: [NumberCase]
    struct VivantsCase: Decodable {
      let input: Int?
      let expected: String
      let phrase: String?
    }
    let formatVivants: [VivantsCase]
    let titleCase: [TitleCase]
  }

  func testFormat() throws {
    // Clés en camelCase dans ce fichier : décodeur sans conversion.
    let f = try JSONDecoder().decode(FormatFixture.self, from: data("format.json"))
    for c in f.formatNumber { XCTAssertEqual(Format.number(c.input), c.expected) }
    for c in f.formatVivants {
      XCTAssertEqual(Format.vivants(c.input), c.expected)
      XCTAssertEqual(c.input.map(Format.environ), c.phrase)
    }
    for c in f.titleCase { XCTAssertEqual(Format.titleCase(c.input), c.expected, c.input) }
    XCTAssertEqual(Format.number(86347), "86\u{202F}347", "espace fine insécable")
    XCTAssertEqual(Format.number(nil as Int?), "—")
    XCTAssertEqual(Format.normalize("  Gérard "), "GERARD")
    XCTAssertEqual(Format.normalize("anne-élise"), "ANNE-ELISE")
    XCTAssertEqual(Format.decimal(2.38), "2,38")
    XCTAssertEqual(Format.decimal(4), "4")
    XCTAssertEqual(Format.decimal(1.9), "1,9")
    XCTAssertEqual(Format.fill("Round {n}/{total}", ["n": "2", "total": "6"]), "Round 2/6")
  }

  // MARK: Easter eggs

  struct EggCase: Decodable {
    struct Expected: Decodable {
      let message: String
      let icon: String?
      let blink: Bool?
    }
    let prenom: String
    let stats: String?
    let data: [String: Double?]?
    let expected: Expected?
  }

  func testEasterEggs() throws {
    // Décodeur sans conversion : les clés de `data` sont des noms de champs JSON.
    let cases = try JSONDecoder().decode([EggCase].self, from: data("easter_eggs.json"))
    XCTAssertGreaterThan(cases.count, 25)
    for c in cases {
      let egg: Rules.EasterEgg?
      if let name = c.stats {
        egg = rules.easterEgg(prenom: c.prenom, stats: try statsFixture(name))
      } else {
        let d = c.data ?? [:]
        egg = rules.easterEgg(prenom: c.prenom, hasData: true) { d[$0] ?? nil }
      }
      let label = "\(c.prenom) \(c.data.map { "\($0)" } ?? "")"
      XCTAssertEqual(egg?.message, c.expected?.message, label)
      XCTAssertEqual(egg?.icon, c.expected?.icon, label)
      XCTAssertEqual(egg?.blink ?? false, c.expected?.blink ?? false, label)
    }
    XCTAssertEqual(rules.easterEgg(prenom: "YVETTE", stats: try statsFixture("YVETTE"))?.blink, true)
    XCTAssertNil(rules.easterEgg(prenom: "MARINE", stats: try statsFixture("MARINE")))
    XCTAssertNil(rules.easterEgg(prenom: "X", stats: nil))
  }

  // MARK: Quiz

  struct ScoreCase: Decodable {
    let guess: Int
    let actual: Int
    let score: Int
    let label: Content.Tag
  }

  func testQuizScore() throws {
    for c in try fixture("quiz_score.json", as: [ScoreCase].self) {
      XCTAssertEqual(rules.score(guess: c.guess, actual: c.actual), c.score, "\(c.guess) / \(c.actual)")
      XCTAssertEqual(rules.scoreLabel(c.score), c.label)
    }
    XCTAssertEqual(rules.score(guess: 100, actual: 100), 1000)
    XCTAssertEqual(rules.score(guess: 0, actual: 100), 1)
    XCTAssertEqual(rules.score(guess: 1000, actual: 100), 135)
  }

  // MARK: Règles de présentation

  struct RulesFixture: Decodable {
    struct Statut: Decodable {
      let input: String
      let expected: Content.StatutStyle
    }
    struct QP: Decodable {
      struct Expected: Decodable {
        let label, couleur: String
        let width: Double
      }
      let input: Double?
      let expected: Expected
      let barre: String?
    }
    struct Longevite: Decodable {
      let ageDeces: Int?
      let ageMedian: Int?
      let expected: Content.Tag?
    }
    struct Kpi: Decodable {
      let prenom: String
      let tauxSurvie: Int?
      let tauxSurvieSousTitre: String?
      let ageMedianSousTitre: String?
    }
    let statut: [Statut]
    let qp: [QP]
    let longevite: [Longevite]
    let kpis: [Kpi]
  }

  func testRules() throws {
    let r: RulesFixture = try fixture("rules.json")
    for c in r.statut { XCTAssertEqual(rules.statusStyle(c.input), c.expected, c.input) }
    for c in r.qp {
      let style = rules.qpStyle(c.input)
      XCTAssertEqual(style.label, c.expected.label)
      XCTAssertEqual(style.couleur, c.expected.couleur)
      XCTAssertEqual(style.width, c.expected.width, accuracy: 1e-9)
      if let qp = c.input { XCTAssertEqual(rules.qpBarColor(qp), c.barre) }
    }
    for c in r.longevite {
      XCTAssertEqual(
        rules.longevity(ageDeces: c.ageDeces, ageMedian: c.ageMedian), c.expected,
        "\(String(describing: c.ageDeces)) / \(String(describing: c.ageMedian))"
      )
    }
    for k in r.kpis {
      let s = try statsFixture(k.prenom)
      XCTAssertEqual(Rules.survivalRate(s), k.tauxSurvie, k.prenom)
      XCTAssertEqual(Rules.survivalRate(s).flatMap(rules.survivalSub), k.tauxSurvieSousTitre, k.prenom)
      XCTAssertEqual(s.ageMedian.flatMap(rules.ageMedianSub), k.ageMedianSousTitre, k.prenom)
    }
    XCTAssertEqual(Rules.statusLabel("🟡 Rare"), "Rare")
    XCTAssertEqual(Rules.statusLabel("🔴 En voie d'extinction"), "En voie d'extinction")
  }

  /// Une courbe commence en 1900 ou en 1975 : jamais de graduation avant.
  func testCourbe() throws {
    typealias P = Trajectoire.Point
    XCTAssertEqual(Trajectoire.graduations(debut: 1900, fin: 2121), [1900, 1950, 2000, 2050, 2121])
    XCTAssertEqual(Trajectoire.graduations(debut: 1975, fin: 2133), [1975, 2000, 2050, 2133])
    XCTAssertNil(Trajectoire.sommet([P(annee: 1975, vivants: 3), P(annee: 1980, vivants: 2)]), "sommet peut-être plus ancien")
    let (marie, gerard) = (try statsFixture("MARIE"), try statsFixture("GERARD"))
    let trace = TraceDuel(marie, gerard, Duel(marie, gerard).depassement)
    XCTAssertEqual(trace.debut, 1975)
    XCTAssertEqual(trace.passe.map(\.count), [11, 11])
  }

  func testWidget() throws {
    let w = try WidgetData.load(from: Self.root.appendingPathComponent("data/widget.json"))
    let hausse = try XCTUnwrap(w.prenoms.first { $0.enHausse == true })
    XCTAssertNil(hausse.anneeDernier, "la fiche écrit « Pas de sitôt »")
    XCTAssertNotNil(hausse.anneeExtinction)
    for p in w.prenoms where p.nesEnFrance != nil { XCTAssertNil(p.statutAffiche, p.prenom) }
  }

  func testQPBreakdown() throws {
    let rows = rules.qpBreakdown(try statsFixture("GERARD"))
    XCTAssertFalse(rows.isEmpty)
    XCTAssertEqual(rows.map(\.qp), rows.map(\.qp).sorted(by: >))
    XCTAssertTrue(rows.allSatisfy { $0.qp > 0 })
  }

  func testPrenomAccentue() throws {
    let url = Self.root.appendingPathComponent("shared/graphies.json")
    let g = try JSONDecoder().decode([String: String].self, from: Data(contentsOf: url))
    let attendus = ["GERARD": "Gérard", "ETIENNE": "Étienne", "JEAN-FRANCOIS": "Jean-François", "KEVIN": "Kevin", "JEAN-PIERRE": "Jean-Pierre"]
    for (cle, nom) in attendus { XCTAssertEqual(Format.prenom(cle, graphies: g), nom) }
    // Un prénom affiché puis cherché doit retrouver sa fiche.
    for (cle, nom) in g { XCTAssertEqual(Format.normalize(nom), cle) }
  }
}
