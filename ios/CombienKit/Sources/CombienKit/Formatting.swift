import Foundation

/// Formatage, à l'identique de `src/utils/prenomUtils.js` (fixtures : format.json).
public enum Format {
  /// Espace fine insécable, séparateur de milliers de `toLocaleString('fr-FR')`.
  public static let separateur = "\u{202F}"

  /// 86347 → « 86 347 ». Imposé explicitement : ne dépend pas de la locale de l'appareil.
  public static func number(_ n: Int?) -> String {
    guard let n else { return "—" }
    let digits = String(abs(n))
    var out = ""
    for (i, ch) in digits.enumerated() {
      if i > 0 && (digits.count - i) % 3 == 0 { out += separateur }
      out.append(ch)
    }
    return n < 0 ? "-" + out : out
  }

  /// Arrondi comme `Math.round` (demi vers le haut).
  public static func number(_ n: Double?) -> String {
    guard let n else { return "—" }
    return number(Int((n + 0.5).rounded(.down)))
  }

  /// 334679 → 335000 : trois chiffres significatifs. Pour l'affichage seulement, jamais pour un calcul.
  public static func arrondi(_ n: Double) -> Int {
    let u = pow(10, max(0, log10(max(1, n)).rounded(.down) - 2))
    return Int((n / u + 0.5).rounded(.down) * u)
  }

  /// Nombre de vivants affiché : 197948 → « 198 000 », 962 → « 962 ». C'est une estimation.
  public static func vivants(_ n: Int?) -> String { number(n.map { arrondi(Double($0)) }) }

  /// Dans une phrase : « environ 198 000 », mais « 962 ».
  public static func environ(_ n: Int) -> String { n < 1000 ? vivants(n) : "environ \(vivants(n))" }

  /// JEAN-PIERRE → Jean-Pierre. Majuscule seulement en début de chaîne ou après
  /// `-`, `'` ou un espace, et seulement sur un caractère ASCII (comme `\w` en JS).
  public static func titleCase(_ str: String) -> String {
    var out = ""
    var boundary = true
    for ch in str.lowercased() {
      if boundary, ch.isASCII, ch.isLetter || ch.isNumber || ch == "_" {
        out += ch.uppercased()
      } else {
        out.append(ch)
      }
      boundary = ch == "-" || ch == "'" || ch == " "
    }
    return out
  }

  /// Graphies accentuées, `shared/graphies.json`, générées par `scripts/build_graphies.py`.
  private static let graphies: [String: String] = Bundle.main.url(forResource: "graphies", withExtension: "json")
    .flatMap { try? JSONDecoder().decode([String: String].self, from: Data(contentsOf: $0)) } ?? [:]

  /// Prénom de la base tel qu'on l'affiche : GERARD → Gérard, JEAN-PIERRE → Jean-Pierre.
  public static func prenom(_ cle: String) -> String { prenom(cle, graphies: graphies) }

  static func prenom(_ cle: String, graphies: [String: String]) -> String {
    graphies[cle] ?? titleCase(cle)
  }

  /// Sans accents, en majuscules, sans espaces autour.
  public static func normalize(_ str: String) -> String {
    let scalars = str.decomposedStringWithCanonicalMapping.unicodeScalars
      .filter { !(0x0300...0x036F).contains($0.value) }
    return String(String.UnicodeScalarView(scalars))
      .uppercased()
      .trimmingCharacters(in: .whitespacesAndNewlines)
  }

  /// Remplace les `{cle}` d'un gabarit : fill("Round {n}", ["n": "2"]) → "Round 2".
  public static func fill(_ template: String, _ vars: [String: String]) -> String {
    var out = template
    for (k, v) in vars { out = out.replacingOccurrences(of: "{\(k)}", with: v) }
    return out
  }

  /// 2.55 → « 2,55 », 4 → « 4 »
  public static func decimal(_ x: Double) -> String {
    let s = x == x.rounded() && abs(x) < 1e15 ? String(Int(x)) : String(x)
    return s.replacingOccurrences(of: ".", with: ",")
  }
}
