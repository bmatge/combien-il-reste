import Foundation

/// Résultat d'un défi du jour.
public struct DefiResult: Codable, Equatable, Sendable {
  public let prenom: String
  public let guess: Int
  public let actual: Int
  public let score: Int

  public init(prenom: String, guess: Int, actual: Int, score: Int) {
    self.prenom = prenom
    self.guess = guess
    self.actual = actual
    self.score = score
  }
}

/// Progression du joueur : prénoms consultés, messages cachés, défis, records.
/// Type valeur sérialisable ; l'app le persiste, les règles sont testées ici.
public struct Progression: Codable, Equatable, Sendable {
  /// Prénoms consultés, du plus récent au plus ancien, sans doublon.
  public private(set) var consultes: [String] = []
  /// Libellés de statut déjà rencontrés (« Rare », « Menacé »…).
  public private(set) var statuts: Set<String> = []
  /// Prénoms dont le message caché a été découvert.
  public private(set) var eggs: Set<String> = []
  /// Défis relevés, par jour (« 2026-12-21 »).
  public private(set) var defis: [String: DefiResult] = [:]
  /// Meilleur score au quiz à un joueur.
  public private(set) var quizRecord = 0

  public init() {}

  // MARK: Enregistrement

  public mutating func recordConsultation(prenom: String, statut: String?, hasEgg: Bool) {
    consultes.removeAll { $0 == prenom }
    consultes.insert(prenom, at: 0)
    if let statut { statuts.insert(statut) } // nil : pas de pastille affichée, rien à collectionner
    if hasEgg { eggs.insert(prenom) }
  }

  /// Une seule tentative par jour : un défi déjà relevé n'est pas remplacé.
  @discardableResult
  public mutating func recordDefi(_ result: DefiResult, on date: Date, calendar: Calendar = .current) -> Bool {
    let key = Self.dayKey(date, calendar: calendar)
    guard defis[key] == nil else { return false }
    defis[key] = result
    return true
  }

  /// Renvoie vrai si c'est un nouveau record. Seules les parties en solo comptent.
  @discardableResult
  public mutating func recordQuiz(score: Int, players: Int) -> Bool {
    guard players == 1, score > quizRecord else { return false }
    quizRecord = score
    return true
  }

  // MARK: Lecture

  public static func dayKey(_ date: Date, calendar: Calendar = .current) -> String {
    let c = calendar.dateComponents([.year, .month, .day], from: date)
    return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
  }

  public func defi(on date: Date, calendar: Calendar = .current) -> DefiResult? {
    defis[Self.dayKey(date, calendar: calendar)]
  }

  /// Jours consécutifs avec un défi relevé. La série reste en vie tant que
  /// le défi d'hier a été relevé, même si celui d'aujourd'hui ne l'est pas encore.
  public func streak(today: Date, calendar: Calendar = .current) -> Int {
    var day = calendar.startOfDay(for: today)
    if defis[Self.dayKey(day, calendar: calendar)] == nil {
      guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day) else { return 0 }
      day = yesterday
    }
    var count = 0
    while defis[Self.dayKey(day, calendar: calendar)] != nil {
      count += 1
      guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
      day = previous
    }
    return count
  }

  /// Plus longue série jamais réalisée.
  public func bestStreak(calendar: Calendar = .current) -> Int {
    let parser = DateFormatter()
    parser.calendar = calendar
    parser.timeZone = calendar.timeZone
    parser.locale = Locale(identifier: "en_US_POSIX")
    parser.dateFormat = "yyyy-MM-dd"
    let days = defis.keys.compactMap { parser.date(from: $0) }.sorted()
    var best = 0
    var run = 0
    var previous: Date?
    for day in days {
      if let p = previous, let next = calendar.date(byAdding: .day, value: 1, to: p),
         calendar.isDate(next, inSameDayAs: day) {
        run += 1
      } else {
        run = 1
      }
      best = max(best, run)
      previous = day
    }
    return best
  }

  public var bestDefiScore: Int { defis.values.map(\.score).max() ?? 0 }

  // MARK: Badges

  /// Avancement d'un badge : valeur atteinte et valeur à atteindre.
  public func advancement(of badge: Content.Badge, calendar: Calendar = .current) -> (value: Int, goal: Int) {
    let goal = badge.seuil ?? 1
    switch badge.type {
    case "consultes": return (consultes.count, goal)
    case "statut": return (badge.valeur.map { statuts.contains($0) ? 1 : 0 } ?? 0, 1)
    case "statuts": return (statuts.count, goal)
    case "eggs": return (eggs.count, goal)
    case "defis": return (defis.count, goal)
    case "serie": return (bestStreak(calendar: calendar), goal)
    case "defi_score": return (bestDefiScore, goal)
    case "quiz_record": return (quizRecord, goal)
    default: return (0, goal)
    }
  }

  public func isUnlocked(_ badge: Content.Badge, calendar: Calendar = .current) -> Bool {
    let a = advancement(of: badge, calendar: calendar)
    return a.value >= a.goal
  }

  public func unlocked(in badges: [Content.Badge], calendar: Calendar = .current) -> Set<String> {
    Set(badges.filter { isUnlocked($0, calendar: calendar) }.map(\.id))
  }
}
