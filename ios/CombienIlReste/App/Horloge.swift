import Foundation

/// Date du jour vue par l'app : prénom du jour, défi et série.
/// En Debug, `-jour 2027-02-19` la fige, pour les captures d'écran et les tests.
enum Horloge {
  static var now: Date {
    #if DEBUG
    if let jour = figee { return jour }
    #endif
    return .now
  }

  #if DEBUG
  private static let figee: Date? = {
    guard let texte = UserDefaults.standard.string(forKey: "jour") else { return nil }
    let parts = texte.split(separator: "-").compactMap { Int($0) }
    guard parts.count == 3 else { return nil }
    return Calendar.current.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12))
  }()
  #endif
}
