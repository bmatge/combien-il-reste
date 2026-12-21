import SwiftUI

/// Tête de mort du logo, à l'identique de l'icône du site (`IconSkull`, tracé
/// Lucide « skull », licence ISC) : dessinée dans une grille 24×24.
struct SkullShape: Shape {
  func path(in rect: CGRect) -> Path {
    let s = min(rect.width, rect.height) / 24
    let ox = rect.midX - 12 * s
    let oy = rect.midY - 12 * s
    func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: ox + x * s, y: oy + y * s) }

    var p = Path()
    // Crâne : coin de mâchoire droit, dôme, coin de mâchoire gauche
    p.move(to: pt(16, 20))
    p.addArc(center: pt(16, 18), radius: 2 * s, startAngle: .degrees(90), endAngle: .degrees(-38.7), clockwise: true)
    p.addArc(center: pt(12, 11), radius: 8 * s, startAngle: .degrees(45.96), endAngle: .degrees(134.04), clockwise: true)
    p.addArc(center: pt(8, 18), radius: 2 * s, startAngle: .degrees(218.7), endAngle: .degrees(90), clockwise: true)
    // Mâchoire
    p.move(to: pt(8, 20))
    p.addLine(to: pt(8, 22))
    p.addLine(to: pt(16, 22))
    p.addLine(to: pt(16, 20))
    // Nez
    p.move(to: pt(12.5, 17))
    p.addLine(to: pt(12, 16))
    p.addLine(to: pt(11.5, 17))
    p.closeSubpath()
    // Yeux
    p.addEllipse(in: CGRect(x: ox + 8 * s, y: oy + 11 * s, width: 2 * s, height: 2 * s))
    p.addEllipse(in: CGRect(x: ox + 14 * s, y: oy + 11 * s, width: 2 * s, height: 2 * s))
    return p
  }
}

/// Le logo, au trait, de la taille voulue.
struct SkullLogo: View {
  var size: CGFloat = 24
  var color: Color = Theme.noir

  var body: some View {
    SkullShape()
      .stroke(color, style: StrokeStyle(lineWidth: size / 12, lineCap: .round, lineJoin: .round))
      .frame(width: size, height: size)
      .accessibilityHidden(true)
  }
}

/// Titre de l'app avec son logo (barre de navigation).
struct BrandTitle: View {
  let title: String

  var body: some View {
    HStack(spacing: 6) {
      SkullLogo(size: 22)
      Text(title).font(.headline.weight(.black)).foregroundStyle(Theme.noir)
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(title)
    .accessibilityAddTraits(.isHeader)
  }
}
