import Foundation

/// Duel de deux prénoms, à l'identique de `shared/stats/duel.js` (calcul) et de
/// `src/utils/duel.js` (textes) : résultats attendus dans `shared/fixtures/duel.json`.
public struct Duel: Codable, Equatable, Sendable {
  public struct Manche: Codable, Equatable, Sendable {
    public let cle: String
    /// 0, 1, ou nil à égalité.
    public let gagnant: Int?
    /// Largeur de la barre du premier prénom, en %.
    public let part: Int
  }

  public struct Depassement: Codable, Equatable, Sendable {
    /// « futur », « passe », « jamais » ou « egalite ».
    public let type: String
    /// Le prénom qui est ou passera devant.
    public let prenom: String?
    public let annee: Int?
  }

  public struct Ressemblance: Codable, Equatable, Sendable {
    public struct Decalage: Codable, Equatable, Sendable {
      public let avant, apres: String
      public let ans, score: Int
    }
    public let score: Int
    public let decalage: Decalage?
  }

  public let manches: [Manche]
  public let score: [Int]
  public let depassement: Depassement
  public let ressemblance: Ressemblance?

  public init(_ a: PrenomStats, _ b: PrenomStats) {
    let manches = Self.manches(a, b)
    self.manches = manches
    score = [0, 1].map { i in manches.filter { $0.gagnant == i }.count }
    depassement = Self.depassement(a, b)
    ressemblance = Self.ressemblance(a, b)
  }

  // MARK: Dépassement

  static func depassement(_ a: PrenomStats, _ b: PrenomStats) -> Depassement {
    guard a.vivants != b.vivants else { return .init(type: "egalite", prenom: nil, annee: nil) }
    let t = a.trajectoire
    let sa = t.passe + t.stable
    let sb = b.trajectoire.passe + b.trajectoire.stable
    let present = t.passe.count - 1
    let signe = a.vivants > b.vivants ? 1 : -1
    func ecart(_ i: Int) -> Int { (sa[i] - sb[i]) * signe }
    let (premier, second) = signe > 0 ? (a.prenom, b.prenom) : (b.prenom, a.prenom)
    func annee(_ i: Int) -> Int {
      let x = Double(t.debut + (i - 1) * t.pas) + Double(t.pas * ecart(i - 1)) / Double(ecart(i - 1) - ecart(i))
      return Int(x.rounded(.up))
    }

    for i in (present + 1)..<sa.count where ecart(i) < 0 {
      return .init(type: "futur", prenom: second, annee: annee(i))
    }
    for i in stride(from: present, to: 0, by: -1) where ecart(i - 1) < 0 {
      return .init(type: "passe", prenom: premier, annee: annee(i))
    }
    return .init(type: "jamais", prenom: premier, annee: nil)
  }

  // MARK: Ressemblance

  static func correlation(_ a: ArraySlice<Int>, _ b: ArraySlice<Int>) -> Double {
    func norme(_ s: ArraySlice<Int>) -> [Double] {
      let m = Double(s.reduce(0, +)) / Double(s.count)
      let c = s.map { Double($0) - m }
      let n = c.reduce(0) { $0 + $1 * $1 }.squareRoot()
      return n > 0 ? c.map { $0 / n } : c
    }
    return zip(norme(a), norme(b)).reduce(0) { $0 + $1.0 * $1.1 }
  }

  /// Arrondi comme `Math.round`.
  private static func pourcent(_ r: Double) -> Int { Int((r * 100 + 0.5).rounded(.down)) }

