import XCTest
@testable import CombienKit

final class ProgressionTests: XCTestCase {
  let content = SharedFixturesTests.content
  var cal: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "Europe/Paris")!
    return c
  }()

  func day(_ y: Int, _ m: Int, _ d: Int, hour: Int = 12) -> Date {
    cal.date(from: DateComponents(year: y, month: m, day: d, hour: hour))!
  }

  func badge(_ id: String) -> Content.Badge {
    content.badges.first { $0.id == id }!
  }

  func jouer(_ p: inout Progression, _ date: Date, justes: Int = 3) {
    p.recordQuizDuJour([0, 1, 2, 3, 0, 1], justes: justes, on: date, calendar: cal)
  }

  func testBadgesAreWellFormed() {
    XCTAssertGreaterThanOrEqual(content.badges.count, 12)
    XCTAssertEqual(Set(content.badges.map(\.id)).count, content.badges.count, "identifiants uniques")
    let known: Set = ["consultes", "statut", "statuts", "eggs", "defis", "serie", "sans_faute", "quiz_record"]
    for b in content.badges {
      XCTAssertTrue(known.contains(b.type), "type inconnu : \(b.type)")
      if b.type == "statut" {
        XCTAssertTrue(content.statuts.contains { $0.label == b.valeur }, "statut inconnu : \(b.valeur ?? "")")
      } else {
        XCTAssertNotNil(b.seuil, b.id)
      }
    }
    XCTAssertTrue(Progression().unlocked(in: content.badges, calendar: cal).isEmpty, "rien n'est débloqué au départ")
  }

  func testConsultations() {
    var p = Progression()
    p.recordConsultation(prenom: "JEAN", statut: "Commun", hasEgg: false)
    p.recordConsultation(prenom: "YVETTE", statut: "Commun", hasEgg: true)
    p.recordConsultation(prenom: "JEAN", statut: "Commun", hasEgg: false)
    XCTAssertEqual(p.consultes, ["JEAN", "YVETTE"], "sans doublon, le plus récent d'abord")
    XCTAssertEqual(p.eggs, ["YVETTE"])
    XCTAssertTrue(p.isUnlocked(badge("premier")))
    XCTAssertTrue(p.isUnlocked(badge("oeuf")))
    XCTAssertFalse(p.isUnlocked(badge("curieux")))
    XCTAssertFalse(p.isUnlocked(badge("extinction")))

    p.recordConsultation(prenom: "CLAUDIUS", statut: "En voie d'extinction", hasEgg: true)
    XCTAssertTrue(p.isUnlocked(badge("extinction")))
    XCTAssertEqual(p.advancement(of: badge("quatre_statuts")).value, 2)
    for i in 0..<8 { p.recordConsultation(prenom: "P\(i)", statut: "Rare", hasEgg: false) }
    XCTAssertTrue(p.isUnlocked(badge("curieux")))
  }

  func testQuizDuJourUnSeulEssai() {
    var p = Progression()
    let d = day(2026, 12, 28)
    p.recordQuizDuJour([1, 2], justes: nil, on: d, calendar: cal)
    XCTAssertEqual(p.quizDuJour(on: d, calendar: cal)?.reponses, [1, 2], "interrompu : les réponses restent")
    XCTAssertFalse(p.isUnlocked(badge("defi"), calendar: cal), "pas encore terminé")
    jouer(&p, d)
    XCTAssertTrue(p.isUnlocked(badge("defi"), calendar: cal))
    XCTAssertFalse(p.isUnlocked(badge("mille"), calendar: cal))
    jouer(&p, day(2026, 12, 28, hour: 23), justes: 6)
    XCTAssertEqual(p.quizDuJour(on: d, calendar: cal)?.justes, 3, "un seul essai par jour")
    XCTAssertNil(p.quizDuJour(on: day(2026, 12, 29), calendar: cal))
    jouer(&p, day(2026, 12, 29), justes: 6)
    XCTAssertTrue(p.isUnlocked(badge("mille"), calendar: cal))
  }

  /// Progression écrite par la 1.1 : sans `quizJours`, et avec des défis du jour.
  func testProgressionDeLaVersionPrecedente() throws {
    let ancienne = """
    {"consultes":["JEAN","YVETTE"],"statuts":["Commun"],"eggs":["YVETTE"],"quizRecord":4200,
     "defis":{"2026-12-26":{"prenom":"A","guess":1,"actual":2,"score":936},"2026-12-27":{"prenom":"B","guess":1,"actual":2,"score":10}}}
    """
    var p = try JSONDecoder().decode(Progression.self, from: Data(ancienne.utf8))
    XCTAssertEqual(p.consultes, ["JEAN", "YVETTE"])
    XCTAssertEqual(p.quizRecord, 4200)
    XCTAssertTrue(p.isUnlocked(badge("mille"), calendar: cal), "badge acquis avec un défi")
    jouer(&p, day(2026, 12, 28))
    XCTAssertEqual(p.streak(today: day(2026, 12, 28), calendar: cal), 3, "la série continue avec le quiz du jour")
  }

  func testStreak() {
    var p = Progression()
    XCTAssertEqual(p.streak(today: day(2026, 12, 21), calendar: cal), 0)
    jouer(&p, day(2026, 12, 19))
    jouer(&p, day(2026, 12, 20))
    XCTAssertEqual(p.streak(today: day(2026, 12, 21), calendar: cal), 2, "la série tient jusqu'à ce soir")
    jouer(&p, day(2026, 12, 21))
    XCTAssertEqual(p.streak(today: day(2026, 12, 21), calendar: cal), 3)
    XCTAssertTrue(p.isUnlocked(badge("serie3"), calendar: cal))
    XCTAssertFalse(p.isUnlocked(badge("serie7"), calendar: cal))

    // Un jour manqué : la série en cours retombe, la meilleure reste.
    XCTAssertEqual(p.streak(today: day(2026, 12, 23), calendar: cal), 0)
    jouer(&p, day(2026, 12, 23))
    XCTAssertEqual(p.streak(today: day(2026, 12, 23), calendar: cal), 1)
    XCTAssertEqual(p.bestStreak(calendar: cal), 3)
    XCTAssertTrue(p.isUnlocked(badge("serie3"), calendar: cal), "un badge acquis le reste")
  }

  func testStreakAcrossYearAndMonth() {
    var p = Progression()
    for d in [day(2026, 12, 30), day(2026, 12, 31), day(2027, 1, 1), day(2027, 1, 2)] {
      jouer(&p, d)
    }
    XCTAssertEqual(p.streak(today: day(2027, 1, 2), calendar: cal), 4)
    XCTAssertEqual(p.bestStreak(calendar: cal), 4)
  }

  func testQuizRecordSoloOnly() {
    var p = Progression()
    XCTAssertFalse(p.recordQuiz(score: 5500, players: 2), "le multijoueur ne compte pas")
    XCTAssertTrue(p.recordQuiz(score: 4200, players: 1))
    XCTAssertFalse(p.recordQuiz(score: 3000, players: 1))
    XCTAssertEqual(p.quizRecord, 4200)
    XCTAssertTrue(p.isUnlocked(badge("quiz4000")))
    XCTAssertFalse(p.isUnlocked(badge("quiz5000")))
  }

  func testCodableRoundTrip() throws {
    var p = Progression()
    p.recordConsultation(prenom: "YVETTE", statut: "Commun", hasEgg: true)
    jouer(&p, day(2026, 12, 21))
    p.recordQuiz(score: 4200, players: 1)
    let decoded = try JSONDecoder().decode(Progression.self, from: JSONEncoder().encode(p))
    XCTAssertEqual(decoded, p)
  }
}
