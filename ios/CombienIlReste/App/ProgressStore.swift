import CombienKit
import Foundation
import Observation

/// Progression du joueur, persistée dans UserDefaults. Détecte les badges
/// nouvellement débloqués pour les annoncer.
@MainActor
@Observable
final class ProgressStore {
  private(set) var progress: Progression
  /// Badge à annoncer (bandeau), s'il y en a un.
  var announced: Content.Badge?

  private let badges: [Content.Badge]
  private let defaults: UserDefaults
  private static let key = "progress.v1"
  private var queue: [Content.Badge] = []

  /// Vrai si l'app a déjà servi, dès la 1.0.
  static func existe(dans defaults: UserDefaults = .standard) -> Bool { defaults.data(forKey: key) != nil }

  init(badges: [Content.Badge], defaults: UserDefaults = .standard) {
    self.badges = badges
    self.defaults = defaults
    #if DEBUG
    // Tests d'interface : `-reset YES` repart d'une progression vierge.
    if defaults.bool(forKey: "reset") { defaults.removeObject(forKey: Self.key) }
    #endif
    if let data = defaults.data(forKey: Self.key), let saved = try? JSONDecoder().decode(Progression.self, from: data) {
      progress = saved
    } else {
      progress = Progression()
    }
  }

  /// Applique un changement, sauvegarde, et met en file les badges gagnés.
  private func update(_ change: (inout Progression) -> Void) {
    let before = progress.unlocked(in: badges)
    change(&progress)
    if let data = try? JSONEncoder().encode(progress) { defaults.set(data, forKey: Self.key) }
    let gained = progress.unlocked(in: badges).subtracting(before)
    queue.append(contentsOf: badges.filter { gained.contains($0.id) })
    showNext()
  }

  private func showNext() {
    guard announced == nil, !queue.isEmpty else { return }
    announced = queue.removeFirst()
    Task {
      try? await Task.sleep(for: .seconds(2.8))
      announced = nil
      try? await Task.sleep(for: .milliseconds(350))
      showNext()
    }
  }

  func consulted(_ stats: PrenomStats, rules: Rules) {
    let statut = stats.statutAffiche.map(Rules.statusLabel)
    let hasEgg = rules.easterEgg(prenom: stats.prenom, stats: stats) != nil
    update { $0.recordConsultation(prenom: stats.prenom, statut: statut, hasEgg: hasEgg) }
  }

  /// `justes` : nil tant que le quiz n'est pas terminé.
  func quizDuJour(_ reponses: [Int], justes: Int?, on jour: Date) {
    update { $0.recordQuizDuJour(reponses, justes: justes, on: jour) }
  }

  /// Renvoie vrai si c'est un nouveau record en partie libre.
  func quizFinished(score: Int, players: Int) -> Bool {
    var isRecord = false
    update { isRecord = $0.recordQuiz(score: score, players: players) }
    return isRecord
  }
}