  static func ressemblance(_ a: PrenomStats, _ b: PrenomStats) -> Ressemblance? {
    guard let pa = a.profil, let pb = b.profil else { return nil }
    let score = max(0, pourcent(correlation(pa[...], pb[...])))
    var decalage: Ressemblance.Decalage?
    if score < 50 {
      let n = pa.count
      for (avant, apres, x, y) in [(a, b, pa, pb), (b, a, pb, pa)] {
        // La vague est passée : sans cela, on ne comparerait que deux débuts de courbe
        guard let maxi = y.max(), Double(y[n - 1]) <= 0.6 * Double(maxi) else { continue }
        let entreSommets = y.firstIndex(of: maxi)! - x.firstIndex(of: x.max()!)!
        for ans in 15...60 where abs(entreSommets - ans) <= 4 {
          let r = pourcent(correlation(x[..<(n - ans)], y[ans...]))
          if r >= 90, r > (decalage?.score ?? 0) {
            decalage = .init(avant: avant.prenom, apres: apres.prenom, ans: ans, score: r)
          }
        }
      }
    }
    return .init(score: score, decalage: decalage)
  }

  // MARK: Manches

  private static func part(_ x: Int, _ y: Int) -> Int {
    guard x + y > 0 else { return 50 }
    return min(95, max(5, pourcent(Double(x) / Double(x + y))))
  }

  private static func partSolde(_ x: Int, _ y: Int) -> Int {
    if x >= 0, y >= 0 { return part(x, y) }
    if x <= 0, y <= 0 { return part(-y, -x) }
    return x > y ? 95 : 5
  }

  static func manches(_ a: PrenomStats, _ b: PrenomStats) -> [Manche] {
    let annee = a.annee.annee
    func manche(_ cle: String, _ va: Int, _ vb: Int, _ part: Int) -> Manche {
      Manche(cle: cle, gagnant: va == vb ? nil : va > vb ? 0 : 1, part: part)
    }
    let (ma, mb) = (a.anneeMoitie ?? annee, b.anneeMoitie ?? annee)
    return [
      manche("vivants", a.vivants, b.vivants, part(a.vivants, b.vivants)),
      manche("solde", a.annee.solde, b.annee.solde, partSolde(a.annee.solde, b.annee.solde)),
      manche("rythme", -a.annee.deces, -b.annee.deces, part(b.annee.deces, a.annee.deces)),
      manche("moitie", ma, mb, part(ma - annee, mb - annee)),
    ]
  }
}

/// Tout ce que l'écran du duel affiche, déjà mis en forme.
public struct DuelTextes: Codable, Equatable, Sendable {
  public struct Manche: Codable, Equatable, Sendable, Identifiable {
    public let cle, titre: String
    public let valeurs: [String]
    public let gagnant: Int?
    public let part: Int
    public let note: String
    public var id: String { cle }
  }
  public struct Ressemblance: Codable, Equatable, Sendable {
    public let valeur: String
    public let phrases: [String]
  }

  public let noms: [String]
  public let score: String
  public let manches: [Manche]
  public let verdict: String
  public let depassement: Duel.Depassement
  public let ressemblance: Ressemblance?
  public let partage: String
}

extension Format {
  /// « de Kevin », « d'Yvette », « d'Hélène », « de Yanis ».
  public static func de(_ nom: String) -> String {
    let cle = Array(normalize(nom))
    let voyelles: Set<Character> = ["A", "E", "I", "O", "U"]
    guard let c = cle.first else { return "de \(nom)" }
    let elision = voyelles.contains(c) || c == "H" || (c == "Y" && !(cle.count > 1 && voyelles.contains(cle[1])))
    return elision ? "d'\(nom)" : "de \(nom)"
  }
}

extension Rules {
  /// Temps moyen entre deux décès, en abrégé : « 1 h 19 », « 2 j 8 h ».
  public func rythmeCourt(_ deces: Int) -> String {
    let t = content.duel.rythme
    if deces == 0 { return t.aucun }
    if deces == 1 { return t.an }
    func arrondi(_ x: Double) -> Int { Int((x + 0.5).rounded(.down)) }
    let heure = 60, jour = 24 * 60
    let min = arrondi(365.0 * 24 * 60 / Double(deces))
    if min < heure { return Format.fill(t.minutes, ["n": "\(min)"]) }
    if min < jour {
      return Format.fill(t.heures, ["h": "\(min / heure)", "m": min % heure < 10 ? "0\(min % heure)" : "\(min % heure)"])
    }
    if min < 10 * jour {
      let heures = arrondi(Double(min) / Double(heure))
      let (j, h) = (heures / 24, heures % 24)
      if h > 0 { return Format.fill(t.jours, ["j": "\(j)", "h": "\(h)"]) }
      return j == 1 ? t.jour : Format.fill(t.joursRonds, ["j": "\(j)"])
    }
    if min < 60 * jour { return Format.fill(t.joursRonds, ["j": "\(arrondi(Double(min) / Double(jour)))"]) }
    return Format.fill(t.mois, ["n": "\(arrondi(12 / Double(deces)))"])
  }

