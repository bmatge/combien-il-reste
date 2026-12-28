import CombienKit
import SwiftUI

/// Accueil de l'onglet Consulter, tant qu'aucun prénom n'est affiché :
/// logo, prénom et quiz du jour, prénoms récents et suggestions.
struct HomeView: View {
  @Environment(AppModel.self) private var app
  let onSelect: (String) -> Void
  @State private var essais: [String] = []
  @State private var palmares: Palmares?

  var body: some View {
    let texts = app.content.app
    let a = app.content.accueil
    let recents = Array(app.progress.progress.consultes.prefix(8))

    VStack(spacing: 20) {
      VStack(spacing: 10) {
        SkullLogo(size: 64)
        Text(texts.videTitre).font(.title3.weight(.semibold)).foregroundStyle(Theme.noir)
        Text(texts.videLignes.joined(separator: "\n"))
          .font(.footnote)
          .foregroundStyle(Theme.gris)
      }
      .multilineTextAlignment(.center)
      .padding(.top, 12)

      if let jour = app.widgetData?.prenomDuJour(Horloge.now) {
        Button {
          onSelect(jour.prenom)
        } label: {
          Card {
            HStack(spacing: 12) {
              VStack(alignment: .leading, spacing: 4) {
                Text(a.prenomDuJour.uppercased())
                  .font(.caption.weight(.heavy))
                  .foregroundStyle(Theme.gris)
                Text(Format.prenom(jour.prenom))
                  .font(.title.weight(.black))
                  .foregroundStyle(Theme.noir)
              }
              Spacer()
              if let statut = jour.statutAffiche { StatusBadge(style: app.rules.statusStyle(statut)) }
              Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.gris)
            }
            .padding(18)
          }
        }
        .buttonStyle(.plain)
        .accessibilityHint("Ouvre la fiche")
      }

      QuizDuJourCard { app.lancerQuizDuJour() }

      if !recents.isEmpty {
        chips(title: a.recents, prenoms: recents)
      }

      VStack(spacing: 10) {
        chips(title: a.essayer, prenoms: essais)
        Button {
          if let p = app.widgetData?.prenoms.randomElement()?.prenom ?? app.content.samplePrenoms.randomElement() {
            onSelect(p)
          }
        } label: {
          Label(a.hasard, systemImage: "dice").font(.subheadline.weight(.semibold))
        }
        .buttonStyle(.bordered)
        .tint(Theme.noir)
      }

      if let palmares { classement(palmares) }
    }
    .task { palmares = await app.store?.palmares() }
    .onAppear {
      if essais.isEmpty { essais = Array(app.content.samplePrenoms.shuffled().prefix(6)) }
    }
  }

  /// Plus fortes pertes et plus fortes hausses de l'année.
  private func classement(_ p: Palmares) -> some View {
    let t = app.content.palmares
    return Carte(titre: Format.fill(t.titre, ["annee": "\(p.annee)"])) {
      HStack(alignment: .top, spacing: 20) {
        colonne(t.pertes, p.pertes)
        colonne(t.hausses, p.hausses)
      }
      Text(t.note).font(.caption).foregroundStyle(Theme.gris)
    }
  }

  private func colonne(_ titre: String, _ lignes: [Palmares.Ligne]) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      Text(titre).font(.footnote.weight(.semibold)).foregroundStyle(Theme.gris).padding(.bottom, 6)
      ForEach(lignes.prefix(5)) { l in
        Divider()
        Button { onSelect(l.prenom) } label: {
          HStack(spacing: 4) {
            Text(Format.prenom(l.prenom)).fontWeight(.bold).foregroundStyle(Theme.noir)
            Spacer(minLength: 2)
            Text(Format.solde(l.solde)).fontWeight(.heavy).monospacedDigit().foregroundStyle(Theme.solde(l.solde))
          }
          .font(.subheadline)
          .lineLimit(1)
          .minimumScaleFactor(0.7)
          .frame(minHeight: 44)
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
      }
    }
    .frame(maxWidth: .infinity)
  }

  private func chips(title: String, prenoms: [String]) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      SectionTitle(text: title)
      FlowLayout(spacing: 8) {
        ForEach(prenoms, id: \.self) { prenom in
          Button(Format.prenom(prenom)) { onSelect(prenom) }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Theme.noir)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Theme.blanc, in: Capsule())
            .overlay(Capsule().stroke(Theme.bordure))
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}

/// Disposition en lignes qui passe à la ligne quand la largeur manque (étiquettes).
struct FlowLayout: Layout {
  var spacing: CGFloat = 8

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
    return CGSize(width: proposal.width ?? rows.width, height: rows.height)
  }

  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    let result = arrange(width: bounds.width, subviews: subviews)
    for (index, point) in result.points.enumerated() {
      subviews[index].place(
        at: CGPoint(x: bounds.minX + point.x, y: bounds.minY + point.y),
        proposal: .unspecified
      )
    }
  }

  private func arrange(width: CGFloat, subviews: Subviews) -> (points: [CGPoint], width: CGFloat, height: CGFloat) {
    var points: [CGPoint] = []
    var x: CGFloat = 0
    var y: CGFloat = 0
    var rowHeight: CGFloat = 0
    var maxX: CGFloat = 0
    for subview in subviews {
      let size = subview.sizeThatFits(.unspecified)
      if x > 0, x + size.width > width {
        x = 0
        y += rowHeight + spacing
        rowHeight = 0
      }
      points.append(CGPoint(x: x, y: y))
      x += size.width + spacing
      rowHeight = max(rowHeight, size.height)
      maxX = max(maxX, x - spacing)
    }
    return (points, maxX, y + rowHeight)
  }
}
