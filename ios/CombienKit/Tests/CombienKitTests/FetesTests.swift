import XCTest
@testable import CombienKit

final class FetesTests: XCTestCase {
  static let calendrier = try! FeteCalendar.load(from: SharedFixturesTests.root.appendingPathComponent("shared/fetes.json"))
  let planner = FetesPlanner(calendrier: FetesTests.calendrier)
  let textes = SharedFixturesTests.content.notifications.message

  var paris: Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "Europe/Paris")!
    return c
  }

  func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 8, _ min: Int = 0) -> Date {
    paris.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
  }

  func contacts(_ prenoms: String...) -> [ContactPrenom] {
    prenoms.enumerated().map { ContactPrenom(id: "\($0.offset)", prenom: $0.element) }
  }

  func plan(_ c: [ContactPrenom], _ r: FetesReglages = FetesReglages(), depuis: Date) -> [JourDeFete] {
    planner.planifier(planner.rapprocher(c, r).prenoms, r, depuis: depuis, calendar: paris)
  }

  // MARK: Calendrier

  func testCalendrierComplet() {
    XCTAssertEqual(Self.calendrier.fetes.count, 366)
    XCTAssertEqual(Self.calendrier.fetes["02-29"], ["Auguste"])
    for cible in Self.calendrier.alias.values { XCTAssertNotNil(Self.calendrier.fete(cible), cible) }
  }

  // MARK: Correspondance

  func testStricteApprochanteEtComposee() {
    func lien(_ p: String) -> (String, FeteCalendar.Lien)? {
      Self.calendrier.correspondance(p).map { ($0.fete.nom, $0.lien) }
    }
    XCTAssert(lien("gérard")! == ("Gérard", .stricte))
    XCTAssert(lien("Cathy")! == ("Catherine", .approchante))
    XCTAssert(lien("Jean-Pierre")! == ("Jean", .composee))
    XCTAssert(lien("Jean Pierre")! == ("Jean", .composee), "une espace vaut un tiret")
    XCTAssert(lien("Jean Baptiste")! == ("Jean-Baptiste", .stricte))
    XCTAssert(lien("Marie Thérèse")! == ("Thérèse", .approchante))
    for p in ["", "  ", "-", "Plombier", "🏠", "Mohamed"] { XCTAssertNil(lien(p), p) }
  }

  func testSurnomSeulementSiLePrenomNaPasDeFete() {
    let r = FetesReglages()
    func fete(_ prenom: String, _ surnom: String) -> String? {
      planner.rapprocher([ContactPrenom(id: "1", prenom: prenom, surnom: surnom)], r).prenoms.first?.fete.nom
    }
    XCTAssertEqual(fete("Gérard", "Philippe"), "Gérard")
    XCTAssertEqual(fete("Zzz", "Philippe"), "Philippe")
    XCTAssertEqual(fete("", "Cathy"), "Catherine")
    XCTAssertEqual(fete("Jean-Pierre", "Philippe"), "Philippe", "un surnom sûr l'emporte sur un composé à confirmer")
    XCTAssertEqual(planner.rapprocher(contacts("Zzz", ""), r).sansFete, 2)
  }

  // MARK: Planification

  func testUneNotificationParJourRegroupeLesContacts() {
    let jours = plan(contacts("Pierre", "Paul", "pierre", "Philippe"), depuis: date(2027, 1, 1))
    XCTAssertEqual(jours.map(\.id), ["2027-05-03", "2027-06-29"])
    XCTAssertEqual(jours[1].prenoms.map(\.contacts.count), [1, 2])
  }

  func testComposeDesactiveParDefaut() {
    XCTAssertTrue(plan(contacts("Jean-Pierre"), depuis: date(2027, 1, 1)).isEmpty)
    var r = FetesReglages()
    r.composesConfirmes = ["JEAN-PIERRE"]
    XCTAssertEqual(plan(contacts("Jean Pierre"), r, depuis: date(2027, 1, 1)).map(\.id), ["2027-12-27"])
  }

  func testExclusions() {
    var r = FetesReglages()
    r.contactsExclus = ["0"]
    r.prenomsExclus = ["GERARD"]
    let jours = plan(contacts("Philippe", "Philippe", "Gérard", "Luc"), r, depuis: date(2027, 1, 1))
    XCTAssertEqual(jours.map(\.id), ["2027-05-03", "2027-10-18"])
    XCTAssertEqual(jours[0].prenoms[0].contacts.map(\.id), ["1"])
  }

  func testDateChoisieEtDateInconnueIgnoree() {
    var r = FetesReglages()
    r.dates = ["JEAN": "06-24", "PHILIPPE": "01-01"]
    XCTAssertEqual(plan(contacts("Jean", "Philippe"), r, depuis: date(2027, 1, 1)).map(\.id), ["2027-05-03", "2027-06-24"])
  }

  func testJourMemeAvantEtApresLHeure() {
    XCTAssertEqual(plan(contacts("Philippe"), depuis: date(2027, 5, 3, 8, 59)).map(\.id), ["2027-05-03"])
    XCTAssertEqual(plan(contacts("Philippe"), depuis: date(2027, 5, 3, 9, 0)).map(\.id), ["2028-05-03"])
  }

  func test29Fevrier() {
    XCTAssertEqual(plan(contacts("Auguste"), depuis: date(2027, 1, 1)).map(\.id), ["2027-02-28"])
    XCTAssertEqual(plan(contacts("Auguste"), depuis: date(2028, 1, 1)).map(\.id), ["2028-02-29"])
    let groupe = plan(contacts("Auguste", "Romain"), depuis: date(2027, 1, 1))
    XCTAssertEqual(groupe.map(\.prenoms.count), [2], "le 28 février reste un seul jour")
  }

  func testChangementDHeure() {
    // 28/03/2027 et 31/10/2027 à Paris : aucun jour sauté ni doublé
    XCTAssertEqual(
      plan(contacts("Habib", "Gontran", "Gwladys"), depuis: date(2027, 3, 26, 23, 30)).map(\.id),
      ["2027-03-27", "2027-03-28", "2027-03-29"])
    XCTAssertEqual(
      plan(contacts("Bienvenue", "Quentin", "Hubert"), depuis: date(2027, 10, 29, 23, 30)).map(\.id),
      ["2027-10-30", "2027-10-31", "2027-11-03"])
  }

  func testPlusDe64DatesGardeLesPlusProches() {
    let tous = Self.calendrier.fetes.values.flatMap { $0 }.enumerated().map { ContactPrenom(id: "\($0.offset)", prenom: $0.element) }
    let jours = plan(tous, depuis: date(2027, 1, 1))
    XCTAssertEqual(jours.count, 60)
    XCTAssertEqual(jours.first?.id, "2027-01-02")
    XCTAssertEqual(jours.map(\.id), jours.map(\.id).sorted())
    XCTAssertEqual(Set(jours.map(\.id)).count, 60)
    XCTAssertLessThan(jours.last!.id, "2027-03-15")
  }

  // MARK: Textes

  func message(_ c: [ContactPrenom], _ vivants: [String: Int]) -> FeteMessage {
    FeteMessage(plan(c, depuis: date(2027, 1, 1))[0], vivants: vivants, textes: textes)
  }

  func testMessageStrict() {
    let m = message(contacts("Philippe", "philippe"), ["PHILIPPE": 361000])
    XCTAssertEqual(m.titre, "Bonne fête aux Philippe\u{A0}!")
    XCTAssertEqual(m.corps, "Il en reste environ 361\u{202F}000, dont 2 dans votre téléphone.")
    XCTAssertTrue(message(contacts("Gerard"), ["GERARD": 1000]).titre.contains("Gérard"), "les accents viennent du calendrier")
  }

  func testMessageApprochantEstExplique() {
    let m = message(contacts("Cathy", "Katia"), ["CATHERINE": 300000])
    XCTAssertEqual(m.titre, "C'est la fête des Catherine")
    XCTAssertEqual(m.corps, "Fête approchante pour Cathy et Katia\u{A0}: pas de fête à ce nom, c'est la plus proche. Il reste environ 300\u{202F}000 Catherine.")
    XCTAssertFalse(m.corps.contains("dont"), "Cathy n'est pas comptée parmi les Catherine")
  }

  func testMessageMixteEtPlusieursPrenoms() {
    let mixte = message(contacts("Catherine", "Cathy"), ["CATHERINE": 300000])
    XCTAssertEqual(mixte.titre, "Bonne fête aux Catherine\u{A0}!")
    XCTAssertTrue(mixte.corps.contains("dont 1 dans votre téléphone. Fête approchante pour Cathy"))
    let trois = message(contacts("Michel", "Gabriel", "Raphaël"), [:])
    XCTAssertEqual(trois.titre, "Bonne fête aux Gabriel, aux Michel et à d'autres\u{A0}!")
  }
}
