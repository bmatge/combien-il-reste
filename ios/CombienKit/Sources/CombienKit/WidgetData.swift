import Foundation

/// Données du widget « Prénom du jour » : `data/widget.json`, généré au build.
/// L'extension n'embarque pas `stats.db`.
public struct WidgetData: Decodable, Sendable {
  public let currentYear: Int
  public let prenoms: [Entry]

  public struct Entry: Decodable, Equatable, Sendable {
    public let prenom: String
    public let vivants: Int
    public let statut: String
    public let decesParAn: Int
    public let anneeExtinction: Int?
    /// « nés en France », quand beaucoup de porteurs sont nés ailleurs.
    public let nesEnFrance: String?
    /// Absents si faux.
    public let enHausse, feminin: Bool?

    /// nil quand beaucoup de porteurs sont nés ailleurs, comme sur la fiche.
    public var statutAffiche: String? { nesEnFrance == nil ? statut : nil }
    /// Année du dernier porteur ; nil quand la fiche écrit « Pas de sitôt ».
    public var anneeDernier: Int? { enHausse == true ? nil : anneeExtinction }
  }

  public static func load(from url: URL) throws -> WidgetData {
    try JSONDecoder.combien.decode(WidgetData.self, from: Data(contentsOf: url))
  }

  /// Choix déterministe : un prénom par jour de l'année.
  public func prenomDuJour(_ date: Date, calendar: Calendar = .current) -> Entry? {
    guard !prenoms.isEmpty else { return nil }
    let day = calendar.ordinality(of: .day, in: .year, for: date) ?? 1
    return prenoms[(day - 1) % prenoms.count]
  }

  /// Prénom du défi du jour : décalé d'une demi-année par rapport au widget,
  /// qui affiche le nombre de vivants de son propre prénom.
  public func defiDuJour(_ date: Date, calendar: Calendar = .current) -> Entry? {
    guard !prenoms.isEmpty else { return nil }
    let day = calendar.ordinality(of: .day, in: .year, for: date) ?? 1
    return prenoms[(day - 1 + prenoms.count / 2) % prenoms.count]
  }
}
