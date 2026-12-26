import XCTest
@testable import CombienKit

final class AnnoncesTests: XCTestCase {
  private func annonce(_ id: String = "1", nom: String? = "Gérard Untel", naissance: String? = "1941-03-12",
                       deces: String? = "2026-12-26", url: String? = nil, prenom: String? = "Gérard") -> Annonce {
    Annonce(id: id, titre: "t", texte: "x", prenom: prenom, nom: nom, profession: "Acteur",
            naissance: naissance, deces: deces, url: url)
  }

  func testAgeExact() {
    XCTAssertEqual(Annonce.age(naissance: "1941-03-12", deces: "2026-12-26"), 85)
    XCTAssertEqual(Annonce.age(naissance: "1941-12-27", deces: "2026-12-26"), 84, "anniversaire non atteint")
    XCTAssertEqual(Annonce.age(naissance: "1941-12-26", deces: "2026-12-26"), 85, "jour de l'anniversaire")
    XCTAssertEqual(Annonce.age(naissance: "1941", deces: "2026-12-26"), 85)
    XCTAssertNil(Annonce.age(naissance: nil, deces: "2026-12-26"))
    XCTAssertNil(Annonce.age(naissance: "2026", deces: "1941"))
  }

  func testChampsFacultatifs() {
    XCTAssertEqual(annonce().prenom, "GERARD")
    XCTAssertEqual(annonce().celebrite?.anneeDeces, 2026)
    XCTAssertNil(annonce(nom: " ").celebrite, "sans nom, pas de ligne")
    XCTAssertNil(annonce(deces: "hier").celebrite, "date illisible, pas de ligne")
    XCTAssertNil(annonce(prenom: "").prenom)
  }

  func testLienHttpsSeulement() {
    XCTAssertNotNil(annonce(url: "https://fr.wikipedia.org/wiki/G%C3%A9rard").lien)
    XCTAssertNil(annonce(url: "http://exemple.fr").lien)
    XCTAssertNil(annonce(url: "tel:123").lien)
  }

  func testCompleterLaFiche() throws {
    let store = try StatsStore(url: SharedFixturesTests.root.appendingPathComponent("data/stats.db"))
    let attente = expectation(description: "stats")
    Task {
      let gerard = try await store.stats(for: "GERARD")!
      let connu = gerard.celebrites[0].nomComplet
      let liste = [
        self.annonce("1"), self.annonce("2", nom: connu.uppercased(), url: "https://exemple.fr"),
        self.annonce("3", nom: "Autre Prénom", prenom: "Jean"),
      ].completer(gerard)
      XCTAssertEqual(liste[0].celebrite.nomComplet, "Gérard Untel")
      XCTAssertEqual(liste.count, gerard.celebrites.count + 1, "ni doublon, ni autre prénom")
      XCTAssertNotNil(liste[1].lien, "l'annonce remplace la ligne embarquée")
      XCTAssertEqual([Annonce]().completer(gerard).count, gerard.celebrites.count)
      attente.fulfill()
    }
    wait(for: [attente], timeout: 5)
  }
}
