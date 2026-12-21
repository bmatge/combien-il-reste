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

/// Barre de progression arrondie (jauges du Quotient de Pouvoir).
struct MeterBar: View {
  /// De 0 à 1.
  let fraction: Double
  let color: Color

  var body: some View {
    GeometryReader { geo in
      ZStack(alignment: .leading) {
        Capsule().fill(Theme.grisClair)
        Capsule().fill(color).frame(width: max(0, min(1, fraction)) * geo.size.width)
      }
    }
    .frame(height: 12)
    .accessibilityHidden(true)
  }
}

/// Photo ronde d'une personnalité, ou son initiale s'il n'y a pas de photo.
struct CelebImage: View {
  let image: String?
  let name: String
  var size: CGFloat = 40

  var body: some View {
    Group {
      if let image, let ui = CelebImageCache.image(named: image) {
        Image(uiImage: ui).resizable().scaledToFill()
      } else {
        ZStack {
          Theme.grisClair
          Text(name.prefix(1)).font(.system(size: size * 0.4, weight: .bold)).foregroundStyle(Theme.gris)
        }
      }
    }
    .frame(width: size, height: size)
    .clipShape(Circle())
    .accessibilityHidden(true)
  }
}

@MainActor
enum CelebImageCache {
  private static let cache = NSCache<NSString, UIImage>()

  static func image(named name: String) -> UIImage? {
    if let hit = cache.object(forKey: name as NSString) { return hit }
    guard let url = Bundle.main.url(forResource: name, withExtension: nil, subdirectory: "celebrites"),
          let img = UIImage(contentsOfFile: url.path)
    else { return nil }
    cache.setObject(img, forKey: name as NSString)
    return img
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
