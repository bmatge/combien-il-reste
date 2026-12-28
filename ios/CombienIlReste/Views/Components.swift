import CombienKit
import SwiftUI
import UIKit

/// Carte blanche arrondie, comme les cartes du site.
struct Card<Inner: View>: View {
  @ViewBuilder var content: Inner

  var body: some View {
    content
      .frame(maxWidth: .infinity)
      .background(Theme.blanc, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
      .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Theme.grisClair))
      .shadow(color: .black.opacity(0.06), radius: 10, y: 4)
  }
}

/// Carte titrée de la fiche.
struct Carte<Inner: View>: View {
  let titre: String
  @ViewBuilder var content: Inner

  var body: some View {
    Card {
      VStack(alignment: .leading, spacing: 14) {
        Text(titre)
          .font(.headline.weight(.heavy))
          .foregroundStyle(Theme.noir)
          .accessibilityAddTraits(.isHeader)
        content
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(18)
    }
  }
}

extension VerticalAlignment {
  private enum ValeurCle: AlignmentID {
    static func defaultValue(in d: ViewDimensions) -> CGFloat { d[.firstTextBaseline] }
  }
  /// Les valeurs de deux chiffres clés restent à la même hauteur, même si une étiquette tient sur deux lignes.
  static let valeurCle = VerticalAlignment(ValeurCle.self)
}

/// Deux chiffres clés : côte à côte, ou l'un sous l'autre en très grands caractères.
struct ClesView<Inner: View>: View {
  @Environment(\.dynamicTypeSize) private var taille
  @ViewBuilder var content: Inner

  var body: some View {
    let disposition = taille.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
      : AnyLayout(HStackLayout(alignment: .valeurCle, spacing: 14))
    disposition { content }
  }
}

/// Chiffre clé : étiquette, valeur, précision.
struct CleView: View {
  let label: String
  let valeur: String
  var detail: String?
  var couleur = Theme.noir

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      Text(label).font(.footnote).foregroundStyle(Theme.gris).fixedSize(horizontal: false, vertical: true)
      Text(valeur)
        .font(.title2.weight(.black))
        .monospacedDigit()
        .foregroundStyle(couleur)
        .lineLimit(2) // « Au-delà du 1 000e »
        .minimumScaleFactor(0.6)
        .fixedSize(horizontal: false, vertical: true)
        .alignmentGuide(.valeurCle) { $0[.firstTextBaseline] }
      if let detail { Text(detail).font(.caption).foregroundStyle(Theme.gris).fixedSize(horizontal: false, vertical: true) }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)
  }
}

/// Ligne d'un tableau de la fiche, sous son filet.
struct LigneView: View {
  let label, valeur: String
  let detail: String?

  var body: some View {
    Divider()
    HStack(alignment: .firstTextBaseline) {
      Text(label).font(.subheadline).foregroundStyle(Theme.gris)
      Spacer(minLength: 12)
      VStack(alignment: .trailing, spacing: 1) {
        Text(valeur).font(.subheadline.weight(.heavy)).monospacedDigit().foregroundStyle(Theme.noir)
        if let detail { Text(detail).font(.caption).foregroundStyle(Theme.gris) }
      }
      .multilineTextAlignment(.trailing)
    }
    .padding(.vertical, 11)
    .accessibilityElement(children: .combine)
  }
}

extension Theme {
  /// Rouge pour une perte, vert pour un gain.
  static func solde(_ n: Int) -> Color { n < 0 ? rouge : n > 0 ? vert : noir }
}

/// Titre de section en petites capitales grises.
struct SectionTitle: View {
  let text: String
  var systemImage: String?

  var body: some View {
    HStack(spacing: 6) {
      if let systemImage { Image(systemName: systemImage).accessibilityHidden(true) }
      Text(text.uppercased())
    }
    .font(.footnote.weight(.semibold))
    .kerning(0.4)
    .foregroundStyle(Theme.gris)
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityAddTraits(.isHeader)
  }
}

struct StatusBadge: View {
  let style: Content.StatutStyle
  var blink = false

