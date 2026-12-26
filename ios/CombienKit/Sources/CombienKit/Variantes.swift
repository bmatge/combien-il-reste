import Foundation

/// Orthographes proches d'un prénom : `shared/variantes.json`, généré par `scripts/build_variantes.js`.
public enum Variantes {
  private static let table: [String: [String]] = Bundle.main.url(forResource: "variantes", withExtension: "json")
    .flatMap { try? JSONDecoder().decode([String: [String]].self, from: Data(contentsOf: $0)) } ?? [:]

  /// De la plus portée à la moins portée, cinq au plus ; vide s'il n'y en a pas.
  public static func proches(de cle: String) -> [String] { table[cle] ?? [] }
}
