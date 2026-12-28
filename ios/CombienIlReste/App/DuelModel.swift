import CombienKit
import Foundation
import Observation

/// Choix des deux prénoms, puis duel.
@MainActor
@Observable
final class DuelModel {
  struct Resultat: Equatable {
    let a, b: PrenomStats
    let textes: DuelTextes
  }

  var noms = ["", ""]
  private(set) var resultat: Resultat?
  private(set) var erreur: String?
  /// Suggestions du champ en cours de saisie.
  private(set) var suggestions: [String] = []
  /// Fiche du premier prénom, pour proposer des adversaires.
  private(set) var premier: PrenomStats?
  private var recherche: Task<Void, Never>?
  private var chargement: Task<Void, Never>?

  private func cle(_ i: Int) -> String { Format.normalize(noms[i]) }
  var complet: Bool { !cle(0).isEmpty && !cle(1).isEmpty }

  func saisir(_ i: Int, store: StatsStore?) {
    erreur = nil
    recherche?.cancel()
    if i == 0 { oublierPremier() }
    let q = noms[i]
    recherche = Task {
      try? await Task.sleep(for: .milliseconds(150))
      guard !Task.isCancelled else { return }
      let trouves = await store?.search(q, limit: 5) ?? []
      if i == 0 { await chargerPremier(store) }
      guard !Task.isCancelled else { return }
      suggestions = trouves.map { Format.prenom($0) }.filter { $0 != q }
    }
  }

  func choisir(_ nom: String, pour i: Int, store: StatsStore?) {
    recherche?.cancel()
    noms[i] = nom
    suggestions = []
    if i == 0 { changerPremier(store) }
  }

  func fermerSuggestions() {
    recherche?.cancel()
    suggestions = []
  }

  /// Les adversaires proposés sont ceux du prénom affiché, jamais ceux du précédent.
  private func oublierPremier() {
    if premier?.prenom != cle(0) { premier = nil }
  }

  private func changerPremier(_ store: StatsStore?) {
    oublierPremier()
    Task { await chargerPremier(store) }
  }

  private func chargerPremier(_ store: StatsStore?) async {
    let cle = cle(0)
    let s = cle.isEmpty ? nil : try? await store?.stats(for: cle)
    if cle == self.cle(0) { premier = s }
  }

  func lancer(_ app: AppModel) {
    let d = app.content.duel
    let (a, b) = (cle(0), cle(1))
    guard complet else { return }
    guard a != b else {
      resultat = nil
      erreur = d.identiques
      return
    }
    chargement?.cancel()
    fermerSuggestions()
    chargement = Task {
      let x = try? await app.store?.stats(for: a)
      let y = try? await app.store?.stats(for: b)
      guard !Task.isCancelled else { return }
      if let x, let y {
        noms = [Format.prenom(a), Format.prenom(b)]
        erreur = nil
        resultat = Resultat(a: x, b: y, textes: app.rules.duel(x, y))
      } else {
        resultat = nil
        erreur = Format.fill(d.inconnu, ["prenom": noms[x == nil ? 0 : 1]])
      }
    }
  }

  func lancer(_ a: String, _ b: String, _ app: AppModel) {
    noms = [Format.prenom(a), Format.prenom(b)]
    changerPremier(app.store)
    lancer(app)
  }

  /// Ouvre le choix, avec le premier prénom s'il est connu.
  func recommencer(avec prenom: String? = nil, store: StatsStore?) {
    chargement?.cancel()
    resultat = nil
    erreur = nil
    noms = [prenom.map { Format.prenom($0) } ?? "", ""]
    fermerSuggestions()
    changerPremier(store)
  }
}
