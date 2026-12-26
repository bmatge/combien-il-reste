import BackgroundTasks
import CombienKit
import Contacts
import Foundation
import Observation
import UserNotifications

/// Fêtes des contacts : réglages, lecture des contacts et notifications locales.
/// Aucun accès réseau : les prénoms restent sur l'appareil.
@MainActor
@Observable
final class FetesModel {
  enum Acces { case inconnu, refuse, limite, complet }

  private(set) var reglages: FetesReglages
  private(set) var accesContacts = Acces.inconnu
  private(set) var notificationsRefusees = false
  /// Tous les prénoms rapprochés, exclus compris (écran de réglage).
  private(set) var prenoms: [PrenomFete] = []
  private(set) var sansFete = 0
  private(set) var jours: [JourDeFete] = []

  let calendrier: FeteCalendar
  private let planner: FetesPlanner
  private let textes: Content.Notifications
  private let store: StatsStore?
  private let defaults: UserDefaults
  private let centre = UNUserNotificationCenter.current()
  private var contacts: [ContactPrenom] = []
  /// Dernière planification lancée : elles s'enchaînent, sans se chevaucher.
  private var planification: Task<Void, Never>?

  private static let cle = "fetes.v1"
  private nonisolated static let prefixe = "fete-"
  nonisolated static let tacheDeFond = (Bundle.main.bundleIdentifier ?? "") + ".fetes"

  init(calendrier: FeteCalendar, textes: Content.Notifications, store: StatsStore?, defaults: UserDefaults = .standard) {
    self.calendrier = calendrier
    self.planner = FetesPlanner(calendrier: calendrier)
    self.textes = textes
    self.store = store
    self.defaults = defaults
    #if DEBUG
    if defaults.bool(forKey: "reset") { defaults.removeObject(forKey: Self.cle) }
    #endif
    reglages = defaults.data(forKey: Self.cle).flatMap { try? JSONDecoder().decode(FetesReglages.self, from: $0) }
      ?? FetesReglages()
  }

  // MARK: Réglages

  /// Première activation : c'est ici, et jamais au lancement, que les autorisations sont demandées.
  func activer(_ active: Bool) async {
    modifier { $0.active = active }
    guard active else { return }
    _ = try? await centre.requestAuthorization(options: [.alert, .sound])
    if Self.contactsSimules == nil, CNContactStore.authorizationStatus(for: .contacts) == .notDetermined {
      _ = try? await CNContactStore().requestAccess(for: .contacts)
    }
    await actualiser()
  }

  /// Enregistre un choix et replanifie, sans relire les contacts.
  func modifier(_ change: (inout FetesReglages) -> Void) {
    change(&reglages)
    if let data = try? JSONEncoder().encode(reglages) { defaults.set(data, forKey: Self.cle) }
    recalculer()
  }

  func estExclu(_ p: PrenomFete) -> Bool {
    if p.lien == .composee { return !reglages.composesConfirmes.contains(p.cle) }
    return reglages.prenomsExclus.contains(p.cle)
  }

  func feter(_ p: PrenomFete, _ oui: Bool) {
    modifier {
      if p.lien == .composee {
        if oui { $0.composesConfirmes.insert(p.cle) } else { $0.composesConfirmes.remove(p.cle) }
      } else {
        if oui { $0.prenomsExclus.remove(p.cle) } else { $0.prenomsExclus.insert(p.cle) }
      }
    }
  }

  // MARK: Actualisation

  /// Relit autorisations et contacts, puis replanifie : à l'ouverture, quand les
  /// contacts changent et en tâche de fond.
  func actualiser() async {
    guard reglages.active else { return }
    let statut = await centre.notificationSettings().authorizationStatus
    notificationsRefusees = statut == .denied
    accesContacts = Self.acces()
    switch accesContacts {
    case .complet, .limite:
      // En cas d'échec de lecture (appareil verrouillé), garder le plan existant.
      guard let lus = await Self.lireContacts() else { return }
      contacts = lus
    case .refuse, .inconnu:
      contacts = []
    }
    recalculer()
    await planification?.value
  }

  private func recalculer() {
    (prenoms, sansFete) = planner.rapprocher(contacts, reglages)
    jours = reglages.active ? planner.planifier(prenoms, reglages, depuis: Horloge.now) : []
    let precedente = planification
    precedente?.cancel()
    planification = Task { [jours, reglages] in
      await precedente?.value
      guard !Task.isCancelled else { return }
      await programmer(jours, heure: reglages.heure, minute: reglages.minute)
    }
  }

