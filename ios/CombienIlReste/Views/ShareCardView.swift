import CombienKit
import SwiftUI
import UIKit

/// Carte de partage, rendue en image (équivalent du canvas de `ShareCard.jsx`).
struct ShareCardView: View {
  enum Format: String, CaseIterable, Identifiable {
    case landscape, square
    var id: String { rawValue }
    var size: CGSize { self == .square ? CGSize(width: 1080, height: 1080) : CGSize(width: 1200, height: 630) }
    var label: String { self == .square ? "Carré 1080×1080" : "Paysage 1200×630" }
  }

  let stats: PrenomStats
  let content: Content
  let rules: Rules
  let format: Format

  private typealias F = CombienKit.Format

  private var rows: [(label: String, value: String)] {
    let k = content.kpis
    var out: [(String, String)] = []
    if let age = stats.ageMedian { out.append((k.ageMedian.label, "\(age) ans")) }
    if stats.picAnnee != 0 { out.append((k.pic.label, "\(stats.picAnnee)")) }
    if stats.totalNaissances > 0 { out.append((k.naissances.label, F.number(stats.totalNaissances))) }
    if let rate = Rules.survivalRate(stats) { out.append((k.survie.label, "\(rate) %")) }
    if stats.decesParAn > 0 { out.append((k.deces.label, "~\(F.number(stats.decesParAn))/an")) }
    if let annee = stats.anneeExtinction, annee != 0, !rules.isExtinctionLointaine(annee) {
      out.append((k.extinction.label, "~\(annee)"))
    }
    return out
  }

  var body: some View {
    let margin: CGFloat = format == .square ? 60 : 50
    ZStack {
      Theme.creme
      Group {
        if format == .square { square } else { landscape }
      }
      .background(Theme.blanc, in: RoundedRectangle(cornerRadius: 32))
      .overlay(RoundedRectangle(cornerRadius: 32).stroke(Theme.bordure, lineWidth: 2))
      .padding(margin)
    }
    .frame(width: format.size.width, height: format.size.height)
    .environment(\.colorScheme, .light)
  }

  private var badge: some View {
    let style = rules.statusStyle(stats.statut)
    return HStack(spacing: 10) {
      Circle().fill(Theme.color(style.point)).frame(width: 10, height: 10)
      Text(style.label)
    }
    .font(.system(size: 24, weight: .semibold))
    .foregroundStyle(Theme.color(style.texte))
    .padding(.horizontal, 20)
    .padding(.vertical, 6)
    .background(Theme.color(style.fond), in: Capsule())
  }

