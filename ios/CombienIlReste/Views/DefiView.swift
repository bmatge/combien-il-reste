import CombienKit
import SwiftUI

/// Défi du jour : estimer le nombre de porteurs vivants du prénom du jour.
/// Une tentative par jour ; les jours consécutifs forment une série.
struct DefiCard: View {
  @Environment(AppModel.self) private var app
  @State private var guess = ""
  @State private var justPlayed = 0
  @FocusState private var focused: Bool

  var body: some View {
    let d = app.content.defi
    let progress = app.progress.progress
    let streak = progress.streak(today: Horloge.now)

    if let entry = app.widgetData?.defiDuJour(Horloge.now) {
      let prenom = Format.prenom(entry.prenom)
      Card {
        VStack(alignment: .leading, spacing: 12) {
          HStack {
            Label(d.titre.uppercased(), systemImage: "calendar")
              .font(.caption.weight(.heavy))
              .foregroundStyle(Theme.gris)
            Spacer()
            if streak > 0 {
              Label(streak == 1 ? d.serieUn : Format.fill(d.serie, ["n": String(streak)]), systemImage: "flame.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.orange)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Theme.orangeClair, in: Capsule())
            }
          }

          if let result = progress.defi(on: Horloge.now) {
            played(result, prenom: prenom, d: d)
          } else {
            Text(Format.fill(d.questionDe, ["de_prenom": Format.de(prenom)]))
              .font(.headline)
              .foregroundStyle(Theme.noir)
            HStack(spacing: 8) {
              TextField(d.placeholder, text: $guess)
                .keyboardType(.numberPad)
                .font(.body.weight(.semibold))
                .focused($focused)
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .background(Theme.creme, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.grisClair))
                .accessibilityIdentifier("defi-estimation")
              Button(d.valider) { submit(entry) }
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Theme.noir, in: RoundedRectangle(cornerRadius: 12))
                .opacity(Int(guess.filter(\.isNumber)) == nil ? 0.4 : 1)
                .disabled(Int(guess.filter(\.isNumber)) == nil)
            }
            Text(d.consigne).font(.caption).foregroundStyle(Theme.gris)
          }
        }
        .padding(18)
      }
      .sensoryFeedback(.success, trigger: justPlayed)
    }
  }

  @ViewBuilder
  private func played(_ result: DefiResult, prenom: String, d: Content.Defi) -> some View {
    let tag = app.rules.scoreLabel(result.score)
    HStack(alignment: .firstTextBaseline) {
      Text(prenom).font(.title2.weight(.black)).foregroundStyle(Theme.noir)
      Spacer()
      VStack(alignment: .trailing, spacing: 0) {
        Text(Format.fill(d.points, ["score": Format.number(result.score)]))
          .font(.headline.weight(.black))
          .foregroundStyle(Theme.noir)
        Text(tag.text).font(.caption.weight(.semibold)).foregroundStyle(Theme.color(tag.couleur))
      }
    }
    Text(Format.fill(d.resultat, ["actual": Format.vivants(result.actual), "guess": Format.number(result.guess)]))
      .font(.subheadline)
      .foregroundStyle(Theme.gris)
    HStack {
      Button(Format.fill(d.voirFiche, ["de_prenom": Format.de(prenom)])) { app.show(result.prenom) }
        .font(.subheadline.weight(.semibold))
      Spacer()
    }
    Text(d.revenir).font(.caption).foregroundStyle(Theme.gris)
  }

  private func submit(_ entry: WidgetData.Entry) {
    guard let value = Int(guess.filter(\.isNumber)) else { return }
    focused = false
    guess = ""
    let score = app.rules.score(guess: value, actual: entry.vivants)
    withAnimation {
      app.progress.defiPlayed(DefiResult(prenom: entry.prenom, guess: value, actual: entry.vivants, score: score))
    }
    justPlayed += 1
  }
}
