import CombienKit
import SwiftUI

/// Onglet « Trophées » : série, compteurs et badges.
struct ProgresView: View {
  @Environment(AppModel.self) private var app
  @Environment(\.horizontalSizeClass) private var sizeClass

  var body: some View {
    let p = app.content.progres
    let progress = app.progress.progress
    let badges = app.content.badges
    let unlocked = progress.unlocked(in: badges)

    NavigationStack {
      ScrollView {
        VStack(spacing: 16) {
          LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 2), spacing: 12) {
            tile(p.serie, "\(progress.streak(today: Horloge.now))", "flame.fill", Theme.orange)
            tile(p.recordSerie, "\(progress.bestStreak())", "crown", Theme.ambre)
            tile(p.consultes, Format.number(progress.consultes.count), "magnifyingglass", Theme.bleu)
            tile(p.defis, Format.number(progress.joursJoues.count), "calendar", Theme.vert)
          }
          if progress.quizRecord > 0 {
            tile(p.recordQuiz, Format.number(progress.quizRecord), "trophy", Theme.rouge)
          }

          Card {
            VStack(alignment: .leading, spacing: 14) {
              HStack {
                SectionTitle(text: p.badges, systemImage: "rosette")
                Text(Format.fill(p.compteur, ["n": String(unlocked.count), "total": String(badges.count)]))
                  .font(.footnote.weight(.semibold))
                  .foregroundStyle(Theme.gris)
                  .fixedSize()
              }
              LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top), count: sizeClass == .regular ? 4 : 2),
                spacing: 16
              ) {
                ForEach(badges) { badge in
                  BadgeCell(badge: badge, unlocked: unlocked.contains(badge.id), advancement: progress.advancement(of: badge))
                }
              }
            }
            .padding(18)
          }
        }
        .padding(16)
        .frame(maxWidth: 760)
        .frame(maxWidth: .infinity)
      }
      .background(Theme.creme)
      .navigationTitle(p.onglet)
      .navigationBarTitleDisplayMode(.inline)
    }
  }

  private func tile(_ label: String, _ value: String, _ icon: String, _ color: Color) -> some View {
    Card {
      HStack(spacing: 12) {
        Image(systemName: icon)
          .font(.title3)
          .foregroundStyle(color)
          .frame(width: 30)
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 2) {
          Text(value).font(.title2.weight(.black)).monospacedDigit().foregroundStyle(Theme.noir)
          Text(label).font(.caption).foregroundStyle(Theme.gris)
        }
        Spacer(minLength: 0)
      }
      .padding(14)
    }
    .accessibilityElement(children: .combine)
  }
}

private struct BadgeCell: View {
  let badge: Content.Badge
  let unlocked: Bool
  let advancement: (value: Int, goal: Int)

  var body: some View {
    VStack(spacing: 6) {
      ZStack {
        Circle().fill(unlocked ? Theme.ambreClair : Theme.grisClair)
        Circle().stroke(unlocked ? Theme.ambreVif : Theme.bordure, lineWidth: 2)
        Image(systemName: unlocked ? badge.icone : "lock.fill")
          .font(.title3)
          .foregroundStyle(unlocked ? Theme.ambre : Theme.gris.opacity(0.6))
      }
      .frame(width: 56, height: 56)

      Text(badge.titre)
        .font(.footnote.weight(.semibold))
        .foregroundStyle(unlocked ? Theme.noir : Theme.gris)
      Text(badge.description)
        .font(.caption2)
        .foregroundStyle(Theme.gris)
      if !unlocked, advancement.goal > 1 {
        Text("\(Format.number(min(advancement.value, advancement.goal))) / \(Format.number(advancement.goal))")
          .font(.caption2.weight(.semibold).monospacedDigit())
          .foregroundStyle(Theme.gris)
      }
    }
    .multilineTextAlignment(.center)
    .frame(maxWidth: .infinity)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("\(badge.titre), \(unlocked ? "débloqué" : "verrouillé"). \(badge.description)")
  }
}

/// Bandeau « Badge débloqué », affiché quelques secondes en haut de l'écran.
struct BadgeBanner: View {
  @Environment(AppModel.self) private var app

  var body: some View {
    let badge = app.progress.announced
    ZStack {
      if let badge {
        HStack(spacing: 10) {
          Image(systemName: badge.icone).font(.headline).foregroundStyle(Theme.ambreVif)
          VStack(alignment: .leading, spacing: 0) {
            Text(app.content.progres.debloque.uppercased()).font(.caption2.weight(.heavy)).opacity(0.7)
            Text(badge.titre).font(.subheadline.weight(.bold))
          }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(Theme.noir, in: Capsule())
        .shadow(color: .black.opacity(0.25), radius: 10, y: 4)
        .padding(.top, 6)
        .transition(.move(edge: .top).combined(with: .opacity))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isStaticText)
        .onTapGesture { app.tab = .progres }
      }
    }
    .animation(.spring(duration: 0.4), value: badge)
    .sensoryFeedback(.success, trigger: badge) { _, new in new != nil }
  }
}
