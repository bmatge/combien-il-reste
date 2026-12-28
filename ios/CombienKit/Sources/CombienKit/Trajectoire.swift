import Foundation

/// Vivants tous les `pas` ans : le passé, puis deux suites possibles
/// (`shared/stats/compute.js`, lecture dans `src/utils/trajectoire.js`).
public struct Trajectoire: Codable, Equatable, Sendable {
  public let debut, pas: Int
  public let passe: [Int]
  /// Si le prénom n'était plus donné ; s'il l'était autant que la dernière année.
  public let sansNaissances, stable: [Int]

  public struct Point: Equatable, Sendable, Identifiable {
    public let annee: Int
    public let vivants: Double
    public var id: Int { annee }

    public init(annee: Int, vivants: Double) {
      self.annee = annee
      self.vivants = vivants
    }
  }

  public var pointsPasse: [Point] {
    passe.enumerated().map { Point(annee: debut + $0.offset * pas, vivants: Double($0.element)) }
  }

  /// La suite commence au dernier point du passé, pour que les deux tracés se touchent.
  public func suite(stable: Bool) -> [Point] {
    guard let dernier = passe.last else { return [] }
    let debutSuite = debut + (passe.count - 1) * pas
    return ([dernier] + (stable ? self.stable : sansNaissances)).enumerated()
      .map { Point(annee: debutSuite + $0.offset * pas, vivants: Double($0.element)) }
  }

  /// Vivants une année donnée, entre deux points.
  public static func vivants(en annee: Int, _ serie: [Point]) -> Double? {
    guard let i = serie.firstIndex(where: { $0.annee >= annee }) else { return nil }
    if serie[i].annee == annee || i == 0 { return serie[i].vivants }
    let (a, b) = (serie[i - 1], serie[i])
    return a.vivants + (b.vivants - a.vivants) * Double(annee - a.annee) / Double(b.annee - a.annee)
  }

  /// Point le plus haut du passé, ou nil si c'est aujourd'hui.
  public static func sommet(_ serie: [Point]) -> Point? {
    guard var haut = serie.first else { return nil }
    for p in serie where p.vivants > haut.vivants { haut = p }
    return haut == serie.last ? nil : haut
  }

  /// 334679 → 335000 : trois chiffres significatifs, pour les étiquettes.
  public static func arrondi(_ n: Double) -> Int {
    let u = pow(10, max(0, log10(max(1, n)).rounded(.down) - 2))
    return Int((n / u + 0.5).rounded(.down) * u)
  }
}
