import CombienKit
import Foundation
import Observation

/// Enveloppe observable de la partie (`QuizGame`, dans CombienKit).
@MainActor
@Observable
final class QuizModel {
  private(set) var game: QuizGame
  private(set) var loading = false
  /// Incrémentés pour déclencher le retour haptique.
  private(set) var goodAnswers = 0
  private(set) var badAnswers = 0
  /// Vrai si la partie qui vient de finir bat le record solo.
  private(set) var isNewRecord = false

  init(rules: Rules) {
    game = QuizGame(rules: rules)
  }

  func start(players: [String], content: Content, store: StatsStore?) async {
    guard let store, !loading else { return }
    loading = true
    var rng = SystemRandomNumberGenerator()
    let questions = await QuizBuilder.build(content: content, using: &rng) { try? await store.stats(for: $0) }
    game.start(players: players, questions: questions)
    loading = false
  }

  func answer(_ value: Int) {
    if let q = game.question, case .qcm(_, _, let correct, _, _) = q.kind {
      if value == correct { goodAnswers += 1 } else { badAnswers += 1 }
    }
    game.answer(value)
    if game.phase == .reveal, let q = game.question, case .estimate = q.kind {
      // Estimation : retour haptique selon le meilleur score du round
      let best = game.roundResults?.map(\.score).max() ?? 0
      if best >= 400 { goodAnswers += 1 } else { badAnswers += 1 }
    }
  }

  func next(progress: ProgressStore) {
    game.next()
    if game.phase == .final {
      isNewRecord = progress.quizFinished(score: game.scores.first ?? 0, players: game.players.count)
      if isNewRecord { goodAnswers += 1 }
    }
  }

  func restart() {
    isNewRecord = false
    game.restart()
  }
}
