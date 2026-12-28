import Foundation

/// « Tout savoir » : réponse de l'API web `/api/savoir?q=`, déjà mise en forme.
public struct Savoir: Decodable, Equatable, Sendable {
  public struct Ligne: Decodable, Equatable, Sendable, Identifiable {
    public let cle, label, valeur: String
    public let detail: String?
    public var id: String { cle }

    public init(cle: String, label: String, valeur: String, detail: String?) {
      (self.cle, self.label, self.valeur, self.detail) = (cle, label, valeur, detail)
    }
  }
  public let lignes: [Ligne]
  public let source: String

  public init(lignes: [Ligne], source: String) {
    (self.lignes, self.source) = (lignes, source)
  }

  public static func adresse(_ cle: String) -> URL {
    URL(string: "https://combien.matge.com/api/savoir")!.appending(queryItems: [URLQueryItem(name: "q", value: cle)])
  }

  /// Seul appel de l'app à notre serveur, à la demande : ni cookie, ni identifiant, ni cache.
  public static func lire(_ cle: String) async throws -> Savoir {
    let config = URLSessionConfiguration.ephemeral
    config.httpShouldSetCookies = false
    config.httpCookieStorage = nil
    config.urlCredentialStorage = nil
    config.urlCache = nil
    config.timeoutIntervalForRequest = 10
    config.timeoutIntervalForResource = 10
    let session = URLSession(configuration: config)
    defer { session.finishTasksAndInvalidate() }
    let (data, reponse) = try await session.data(from: adresse(cle))
    guard (reponse as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
    return try JSONDecoder.combien.decode(Savoir.self, from: data)
  }
}
