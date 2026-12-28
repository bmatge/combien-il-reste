import Foundation

/// Une question du quiz, préparée par `scripts/build_quiz.js`.
public struct QuizQuestion: Decodable, Equatable, Sendable {
  public let theme: String
  /// 1 facile, 2 moyenne, 3 difficile : décide des points.
  public let niveau: Int
  public let texte: String
  public let choix: [String]
  /// Rang de la bonne réponse dans `choix`.
  public let bonne: Int
  public let anecdote: String
  /// Clé de la fiche à proposer après la réponse.
  public let prenom: String?

  public init(theme: String, niveau: Int, texte: String, choix: [String], bonne: Int, anecdote: String, prenom: String?) {
    self.theme = theme
    self.niveau = niveau
    self.texte = texte
    self.choix = choix
    self.bonne = bonne
    self.anecdote = anecdote
    self.prenom = prenom
  }
}

/// `shared/quiz.json` : les questions, et celles de chaque quiz du jour.
public struct QuizData: Decodable, Sendable {
  public let debut: String
  public let jours: [[Int]]
  public let questions: [QuizQuestion]

  public static func load(from url: URL) throws -> QuizData {
    try JSONDecoder.combien.decode(QuizData.self, from: Data(contentsOf: url))
  }

  /// Les questions d'un jour, les mêmes pour tous et sur le site. La liste recommence quand elle est épuisée.
  public func duJour(_ date: Date, fuseau: TimeZone = .current) -> [QuizQuestion] {
    guard !jours.isEmpty, let depart = Self.numero(debut) else { return [] }
    // Calendrier grégorien quel que soit celui du téléphone : le jour doit être le même pour tous
    var calendrier = Calendar(identifier: .gregorian)
    calendrier.timeZone = fuseau
    let c = calendrier.dateComponents([.year, .month, .day], from: date)
    guard let jour = Self.numero(c.year ?? 0, c.month ?? 0, c.day ?? 0) else { return [] }
    let n = jours.count
    return jours[((jour - depart) % n + n) % n].map { questions[$0] }
  }

  private static func numero(_ cle: String) -> Int? {
    let p = cle.split(separator: "-").compactMap { Int($0) }
    return p.count == 3 ? numero(p[0], p[1], p[2]) : nil
  }

  private static func numero(_ annee: Int, _ mois: Int, _ jour: Int) -> Int? {
    var utc = Calendar(identifier: .gregorian)
    utc.timeZone = TimeZone(identifier: "UTC")!
    return utc.date(from: DateComponents(year: annee, month: mois, day: jour))
      .map { Int(($0.timeIntervalSince1970 / 86_400).rounded()) }
  }

  /// Six questions au hasard, de la plus facile à la plus difficile, thèmes et prénoms différents.
  public func libre<G: RandomNumberGenerator>(_ quiz: Content.QuizContent, using rng: inout G) -> [QuizQuestion] {
    var choisies: [QuizQuestion] = []
    for k in 0..<quiz.rounds {
      let niveau = 1 + k * quiz.points.count / quiz.rounds
      let libres = questions.filter { q in
        q.niveau == niveau && choisies.allSatisfy { $0.theme != q.theme && $0.prenom != q.prenom }
      }
      // Le thème d'abord : sinon le plus fourni reviendrait sans cesse
      let theme = Set(libres.map(\.theme)).sorted().randomElement(using: &rng)
      if let q = libres.filter({ $0.theme == theme }).randomElement(using: &rng) { choisies.append(q) }
    }
    return choisies
  }
}

/// Points d'un joueur, question par question.
public struct QuizScore: Equatable, Sendable {
  public struct Detail: Equatable, Sendable {
    public let juste: Bool
    /// Part des points due à une série de bonnes réponses.
    public let bonus: Int
    public let points: Int
  }

  public let detail: [Detail]
  public var justes: Int { detail.filter(\.juste).count }
  public var points: Int { detail.reduce(0) { $0 + $1.points } }
}

extension Rules {
  public func scorer(_ questions: [QuizQuestion], _ reponses: [Int]) -> QuizScore {
    let quiz = content.quiz
    var serie = 0
    return QuizScore(detail: zip(questions, reponses).map { q, r in
      guard r == q.bonne else {
        serie = 0
        return .init(juste: false, bonus: 0, points: 0)
      }
      let bonus = serie * quiz.bonusSerie
      serie += 1
      return .init(juste: true, bonus: bonus, points: quiz.points[q.niveau - 1] + bonus)
    })
  }

  public func verdict(justes: Int) -> String {
    content.quiz.verdicts.first { justes >= $0.min }?.text ?? ""
  }

  /// Résultat à partager, sans dévoiler les réponses. `jour` : nil en partie libre.
  public func textePartage(_ score: QuizScore, jour: Date?, fuseau: TimeZone = .current) -> String {
    let t = content.quiz.textes
    var titre = t.partageLibre
    if let jour {
      let f = DateFormatter()
      f.calendar = Calendar(identifier: .gregorian)
      f.locale = Locale(identifier: "fr_FR")
      f.timeZone = fuseau
      f.dateFormat = "d MMMM"
      var date = f.string(from: jour)
      if date.hasPrefix("1 ") { date = "1er " + date.dropFirst(2) }
      titre = Format.fill(t.partageJour, ["date": date])
    }
    return [titre, score.detail.map { $0.juste ? "🟩" : "🟥" }.joined(), resume(score)].joined(separator: "\n")
  }

  /// « 4 sur 6, 4 100 points »
  public func resume(_ score: QuizScore) -> String {
    Format.fill(content.quiz.textes.partageScore, [
      "justes": String(score.justes), "total": String(score.detail.count), "points": Format.number(score.points),
    ])
  }
}

/// Partie en cours. Type valeur, sans interface : testable tel quel.
public struct QuizGame: Sendable {
  public let joueurs: [String]
  public let questions: [QuizQuestion]
  /// Jour du quiz du jour ; nil en partie libre.
  public let jour: Date?
  /// Réponses de chaque joueur, dans l'ordre des questions.
  public private(set) var reponses: [[Int]]
  public private(set) var manche: Int
  public private(set) var finie = false

  /// `dejaDites` : réponses d'un quiz du jour interrompu, qui reprend où il en était.
  public init(joueurs: [String], questions: [QuizQuestion], jour: Date? = nil, dejaDites: [Int] = []) {
    self.joueurs = joueurs
    self.questions = questions
    self.jour = jour
    reponses = joueurs.map { _ in dejaDites }
    manche = min(dejaDites.count, questions.count - 1)
  }

  public var question: QuizQuestion { questions[manche] }
  public var seul: Bool { joueurs.count == 1 }
  public var derniere: Bool { manche + 1 >= questions.count }
  /// Tous les joueurs ont répondu : la bonne réponse peut s'afficher.
  public var revelee: Bool { reponses.allSatisfy { $0.count > manche } }
  /// Joueur dont c'est le tour.
  public var joueur: Int { reponses.firstIndex { $0.count <= manche } ?? 0 }

  public mutating func repondre(_ choix: Int) {
    guard !revelee, question.choix.indices.contains(choix) else { return }
    reponses[joueur].append(choix)
  }

  public mutating func suite() {
    guard revelee else { return }
    if derniere { finie = true } else { manche += 1 }
  }
}
