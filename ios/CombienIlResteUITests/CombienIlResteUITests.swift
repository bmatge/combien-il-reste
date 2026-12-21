import XCTest

/// Parcours minimal : rechercher « Yvette », voir le nombre de vivants, ouvrir le partage.
final class CombienIlResteUITests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  @MainActor
  func testRechercheYvettePuisPartage() {
    let app = XCUIApplication()
    app.launch()

    let search = app.searchFields.firstMatch
    XCTAssertTrue(search.waitForExistence(timeout: 10))
    search.tap()
    search.typeText("Yvette\n")

    // Nombre de vivants de la fiche (fixture shared/fixtures/stats/YVETTE.json)
    let vivants = app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "86\u{202F}347")).firstMatch
    XCTAssertTrue(vivants.waitForExistence(timeout: 10), "le nombre de vivants de Yvette est affiché")
    XCTAssertTrue(app.staticTexts["Yvette"].exists)

    app.buttons["Partager"].firstMatch.tap()
    XCTAssertTrue(app.buttons["partager-image"].waitForExistence(timeout: 10), "la feuille de partage est ouverte")
  }

  /// Une partie complète à un joueur : inscription, 6 questions, classement final.
  @MainActor
  func testPartieDeQuizComplete() {
    let app = XCUIApplication()
    app.launchArguments = ["-onglet", "quiz", "-reset", "YES"]
    app.launch()

    let joueur1 = app.textFields["joueur-1"]
    XCTAssertTrue(joueur1.waitForExistence(timeout: 10))
    // Retirer le deuxième joueur ne doit pas faire planter l'écran
    app.buttons["Retirer le joueur 2"].tap()
    XCTAssertFalse(app.textFields["joueur-2"].exists)
    joueur1.tap()
    joueur1.typeText("Ana")
    app.buttons["C'est parti !"].tap()

    let estimation = app.textFields["estimation"]
    let annee = app.buttons.matching(NSPredicate(format: "label MATCHES %@", "^(19|20)[0-9]{2}$")).firstMatch
    let suivante = app.buttons["Question suivante →"]
    let classement = app.buttons["Voir le classement final"]

    for round in 1...6 {
      XCTAssertTrue(app.staticTexts["Round \(round)/6"].waitForExistence(timeout: 10), "round \(round)")
      if estimation.exists {
        estimation.tap()
        estimation.typeText("50000")
        app.buttons["OK"].tap()
      } else {
        XCTAssertTrue(annee.waitForExistence(timeout: 5), "question à choix multiples")
        annee.tap()
      }
      if round < 6 {
        XCTAssertTrue(suivante.waitForExistence(timeout: 5))
        suivante.tap()
      } else {
        XCTAssertTrue(classement.waitForExistence(timeout: 5))
        classement.tap()
      }
    }

    XCTAssertTrue(app.staticTexts["Classement final"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.buttons["Rejouer"].exists)
  }

  /// Défi du jour : une estimation, un score, un badge, puis plus de saisie possible.
  @MainActor
  func testDefiDuJourEtBadge() {
    let app = XCUIApplication()
    app.launchArguments = ["-reset", "YES"]
    app.launch()

    let champ = app.textFields["defi-estimation"]
    XCTAssertTrue(champ.waitForExistence(timeout: 10))
    champ.tap()
    champ.typeText("50000")
    app.buttons["Valider"].tap()

    let points = app.staticTexts.containing(NSPredicate(format: "label ENDSWITH %@", " points")).firstMatch
    XCTAssertTrue(points.waitForExistence(timeout: 5), "le score du défi est affiché")
    XCTAssertFalse(champ.exists, "une seule tentative par jour")
    XCTAssertTrue(app.staticTexts["1 jour de suite"].exists, "la série démarre")

    // Le badge « Ponctuel » est acquis et visible dans les trophées
    app.tabBars.buttons["Trophées"].tap()
    let badge = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Ponctuel, débloqué")).firstMatch
    XCTAssertTrue(badge.waitForExistence(timeout: 5))
  }
}