  /// Remplace toutes les notifications de fête en attente.
  private func programmer(_ jours: [JourDeFete], heure: Int, minute: Int) async {
    var vivants: [String: Int] = [:]
    for cle in Set(jours.flatMap { $0.prenoms.map(\.fete.cle) }) {
      vivants[cle] = (try? await store?.stats(for: cle))?.vivants
    }
    let anciennes = await centre.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(Self.prefixe) }
    guard !Task.isCancelled else { return }
    centre.removePendingNotificationRequests(withIdentifiers: anciennes)
    for jour in jours {
      guard !Task.isCancelled else { return }
      let message = FeteMessage(jour, vivants: vivants, textes: textes.message)
      let contenu = UNMutableNotificationContent()
      contenu.title = message.titre
      contenu.body = message.corps
      contenu.sound = .default
      contenu.userInfo = [NotificationTaps.prenom: jour.prenoms[0].fete.cle]
      // Sans fuseau : 9 h à l'heure locale, changement d'heure et voyages compris.
      let quand = DateComponents(
        calendar: Calendar(identifier: .gregorian), year: jour.annee, month: jour.mois, day: jour.jour, hour: heure, minute: minute)
      try? await centre.add(UNNotificationRequest(
        identifier: Self.prefixe + jour.id, content: contenu,
        trigger: UNCalendarNotificationTrigger(dateMatching: quand, repeats: false)))
    }
  }

  func demanderTacheDeFond() {
    guard reglages.active else { return }
    let demande = BGAppRefreshTaskRequest(identifier: Self.tacheDeFond)
    demande.earliestBeginDate = .now.addingTimeInterval(24 * 3600)
    try? BGTaskScheduler.shared.submit(demande)
  }

  // MARK: Contacts

  private static func acces() -> Acces {
    if contactsSimules != nil { return .complet }
    let statut = CNContactStore.authorizationStatus(for: .contacts)
    if #available(iOS 18.0, *), statut == .limited { return .limite }
    switch statut {
    case .authorized: return .complet
    case .notDetermined: return .inconnu
    default: return .refuse
    }
  }

  /// Prénoms et surnoms seulement. nil si la lecture échoue.
  private nonisolated static func lireContacts() async -> [ContactPrenom]? {
    if let contactsSimules { return contactsSimules }
    return await Task.detached {
      let demande = CNContactFetchRequest(keysToFetch: [CNContactGivenNameKey, CNContactNicknameKey] as [CNKeyDescriptor])
      var out: [ContactPrenom] = []
      do {
        try CNContactStore().enumerateContacts(with: demande) { c, _ in
          guard !c.givenName.isEmpty || !c.nickname.isEmpty else { return }
          out.append(ContactPrenom(id: c.identifier, prenom: c.givenName, surnom: c.nickname))
        }
      } catch {
        return nil
      }
      return out
    }.value
  }

  /// En Debug, `-contacts "Philippe,Cathy"` remplace le carnet (tests et captures).
  private nonisolated static var contactsSimules: [ContactPrenom]? {
    #if DEBUG
    return UserDefaults.standard.string(forKey: "contacts")?.split(separator: ",").enumerated()
      .map { ContactPrenom(id: "simule-\($0.offset)", prenom: String($0.element)) }
    #else
    return nil
    #endif
  }
}

/// Appui sur une notification : ouvre la fiche du prénom fêté ou annoncé.
///
/// Variantes à `completionHandler` : avec les variantes `async`, la réponse part d'un fil
/// secondaire et UIKit arrête l'app.
final class NotificationTaps: NSObject, UNUserNotificationCenterDelegate {
  static let prenom = "prenom"
  @MainActor var onPrenom: ((String) -> Void)?
  @MainActor var onAnnonce: ((AnnoncesModel.Recue) -> Void)?

  func userNotificationCenter(
    _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    let infos = response.notification.request.content.userInfo
    let prenom = infos[Self.prenom] as? String
    let annonce = AnnoncesModel.Recue(infos)
    DispatchQueue.main.async {
      if let prenom { self.onPrenom?(prenom) } else if let annonce { self.onAnnonce?(annonce) }
      completionHandler()
    }
  }

  func userNotificationCenter(
    _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    completionHandler([.banner, .list, .sound])
  }
}
