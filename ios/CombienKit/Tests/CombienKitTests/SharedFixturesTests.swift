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

  // MARK: Stats

  func testDecodeAllStatsFixtures() throws {
    XCTAssertGreaterThanOrEqual(statsFixtureNames.count, 20)
    for name in statsFixtureNames {
      let s = try statsFixture(name)
      XCTAssertEqual(s.prenom, name)
      XCTAssertEqual(s.courbe.count, 13, name)
    }
    let yvette = try statsFixture("YVETTE")
    XCTAssertEqual(yvette.vivants, 86352)
    XCTAssertEqual(yvette.anneeExtinction, 2043)
    XCTAssertEqual(yvette.sexeMajoritaire, "F")
    let jm = try statsFixture("JEAN-MARIE")
    XCTAssertEqual(jm.quotientPouvoir, 3.89)
    XCTAssertNotNil(jm.qpParNiveau["municipal"], "les clés de qp_par_niveau ne sont pas transformées")
    XCTAssertNil(try statsFixture("ETHAN").quotientPouvoir)
    XCTAssertNil(try statsFixture("ALEXANE").anneeExtinction)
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
    let titleCase: [TitleCase]
  }

  func testFormat() throws {
    // Clés en camelCase dans ce fichier : décodeur sans conversion.
    let f = try JSONDecoder().decode(FormatFixture.self, from: data("format.json"))
    for c in f.formatNumber { XCTAssertEqual(Format.number(c.input), c.expected) }
    for c in f.titleCase { XCTAssertEqual(Format.titleCase(c.input), c.expected, c.input) }
    XCTAssertEqual(Format.number(86347), "86\u{202F}347", "espace fine insécable")
    XCTAssertEqual(Format.number(nil as Int?), "—")
    XCTAssertEqual(Format.normalize("  Gérard "), "GERARD")
    XCTAssertEqual(Format.normalize("anne-élise"), "ANNE-ELISE")
    XCTAssertEqual(Format.qp(2.38), "2.38x")
    XCTAssertEqual(Format.qp(4), "4x")
    XCTAssertEqual(Format.qp(1.9), "1.9x")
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
      let extinctionLointaine: Bool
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
      XCTAssertEqual(rules.isExtinctionLointaine(s.anneeExtinction), k.extinctionLointaine, k.prenom)
      XCTAssertEqual(Rules.survivalRate(s), k.tauxSurvie, k.prenom)
      XCTAssertEqual(Rules.survivalRate(s).flatMap(rules.survivalSub), k.tauxSurvieSousTitre, k.prenom)
      XCTAssertEqual(s.ageMedian.flatMap(rules.ageMedianSub), k.ageMedianSousTitre, k.prenom)
    }
    XCTAssertEqual(Rules.statusLabel("🟡 Rare"), "Rare")
    XCTAssertEqual(Rules.statusLabel("🔴 En voie d'extinction"), "En voie d'extinction")
    XCTAssertFalse(rules.isExtinctionLointaine(2226))
    XCTAssertTrue(rules.isExtinctionLointaine(2227))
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
