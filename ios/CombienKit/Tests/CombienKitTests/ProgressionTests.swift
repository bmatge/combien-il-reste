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

  let result = DefiResult(prenom: "YVETTE", guess: 80000, actual: 86347, score: 936)

  func testBadgesAreWellFormed() {
    XCTAssertGreaterThanOrEqual(content.badges.count, 12)
    XCTAssertEqual(Set(content.badges.map(\.id)).count, content.badges.count, "identifiants uniques")
    let known: Set = ["consultes", "statut", "statuts", "eggs", "defis", "serie", "defi_score", "quiz_record"]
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

  func testDefiOncePerDay() {
    var p = Progression()
    XCTAssertTrue(p.recordDefi(result, on: day(2026, 12, 21), calendar: cal))
    let other = DefiResult(prenom: "YVETTE", guess: 1, actual: 86347, score: 1)
    XCTAssertFalse(p.recordDefi(other, on: day(2026, 12, 21, hour: 23), calendar: cal), "une seule tentative par jour")
    XCTAssertEqual(p.defi(on: day(2026, 12, 21), calendar: cal), result)
    XCTAssertNil(p.defi(on: day(2026, 12, 22), calendar: cal))
    XCTAssertTrue(p.isUnlocked(badge("defi"), calendar: cal))
    XCTAssertTrue(p.isUnlocked(badge("mille"), calendar: cal))
  }

  func testStreak() {
    var p = Progression()
    XCTAssertEqual(p.streak(today: day(2026, 12, 21), calendar: cal), 0)
    p.recordDefi(result, on: day(2026, 12, 19), calendar: cal)
    p.recordDefi(result, on: day(2026, 12, 20), calendar: cal)
    XCTAssertEqual(p.streak(today: day(2026, 12, 21), calendar: cal), 2, "la série tient jusqu'à ce soir")
    p.recordDefi(result, on: day(2026, 12, 21), calendar: cal)
    XCTAssertEqual(p.streak(today: day(2026, 12, 21), calendar: cal), 3)
    XCTAssertTrue(p.isUnlocked(badge("serie3"), calendar: cal))
    XCTAssertFalse(p.isUnlocked(badge("serie7"), calendar: cal))

    // Un jour manqué : la série en cours retombe, la meilleure reste.
    XCTAssertEqual(p.streak(today: day(2026, 12, 23), calendar: cal), 0)
    p.recordDefi(result, on: day(2026, 12, 23), calendar: cal)
    XCTAssertEqual(p.streak(today: day(2026, 12, 23), calendar: cal), 1)
    XCTAssertEqual(p.bestStreak(calendar: cal), 3)
    XCTAssertTrue(p.isUnlocked(badge("serie3"), calendar: cal), "un badge acquis le reste")
  }

  func testStreakAcrossYearAndMonth() {
    var p = Progression()
    for d in [day(2026, 12, 30), day(2026, 12, 31), day(2027, 1, 1), day(2027, 1, 2)] {
      p.recordDefi(result, on: d, calendar: cal)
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
    p.recordDefi(result, on: day(2026, 12, 21), calendar: cal)
    p.recordQuiz(score: 4200, players: 1)
    let decoded = try JSONDecoder().decode(Progression.self, from: JSONEncoder().encode(p))
    XCTAssertEqual(decoded, p)
  }

  func testDefiDiffersFromWidget() throws {
    let data = try WidgetData.load(from: SharedFixturesTests.root.appendingPathComponent("data/widget.json"))
    for offset in 0..<366 {
      let d = cal.date(byAdding: .day, value: offset, to: day(2026, 1, 1))!
      XCTAssertNotEqual(data.defiDuJour(d, calendar: cal), data.prenomDuJour(d, calendar: cal))
    }
  }
}
