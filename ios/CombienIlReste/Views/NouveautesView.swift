import CombienKit
import SwiftUI

/// « Du nouveau » : présente les notifications après une mise à jour depuis la 1.0.
struct NouveautesView: View {
  let choisir: () -> Void
  @Environment(AppModel.self) private var app
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    let t = app.content.nouveautes
    ScrollView {
      VStack(spacing: 24) {
        VStack(spacing: 12) {
          SkullLogo(size: 48)
            .accessibilityHidden(true)
          Text(t.titre)
            .font(.largeTitle.weight(.black))
            .accessibilityAddTraits(.isHeader)
          Text(t.intro).font(.body).foregroundStyle(Theme.gris).multilineTextAlignment(.center)
        }
        VStack(alignment: .leading, spacing: 22) {
          ForEach(t.lignes, id: \.titre) { l in
            HStack(alignment: .top, spacing: 14) {
              Image(systemName: l.icone)
                .font(.title2)
                .foregroundStyle(Theme.bleu)
                .frame(width: 36)
                .accessibilityHidden(true)
              VStack(alignment: .leading, spacing: 3) {
                Text(l.titre).font(.headline)
                Text(l.detail).font(.subheadline).foregroundStyle(Theme.gris)
              }
            }
            .accessibilityElement(children: .combine)
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      }
      .foregroundStyle(Theme.noir)
      .padding(.horizontal, 28)
      .padding(.top, 44)
      .padding(.bottom, 16)
      .frame(maxWidth: 560)
      .frame(maxWidth: .infinity)
    }
    .safeAreaInset(edge: .bottom) {
      VStack(spacing: 12) {
        Text(t.rappel).font(.footnote).foregroundStyle(Theme.gris).multilineTextAlignment(.center)
        Button {
          choisir()
          dismiss()
        } label: {
          Text(t.choisir).fontWeight(.semibold).frame(maxWidth: .infinity).padding(.vertical, 6)
        }
        .buttonStyle(.borderedProminent)
        .accessibilityIdentifier("nouveautes-choisir")
        Button(t.plusTard) { dismiss() }
          .accessibilityIdentifier("nouveautes-plus-tard")
      }
      .padding(.horizontal, 28)
      .padding(.vertical, 14)
      .frame(maxWidth: 560)
      .frame(maxWidth: .infinity)
      .background(Theme.creme)
    }
    .background(Theme.creme)
  }
}
