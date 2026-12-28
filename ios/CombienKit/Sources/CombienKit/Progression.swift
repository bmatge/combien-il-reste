import Foundation

/// Défi du jour des versions 1.0 et 1.1, remplacé par le quiz du jour : relu pour garder les séries.
public struct DefiResult: Codable, Equatable, Sendable {
  public let prenom: String
  public let guess, actual, score: Int
}

/// Quiz du jour, commencé ou terminé.
public struct QuizDuJour: Codable, Equatable, Sendable {
  public internal(set) var reponses: [Int]
  /// Bonnes réponses ; nil tant que le quiz n'est pas terminé.
  public internal(set) var justes: Int?
  public var fini: Bool { justes != nil }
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
  /// Défis des anciennes versions, par jour (« 2026-12-21 »).
  public private(set) var defis: [String: DefiResult] = [:]
  /// Quiz du jour, par jour.
  public private(set) var quizJours: [String: QuizDuJour] = [:]
  /// Meilleur score en partie libre, seul.
  public private(set) var quizRecord = 0

  public init() {}

  /// Une clé absente vient d'une version précédente : elle ne doit pas effacer le reste.
  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    consultes = try c.decodeIfPresent([String].self, forKey: .consultes) ?? []
    statuts = try c.decodeIfPresent(Set<String>.self, forKey: .statuts) ?? []
    eggs = try c.decodeIfPresent(Set<String>.self, forKey: .eggs) ?? []
    defis = try c.decodeIfPresent([String: DefiResult].self, forKey: .defis) ?? [:]
    quizJours = try c.decodeIfPresent([String: QuizDuJour].self, forKey: .quizJours) ?? [:]
    quizRecord = try c.decodeIfPresent(Int.self, forKey: .quizRecord) ?? 0
  }

  // MARK: Enregistrement

  public mutating func recordConsultation(prenom: String, statut: String?, hasEgg: Bool) {
    consultes.removeAll { $0 == prenom }
    consultes.insert(prenom, at: 0)
    if let statut { statuts.insert(statut) } // nil : pas de pastille affichée, rien à collectionner
    if hasEgg { eggs.insert(prenom) }
  }

  /// Réponses du quiz du jour, enregistrées une à une : un seul essai, même si l'app est fermée au milieu.
  /// `justes` termine le quiz.
  public mutating func recordQuizDuJour(_ reponses: [Int], justes: Int?, on date: Date, calendar: Calendar = .current) {
    let key = Self.dayKey(date, calendar: calendar)
    guard quizJours[key]?.fini != true else { return }
    quizJours[key] = QuizDuJour(reponses: reponses, justes: justes)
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

  public func quizDuJour(on date: Date, calendar: Calendar = .current) -> QuizDuJour? {
    quizJours[Self.dayKey(date, calendar: calendar)]
  }

  /// Jours joués : quiz du jour terminés et anciens défis.
  public var joursJoues: Set<String> {
    Set(defis.keys).union(quizJours.filter(\.value.fini).keys)
  }

  /// Jours consécutifs joués. La série reste en vie tant que le quiz d'hier a été joué,
  /// même si celui d'aujourd'hui ne l'est pas encore.
  public func streak(today: Date, calendar: Calendar = .current) -> Int {
    let joues = joursJoues
    var day = calendar.startOfDay(for: today)
    if !joues.contains(Self.dayKey(day, calendar: calendar)) {
      guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day) else { return 0 }
      day = yesterday
    }
    var count = 0
    while joues.contains(Self.dayKey(day, calendar: calendar)) {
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
    let days = joursJoues.compactMap { parser.date(from: $0) }.sorted()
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

  /// Quiz du jour sans faute, ou défi à 900 points et plus dans les anciennes versions.
  public var sansFaute: Int {
    quizJours.values.filter { $0.fini && $0.justes == $0.reponses.count }.count + defis.values.filter { $0.score >= 900 }.count
  }

  // MARK: Badges

  /// Avancement d'un badge : valeur atteinte et valeur à atteindre.
  public func advancement(of badge: Content.Badge, calendar: Calendar = .current) -> (value: Int, goal: Int) {
    let goal = badge.seuil ?? 1
    switch badge.type {
    case "consultes": return (consultes.count, goal)
    case "statut": return (badge.valeur.map { statuts.contains($0) ? 1 : 0 } ?? 0, 1)
    case "statuts": return (statuts.count, goal)
    case "eggs": return (eggs.count, goal)
    case "defis": return (joursJoues.count, goal)
    case "serie": return (bestStreak(calendar: calendar), goal)
    case "sans_faute": return (sansFaute, goal)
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