  /// `nom` met en forme une clé de la base (GERARD → Gérard).
  public func duel(_ a: PrenomStats, _ b: PrenomStats, nom: (String) -> String = { Format.prenom($0) }) -> DuelTextes {
    let t = content.duel
    let d = Duel(a, b)
    let noms = [nom(a.prenom), nom(b.prenom)]
    let annee = "\(a.annee.annee)"

    func valeur(_ cle: String, _ s: PrenomStats) -> String {
      switch cle {
      case "vivants": return Format.number(s.vivants)
      case "solde": return Format.solde(s.annee.solde)
      case "rythme": return rythmeCourt(s.annee.deces)
      default: return s.anneeMoitie.map(String.init) ?? t.moitieAucune
      }
    }
    let manches = d.manches.map { m -> DuelTextes.Manche in
      let textes = t.manches[m.cle]!
      let note = m.gagnant == nil ? textes.noteEgalite ?? textes.note : textes.note
      let ailleurs = m.cle == "vivants" && (a.nesAilleurs != nil || b.nesAilleurs != nil) ? " " + (textes.nesEnFrance ?? "") : ""
      return .init(
        cle: m.cle, titre: Format.fill(textes.titre, ["annee": annee]),
        valeurs: [valeur(m.cle, a), valeur(m.cle, b)], gagnant: m.gagnant, part: m.part,
        note: Format.fill(note, ["annee": annee, "prenom": noms[m.gagnant ?? 0], "n": Format.number(abs(a.vivants - b.vivants))]) + ailleurs
      )
    }

    let r = t.ressemblance
    let ressemblance = d.ressemblance.map { x -> DuelTextes.Ressemblance in
      var phrases: [String] = []
      if let c = x.decalage {
        phrases.append(Format.fill(r.decalage, [
          "ans": "\(c.ans)", "score": "\(c.score)", "de_avant": Format.de(nom(c.avant)), "apres": nom(c.apres),
        ]))
      }
      for (i, s) in [a, b].enumerated() {
        guard let j = s.jumeaux.first else { continue }
        phrases.append(Format.fill(r.jumeau, ["de_prenom": Format.de(noms[i]), "jumeau": nom(j.prenom), "score": "\(j.score)"]))
      }
      return .init(valeur: Format.fill(r.valeur, ["n": "\(x.score)"]), phrases: phrases)
    }

    let second = d.depassement.prenom == b.prenom
    let gabarit: String
    switch d.depassement.type {
    case "futur": gabarit = t.verdict.futur
    case "passe": gabarit = t.verdict.passe
    case "jamais": gabarit = t.verdict.jamais
    default: gabarit = t.verdict.egalite
    }
    let verdict = Format.fill(gabarit, [
      "de_devant": Format.de(noms[second ? 1 : 0]), "de_derriere": Format.de(noms[second ? 0 : 1]),
      "annee": d.depassement.annee.map(String.init) ?? "",
    ])
    let score = "\(d.score[0])\u{A0}–\u{A0}\(d.score[1])"
    return DuelTextes(
      noms: noms, score: score, manches: manches, verdict: verdict, depassement: d.depassement, ressemblance: ressemblance,
      partage: Format.fill(t.partage.texte, ["a": noms[0], "b": noms[1], "score": score, "verdict": verdict])
    )
  }
}
