import Foundation

/// Calendrier des fêtes : `shared/fetes.json`, généré par `scripts/build_fetes.js`.
public struct FeteCalendar: Decodable, Sendable {
  /// Date usuelle : « 05-03 » → [« Philippe »], avec les accents.
  public let fetes: [String: [String]]
  /// Variante → prénom fêté, clés normalisées : CATHY → CATHERINE.
  public let alias: [String: String]
  /// Autres dates possibles d'un prénom fêté.
  public let autres: [String: [AutreDate]]

  public struct AutreDate: Decodable, Equatable, Sendable {
    public let jour, saint: String
  }

  /// Un prénom fêté et sa date usuelle (« MM-JJ »).
  public struct Fete: Equatable, Sendable {
    public let cle, nom, jour: String
  }

  /// Ce qui relie un prénom à une fête.
  public enum Lien: Equatable, Sendable {
    /// Le prénom a sa propre fête.
    case stricte
    /// Variante ou diminutif : fête du prénom le plus proche.
    case approchante
    /// Première partie d'un prénom composé : à confirmer par l'utilisateur.
    case composee
  }

  public struct Correspondance: Equatable, Sendable {
    public let fete: Fete
    public let lien: Lien
  }

  private let index: [String: Fete]

  private enum CodingKeys: String, CodingKey { case fetes, alias, autres }

  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    fetes = try c.decode([String: [String]].self, forKey: .fetes)
    alias = try c.decode([String: String].self, forKey: .alias)
    autres = try c.decode([String: [AutreDate]].self, forKey: .autres)
    var index: [String: Fete] = [:]
    for (jour, noms) in fetes {
      for nom in noms {
        let cle = Format.normalize(nom)
        index[cle] = Fete(cle: cle, nom: nom, jour: jour)
      }
    }
    self.index = index
  }

  public static func load(from url: URL) throws -> FeteCalendar {
    try JSONDecoder().decode(FeteCalendar.self, from: Data(contentsOf: url))
  }

  public func fete(_ cle: String) -> Fete? { index[cle] }

  /// Clé d'un prénom saisi dans les contacts : celle de l'app, où une espace vaut
  /// un tiret (« Jean Pierre » → JEAN-PIERRE). Ne concerne pas les fichiers de l'Insee.
  public static func cle(_ prenom: String) -> String {
    Format.normalize(prenom)
      .split { $0.isWhitespace || $0 == "-" || $0 == "\u{2011}" || $0 == "\u{2010}" }
      .joined(separator: "-")
  }

  /// Prénom exact, puis variante, puis première partie d'un composé.
  public func correspondance(_ prenom: String) -> Correspondance? {
    let cle = Self.cle(prenom)
    if let directe = directe(cle) { return directe }
    let parties = cle.split(separator: "-")
    guard parties.count > 1, let premiere = directe(String(parties[0])) else { return nil }
    return Correspondance(fete: premiere.fete, lien: .composee)
  }

  private func directe(_ cle: String) -> Correspondance? {
    if let fete = index[cle] { return Correspondance(fete: fete, lien: .stricte) }
    if let cible = alias[cle], let fete = index[cible] { return Correspondance(fete: fete, lien: .approchante) }
    return nil
  }
}

/// Ce que l'app lit d'un contact, et rien d'autre.
public struct ContactPrenom: Equatable, Sendable, Identifiable {
  public let id, prenom, surnom: String

  public init(id: String, prenom: String, surnom: String = "") {
    self.id = id
    self.prenom = prenom
    self.surnom = surnom
  }
}

/// Choix de l'utilisateur, gardés sur l'appareil.
public struct FetesReglages: Codable, Equatable, Sendable {
  public var active = false
  public var heure = 9
  public var minute = 0
  /// Identifiants de contacts à ne pas fêter.
  public var contactsExclus: Set<String> = []
  /// Clés de prénoms (tels qu'écrits dans les contacts) à ne pas fêter.
  public var prenomsExclus: Set<String> = []
  /// Clés de prénoms composés que l'utilisateur veut fêter avec leur première partie.
  public var composesConfirmes: Set<String> = []
  /// Date choisie par prénom fêté, si ce n'est pas l'usuelle.
  public var dates: [String: String] = [:]

