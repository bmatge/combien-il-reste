import XCTest
@testable import CombienKit

/// Générateur pseudo-aléatoire déterministe (SplitMix64) pour des tirages reproductibles.
struct SeededRNG: RandomNumberGenerator {
  var state: UInt64
  mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var z = state
    z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
    z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
    return z ^ (z >> 31)
  }
}

final class QuizTests: XCTestCase {
  let content = SharedFixturesTests.content
  var rules: Rules { Rules(content: content) }
  static let quiz = try! QuizData.load(from: SharedFixturesTests.root.appendingPathComponent("shared/quiz.json"))
  let paris = TimeZone(identifier: "Europe/Paris")!

  struct Fixture: Decodable {
    struct Jour: Decodable { let cle: String; let questions: [Int] }
    struct Partie: Decodable {
      let questions, reponses, bonus: [Int]
      let justes, points: Int
      let verdict, partage: String
    }
    let jours: [Jour]
    let parties: [Partie]
  }

  func fixture() throws -> Fixture {
    try JSONDecoder.combien.decode(Fixture.self, from: Data(contentsOf: SharedFixturesTests.fixtures.appendingPathComponent("quiz.json")))
  }

  func jour(_ cle: String, heure: Int = 12, fuseau: TimeZone? = nil) -> Date {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = fuseau ?? paris
    let p = cle.split(separator: "-").compactMap { Int($0) }
    return c.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: heure))!
  }

  func testMemeQuizDuJourQueLeSite() throws {
    for f in try fixture().jours {
      for heure in [0, 12, 23] {
        XCTAssertEqual(Self.quiz.duJour(jour(f.cle, heure: heure), fuseau: paris), f.questions.map { Self.quiz.questions[$0] }, f.cle)
      }
    }
    let tokyo = TimeZone(identifier: "Asia/Tokyo")!
    XCTAssertEqual(
      Self.quiz.duJour(jour("2027-01-01", heure: 1, fuseau: tokyo), fuseau: tokyo),
      Self.quiz.duJour(jour("2027-01-01"), fuseau: paris), "le jour du téléphone, pas celui de Paris")
  }

  func testPointsEtPartage() throws {
    for p in try fixture().parties {
      let score = rules.scorer(p.questions.map { Self.quiz.questions[$0] }, p.reponses)
      XCTAssertEqual(score.justes, p.justes)
      XCTAssertEqual(score.points, p.points)
      XCTAssertEqual(score.detail.map(\.bonus), p.bonus)
      XCTAssertEqual(rules.verdict(justes: p.justes), p.verdict)
      XCTAssertEqual(rules.textePartage(score, jour: jour("2027-01-01"), fuseau: paris), p.partage)
    }
  }

  func testPartieLibre() {
    for seed in UInt64(1)...100 {
      var rng = SeededRNG(state: seed)
      let qs = Self.quiz.libre(content.quiz, using: &rng)
      XCTAssertEqual(qs.map(\.niveau), [1, 1, 2, 2, 3, 3])
      XCTAssertEqual(Set(qs.map(\.theme)).count, 6)
      XCTAssertEqual(Set(qs.map(\.prenom)).count, 6)
    }
  }

  func question(_ niveau: Int) -> QuizQuestion {
    QuizQuestion(theme: "t", niveau: niveau, texte: "?", choix: ["a", "b", "c", "d"], bonne: 2, anecdote: "", prenom: nil)
  }

  func testPartieADeux() {
    var game = QuizGame(joueurs: ["Ana", "Bob"], questions: [question(1), question(3)])
    game.suite()
    XCTAssertEqual(game.manche, 0, "pas de suite sans réponse")
    game.repondre(2)
    XCTAssertFalse(game.revelee, "on attend le deuxième joueur")
    XCTAssertEqual(game.joueur, 1)
    game.repondre(0)
    XCTAssertTrue(game.revelee)
    game.repondre(2)
    XCTAssertEqual(game.reponses, [[2], [0]], "réponse affichée : trop tard")
    game.suite()
    XCTAssertEqual(game.joueur, 0)
    XCTAssertTrue(game.derniere)
    game.repondre(2)
    game.repondre(2)
    XCTAssertFalse(game.finie)
    game.suite()
    XCTAssertTrue(game.finie)
    XCTAssertEqual(game.reponses.map { rules.scorer(game.questions, $0).points }, [2100, 1500])
  }

  func testRepriseDuQuizDuJour() {
    let qs = [question(1), question(2)]
    var game = QuizGame(joueurs: [""], questions: qs, jour: .now, dejaDites: [2])
    XCTAssertEqual(game.manche, 1)
    XCTAssertFalse(game.revelee)
    game.repondre(9)
    XCTAssertEqual(game.reponses, [[2]], "choix inconnu ignoré")
  }

  func testWidgetPrenomDuJour() throws {
    let url = SharedFixturesTests.root.appendingPathComponent("data/widget.json")
    let data = try WidgetData.load(from: url)
    XCTAssertEqual(data.prenoms.count, 366)
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = paris
    let d1 = jour("2026-12-21", heure: 9)
    XCTAssertEqual(data.prenomDuJour(d1, calendar: cal), data.prenomDuJour(jour("2026-12-21", heure: 23), calendar: cal), "stable dans la journée")
    XCTAssertNotEqual(data.prenomDuJour(d1, calendar: cal), data.prenomDuJour(jour("2026-12-22", heure: 9), calendar: cal))
    XCTAssertEqual(data.prenomDuJour(jour("2027-01-01", heure: 9), calendar: cal), data.prenoms.first)
  }
}
