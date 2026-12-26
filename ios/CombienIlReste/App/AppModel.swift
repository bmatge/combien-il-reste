import CombienKit
import Foundation
import Observation
import UserNotifications

/// État global : contenus partagés, base embarquée, onglet courant, liens profonds.
@MainActor
@Observable
final class AppModel {
  enum Tab: Hashable { case consulter, quiz, progres }

  let content: Content
  let rules: Rules
  let store: StatsStore?
  let loadError: String?
  let progress: ProgressStore
  /// Prénoms du widget : sert au prénom du jour, au défi et au tirage au hasard.
  let widgetData: WidgetData?
  /// Fêtes des contacts : nil si le calendrier embarqué est illisible.
  let fetes: FetesModel?
  /// Annonces « Un de moins ».
  let annonces = AnnoncesModel()
  private let notificationTaps = NotificationTaps()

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
    self.progress = ProgressStore(badges: content.badges)
    self.widgetData = bundle.url(forResource: "widget", withExtension: "json").flatMap { try? WidgetData.load(from: $0) }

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
    self.fetes = bundle.url(forResource: "fetes", withExtension: "json")
      .flatMap { try? FeteCalendar.load(from: $0) }
      .map { [store] in FetesModel(calendrier: $0, textes: content.notifications, store: store) }
    // Avant la fin du lancement, pour recevoir l'appui qui a ouvert l'app.
    notificationTaps.onPrenom = { [weak self] prenom in
      self?.show(prenom)
      Task { await self?.annonces.actualiser(force: true) }
    }
    UNUserNotificationCenter.current().delegate = notificationTaps

    #if DEBUG
    // Captures d'écran et tests : `-prenom GERARD` ouvre directement une fiche,
    // `-onglet quiz` l'onglet Quiz.
    pendingPrenom = UserDefaults.standard.string(forKey: "prenom")
    switch UserDefaults.standard.string(forKey: "onglet") {
    case "quiz": tab = .quiz
    case "progres": tab = .progres
    default: break
    }
    #endif
  }

  /// Ouvre la fiche d'un prénom depuis n'importe quel onglet.
  func show(_ prenom: String) {
    tab = .consulter
    pendingPrenom = prenom
  }

  /// `combien://prenom/GERARD`
  func open(_ url: URL) {
    guard url.scheme == "combien", url.host == "prenom" else { return }
    let prenom = url.lastPathComponent.removingPercentEncoding ?? url.lastPathComponent
    guard !prenom.isEmpty, prenom != "/" else { return }
    show(prenom)
  }
}
