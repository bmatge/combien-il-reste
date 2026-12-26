import XCTest

/// Captures d'écran de la fiche App Store. Ne s'exécute que si SCREENSHOT_DIR
/// est défini : voir `scripts/store_screenshots.sh`.
final class StoreScreenshots: XCTestCase {
  private var directory: URL!
  /// Date figée des captures : le 19 février, le prénom du jour est Berthe.
  /// Écran de présentation déjà vu ; annonces fictives, pour ne pas dépendre de la base en ligne.
  private let jour = ["-jour", "2027-02-19", "-nouveautes.1.1", "YES", "-annonces", "YES"]

  override func setUpWithError() throws {
    guard let path = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"], !path.isEmpty else {
      throw XCTSkip("SCREENSHOT_DIR non défini")
    }
    directory = URL(fileURLWithPath: path)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    continueAfterFailure = false
  }

  @MainActor
  func testCaptures() throws {
    // 1. Accueil, progression vierge
    let app = XCUIApplication()
    app.launchArguments = jour + ["-reset", "YES"]
    app.launch()
    let champ = app.textFields["defi-estimation"]
    XCTAssertTrue(champ.waitForExistence(timeout: 15))
    try shoot("01-accueil")

    // Défi du jour relevé, pour lancer la série et un premier trophée
    champ.tap()
    champ.typeText("50000")
    app.buttons["Valider"].tap()
    XCTAssertTrue(app.staticTexts["1 jour de suite"].waitForExistence(timeout: 5))

    // Quelques fiches consultées, pour peupler les trophées
    for prenom in ["KEVIN", "YVETTE", "ADOLPHE", "CLAUDE", "BERNARD"] {
      app.terminate()
      app.launchArguments = jour + ["-prenom", prenom]
      app.launch()
      XCTAssertTrue(app.staticTexts["vivants"].waitForExistence(timeout: 15), prenom)
    }

    // 2. Fiche de Bernard
    sleep(4) // le bandeau de badge se retire
    try shoot("02-fiche")

    // 3. Quotient de pouvoir et personnalités : le titre de la carte est amené sous l'en-tête
    let pouvoir = app.staticTexts.matching(NSPredicate(format: "label ==[c] %@", "Quotient de Pouvoir")).firstMatch
    for _ in 0..<10 where !pouvoir.exists || pouvoir.frame.minY > app.frame.height * 0.8 {
      app.swipeUp(velocity: .slow)
    }
    XCTAssertTrue(pouvoir.exists)
    let cible = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2))
    pouvoir.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
      .press(forDuration: 0.1, thenDragTo: cible, withVelocity: .slow, thenHoldForDuration: 0.5)
    sleep(1)
    try shoot("03-pouvoir")

    // 4. Trophées
    onglet("Trophées", in: app).tap()
    sleep(2)
    try shoot("04-trophees")

    // 5. Quiz : la première question à choix multiples
    onglet("Quiz", in: app).tap()
    let joueur1 = app.textFields["joueur-1"]
    XCTAssertTrue(joueur1.waitForExistence(timeout: 10))
    app.buttons["Retirer le joueur 2"].tap()
    joueur1.tap()
    joueur1.typeText("Ana")
    app.buttons["C'est parti !"].tap()
    let estimation = app.textFields["estimation"]
    let annee = app.buttons.matching(NSPredicate(format: "label MATCHES %@", "^(19|20)[0-9]{2}$")).firstMatch
    for round in 1...6 {
      XCTAssertTrue(app.staticTexts["Round \(round)/6"].waitForExistence(timeout: 10))
      if annee.exists || round == 6 { break }
      estimation.tap()
      estimation.typeText("50000")
      app.buttons["OK"].tap()
      app.buttons["Question suivante →"].tap()
    }
    sleep(1)
    try shoot("05-quiz")

    // 6. Carte à partager
    app.terminate()
    app.launchArguments = jour + ["-prenom", "BERNARD", "-partage", "YES"]
    app.launch()
    XCTAssertTrue(app.buttons["partager-image"].waitForExistence(timeout: 15))
    sleep(1)
    try shoot("06-partage")

    // 7. Notifications et 8. fêtes des contacts, avec un carnet fictif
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
    try shoot("07-notifications")

    for _ in 0..<4 where !voirFetes.isHittable { app.swipeDown(velocity: .slow) }
    voirFetes.tap()
    XCTAssertTrue(app.staticTexts["Philippe (2)"].waitForExistence(timeout: 5))
    sleep(1)
    try shoot("08-fetes")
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
