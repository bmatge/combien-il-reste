import CombienKit
import Foundation
import Observation

/// Recherche et consultation d'un prénom.
@MainActor
@Observable
final class ConsulterModel {
  enum State: Equatable {
    case idle
    case loading
    case found(PrenomStats)
    case notFound
  }

  var query = ""
  var suggestions: [String] = []
  var state: State = .idle
  /// Orthographes proches du prénom affiché.
  private(set) var proches: [Proche] = []

  struct Proche: Equatable, Identifiable {
    let prenom: String
    let vivants: Int
    var id: String { prenom }
  }

  private var searchTask: Task<Void, Never>?
  private var loadTask: Task<Void, Never>?

  /// Revient à l'accueil.
  func clear() {
    searchTask?.cancel()
    loadTask?.cancel()
    suggestions = []
    query = ""
    state = .idle
  }

  var stats: PrenomStats? {
    if case .found(let s) = state { return s }
    return nil
  }

  /// Autocomplétion, après 150 ms sans frappe (comme le web).
  func queryChanged(store: StatsStore?) {
    searchTask?.cancel()
    let q = query
    guard !q.trimmingCharacters(in: .whitespaces).isEmpty, let store else {
      suggestions = []
      return
    }
    searchTask = Task {
      try? await Task.sleep(for: .milliseconds(150))
      guard !Task.isCancelled else { return }
      let found = await store.search(q)
      guard !Task.isCancelled else { return }
      suggestions = found
    }
  }

  /// Charge un prénom : suggestion choisie, saisie libre validée ou lien profond.
  func select(_ prenom: String, store: StatsStore?, onFound: ((PrenomStats) -> Void)? = nil) {
    let key = Format.normalize(prenom)
    guard !key.isEmpty, let store else { return }
    searchTask?.cancel()
    loadTask?.cancel()
    suggestions = []
    query = Format.prenom(key)
    state = .loading
    loadTask = Task {
      let found = try? await store.stats(for: key)
      var proches: [Proche] = []
      if found != nil {
        for p in Variantes.proches(de: key) {
          if let s = try? await store.stats(for: p) { proches.append(Proche(prenom: p, vivants: s.vivants)) }
        }
      }
      guard !Task.isCancelled else { return }
      self.proches = proches
      state = found.map(State.found) ?? .notFound
      if let found { onFound?(found) }
    }
  }
}
