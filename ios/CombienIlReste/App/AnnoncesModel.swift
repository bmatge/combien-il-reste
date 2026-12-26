import CloudKit
import CombienKit
import Observation
import UIKit
import UserNotifications

/// « Un de moins » : annonces de la base publique CloudKit, poussées par Apple aux abonnés.
/// La lecture ne demande pas de compte iCloud ; l'abonnement, si.
@MainActor
@Observable
final class AnnoncesModel {
  enum Probleme { case notificationsRefusees, sansCompte, echec }

  private(set) var liste: [Annonce] = []
  /// Choix fait sur cet appareil.
  private(set) var abonne: Bool
  private(set) var enCours = false
  private(set) var probleme: Probleme?

  private let defaults: UserDefaults
  private var derniereLecture = Date.distantPast
  private static let cle = "annonces.abonne"
  private static let type = "Annonce"
  private static let abonnement = "un-de-moins"
  private static let cache = URL.applicationSupportDirectory.appending(path: "annonces.json")
  /// Créé au premier accès au réseau : sans les droits iCloud, CloudKit arrête l'app.
  @ObservationIgnored private lazy var base =
    CKContainer(identifier: "iCloud." + (Bundle.main.bundleIdentifier ?? "")).publicCloudDatabase

  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
    #if DEBUG
    if defaults.bool(forKey: "reset") { defaults.removeObject(forKey: Self.cle) }
    #endif
    abonne = defaults.bool(forKey: Self.cle)
    if let simulees = Self.simulees {
      liste = simulees
    } else if let data = try? Data(contentsOf: Self.cache) {
      liste = (try? JSONDecoder().decode([Annonce].self, from: data)) ?? []
    }
  }

  /// À l'ouverture de l'app, au plus toutes les 15 minutes, et à l'appui sur une annonce.
  /// Sans réseau, la dernière liste lue reste affichée.
  func actualiser(force: Bool = false) async {
    if abonne, Self.simulees == nil {
      let refusees = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied
      probleme = refusees ? .notificationsRefusees : nil
    }
    guard Self.simulees == nil, force || Date.now.timeIntervalSince(derniereLecture) > 15 * 60 else { return }
    derniereLecture = .now
    let requete = CKQuery(recordType: Self.type, predicate: NSPredicate(value: true))
    requete.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
    if let lus = try? await base.records(matching: requete, resultsLimit: 200).matchResults {
      liste = lus.compactMap { id, r in (try? r.get()).map { Self.annonce(id, $0) } }
      try? FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
      try? JSONEncoder().encode(liste).write(to: Self.cache, options: .atomic)
    } else {
      derniereLecture = .distantPast
    }
    if abonne {
      UIApplication.shared.registerForRemoteNotifications()
      // L'abonnement appartient au compte iCloud : un autre appareil a pu le retirer.
      try? await creerAbonnement()
    }
  }

  func abonner(_ oui: Bool) async {
    guard !enCours else { return }
    enCours = true
    probleme = nil
    abonne = oui
    defer {
      enCours = false
      defaults.set(abonne, forKey: Self.cle)
    }
    guard Self.simulees == nil else { return }
    guard oui else {
      // Cet appareil d'abord : il ne reçoit plus rien, même si iCloud ne répond pas.
      UIApplication.shared.unregisterForRemoteNotifications()
      _ = try? await base.deleteSubscription(withID: Self.abonnement)
      return
    }
    do {
      guard try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) else {
        return refuser(.notificationsRefusees)
      }
      UIApplication.shared.registerForRemoteNotifications()
      try await creerAbonnement()
    } catch let erreur as CKError where erreur.code == .notAuthenticated {
      refuser(.sansCompte)
    } catch {
      refuser(.echec)
    }
  }

  private func refuser(_ p: Probleme) {
    abonne = false
    probleme = p
  }

  private func creerAbonnement() async throws {
    let existants = try await base.allSubscriptions().map(\.subscriptionID)
    guard !existants.contains(Self.abonnement) else { return }
    let s = CKQuerySubscription(
      recordType: Self.type, predicate: NSPredicate(value: true),
      subscriptionID: Self.abonnement, options: .firesOnRecordCreation)
    let info = CKSubscription.NotificationInfo()
    info.titleLocalizationKey = "ANNONCE_TITRE"
    info.titleLocalizationArgs = ["titre"]
    info.alertLocalizationKey = "ANNONCE_TEXTE"
    info.alertLocalizationArgs = ["texte"]
    info.desiredKeys = ["prenom"]
    info.soundName = "default"
    s.notificationInfo = info
    _ = try await base.save(s)
    // Abonnement de l'essai du 26/12/2026 : il ferait arriver chaque annonce deux fois.
    if existants.contains("annonces") { _ = try? await base.deleteSubscription(withID: "annonces") }
  }

  private static func annonce(_ id: CKRecord.ID, _ r: CKRecord) -> Annonce {
    func champ(_ nom: String) -> String? { r[nom] as? String }
    return Annonce(
      id: id.recordName, titre: champ("titre") ?? "", texte: champ("texte") ?? "", prenom: champ("prenom"),
      nom: champ("nom"), profession: champ("profession"), naissance: champ("naissance"), deces: champ("deces"),
      url: champ("url"))
  }

  /// Annonce désignée par une notification.
  struct Recue: Sendable {
    let id: String
    let prenom: String?

    init?(_ infos: [AnyHashable: Any]) {
      guard let n = CKNotification(fromRemoteNotificationDictionary: infos) as? CKQueryNotification,
            let id = n.recordID?.recordName else { return nil }
      self.id = id
      prenom = (n.recordFields?["prenom"] as? String).map(Format.normalize).flatMap { $0.isEmpty ? nil : $0 }
    }
  }

  /// Prénom d'une annonce reçue : celui de la notification, sinon celui de l'enregistrement.
  func prenom(de recue: Recue) async -> String? {
    if let prenom = recue.prenom { return prenom }
    if !liste.contains(where: { $0.id == recue.id }) { await actualiser(force: true) }
    return liste.first { $0.id == recue.id }?.prenom
  }

  /// En Debug, `-annonces YES` remplace CloudKit par une annonce fictive (tests et captures).
  private static var simulees: [Annonce]? {
    #if DEBUG
    guard UserDefaults.standard.bool(forKey: "annonces") else { return nil }
    return [Annonce(
      id: "essai", titre: "Un Gérard de moins", texte: "Essai", prenom: "GERARD", nom: "Gérard Exemple",
      profession: "Acteur", naissance: "1941-03-12", deces: "2026-12-26", url: "https://fr.wikipedia.org")]
    #else
    return nil
    #endif
  }
}
