import Foundation

/// Une question du quiz.
public struct QuizQuestion: Equatable, Sendable {
  public enum Kind: Equatable, Sendable {
    /// Estimation libre du nombre de vivants.
    case estimate(prenom: String, actual: Int)
    /// QCM : année de décès d'une personnalité.
    case qcm(subtitle: String?, image: String?, correct: Int, choices: [Int], explanation: String)
  }

  public let question: String
  public let kind: Kind
}

public struct QuizResult: Equatable, Sendable {
  /// Estimation ou choix du joueur.
  public let guess: Int
  public let score: Int
}

/// Partie de quiz : machine à états setup → round → reveal → final, à l'identique
/// de `src/pages/Quiz.jsx`. Type valeur, sans interface : testable tel quel.
public struct QuizGame: Sendable {
  public enum Phase: Equatable, Sendable { case setup, round, reveal, final }

  public let rules: Rules
  public private(set) var phase: Phase = .setup
  public private(set) var players: [String] = []
  public private(set) var scores: [Int] = []
  public private(set) var questions: [QuizQuestion] = []
  public private(set) var round = 0
  /// Joueur dont c'est le tour pendant un round.
  public private(set) var currentPlayer = 0
  private var pending: [Int] = []
  public private(set) var roundResults: [QuizResult]?

  public init(rules: Rules) {
    self.rules = rules
  }

  public var question: QuizQuestion? { questions.indices.contains(round) ? questions[round] : nil }
  public var isLastRound: Bool { round + 1 >= questions.count }
  /// Nombre de joueurs ayant déjà répondu à la question en cours.
  public var answeredCount: Int { pending.count }

  public mutating func start(players: [String], questions: [QuizQuestion]) {
    self.players = players
    self.scores = players.map { _ in 0 }
    self.questions = questions
    round = 0
    currentPlayer = 0
    pending = []
    roundResults = nil
    phase = questions.isEmpty ? .final : .round
  }

  /// Réponse du joueur courant. Quand tous ont répondu, passe à la révélation.
  public mutating func answer(_ value: Int) {
    guard phase == .round, let q = question, value >= 0 else { return }
    pending.append(value)
    if pending.count < players.count {
      currentPlayer += 1
      return
    }
    let results = pending.map { g -> QuizResult in
      switch q.kind {
      case .estimate(_, let actual):
        return QuizResult(guess: g, score: rules.score(guess: g, actual: actual))
      case .qcm(_, _, let correct, _, _):
        return QuizResult(guess: g, score: g == correct ? rules.content.quiz.scoreMax : 0)
      }
    }
    roundResults = results
    for (i, r) in results.enumerated() { scores[i] += r.score }
    phase = .reveal
  }

  public mutating func next() {
    guard phase == .reveal else { return }
    if isLastRound {
      phase = .final
    } else {
      round += 1
      currentPlayer = 0
      pending = []
      roundResults = nil
      phase = .round
    }
  }

  public mutating func restart() {
    self = QuizGame(rules: rules)
  }

  /// Classement final, du meilleur score au moins bon.
  public var ranking: [(name: String, score: Int)] {
    zip(players, scores).map { (name: $0, score: $1) }.sorted { $0.score > $1.score }
  }

  public var maxTotal: Int { rules.content.quiz.rounds * rules.content.quiz.scoreMax }
}

/// Tirage des questions : 3 prénoms communs, 2 rares et 1 personnalité, mélangés.
public enum QuizBuilder {
  public static func build<G: RandomNumberGenerator>(
    content: Content,
    using rng: inout G,
    stats: (String) async -> PrenomStats?
  ) async -> [QuizQuestion] {
    let q = content.quiz
    let t = q.textes

    func pick(_ pool: [String], count: Int) async -> [PrenomStats] {
      var out: [PrenomStats] = []
      for prenom in pool.shuffled(using: &rng) {
        if out.count >= count { break }
        if let s = await stats(prenom), s.vivants > q.vivantsMin { out.append(s) }
      }
      return out
    }

    let communs = await pick(q.prenomsCommuns, count: q.nbCommuns)
    let rares = await pick(q.prenomsRares, count: q.nbRares)

    var questions = (rares + communs).map { s -> QuizQuestion in
      let prenom = Format.prenom(s.prenom)
      return QuizQuestion(
        question: Format.fill(t.questionCombienDe, ["de_prenom": Format.de(prenom)]),
        kind: .estimate(prenom: prenom, actual: s.vivants)
      )
    }

    // Une personnalité tirée parmi les prénoms déjà chargés
    if q.nbCelebrites > 0 {
      for s in (communs + rares).shuffled(using: &rng) {
        guard let celeb = s.celebrites.randomElement(using: &rng) else { continue }
        guard let annee = celeb.anneeDeces, annee != 0, let age = celeb.ageDeces, age != 0 else { continue }
        questions.append(QuizQuestion(
          question: Format.fill(t.questionAnnee, ["nom": celeb.nomComplet]),
          kind: .qcm(
            subtitle: celeb.categorie,
            image: celeb.image,
            correct: annee,
            choices: yearChoices(correct: annee, maxOffset: q.ecartAnneeMax, using: &rng),
            explanation: Format.fill(
              t.explicationAnnee,
              ["nom": celeb.nomComplet, "annee": String(annee), "age": String(age)]
            )
          )
        ))
        break
      }
    }

    return Array(questions.shuffled(using: &rng).prefix(q.rounds))
  }

  /// 4 années distinctes, dont la bonne, à ±1…maxOffset ans, sans jamais dépasser `latest`
  /// (l'année en cours) : une année de décès future se repère sans rien savoir.
  public static func yearChoices<G: RandomNumberGenerator>(
    correct: Int, maxOffset: Int, latest: Int = currentYear, using rng: inout G
  ) -> [Int] {
    // 3 écarts au moins, pour qu'il reste 3 mauvaises réponses quand seules les années passées sont permises.
    let reach = max(maxOffset, 3)
    var choices: Set<Int> = [correct]
    while choices.count < 4 {
      let offset = Int.random(in: 1...reach, using: &rng) * (Bool.random(using: &rng) ? 1 : -1)
      let year = correct + offset
      if year <= max(latest, correct) { choices.insert(year) }
    }
    return Array(choices).shuffled(using: &rng)
  }

  /// Année en cours, plafond des années proposées.
  public static var currentYear: Int { Calendar.current.component(.year, from: Date()) }
}