  var body: some View {
    HStack(spacing: 6) {
      Circle()
        .fill(Theme.color(style.point))
        .frame(width: 8, height: 8)
        .phaseAnimator([1.0, 0.3]) { view, opacity in
          view.opacity(blink ? opacity : 1)
        } animation: { _ in .easeInOut(duration: 1) }
      Text(style.label)
    }
    .font(.subheadline.weight(.semibold))
    .foregroundStyle(Theme.color(style.texte))
    .padding(.horizontal, 12)
    .padding(.vertical, 5)
    .background(Theme.color(style.fond), in: Capsule())
    .accessibilityElement(children: .combine)
    .accessibilityLabel("Statut : \(style.label)")
  }
}

struct EasterEggView: View {
  let egg: Rules.EasterEgg

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 8) {
      if let icon = egg.icon { Text(icon).accessibilityHidden(true) }
      Text(egg.message)
    }
    .font(.subheadline.weight(.medium))
    .foregroundStyle(egg.blink ? Theme.rouge : Theme.ambreFonce)
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.horizontal, 14)
    .padding(.vertical, 10)
    .background(egg.blink ? Theme.rougeClair : Theme.ambreClair, in: RoundedRectangle(cornerRadius: 12))
    .overlay(RoundedRectangle(cornerRadius: 12).stroke(egg.blink ? Theme.rouge : Theme.ambreBordure))
    .phaseAnimator([1.0, 0.55]) { view, opacity in
      view.opacity(egg.blink ? opacity : 1)
    } animation: { _ in .easeInOut(duration: 1) }
  }
}

/// Barre de progression arrondie (Quotient de Pouvoir, prénoms jumeaux).
struct MeterBar: View {
  /// De 0 à 1.
  let fraction: Double
  let color: Color
  var hauteur: CGFloat = 12

  var body: some View {
    GeometryReader { geo in
      ZStack(alignment: .leading) {
        Capsule().fill(Theme.grisClair)
        Capsule().fill(color).frame(width: max(0, min(1, fraction)) * geo.size.width)
      }
    }
    .frame(height: hauteur)
    .accessibilityHidden(true)
  }
}

/// Pastille ronde d'une personnalité : son initiale. L'app n'embarque pas de
/// photos (droits de diffusion non établis).
struct CelebAvatar: View {
  let name: String
  var size: CGFloat = 40

  var body: some View {
    ZStack {
      Theme.grisClair
      Text(name.prefix(1)).font(.system(size: size * 0.4, weight: .bold)).foregroundStyle(Theme.gris)
    }
    .frame(width: size, height: size)
    .clipShape(Circle())
    .accessibilityHidden(true)
  }
}

/// Bouton secondaire en contour, pleine largeur.
struct SecondaryButtonStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .font(.headline)
      .foregroundStyle(Theme.noir)
      .frame(maxWidth: .infinity)
      .padding(.vertical, 14)
      .background(configuration.isPressed ? Theme.grisClair : Theme.blanc, in: RoundedRectangle(cornerRadius: 16))
      .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.noir, lineWidth: 1.5))
  }
}

/// Étiquette arrondie à toucher.
struct PuceStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .font(.subheadline.weight(.semibold))
      .foregroundStyle(Theme.noir)
      .padding(.horizontal, 15)
      .frame(minHeight: 44)
      .background(configuration.isPressed ? Theme.grisClair : Theme.blanc, in: Capsule())
      .overlay(Capsule().stroke(Theme.bordure))
  }
}

/// Bouton principal noir, pleine largeur.
struct PrimaryButtonStyle: ButtonStyle {
  @Environment(\.isEnabled) private var isEnabled

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .font(.headline)
      .foregroundStyle(.white)
      .frame(maxWidth: .infinity)
      .padding(.vertical, 14)
      .background(Theme.noir.opacity(configuration.isPressed ? 0.85 : 1), in: RoundedRectangle(cornerRadius: 16))
      .opacity(isEnabled ? 1 : 0.4)
  }
}