  public init() {}
}

/// Les contacts qui portent un même prénom, et la fête qui leur correspond.
public struct PrenomFete: Equatable, Sendable, Identifiable {
  public let cle, nom: String
  public let fete: FeteCalendar.Fete
  public let lien: FeteCalendar.Lien
  /// Date retenue, usuelle ou choisie (« MM-JJ »).
  public let jour: String
  public let contacts: [ContactPrenom]

  public var id: String { cle }
}

/// Une notification : un jour et les prénoms à fêter.
public struct JourDeFete: Equatable, Sendable, Identifiable {
  public let annee, mois, jour: Int
  public let prenoms: [PrenomFete]

  public var id: String { String(format: "%04d-%02d-%02d", annee, mois, jour) }
}

/// Rapproche les contacts du calendrier et planifie les prochaines fêtes.
public struct FetesPlanner: Sendable {
  public let calendrier: FeteCalendar
  /// iOS garde au plus 64 notifications locales en attente.
  public static let maximum = 60

  public init(calendrier: FeteCalendar) {
    self.calendrier = calendrier
  }

  /// Contacts regroupés par prénom, exclusions comprises, et nombre de contacts sans fête.
  public func rapprocher(_ contacts: [ContactPrenom], _ reglages: FetesReglages) -> (prenoms: [PrenomFete], sansFete: Int) {
    var groupes: [String: (nom: String, c: FeteCalendar.Correspondance, contacts: [ContactPrenom])] = [:]
    var sansFete = 0
    for contact in contacts {
      guard let (nom, c) = meilleure(contact) else {
        sansFete += 1
        continue
      }
      let cle = FeteCalendar.cle(nom)
      groupes[cle, default: (nom, c, [])].contacts.append(contact)
    }
    let prenoms = groupes.map { cle, g in
      PrenomFete(cle: cle, nom: g.nom, fete: g.c.fete, lien: g.c.lien, jour: date(g.c.fete, reglages), contacts: g.contacts)
    }
    return (prenoms.sorted { ($0.jour, $0.cle) < ($1.jour, $1.cle) }, sansFete)
  }

  /// Le prénom d'abord ; le surnom seulement si le prénom n'a ni fête ni variante.
  private func meilleure(_ contact: ContactPrenom) -> (String, FeteCalendar.Correspondance)? {
    let essais = [contact.prenom, contact.surnom]
      .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
      .compactMap { nom in calendrier.correspondance(nom).map { (nom, $0) } }
    return essais.first { $0.1.lien != .composee } ?? essais.first
  }

  private func date(_ fete: FeteCalendar.Fete, _ reglages: FetesReglages) -> String {
    guard let choix = reglages.dates[fete.cle],
          calendrier.autres[fete.cle]?.contains(where: { $0.jour == choix }) == true
    else { return fete.jour }
    return choix
  }

  /// Retire les prénoms et contacts exclus, et les composés non confirmés.
  public func aFeter(_ prenoms: [PrenomFete], _ reglages: FetesReglages) -> [PrenomFete] {
    prenoms.compactMap { p in
      if reglages.prenomsExclus.contains(p.cle) { return nil }
      if p.lien == .composee, !reglages.composesConfirmes.contains(p.cle) { return nil }
      let contacts = p.contacts.filter { !reglages.contactsExclus.contains($0.id) }
      guard !contacts.isEmpty else { return nil }
      return PrenomFete(cle: p.cle, nom: p.nom, fete: p.fete, lien: p.lien, jour: p.jour, contacts: contacts)
    }
  }

