import Foundation

/// Règles de présentation, à l'identique de `src/utils/rules.js` et
/// `src/utils/easterEggs.js`. Seuils et libellés viennent de `Content`.
/// Fixtures : rules.json, easter_eggs.json, quiz_score.json.
public struct Rules: Sendable {
  public let content: Content

  public init(content: Content) {
    self.content = content
  }

  // MARK: Statut

  /// « 🟡 Rare » → « Rare »
  public static func statusLabel(_ statut: String) -> String {
    var s = Substring(statut)
    // Comme /^[^\w\s]*\s*/ : retire le préfixe non alphanumérique (emoji), puis les espaces.
    while let c = s.first, !(c.isASCII && (c.isLetter || c.isNumber || c == "_")), !c.isWhitespace {
      s = s.dropFirst()
    }
    while let c = s.first, c.isWhitespace { s = s.dropFirst() }
    return String(s)
  }

  public func statusStyle(_ statut: String) -> Content.StatutStyle {
    let label = Self.statusLabel(statut)
    let found = content.statuts.first { $0.label == label }
      ?? content.statuts.first { $0.label == content.statutDefaut }
      ?? content.statuts[0]
    return Content.StatutStyle(label: label, fond: found.fond, texte: found.texte, point: found.point)
  }

  // MARK: Quotient de Pouvoir

  public struct QPStyle: Equatable, Sendable {
    public let label: String
    public let couleur: String
    /// Largeur de la jauge, de 0 à 1.
    public let width: Double
  }

  public func qpStyle(_ qp: Double?) -> QPStyle {
    let p = content.pouvoir
    guard let qp else { return QPStyle(label: p.aucun.label, couleur: p.aucun.couleur, width: 0) }
    if let palier = p.paliers.first(where: { qp > $0.gt }) {
      return QPStyle(label: palier.label, couleur: palier.couleur, width: min(qp / p.barreMax, 1))
    }
    return QPStyle(label: p.defaut.label, couleur: p.defaut.couleur, width: max(qp / p.barreMax, p.largeurMin))
  }

  public func qpBarColor(_ qp: Double) -> String {
    content.pouvoir.paliers.first { qp > $0.gt }?.couleur ?? content.pouvoir.defaut.couleur
  }

  /// Détail par niveau de mandat : QP > 0, du plus fort au plus faible.
  public func qpBreakdown(_ stats: PrenomStats) -> [(niveau: String, label: String, qp: Double)] {
    stats.qpParNiveau
      .filter { $0.value > 0 }
      .sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
      .map { (niveau: $0.key, label: content.pouvoir.niveaux[$0.key] ?? $0.key, qp: $0.value) }
  }

  // MARK: Personnalités

  /// Comparer un âge au décès à celui des vivants n'a de sens que pour un prénom âgé.
  public func compareLongevite(_ ageMedian: Int?) -> Bool {
    ageMedian.map { $0 > content.celebrites.longevite.ageMedianGt } ?? false
  }

  public func longevity(ageDeces: Int?, ageMedian: Int?) -> Content.Tag? {
    guard let ageDeces, let ageMedian, compareLongevite(ageMedian) else { return nil }
    let diff = ageDeces - ageMedian
    let l = content.celebrites.longevite
    let palier = l.paliers.first { p in
      if let lte = p.lte { return diff <= lte }
      if let gte = p.gte { return diff >= gte }
      return false
    }
    return palier.map { Content.Tag(text: $0.text, couleur: $0.couleur) } ?? l.defaut
  }

  // MARK: Indicateurs

  /// Taux de survie en %, arrondi, ou nil.
  public static func survivalRate(_ s: PrenomStats) -> Int? {
    guard s.totalNaissances > 0 else { return nil }
    return Int((Double(s.vivants) / Double(s.totalNaissances) * 100 + 0.5).rounded(.down))
  }

  public func ageMedianSub(_ age: Int) -> String? {
    let k = content.kpis.ageMedian
    if age < k.jeuneLt { return k.jeune }
    if age > k.vieillissantGt { return k.vieillissant }
    return nil
  }

  public func survivalSub(_ rate: Int) -> String? {
    let k = content.kpis.survie
    if rate > k.hautGt { return k.haut }
    if rate < k.basLt { return k.bas }
    return nil
  }

  // MARK: Easter eggs

  public struct EasterEgg: Equatable, Sendable {
    public let message: String
    public let icon: String?
    public let blink: Bool
  }

  public func easterEgg(prenom: String, stats: PrenomStats?) -> EasterEgg? {
    easterEgg(prenom: prenom, hasData: stats != nil) { champ in
      // Porteurs souvent nés à l'étranger : leur nombre de vivants n'est pas connu
      champ == "vivants" && stats?.nesAilleurs != nil ? nil : stats?.number(champ)
    }
  }

  /// `value` renvoie la valeur numérique d'un champ des stats, ou nil.
  public func easterEgg(prenom: String, hasData: Bool, value: (String) -> Double?) -> EasterEgg? {
    func matches(_ when: [Content.EasterEggs.Condition]) -> Bool {
      when.allSatisfy { c in
        guard let v = value(c.field) else { return false }
        if let x = c.lt, !(v < x) { return false }
        if let x = c.lte, !(v <= x) { return false }
        if let x = c.gt, !(v > x) { return false }
        if let x = c.gte, !(v >= x) { return false }
        if let x = c.eq, v != x { return false }
        return true
      }
    }
    func interpolate(_ message: String) -> String {
      var out = message
      while let open = out.firstIndex(of: "{"), let close = out[open...].firstIndex(of: "}") {
        let field = String(out[out.index(after: open)..<close])
        out.replaceSubrange(open...close, with: field == "vivants" ? Format.vivants(value(field).map { Int($0) }) : Format.number(value(field)))
      }
      return out
    }

    guard let egg = content.easterEggs.prenoms[prenom] else {
      guard hasData, let rule = content.easterEggs.generiques.first(where: { matches($0.when) }) else {
        return nil
      }
      return EasterEgg(message: interpolate(rule.message), icon: rule.icon, blink: false)
    }

    var message = egg.message
    if let si = egg.si, hasData, matches(si.when) { message = si.message }
    guard let message, !message.isEmpty else { return nil }
    return EasterEgg(message: message, icon: egg.icon, blink: egg.blink ?? false)
  }

  // MARK: Quiz

  /// Score : proximité logarithmique, jamais 0.
  /// `max(1, round(score_max · e^(−2·|log10(estimation / réel)|)))`
  public func score(guess: Int, actual: Int) -> Int {
    guard actual > 0, guess > 0 else { return 1 }
    let error = abs(log10(Double(guess) / Double(actual)))
    return max(1, Int((Double(content.quiz.scoreMax) * exp(-2 * error)).rounded()))
  }

  public func scoreLabel(_ score: Int) -> Content.Tag {
    content.quiz.paliersScore.first { score >= $0.gte }
      .map { Content.Tag(text: $0.text, couleur: $0.couleur) } ?? content.quiz.scoreDefaut
  }
}