  private func stat(_ row: (label: String, value: String), valueSize: CGFloat) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(row.label).font(.system(size: 22, weight: .medium)).foregroundStyle(Theme.gris)
      Text(row.value).font(.system(size: valueSize, weight: .heavy)).foregroundStyle(Theme.noir)
    }
  }

  private var landscape: some View {
    HStack(spacing: 0) {
      VStack(alignment: .leading, spacing: 14) {
        HStack(spacing: 10) {
          SkullLogo(size: 30, color: Theme.gris)
          Text(content.partage.surtitre).font(.system(size: 22, weight: .heavy)).foregroundStyle(Theme.gris)
        }
        Text(F.titleCase(stats.prenom))
          .font(.system(size: 72, weight: .black))
          .foregroundStyle(Theme.noir)
          .minimumScaleFactor(0.4)
          .lineLimit(1)
        badge
        Spacer(minLength: 0)
        Text(F.number(stats.vivants))
          .font(.system(size: 100, weight: .black))
          .foregroundStyle(Theme.noir)
          .minimumScaleFactor(0.4)
          .lineLimit(1)
        Text(content.partage.enVie).font(.system(size: 28, weight: .medium)).foregroundStyle(Theme.gris)
        Spacer(minLength: 0)
        Text(content.partage.pied).font(.system(size: 20, weight: .medium)).foregroundStyle(Theme.gris)
      }
      .padding(.horizontal, 56)
      .padding(.vertical, 36)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)

      Rectangle().fill(Theme.bordure).frame(width: 2).padding(.vertical, 40)

      VStack(alignment: .leading, spacing: 0) {
        ForEach(Array(rows.prefix(6).enumerated()), id: \.offset) { _, row in
          stat(row, valueSize: 32).frame(maxHeight: .infinity)
        }
      }
      .padding(.horizontal, 40)
      .padding(.vertical, 36)
      .frame(width: 470, alignment: .leading)
      .frame(maxHeight: .infinity)
    }
  }

  private var square: some View {
    VStack(spacing: 0) {
      HStack(spacing: 12) {
        SkullLogo(size: 38, color: Theme.gris)
        Text(content.partage.surtitre).font(.system(size: 28, weight: .black)).foregroundStyle(Theme.gris)
      }
      Spacer(minLength: 0)
      Text(F.titleCase(stats.prenom))
        .font(.system(size: 96, weight: .black))
        .foregroundStyle(Theme.noir)
        .minimumScaleFactor(0.4)
        .lineLimit(1)
      badge.padding(.top, 16)
      Spacer(minLength: 0)
      Text(F.number(stats.vivants))
        .font(.system(size: 120, weight: .black))
        .foregroundStyle(Theme.noir)
        .minimumScaleFactor(0.4)
        .lineLimit(1)
      Text(content.partage.enVie).font(.system(size: 32, weight: .medium)).foregroundStyle(Theme.gris)
      Spacer(minLength: 0)
      Rectangle().fill(Theme.bordure).frame(height: 2).padding(.horizontal, 80)
      HStack(alignment: .top, spacing: 0) {
        ForEach(Array(rows.prefix(4).enumerated()), id: \.offset) { _, row in
          VStack(spacing: 6) {
            Text(row.label).font(.system(size: 22, weight: .medium)).foregroundStyle(Theme.gris)
            Text(row.value).font(.system(size: 34, weight: .heavy)).foregroundStyle(Theme.noir)
          }
          .frame(maxWidth: .infinity)
          .lineLimit(1)
          .minimumScaleFactor(0.6)
        }
      }
      .padding(.vertical, 44)
      Spacer(minLength: 0)
      Text(content.partage.pied).font(.system(size: 22, weight: .medium)).foregroundStyle(Theme.gris)
    }
    .padding(.horizontal, 40)
    .padding(.vertical, 48)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}

/// Feuille « Partager » : choix du format, aperçu, partage natif et copie.
struct ShareSheetView: View {
  @Environment(AppModel.self) private var app
  @Environment(\.dismiss) private var dismiss
  let stats: PrenomStats
  @State private var format: ShareCardView.Format = .landscape
  @State private var copied = false

  private var card: ShareCardView {
    ShareCardView(stats: stats, content: app.content, rules: app.rules, format: format)
  }

  /// Image à la taille exacte du format (scale 1 : 1200×630 ou 1080×1080 pixels).
  private var rendered: UIImage? {
    let renderer = ImageRenderer(content: card)
    renderer.scale = 1
    return renderer.uiImage
  }

  var body: some View {
    let prenom = Format.titleCase(stats.prenom)
    let texte = Format.fill(app.content.partage.texte, ["vivants": Format.number(stats.vivants), "prenom": prenom])

    NavigationStack {
      VStack(spacing: 16) {
        Picker("Format", selection: $format) {
          ForEach(ShareCardView.Format.allCases) { Text($0.label).tag($0) }
        }
        .pickerStyle(.segmented)

        GeometryReader { geo in
          let scale = min(geo.size.width / format.size.width, geo.size.height / format.size.height)
          card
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
              subject: Text("\(prenom) — \(app.content.app.titre)"),
              message: Text(texte),
              preview: SharePreview("\(prenom) — \(app.content.app.titre)", image: shareImage)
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
