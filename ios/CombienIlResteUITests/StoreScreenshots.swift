import XCTest

/// Captures d'écran de la fiche App Store. Ne s'exécute que si SCREENSHOT_DIR
/// est défini : voir `scripts/store_screenshots.sh`.
final class StoreScreenshots: XCTestCase {
  private var directory: URL!
  /// Date figée des captures : le 19 février, le prénom du jour est Berthe.
  /// Écran de présentation déjà vu ; annonces fictives, pour ne pas dépendre de la base en ligne.
  private let jour = ["-jour", "2027-02-19", "-nouveautes.1.2", "YES", "-annonces", "YES"]

  override func setUpWithError() throws {
    guard let path = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"], !path.isEmpty else {
      throw XCTSkip("SCREENSHOT_DIR non défini")
    }
    directory = URL(fileURLWithPath: path)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    continueAfterFailure = false
  }

  /// Les numéros donnent l'ordre de la fiche App Store ; le parcours, lui, part d'une progression vierge.
  @MainActor
  func testCaptures() throws {
    let app = XCUIApplication()

    // 4. Accueil, progression vierge
    app.launchArguments = jour + ["-reset", "YES"]
    app.launch()
    let champ = app.textFields["defi-estimation"]
    XCTAssertTrue(champ.waitForExistence(timeout: 15))
    try shoot("04-accueil")

    // Défi du jour relevé, pour lancer la série et un premier trophée
    champ.tap()
    champ.typeText("50000")
    app.buttons["Valider"].tap()
    XCTAssertTrue(app.staticTexts["1 jour de suite"].waitForExistence(timeout: 5))

    // Quelques fiches consultées, pour peupler les trophées
    for prenom in ["KEVIN", "YVETTE", "ADOLPHE", "CLAUDE", "PHILIPPE"] {
      app.terminate()
      app.launchArguments = jour + ["-prenom", prenom]
      app.launch()
      XCTAssertTrue(app.staticTexts["vivants"].waitForExistence(timeout: 15), prenom)
    }

    // 1. Fiche de Philippe
    sleep(4) // le bandeau de badge se retire
    try shoot("01-fiche")

    // 3. Prénoms jumeaux, origine et régions, puis 7. Quotient de Pouvoir et personnalités
    amener("Ses prénoms jumeaux", in: app)
    try shoot("03-jumeaux")
    amener("Quotient de Pouvoir", in: app)
    try shoot("07-pouvoir")

    // 8. Trophées
    onglet("Trophées", in: app).tap()
    sleep(2)
    try shoot("08-trophees")

    // 6. Quiz : la première question à choix multiples
    onglet("Quiz", in: app).tap()
    let joueur1 = app.textFields["joueur-1"]
    XCTAssertTrue(joueur1.waitForExistence(timeout: 10))
    app.buttons["Retirer le joueur 2"].tap()
    joueur1.tap()
    joueur1.typeText("Ana")
    app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "C'est parti")).firstMatch.tap()
    let estimation = app.textFields["estimation"]
    let annee = app.buttons.matching(NSPredicate(format: "label MATCHES %@", "^(19|20)[0-9]{2}$")).firstMatch
    for round in 1...6 {
      XCTAssertTrue(app.staticTexts["Question \(round)/6"].waitForExistence(timeout: 10))
      if annee.exists || round == 6 { break }
      estimation.tap()
      estimation.typeText("50000")
      app.buttons["OK"].tap()
      app.buttons["Question suivante →"].tap()
    }
    sleep(1)
    try shoot("06-quiz")

    // 2. Duel : le verdict et ses courbes
    app.terminate()
    app.launchArguments = jour + ["-duel", "KEVIN/GERARD"]
    app.launch()
    XCTAssertTrue(app.descendants(matching: .any)["score-duel"].firstMatch.waitForExistence(timeout: 15))
    sleep(1)
    try shoot("02-duel")

    // 5. Carte à partager
    app.terminate()
    app.launchArguments = jour + ["-prenom", "PHILIPPE", "-partage", "YES"]
    app.launch()
    XCTAssertTrue(app.buttons["partager-image"].waitForExistence(timeout: 15))
    sleep(1)
    try shoot("05-partage")

    // 9. Notifications et 10. fêtes des contacts, avec un carnet fictif
    app.terminate()
    app.launchArguments = jour + ["-contacts", "Philippe,Philippe,Cathy,Sylvie,Gérard,Jean-Pierre"]
    app.launch()
    XCTAssertTrue(app.buttons["notifications"].waitForExistence(timeout: 15))
    app.buttons["notifications"].tap()
    let fetes = app.switches["fetes-actives"]
    XCTAssertTrue(fetes.waitForExistence(timeout: 5))
    fetes.switches.firstMatch.tap()
    let alerte = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
    if alerte.waitForExistence(timeout: 5) { alerte.buttons.element(boundBy: alerte.buttons.count - 1).tap() }
    let voirFetes = app.buttons["voir-fetes"]
    XCTAssertTrue(voirFetes.waitForExistence(timeout: 5))
    let annonces = app.switches["annonces-actives"]
    for _ in 0..<4 where !annonces.isHittable { app.swipeUp(velocity: .slow) }
    annonces.switches.firstMatch.tap()
    sleep(1)
    try shoot("09-notifications")

    for _ in 0..<4 where !voirFetes.isHittable { app.swipeDown(velocity: .slow) }
    voirFetes.tap()
    XCTAssertTrue(app.staticTexts["Philippe (2)"].waitForExistence(timeout: 5))
    sleep(1)
    try shoot("10-fetes")
  }

  /// Fait défiler la fiche jusqu'à la carte `titre`, amenée sous l'en-tête.
  @MainActor
  private func amener(_ titre: String, in app: XCUIApplication) {
    let carte = app.staticTexts.matching(NSPredicate(format: "label ==[c] %@", titre)).firstMatch
    for _ in 0..<10 where !carte.exists || carte.frame.minY > app.frame.height * 0.8 {
      app.swipeUp(velocity: .slow)
    }
    XCTAssertTrue(carte.exists, titre)
    let cible = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2))
    carte.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
      .press(forDuration: 0.1, thenDragTo: cible, withVelocity: .slow, thenHoldForDuration: 0.5)
    sleep(1)
  }

  /// Onglet de la barre : en bas sur iPhone, en haut sur iPad.
  @MainActor
  private func onglet(_ titre: String, in app: XCUIApplication) -> XCUIElement {
    let bouton = app.tabBars.buttons[titre]
    return bouton.exists ? bouton : app.buttons[titre].firstMatch
  }

  @MainActor
  private func shoot(_ name: String) throws {
    let png = XCUIScreen.main.screenshot().pngRepresentation
    try png.write(to: directory.appendingPathComponent("\(name).png"))
  }
}
