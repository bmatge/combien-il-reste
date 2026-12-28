import CombienKit
import Foundation
import Observation
import UIKit
import UserNotifications

/// État global : contenus partagés, base embarquée, onglet courant, liens profonds.
@MainActor
@Observable
final class AppModel {
  enum Tab: Hashable { case consulter, duel, quiz, progres }

  let content: Content
  let rules: Rules
  let store: StatsStore?
  let loadError: String?
  let progress: ProgressStore
  /// Questions du quiz ; nil si le fichier embarqué est illisible.
  let quiz: QuizData?
  /// Prénoms du widget : sert au prénom du jour et au tirage au hasard.
  let widgetData: WidgetData?
  /// Fêtes des contacts : nil si le calendrier embarqué est illisible.
  let fetes: FetesModel?
  /// Annonces « Un de moins ».
  let annonces = AnnoncesModel()
  private let notificationTaps = NotificationTaps()

  /// Écran de présentation de la 1.2, montré une seule fois.
  enum Presentation { case bienvenue, nouveautes }
  private(set) var presentation: Presentation?
  private static let clePresentation = "nouveautes.1.2"

  var tab: Tab = .consulter
  /// Prénom demandé par un lien profond (`combien://prenom/GERARD`), à consommer par l'écran Consulter.
  var pendingPrenom: String?
  struct DuelDemande: Equatable { let premier: String; let second: String? }
  /// Duel demandé par une fiche ou un lien, à consommer par l'écran Duel.
  var duelDemande: DuelDemande?
  /// Quiz du jour demandé depuis l'accueil, à consommer par l'écran Quiz.
  var quizDemande = false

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
    self.quiz = bundle.url(forResource: "quiz", withExtension: "json").flatMap { try? QuizData.load(from: $0) }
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
    #if DEBUG
    // `-reset YES` simule une première installation ; `-nouveautes.1.2 YES` ou `NO` force « déjà vu » ou « à voir ».
    if UserDefaults.standard.bool(forKey: "reset") { [Self.clePresentation, "nouveautes.1.1"].forEach(UserDefaults.standard.removeObject) }
    #endif
    if !UserDefaults.standard.bool(forKey: Self.clePresentation) {
      // Sans progression, l'app n'a jamais servi : rien n'y est « nouveau ».
      let dejaVenu = ProgressStore.existe() || UserDefaults.standard.bool(forKey: "nouveautes.1.1")
      presentation = dejaVenu ? .nouveautes : .bienvenue
    }
    // Avant la fin du lancement, pour recevoir l'appui qui a ouvert l'app.
    notificationTaps.onPrenom = { [weak self] in self?.show($0) }
    notificationTaps.onAnnonce = { [weak self] recue in
      Task {
        if let prenom = await self?.annonces.prenom(de: recue) { self?.show(prenom) }
        await self?.annonces.actualiser(force: true)
      }
    }
    UNUserNotificationCenter.current().delegate = notificationTaps

    #if DEBUG
    // Captures d'écran et tests : `-prenom GERARD` ouvre directement une fiche,
    // `-onglet quiz` l'onglet Quiz.
    pendingPrenom = UserDefaults.standard.string(forKey: "prenom")
    switch UserDefaults.standard.string(forKey: "onglet") {
    case "duel": tab = .duel
    case "quiz": tab = .quiz
    case "progres": tab = .progres
    default: break
    }
    // `-duel KEVIN/GERARD` : un duel.
    if let duel = UserDefaults.standard.string(forKey: "duel") { open(URL(string: "combien://duel/\(duel)")!) }
    if let genre = UserDefaults.standard.string(forKey: "notification") { simulerNotification(genre) }
    #endif
  }

  #if DEBUG
  /// Tests : `-notification fete` ou `annonce` en fait arriver une après le passage en arrière-plan.
  private func simulerNotification(_ genre: String) {
    let contenu = UNMutableNotificationContent()
    contenu.title = "Essai \(genre)"
    contenu.body = "Gérard"
    // « annonce » : forme d'une notification CloudKit, sans le prénom, à retrouver par l'identifiant.
    contenu.userInfo = genre == "fete" ? [NotificationTaps.prenom: "GERARD"] : [
      "ck": ["ce": 2, "cid": "essai", "nid": "essai",
             "qry": ["dbs": 2, "fo": 1, "rid": "essai", "sid": "un-de-moins", "zid": "_defaultZone", "zoid": "_defaultOwner"]],
    ]
    Task {
      let centre = UNUserNotificationCenter.current()
      _ = try? await centre.requestAuthorization(options: [.alert, .sound])
      for await _ in NotificationCenter.default.notifications(named: UIApplication.didEnterBackgroundNotification).map({ _ in }) { break }
      try? await centre.add(UNNotificationRequest(
        identifier: "essai", content: contenu, trigger: UNTimeIntervalNotificationTrigger(timeInterval: 3, repeats: false)))
    }
  }
  #endif

  /// Ouvre la fiche d'un prénom depuis n'importe quel onglet.
  func show(_ prenom: String) {
    tab = .consulter
    pendingPrenom = prenom
  }

  /// Ouvre un duel ; sans second prénom, l'écran de choix prérempli.
  func lancerDuel(_ premier: String, contre second: String? = nil) {
    duelDemande = DuelDemande(premier: premier, second: second)
    tab = .duel
  }

  func lancerQuizDuJour() {
    quizDemande = true
    tab = .quiz
  }

  func presentationVue() {
    presentation = nil
    UserDefaults.standard.set(true, forKey: Self.clePresentation)
  }

  /// `combien://prenom/GERARD` ou `combien://duel/KEVIN/GERARD`
  func open(_ url: URL) {
    guard url.scheme == "combien" else { return }
    let prenoms = url.pathComponents.filter { $0 != "/" }
    switch (url.host, prenoms.count) {
    case ("prenom", 1): show(prenoms[0])
    case ("duel", 1): lancerDuel(prenoms[0])
    case ("duel", 2): lancerDuel(prenoms[0], contre: prenoms[1])
    default: break
    }
  }
}
