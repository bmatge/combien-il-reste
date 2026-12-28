import CombienKit
import Foundation
import Observation

/// Partie en cours (`QuizGame`, dans CombienKit), et ce que l'écran doit signaler.
@MainActor
@Observable
final class QuizModel {
  private(set) var game: QuizGame?
  /// Incrémentés pour déclencher le retour haptique.
  private(set) var goodAnswers = 0
  private(set) var badAnswers = 0
  /// Vrai si la partie qui vient de finir bat le record.
  private(set) var isNewRecord = false
  /// Noms saisis, gardés d'une partie à l'autre. Un seul : on joue sans nom.
  var noms = [""]

  /// Quiz du jour ; reprend où il en était s'il a été interrompu.
  func jouerDuJour(_ app: AppModel) {
    let jour = Horloge.now
    let commence = app.progress.progress.quizDuJour(on: jour)
    guard let questions = app.quiz?.duJour(jour), !questions.isEmpty, commence?.fini != true else { return }
    isNewRecord = false
    game = QuizGame(joueurs: [""], questions: questions, jour: jour, dejaDites: commence?.reponses ?? [])
  }

  func jouerLibre(_ app: AppModel) {
    var rng = SystemRandomNumberGenerator()
    let quiz = app.content.quiz
    guard let questions = app.quiz?.libre(quiz, using: &rng), !questions.isEmpty else { return }
    let joueurs = noms.enumerated().map { i, nom in
      let nom = nom.trimmingCharacters(in: .whitespaces)
      return nom.isEmpty ? Format.fill(quiz.textes.joueur, ["n": String(i + 1)]) : nom
    }
    isNewRecord = false
    game = QuizGame(joueurs: joueurs, questions: questions)
  }

  func repondre(_ choix: Int, _ app: AppModel) {
    guard var g = game, !g.revelee else { return }
    g.repondre(choix)
    game = g
    if let jour = g.jour {
      // La dernière réponse termine le quiz, même si l'app est fermée avant l'écran de résultat
      let justes = g.reponses[0].count == g.questions.count ? app.rules.scorer(g.questions, g.reponses[0]).justes : nil
      app.progress.quizDuJour(g.reponses[0], justes: justes, on: jour)
    }
    guard g.revelee else { return }
    if g.reponses.contains(where: { $0[g.manche] == g.question.bonne }) { goodAnswers += 1 } else { badAnswers += 1 }
  }

  func suite(_ app: AppModel) {
    game?.suite()
    guard let g = game, g.finie, g.jour == nil else { return }
    isNewRecord = app.progress.quizFinished(score: app.rules.scorer(g.questions, g.reponses[0]).points, players: g.joueurs.count)
    if isNewRecord { goodAnswers += 1 }
  }

  func quitter() { game = nil }
}