  /// Les prochains jours utiles, du plus proche au plus lointain, une notification par jour.
  /// Le 29 février est fêté le 28 les années non bissextiles.
  public func planifier(
    _ prenoms: [PrenomFete], _ reglages: FetesReglages, depuis now: Date,
    calendar: Calendar = .current, maximum: Int = FetesPlanner.maximum
  ) -> [JourDeFete] {
    // L'app compte en années civiles françaises, quel que soit le calendrier de l'appareil.
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = calendar.timeZone
    let parJour = Dictionary(grouping: aFeter(prenoms, reglages), by: \.jour)
    guard !parJour.isEmpty else { return [] }

    var out: [JourDeFete] = []
    // Midi : jamais supprimé ni doublé par un changement d'heure.
    guard let midi = cal.date(bySettingHour: 12, minute: 0, second: 0, of: now) else { return [] }
    let actuel = cal.dateComponents([.hour, .minute], from: now)
    let dejaPasse = (actuel.hour!, actuel.minute!) >= (reglages.heure, reglages.minute)
    // 366 jours : chaque date une fois, 29 février compris.
    let premier = dejaPasse ? 1 : 0
    for ecart in premier..<(premier + 366) {
      guard out.count < maximum, let date = cal.date(byAdding: .day, value: ecart, to: midi) else { break }
      let c = cal.dateComponents([.year, .month, .day], from: date)
      var jour = parJour[String(format: "%02d-%02d", c.month!, c.day!)] ?? []
      if c.month == 2, c.day == 28, cal.range(of: .day, in: .month, for: date)?.count == 28 {
        jour += parJour["02-29"] ?? []
      }
      if !jour.isEmpty { out.append(JourDeFete(annee: c.year!, mois: c.month!, jour: c.day!, prenoms: jour)) }
    }
    return out
  }
}

/// Texte de la notification d'un jour.
public struct FeteMessage: Equatable, Sendable {
  public let titre, corps: String

  /// - Parameter vivants: nombre de porteurs en vie, par clé de prénom fêté.
  public init(_ jour: JourDeFete, vivants: [String: Int], textes t: Content.Notifications.Message) {
    let stricts = jour.prenoms.filter { $0.lien == .stricte }
    let proches = jour.prenoms.filter { $0.lien != .stricte }
    var phrases: [String] = []

    if stricts.isEmpty {
      titre = Format.fill(t.titreApprochant, ["a": Self.enumerer(Self.uniques(proches.map(\.fete.nom)))])
    } else {
      let noms = stricts.map(\.fete.nom)
      let modele = noms.count == 1 ? t.titreUn : noms.count == 2 ? t.titreDeux : t.titrePlus
      titre = Format.fill(modele, ["a": noms[0], "b": noms.count > 1 ? noms[1] : ""])
      for p in stricts {
        let k = String(p.contacts.count)
        if let n = vivants[p.fete.cle] {
          phrases.append(Format.fill(noms.count == 1 ? t.reste : t.resteNomme, ["a": p.fete.nom, "n": Format.environ(n), "k": k]))
        } else if noms.count == 1 {
          phrases.append(Format.fill(t.sansCompte, ["k": k]))
        }
      }
    }
    if !proches.isEmpty {
      phrases.append(Format.fill(t.approchant, ["noms": Self.enumerer(proches.map(\.nom))]))
      let cles = Self.uniques(proches.map(\.fete.cle))
      if stricts.isEmpty, cles.count == 1, let n = vivants[cles[0]] {
        phrases.append(Format.fill(t.resteApprochant, ["n": Format.environ(n), "a": proches[0].fete.nom]))
      }
    } else if stricts.count == 1, stricts[0].contacts.count == 1 {
      phrases.append(t.appel)
    }
    corps = phrases.joined(separator: " ")
  }

  private static func uniques(_ noms: [String]) -> [String] {
    var vus = Set<String>()
    return noms.filter { vus.insert($0).inserted }
  }

  /// « A », « A et B », « A, B et C ».
  static func enumerer(_ noms: [String]) -> String {
    guard noms.count > 1, let dernier = noms.last else { return noms.first ?? "" }
    return noms.dropLast().joined(separator: ", ") + " et " + dernier
  }
}
