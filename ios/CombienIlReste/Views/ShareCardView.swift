import CombienKit
import SwiftUI
import UIKit

/// Format des images partagées, en pixels.
enum FormatImage: String, CaseIterable, Identifiable {
  case landscape, square
  var id: String { rawValue }
  var size: CGSize { self == .square ? CGSize(width: 1080, height: 1080) : CGSize(width: 1200, height: 630) }
  var label: String { self == .square ? "Carré 1080×1080" : "Paysage 1200×630" }
}

/// Carte de partage, rendue en image (équivalent du canvas de `ShareCard.jsx`).
struct ShareCardView: View {
  let stats: PrenomStats
  let content: Content
  let rules: Rules
  let format: FormatImage

  var body: some View {
    Group {
      if format == .square { carre } else { paysage }
    }
    .frame(width: format.size.width, height: format.size.height)
    .background(Theme.creme)
    .environment(\.colorScheme, .light)
  }

  private func titre(_ taille: CGFloat, _ nombre: CGFloat, _ phrase: CGFloat) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      Text(Format.prenom(stats.prenom))
        .font(.system(size: taille, weight: .black))
        .foregroundStyle(Theme.noir)
        .minimumScaleFactor(0.4)
        .lineLimit(1)
      HStack(alignment: .firstTextBaseline, spacing: phrase * 0.3) {
        Text(content.resultat.encore)
        Text(Format.number(stats.vivants)).font(.system(size: nombre, weight: .black)).foregroundStyle(Theme.noir)
        Text(rules.enFrance(stats))
      }
      .font(.system(size: phrase))
      .foregroundStyle(Theme.gris)
      .lineLimit(1)
      .minimumScaleFactor(0.6)
    }
  }

  private func cle(_ c: Fiche.Cle, _ label: CGFloat, _ valeur: CGFloat, _ couleur: Color) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(c.label).font(.system(size: label)).foregroundStyle(Theme.gris)
      Text(c.valeur).font(.system(size: valeur, weight: .black)).foregroundStyle(couleur)
    }
    .lineLimit(1)
    .minimumScaleFactor(0.5)
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private func cles(_ label: CGFloat, _ valeur: CGFloat) -> some View {
    let fiche = rules.fiche(stats)
    return HStack(alignment: .top, spacing: 30) {
      cle(fiche.solde, label, valeur, Theme.solde(stats.annee.solde))
      cle(fiche.dernier, label, valeur, Theme.noir)
    }
  }

  private var pied: some View {
    HStack(spacing: 14) {
      SkullLogo(size: 44, color: Theme.noir)
      Text(content.partage.pied).font(.system(size: 30, weight: .bold)).foregroundStyle(Theme.noir)
    }
  }

  private var carre: some View {
    VStack(alignment: .leading, spacing: 0) {
      titre(150, 110, 44)
      Spacer()
      cles(32, 76)
      Spacer()
      CourbeVivantsView(stats: stats, textes: content.graphique, echelle: 2.3).frame(height: 370)
      Spacer()
      pied
    }
    .padding(80)
  }

  private var paysage: some View {
    HStack(spacing: 60) {
      VStack(alignment: .leading, spacing: 0) {
        titre(100, 76, 28)
        Spacer()
        cles(26, 52)
        Spacer()
        pied
      }
      .frame(width: 480, alignment: .leading)
      CourbeVivantsView(stats: stats, textes: content.graphique, echelle: 2.2)
    }
    .padding(60)
  }
}

/// Feuille « Partager » d'une fiche.
struct ShareSheetView: View {
  @Environment(AppModel.self) private var app
  let stats: PrenomStats

  var body: some View {
    let prenom = Format.prenom(stats.prenom)
    PartageView(
      titre: prenom,
      texte: Format.fill(app.content.partage.texte, ["vivants": Format.number(stats.vivants), "prenom": prenom, "en_france": app.rules.enFrance(stats)])
    ) { ShareCardView(stats: stats, content: app.content, rules: app.rules, format: $0) }
  }
}

/// Feuille de partage : choix du format, aperçu, partage natif et copie.
struct PartageView<Carte_: View>: View {
  @Environment(AppModel.self) private var app
  @Environment(\.dismiss) private var dismiss
  let titre: String
  let texte: String
  /// Adresse ajoutée au message.
  var lien: URL?
  @ViewBuilder let carte: (FormatImage) -> Carte_
  @State private var format = FormatImage.square
  @State private var copied = false

  /// Image à la taille exacte du format (scale 1 : 1200×630 ou 1080×1080 pixels).
  private var rendered: UIImage? {
    let renderer = ImageRenderer(content: carte(format))
    renderer.scale = 1
    return renderer.uiImage
  }

  var body: some View {
    let sujet = "\(titre) — \(app.content.app.titre)"
    NavigationStack {
      VStack(spacing: 16) {
        Picker("Format", selection: $format) {
          ForEach(FormatImage.allCases) { Text($0.label).tag($0) }
        }
        .pickerStyle(.segmented)

        GeometryReader { geo in
          let scale = min(geo.size.width / format.size.width, geo.size.height / format.size.height)
          carte(format)
            .scaleEffect(scale)
            .frame(width: format.size.width * scale, height: format.size.height * scale)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .shadow(color: .black.opacity(0.15), radius: 8, y: 3)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .accessibilityLabel("Aperçu de la carte : \(texte)")

        if let image = rendered {
          let shareImage = Image(uiImage: image)
          HStack(spacing: 12) {
            Button {
              UIPasteboard.general.image = image
              copied = true
            } label: {
              Label(copied ? "Copié !" : "Copier l'image", systemImage: copied ? "checkmark" : "doc.on.doc")
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .sensoryFeedback(.success, trigger: copied)

            ShareLink(
              item: shareImage,
              subject: Text(sujet),
              message: Text([texte, lien?.absoluteString].compactMap { $0 }.joined(separator: " ")),
              preview: SharePreview(sujet, image: shareImage)
            ) {
              Label(app.content.resultat.partager, systemImage: "square.and.arrow.up").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.noir)
            .accessibilityIdentifier("partager-image")
          }
          .controlSize(.large)
        }
      }
      .padding(16)
      .background(Theme.creme)
      .navigationTitle(app.content.resultat.partager)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) { Button("Fermer") { dismiss() } }
      }
      .onChange(of: format) { copied = false }
    }
    .presentationDetents([.medium, .large])
  }
}
