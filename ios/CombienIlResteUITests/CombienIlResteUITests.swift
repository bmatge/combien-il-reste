import XCTest

/// Parcours minimal : rechercher « Yvette », voir le nombre de vivants, ouvrir le partage.
final class CombienIlResteUITests: XCTestCase {
  /// L'écran de présentation, déjà vu, ne couvre pas le parcours testé.
  private let dejaVu = ["-nouveautes.1.2", "YES"]

  override func setUp() {
    continueAfterFailure = false
  }

  @MainActor
  func testRechercheYvettePuisPartage() {
    let app = XCUIApplication()
    app.launchArguments = dejaVu
    app.launch()

    let search = app.searchFields.firstMatch
    XCTAssertTrue(search.waitForExistence(timeout: 10))
    search.tap()
    search.typeText("Yvette\n")

    // Nombre de vivants de la fiche (fixture shared/fixtures/stats/YVETTE.json)
    let vivants = app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "75\u{202F}400")).firstMatch
    XCTAssertTrue(vivants.waitForExistence(timeout: 10), "le nombre de vivants de Yvette est affiché")
    XCTAssertTrue(app.staticTexts["Yvette"].exists)

    app.buttons["Partager"].firstMatch.tap()
    XCTAssertTrue(app.buttons["partager-image"].waitForExistence(timeout: 10), "la feuille de partage est ouverte")
    capture(app, "partage-carre")
    app.buttons["Paysage 1200×630"].tap()
    capture(app, "partage-paysage")
  }

  /// De la fiche au duel : adversaire saisi, verdict, partage, puis retour au choix.
  @MainActor
  func testDuelDepuisUneFiche() {
    let app = XCUIApplication()
    app.launchArguments = dejaVu + ["-prenom", "GERARD"]
    app.launch()

    let bouton = app.buttons["duel-avec"]
    XCTAssertTrue(bouton.waitForExistence(timeout: 10))
    // La barre d'onglets flotte au-dessus de la fiche
    let barre = app.tabBars.firstMatch.frame.minY
    for _ in 0..<5 where bouton.frame.maxY > barre { app.swipeUp(velocity: .slow) }
    bouton.tap()

    let second = app.textFields["duel-2"]
    XCTAssertTrue(second.waitForExistence(timeout: 5))
    XCTAssertEqual(app.textFields["duel-1"].value as? String, "Gérard")
    second.tap()
    second.typeText("Zzzz\n")
    XCTAssertTrue(app.staticTexts["Zzzz ne figure pas dans le fichier de l'Insee."].waitForExistence(timeout: 5))
    second.tap()
    second.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 4) + "Kevin\n")

    XCTAssertTrue(app.descendants(matching: .any)["score-duel"].firstMatch.waitForExistence(timeout: 10))
    let verdict = app.staticTexts["Il y aura plus de Kevin que de Gérard à partir de 2030"]
    XCTAssertTrue(verdict.exists)
    app.buttons["Partager ce duel"].firstMatch.tap()
    XCTAssertTrue(app.buttons["partager-image"].waitForExistence(timeout: 10))
    app.buttons["Fermer"].tap()
    app.buttons["Un autre duel"].firstMatch.tap()
    XCTAssertTrue(app.buttons["lancer-duel"].waitForExistence(timeout: 5))
  }

  /// Après Gérard, un lien vers un duel inconnu propose les adversaires de Kevin, pas ceux de Gérard.
  @MainActor
  func testAdversairesDuPrenomAffiche() {
    let app = XCUIApplication()
    app.launchArguments = dejaVu + ["-duel", "GERARD"]
    app.launch()
    let deGerard = app.buttons["Bernard, son jumeau"]
    XCTAssertTrue(deGerard.waitForExistence(timeout: 15))

    app.open(URL(string: "combien://duel/KEVIN/ZZZZ")!)
    XCTAssertTrue(app.staticTexts["Zzzz ne figure pas dans le fichier de l'Insee."].waitForExistence(timeout: 15))
    XCTAssertEqual(app.textFields["duel-1"].value as? String, "Kevin")
    XCTAssertTrue(app.buttons["Marine, sa jumelle"].waitForExistence(timeout: 5))
    XCTAssertFalse(deGerard.exists, "les adversaires de Gérard ont disparu")
    capture(app, "adversaires-kevin")
  }

  /// « Tout savoir » : rien avant l'appui, échec avec nouvel essai, puis résultat.
  @MainActor
  func testToutSavoir() {
    let app = XCUIApplication()
    for (genre, attendu) in [("panne", "Impossible de charger ces informations."), ("exemple", "Personnalités")] {
      app.launchArguments = dejaVu + ["-prenom", "GERARD", "-savoir", genre]
      app.launch()
      let bouton = app.buttons["tout-savoir"]
      XCTAssertTrue(bouton.waitForExistence(timeout: 15))
      // La barre d'onglets flotte au-dessus de la fiche
      let barre = app.tabBars.firstMatch.frame.minY
      for _ in 0..<12 where bouton.frame.maxY > barre { app.swipeUp(velocity: .slow) }
      XCTAssertEqual(bouton.label, "Tout savoir")
      bouton.tap()

      let ligne = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", attendu)).firstMatch
      XCTAssertTrue(ligne.waitForExistence(timeout: 5), genre)
      XCTAssertEqual(app.buttons["Réessayer"].exists, genre == "panne")
      XCTAssertEqual(bouton.exists, genre == "panne")
      capture(app, "savoir-\(genre)")
      app.terminate()
    }
  }

  /// Répond à la question affichée, vérifie l'explication, puis passe à la suite.
  @MainActor
  private func repondre(_ n: Int, joueurs: Int = 1, in app: XCUIApplication) {
    XCTAssertTrue(app.staticTexts["Question \(n)/6"].waitForExistence(timeout: 10), "question \(n)")
    let suite = app.buttons[n < 6 ? "Question suivante →" : "Voir le résultat"]
    for j in 0..<joueurs {
      XCTAssertFalse(suite.exists, "rien n'est dévoilé avant la dernière réponse")
      let choix = app.buttons["choix-\(j % 4)"]
      XCTAssertTrue(choix.waitForExistence(timeout: 5))
      choix.tap()
    }
    XCTAssertTrue(suite.waitForExistence(timeout: 5))
    if n == 1 { capture(app, "quiz-reponse-\(joueurs)") }
    amener(suite, in: app)
    suite.tap()
  }

  @MainActor
  private func amener(_ bouton: XCUIElement, in app: XCUIApplication) {
    for _ in 0..<5 where !bouton.isHittable { app.swipeUp(velocity: .slow) }
  }

  /// Partie libre : seul sans rien saisir, puis à deux.
  @MainActor
  func testPartieDeQuizComplete() {
    let app = XCUIApplication()
    app.launchArguments = dejaVu + ["-onglet", "quiz", "-reset", "YES"]
    app.launch()

    let jouer = app.buttons["Jouer"]
    XCTAssertTrue(jouer.waitForExistence(timeout: 10))
    XCTAssertFalse(app.textFields["joueur-1"].exists, "seul par défaut : aucun nom demandé")
    jouer.tap()
    for n in 1...6 { repondre(n, in: app) }
    XCTAssertTrue(app.buttons["Partager mon résultat"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.buttons["Rejouer"].exists)
    app.buttons["Retour au quiz"].tap()

    app.buttons["Jouer à plusieurs"].tap()
    app.buttons["+ Ajouter un joueur"].tap()
    // Retirer un joueur ne doit pas faire planter l'écran
    app.buttons["Retirer le joueur 3"].tap()
    XCTAssertFalse(app.textFields["joueur-3"].exists)
    let joueur1 = app.textFields["joueur-1"]
    joueur1.tap()
    joueur1.typeText("Ana\n")
    amener(jouer, in: app)
    jouer.tap()
    XCTAssertTrue(app.staticTexts["À vous, Ana"].waitForExistence(timeout: 5))
    for n in 1...6 { repondre(n, joueurs: 2, in: app) }
    XCTAssertTrue(app.staticTexts["Classement final"].waitForExistence(timeout: 5))
    capture(app, "quiz-classement")
  }

  /// Quiz du jour lancé de l'accueil, interrompu, repris : un seul essai, une série, un badge.
  @MainActor
  func testQuizDuJourEtBadge() {
    let app = XCUIApplication()
    app.launchArguments = dejaVu + ["-reset", "YES", "-jour", "2027-01-05"]
    app.launch()

    let jouer = app.buttons["Jouer le quiz du jour"]
    XCTAssertTrue(jouer.waitForExistence(timeout: 10))
    amener(jouer, in: app)
    jouer.tap()
    repondre(1, in: app)
    repondre(2, in: app)

    app.terminate()
    app.launchArguments = dejaVu + ["-onglet", "quiz", "-jour", "2027-01-05"]
    app.launch()
    let reprendre = app.buttons["Reprendre le quiz du jour"]
    XCTAssertTrue(reprendre.waitForExistence(timeout: 10))
    reprendre.tap()
    for n in 3...6 { repondre(n, in: app) }
    XCTAssertTrue(app.buttons["Partager mon résultat"].waitForExistence(timeout: 5))
    capture(app, "quiz-du-jour")
    app.buttons["Retour au quiz"].tap()
    XCTAssertTrue(app.staticTexts["Prochain quiz demain."].waitForExistence(timeout: 5))
    XCTAssertFalse(reprendre.exists || jouer.exists, "un seul essai par jour")
    XCTAssertTrue(app.staticTexts["1 jour de suite"].exists, "la série démarre")
    capture(app, "quiz-accueil")

    // Le badge « Ponctuel » est acquis et visible dans les trophées
    app.tabBars.buttons["Trophées"].tap()
    let badge = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Ponctuel, débloqué")).firstMatch
    XCTAssertTrue(badge.waitForExistence(timeout: 5))
  }

  /// Fêtes des contacts : activation, fête stricte, approchante expliquée, composé à confirmer.
  @MainActor
  func testFetesDesContacts() {
    let app = XCUIApplication()
    app.launchArguments = dejaVu + ["-reset", "YES", "-contacts", "Philippe,Philippe,Cathy,Jean-Pierre,Zzz", "-jour", "2027-04-01"]
    app.launch()

    let bouton = app.buttons["notifications"]
    XCTAssertTrue(bouton.waitForExistence(timeout: 10))
    bouton.tap()
    let active = app.switches["fetes-actives"]
    XCTAssertTrue(active.waitForExistence(timeout: 5))
    XCTAssertEqual(active.value as? String, "0", "désactivé par défaut")
    active.switches.firstMatch.tap()

    // L'autorisation n'est demandée qu'à l'activation, et une seule fois par installation
    let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    let alerte = springboard.alerts.firstMatch
    if alerte.waitForExistence(timeout: 5) { alerte.buttons.element(boundBy: alerte.buttons.count - 1).tap() }

    XCTAssertTrue(app.buttons["voir-fetes"].waitForExistence(timeout: 5))
    capture(app, "notifications")
    app.buttons["voir-fetes"].tap()
    XCTAssertTrue(app.staticTexts["Philippe (2)"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts["3 mai"].exists)
    capture(app, "fetes-liste")

    app.staticTexts["Cathy"].tap()
    let explication = app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "Cathy n'a pas sa propre fête")).firstMatch
    XCTAssertTrue(explication.waitForExistence(timeout: 5), "la fête approchante est expliquée")
    XCTAssertTrue(app.staticTexts["25 novembre"].exists)
    capture(app, "fetes-cathy")
    app.navigationBars.buttons.firstMatch.tap()

    app.swipeUp()
    let compose = app.switches.containing(NSPredicate(format: "label CONTAINS %@", "Jean-Pierre")).firstMatch
    XCTAssertTrue(compose.waitForExistence(timeout: 5))
    XCTAssertEqual(compose.value as? String, "0", "un composé est à confirmer")
    capture(app, "fetes-composes")
  }

  /// « Un de moins » : la personne annoncée est en tête de la fiche, avec son lien.
  @MainActor
  func testUnDeMoins() {
    let app = XCUIApplication()
    app.launchArguments = dejaVu + ["-reset", "YES", "-annonces", "YES", "-prenom", "GERARD"]
    app.launch()
    XCTAssertTrue(app.staticTexts["vivants"].waitForExistence(timeout: 15))
    let lien = app.descendants(matching: .any)["disparu-lien"].firstMatch
    for _ in 0..<8 where !lien.isHittable { app.swipeUp() }
    XCTAssertTrue(lien.label.contains("Gérard Exemple"), lien.label)
    XCTAssertTrue(lien.label.contains("85 ans"), lien.label)
    capture(app, "un-de-moins-fiche")

    app.terminate()
    app.launchArguments = dejaVu + ["-reset", "YES", "-annonces", "YES"]
    app.launch()
    XCTAssertTrue(app.buttons["notifications"].waitForExistence(timeout: 10))
    app.buttons["notifications"].tap()
    let active = app.switches["annonces-actives"]
    XCTAssertTrue(active.waitForExistence(timeout: 5))
    XCTAssertEqual(active.value as? String, "0", "désactivé par défaut")
    active.switches.firstMatch.tap()
    XCTAssertEqual(active.value as? String, "1")
    capture(app, "un-de-moins-reglage")
  }

  /// L'appui sur une notification ouvre la fiche : app en arrière-plan, puis app fermée.
  @MainActor
  func testAppuiSurNotification() {
    let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    for (i, (genre, fermee)) in [("fete", false), ("annonce", false), ("fete", true)].enumerated() {
      let cas = "\(genre), app fermée : \(fermee)"
      let app = XCUIApplication()
      app.launchArguments = dejaVu + ["-annonces", "YES", "-notification", genre]
      app.launch()
      let alerte = springboard.alerts.firstMatch
      if alerte.waitForExistence(timeout: i == 0 ? 15 : 1) { alerte.buttons.element(boundBy: alerte.buttons.count - 1).tap() }
      XCUIDevice.shared.press(.home)
      if fermee {
        sleep(1) // le temps de programmer la notification
        app.terminate()
      }

      let banniere = springboard.descendants(matching: .any)
        .matching(NSPredicate(format: "label CONTAINS %@", "Essai \(genre)")).firstMatch
      XCTAssertTrue(banniere.waitForExistence(timeout: 20), cas)
      banniere.tap()
      XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10), cas)
      XCTAssertTrue(app.staticTexts["vivants"].waitForExistence(timeout: 15), cas)
      XCTAssertTrue(app.staticTexts["Gérard"].exists, cas)
      sleep(2)
      XCTAssertEqual(app.state, .runningForeground, "\(cas) : l'app ne s'arrête pas après l'appui")
    }
  }

  /// Première installation : « Bienvenue », une seule fois, et l'app en premier.
  @MainActor
  func testBienvenue() {
    let app = XCUIApplication()
    app.launchArguments = ["-reset", "YES"]
    app.launch()
    let commencer = app.buttons["presentation-fermer"]
    XCTAssertTrue(commencer.waitForExistence(timeout: 15))
    XCTAssertTrue(app.staticTexts["Bienvenue"].exists)
    capture(app, "bienvenue")
    commencer.tap()
    XCTAssertTrue(app.buttons["Jouer le quiz du jour"].waitForExistence(timeout: 5))

    app.terminate()
    app.launchArguments = []
    app.launch()
    XCTAssertTrue(app.buttons["notifications"].waitForExistence(timeout: 10))
    XCTAssertFalse(commencer.waitForExistence(timeout: 2), "montré une seule fois")
  }

  /// Mise à jour depuis la 1.1 : « Du nouveau » mène aux notifications, et ne revient pas.
  @MainActor
  func testNouveautes() {
    let app = XCUIApplication()
    // Une fiche consultée laisse la progression qu'aurait laissée la 1.1
    app.launchArguments = dejaVu + ["-prenom", "YVETTE"]
    app.launch()
    XCTAssertTrue(app.staticTexts["vivants"].waitForExistence(timeout: 15))

    app.terminate()
    app.launchArguments = ["-nouveautes.1.2", "NO"]
    app.launch()
    let choisir = app.buttons["presentation-choisir"]
    XCTAssertTrue(choisir.waitForExistence(timeout: 15))
    XCTAssertTrue(app.staticTexts["Du nouveau"].exists)
    capture(app, "nouveautes")
    choisir.tap()
    XCTAssertTrue(app.switches["fetes-actives"].waitForExistence(timeout: 5), "l'écran des notifications s'ouvre")

    app.terminate()
    app.launchArguments = []
    app.launch()
    XCTAssertTrue(app.buttons["notifications"].waitForExistence(timeout: 10))
    XCTAssertFalse(choisir.waitForExistence(timeout: 2), "montré une seule fois")
  }

  @MainActor
  private func capture(_ app: XCUIApplication, _ nom: String) {
    let image = XCTAttachment(screenshot: app.screenshot())
    image.name = nom
    image.lifetime = .keepAlways
    add(image)
  }

  /// Christelle propose Christel, qui ouvre sa propre fiche.
  @MainActor
  func testOrthographesProches() {
    let app = XCUIApplication()
    app.launchArguments = dejaVu + ["-prenom", "CHRISTELLE"]
    app.launch()
    let christel = app.buttons["proche-CHRISTEL"]
    XCTAssertTrue(christel.waitForExistence(timeout: 15))
    capture(app, "orthographes-proches")
    christel.tap()
    XCTAssertTrue(app.staticTexts["Christel"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.buttons["proche-CHRISTELLE"].waitForExistence(timeout: 5))
  }
}
