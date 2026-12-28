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

  /// Point le plus haut du passé. Nil si c'est aujourd'hui, ou le premier point : le vrai
  /// sommet est alors peut-être plus ancien que la courbe.
  public static func sommet(_ serie: [Point]) -> Point? {
    guard var haut = serie.first else { return nil }
    for p in serie where p.vivants > haut.vivants { haut = p }
    return haut == serie.first || haut == serie.last ? nil : haut
  }

  /// Trois chiffres significatifs, pour les étiquettes.
  public static func arrondi(_ n: Double) -> Int { Format.arrondi(n) }

  /// Années à écrire sous la courbe d'une fiche, de la première à la dernière.
  public static func graduations(debut: Int, fin: Int) -> [Int] {
    [debut] + [1950, 2000, 2050].filter { $0 > debut } + [fin]
  }
}

/// Tracé des deux courbes d'un duel (`traceDuel` dans `src/utils/trajectoire.js`) :
/// fenêtre utile, étiquettes et croisement.
public struct TraceDuel: Sendable {
  public typealias Point = Trajectoire.Point
  public struct Etiquette: Sendable {
    public let annee: Int
    public let vivants: Double
    public let dessus: Bool
    /// 1, 0 ou -1 : la courbe monte, est presque plate ou descend.
    public let pente: Int
  }

  public let debut, fin: Int
  public let maxi: Double
  public let passe, futur: [[Point]]
  public let etiquettes: [Etiquette]
  public let croisement: Point?

  public init(_ a: PrenomStats, _ b: PrenomStats, _ depassement: Duel.Depassement) {
    // Les deux courbes ne partent pas toutes de 1900
    let origine = Duel.debutCommun(a, b)
    let brutes = [a, b].map { s in
      (passe: s.trajectoire.pointsPasse.filter { $0.annee >= origine }, futur: s.trajectoire.suite(stable: true))
    }
    let maxi = max(1, brutes.flatMap { $0.passe + $0.futur }.map(\.vivants).max() ?? 1)
    let visible = brutes.map { s in s.passe.first { $0.vivants > maxi * 0.03 }?.annee ?? origine }
    let debut = max(origine, min(1950, (visible.min() ?? origine) - a.trajectoire.pas))
    let fin = brutes[0].futur.last?.annee ?? 2080
    passe = brutes.map { $0.passe.filter { $0.annee >= debut } }
    futur = brutes.map(\.futur)
    let tout = zip(passe, futur).map { $0 + Array($1.dropFirst()) }
    let marge = Double(fin - debut) * 0.12

    etiquettes = [0, 1].map { i in
      let (serie, autre) = (tout[i], tout[1 - i])
      let k = serie.indices
        .filter { Double(serie[$0].annee) >= Double(debut) + marge && Double(serie[$0].annee) <= Double(fin) - marge }
        .max { abs(serie[$0].vivants - autre[$0].vivants) * serie[$0].vivants < abs(serie[$1].vivants - autre[$1].vivants) * serie[$1].vivants } ?? 0
      let pente = serie[min(k + 1, serie.count - 1)].vivants - serie[max(k - 1, 0)].vivants
      return Etiquette(annee: serie[k].annee, vivants: serie[k].vivants, dessus: serie[k].vivants >= autre[k].vivants,
                       pente: abs(pente) < maxi * 0.04 ? 0 : pente > 0 ? 1 : -1)
    }
    if let annee = depassement.annee, annee >= debut, annee <= fin,
       let x = Trajectoire.vivants(en: annee, tout[0]), let y = Trajectoire.vivants(en: annee, tout[1]) {
      croisement = Point(annee: annee, vivants: (x + y) / 2)
    } else {
      croisement = nil
    }
    (self.debut, self.fin, self.maxi) = (debut, fin, maxi)
  }
}
