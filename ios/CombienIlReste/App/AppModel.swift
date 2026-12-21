import CombienKit
import Foundation
import Observation

/// État global : contenus partagés, base embarquée, onglet courant, liens profonds.
@MainActor
@Observable
final class AppModel {
  enum Tab: Hashable { case consulter, quiz }

  let content: Content
  let rules: Rules
  let store: StatsStore?
  let loadError: String?

  var tab: Tab = .consulter
  /// Prénom demandé par un lien profond (`combien://prenom/GERARD`), à consommer par l'écran Consulter.
  var pendingPrenom: String?

  init(bundle: Bundle = .main) {
    // Les contenus sont embarqués : leur absence est une erreur de build, pas d'exécution.
    guard let contentURL = bundle.url(forResource: "content.fr", withExtension: "json"),
          let content = try? Content.load(from: contentURL)
    else {
      fatalError("content.fr.json absent ou invalide dans le bundle")
    }
    self.content = content
    self.rules = Rules(content: content)

    do {
      guard let dbURL = bundle.url(forResource: "stats", withExtension: "db") else {
        throw StatsStore.StoreError.open("stats.db absent du bundle")
      }
      store = try StatsStore(url: dbURL)
      loadError = nil
    } catch {
      store = nil
      loadError = String(describing: error)
    }

    #if DEBUG
    // Captures d'écran et tests : `-prenom GERARD` ouvre directement une fiche,
    // `-onglet quiz` l'onglet Quiz.
    pendingPrenom = UserDefaults.standard.string(forKey: "prenom")
    if UserDefaults.standard.string(forKey: "onglet") == "quiz" { tab = .quiz }
    #endif
  }

  /// `combien://prenom/GERARD`
  func open(_ url: URL) {
    guard url.scheme == "combien", url.host == "prenom" else { return }
    let prenom = url.lastPathComponent.removingPercentEncoding ?? url.lastPathComponent
    guard !prenom.isEmpty, prenom != "/" else { return }
    tab = .consulter
    pendingPrenom = prenom
  }
}
