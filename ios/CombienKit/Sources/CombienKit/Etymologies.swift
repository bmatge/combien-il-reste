import Foundation

/// Origines des prénoms : `shared/etymologies.json`, généré par `scripts/build_etymologies.py`.
public struct Etymologies: Decodable, Sendable {
  public struct Origine: Decodable, Equatable, Sendable {
    /// Titre de la page du Wiktionnaire.
    public let article, texte: String
  }
  let prenoms: [String: Origine]

  /// Vide si le fichier n'est pas embarqué.
  private static let table: [String: Origine] = Bundle.main.url(forResource: "etymologies", withExtension: "json")
    .flatMap { try? JSONDecoder().decode(Etymologies.self, from: Data(contentsOf: $0)) }?.prenoms ?? [:]

  public static func origine(de cle: String) -> Origine? { table[cle] }
}

extension Etymologies.Origine {
  /// Adresse de l'article, encodé comme `encodeURIComponent`.
  public func lien(_ gabarit: String) -> URL? {
    let permis = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.!~*'()")
    return article.addingPercentEncoding(withAllowedCharacters: permis)
      .flatMap { URL(string: Format.fill(gabarit, ["article": $0])) }
  }
}
