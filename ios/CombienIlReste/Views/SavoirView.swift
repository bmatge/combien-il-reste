import CombienKit
import SwiftUI

/// « Tout savoir » : la seule carte de la fiche qui demande le réseau, et seulement à l'appui.
struct SavoirView: View {
  @Environment(AppModel.self) private var app
  let prenom: String

  private enum Etat: Equatable { case repos, chargement, echec, resultat(Savoir) }
  @State private var etat = Etat.repos

  var body: some View {
    let t = app.content.fiche.savoir
    Carte(titre: Format.fill(t.titre, ["prenom": Format.prenom(prenom)])) {
      switch etat {
      case .repos:
        texte(t.accroche)
        bouton(t.bouton)
      case .chargement:
        GeometryReader { geo in
          VStack(alignment: .leading, spacing: 12) {
            ForEach([0.9, 0.7, 0.8], id: \.self) { part in
              Capsule().fill(Theme.bordure).frame(width: geo.size.width * part, height: 14)
            }
          }
        }
        .frame(height: 66)
        .accessibilityElement()
        .accessibilityLabel(t.chargement)
      case .echec:
        texte(t.horsLigne)
        bouton(t.reessayer)
      case .resultat(let savoir):
        if savoir.lignes.isEmpty {
          texte(t.rien)
        } else {
          VStack(spacing: 0) {
            ForEach(savoir.lignes) { LigneView(label: $0.label, valeur: $0.valeur, detail: $0.detail) }
          }
          Text(savoir.source).font(.caption).foregroundStyle(Theme.gris)
        }
      }
    }
    // Annulée si la fiche disparaît ; reprise au retour si la réponse n'était pas arrivée.
    .task(id: etat == .chargement) {
      guard etat == .chargement else { return }
      do {
        etat = .resultat(try await lire())
      } catch {
        if !Task.isCancelled { etat = .echec }
      }
    }
  }

  private func texte(_ s: String) -> some View {
    Text(s).font(.subheadline).foregroundStyle(Theme.gris)
  }

  private func bouton(_ titre: String) -> some View {
    Button(titre) { etat = .chargement }
      .buttonStyle(SecondaryButtonStyle())
      .accessibilityIdentifier("tout-savoir")
  }

  private func lire() async throws -> Savoir {
    #if DEBUG
    if let simule = UserDefaults.standard.string(forKey: "savoir") { return try await Self.simuler(simule) }
    #endif
    return try await Savoir.lire(prenom)
  }

  #if DEBUG
  /// `-savoir exemple`, `vide`, `panne` ou `attente` remplace l'appel au serveur (tests et captures).
  private static func simuler(_ genre: String) async throws -> Savoir {
    try await Task.sleep(for: .seconds(genre == "attente" ? 60 : 0.5))
    switch genre {
    case "panne": throw URLError(.notConnectedToInternet)
    case "vide": return Savoir(lignes: [], source: "")
    default:
      return Savoir(
        lignes: [
          .init(cle: "communes", label: "Communes", valeur: "12", detail: "dont Exemple-sur-Mer, Exemple-les-Bains"),
          .init(cle: "personnes", label: "Personnalités", valeur: "1\u{202F}234", detail: "le plus souvent : exemple"),
          .init(cle: "personnages", label: "Personnages de fiction", valeur: "56", detail: nil),
        ],
        source: "Sources : exemple. Données du 1er janvier 2026.")
    }
  }
  #endif
}
