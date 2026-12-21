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

  func testYearChoices() {
    var rng = SeededRNG(state: 42)
    for _ in 0..<200 {
      let choices = QuizBuilder.yearChoices(correct: 2010, maxOffset: 8, using: &rng)
      XCTAssertEqual(choices.count, 4)
      XCTAssertEqual(Set(choices).count, 4)
      XCTAssertTrue(choices.contains(2010))
      XCTAssertTrue(choices.allSatisfy { abs($0 - 2010) <= 8 })
    }
  }

  func testYearChoicesNeverInTheFuture() {
    var rng = SeededRNG(state: 7)
    for correct in [2026, 2025, 2024, 2020] {
      for maxOffset in [1, 2, 8] {
        for _ in 0..<200 {
          let choices = QuizBuilder.yearChoices(correct: correct, maxOffset: maxOffset, latest: 2026, using: &rng)
          XCTAssertEqual(Set(choices).count, 4)
          XCTAssertTrue(choices.contains(correct))
          XCTAssertTrue(choices.allSatisfy { $0 <= 2026 }, "année future proposée : \(choices)")
        }
      }
    }
  }

  func testBuildQuestions() async throws {
    let size = (try? FileManager.default.attributesOfItem(atPath: SharedFixturesTests.statsDB.path)[.size] as? Int) ?? 0
    try XCTSkipIf(size < 1_000_000, "data/stats.db absente ou pointeur LFS")
    let store = try StatsStore(url: SharedFixturesTests.statsDB)

    for seed in UInt64(1)...20 {
      var rng = SeededRNG(state: seed)
      let questions = await QuizBuilder.build(content: content, using: &rng) { try? await store.stats(for: $0) }
      XCTAssertEqual(questions.count, content.quiz.rounds)
      var estimates = 0
      var qcms = 0
      for q in questions {
        switch q.kind {
        case .estimate(let prenom, let actual):
          estimates += 1
          XCTAssertGreaterThan(actual, content.quiz.vivantsMin)
          XCTAssertTrue(q.question.contains(prenom))
        case .qcm(_, _, let correct, let choices, let explanation):
          qcms += 1
          XCTAssertTrue(choices.contains(correct))
          XCTAssertTrue(explanation.contains(String(correct)))
        }
      }
      XCTAssertEqual(estimates, content.quiz.nbCommuns + content.quiz.nbRares)
      XCTAssertEqual(qcms, content.quiz.nbCelebrites)
    }
  }

  func testGameFlowTwoPlayers() {
    var game = QuizGame(rules: rules)
    XCTAssertEqual(game.phase, .setup)

    let questions = [
      QuizQuestion(question: "Combien de Yvette ?", kind: .estimate(prenom: "Yvette", actual: 100)),
      QuizQuestion(question: "Quelle année ?", kind: .qcm(subtitle: nil, image: nil, correct: 2010, choices: [2008, 2010, 2012, 2015], explanation: "")),
    ]
    game.start(players: ["Ana", "Bob"], questions: questions)
    XCTAssertEqual(game.phase, .round)
    XCTAssertEqual(game.currentPlayer, 0)

    game.answer(100)
    XCTAssertEqual(game.phase, .round, "on attend le deuxième joueur")
    XCTAssertEqual(game.currentPlayer, 1)
    game.answer(1000)
    XCTAssertEqual(game.phase, .reveal)
    XCTAssertEqual(game.roundResults, [QuizResult(guess: 100, score: 1000), QuizResult(guess: 1000, score: 135)])
    XCTAssertEqual(game.scores, [1000, 135])
    XCTAssertFalse(game.isLastRound)

    game.next()
    XCTAssertEqual(game.phase, .round)
    XCTAssertEqual(game.currentPlayer, 0)
    game.answer(2012)
    game.answer(2010)
    XCTAssertEqual(game.phase, .reveal)
    XCTAssertEqual(game.scores, [1000, 1135])
    XCTAssertTrue(game.isLastRound)

    game.next()
    XCTAssertEqual(game.phase, .final)
    XCTAssertEqual(game.ranking.map(\.name), ["Bob", "Ana"])

    game.restart()
    XCTAssertEqual(game.phase, .setup)
    XCTAssertTrue(game.players.isEmpty)
  }

  func testWidgetPrenomDuJour() throws {
    let url = SharedFixturesTests.root.appendingPathComponent("data/widget.json")
    let data = try WidgetData.load(from: url)
    XCTAssertEqual(data.prenoms.count, 366)
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(identifier: "Europe/Paris")!
    let d1 = cal.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 9))!
    let d2 = cal.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 23))!
    let d3 = cal.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 9))!
    XCTAssertEqual(data.prenomDuJour(d1, calendar: cal), data.prenomDuJour(d2, calendar: cal), "stable dans la journée")
    XCTAssertNotEqual(data.prenomDuJour(d1, calendar: cal), data.prenomDuJour(d3, calendar: cal))
    let jan1 = cal.date(from: DateComponents(year: 2027, month: 1, day: 1, hour: 9))!
    XCTAssertEqual(data.prenomDuJour(jan1, calendar: cal), data.prenoms.first)
  }
}
