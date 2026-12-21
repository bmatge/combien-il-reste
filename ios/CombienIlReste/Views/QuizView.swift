import CombienKit
import SwiftUI

/// Onglet « Quiz » : setup → round → reveal → final (équivalent de `Quiz.jsx`).
struct QuizView: View {
  @Environment(AppModel.self) private var app
  @State private var model: QuizModel?

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(spacing: 20) {
          if let model {
            if model.game.phase == .setup, !model.loading { DefiCard() }
            QuizContent(model: model)
          }
        }
        .padding(16)
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity)
      }
      .background(Theme.creme)
      .scrollDismissesKeyboard(.interactively)
      .navigationTitle(app.content.app.onglets.quiz)
      .navigationBarTitleDisplayMode(.inline)
    }
    .task {
      if model == nil { model = QuizModel(rules: app.rules) }
    }
  }
}

private struct QuizContent: View {
  @Environment(AppModel.self) private var app
  let model: QuizModel

  var body: some View {
    let game = model.game
    let t = app.content.quiz.textes

    Group {
      if model.loading {
        ProgressView(t.preparation).padding(.top, 60)
      } else {
        switch game.phase {
        case .setup:
          QuizSetup { names in
            Task { await model.start(players: names, content: app.content, store: app.store) }
          }
        case .round:
          if let q = game.question {
            QuizRound(model: model, question: q).id(game.round)
          }
        case .reveal:
          if let q = game.question, let results = game.roundResults {
            QuizReveal(model: model, question: q, results: results)
          }
        case .final:
          QuizFinal(model: model)
        }

        if game.phase == .round || game.phase == .reveal, game.players.count > 1 {
          ScoreStrip(players: game.players, scores: game.scores)
        }
      }
    }
    .sensoryFeedback(.success, trigger: model.goodAnswers)
    .sensoryFeedback(.error, trigger: model.badAnswers)
  }
}

private struct ScoreStrip: View {
  let players: [String]
  let scores: [Int]

  var body: some View {
    ScrollView(.horizontal, showsIndicators: false) {
      HStack(spacing: 8) {
        ForEach(Array(players.enumerated()), id: \.offset) { i, name in
          HStack(spacing: 4) {
            Text(name).fontWeight(.medium).foregroundStyle(Theme.noir)
            Text("\(Format.number(scores[i])) pts").foregroundStyle(Theme.gris)
          }
          .font(.footnote)
          .padding(.horizontal, 12)
          .padding(.vertical, 6)
          .background(Theme.blanc, in: Capsule())
          .overlay(Capsule().stroke(Theme.grisClair))
        }
      }
      .frame(maxWidth: .infinity)
    }
  }
}

// MARK: Setup

private struct QuizSetup: View {
  @Environment(AppModel.self) private var app
  let onStart: ([String]) -> Void
  @State private var names = ["", ""]
  @FocusState private var focused: Int?

  private var validNames: [String] {
    names.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
  }

  /// Liaison protégée : retirer un joueur ne doit pas lire un indice disparu.
  private func name(_ i: Int) -> Binding<String> {
    Binding(
      get: { names.indices.contains(i) ? names[i] : "" },
      set: { if names.indices.contains(i) { names[i] = $0 } }
    )
  }

  var body: some View {
    let t = app.content.quiz.textes
    Card {
      VStack(alignment: .leading, spacing: 14) {
        Text(t.quiJoue).font(.title2.bold()).foregroundStyle(Theme.noir)
        Text(t.consigne).font(.subheadline).foregroundStyle(Theme.gris)

        ForEach(names.indices, id: \.self) { i in
          HStack {
            TextField(Format.fill(t.joueur, ["n": String(i + 1)]), text: name(i))
              .textInputAutocapitalization(.words)
              .autocorrectionDisabled()
              .submitLabel(.done)
              .focused($focused, equals: i)
              .padding(.horizontal, 14)
              .padding(.vertical, 10)
              .background(Theme.creme, in: RoundedRectangle(cornerRadius: 12))
              .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.grisClair))
              .accessibilityIdentifier("joueur-\(i + 1)")
            if names.count > 1 {
              Button {
                focused = nil
                if names.indices.contains(i) { names.remove(at: i) }
              } label: {
                Image(systemName: "xmark").foregroundStyle(Theme.gris)
              }
              .accessibilityLabel("Retirer le joueur \(i + 1)")
            }
          }
        }

        Button(t.ajouter) { names.append("") }
          .font(.subheadline)

        Button(t.demarrer) {
          focused = nil
          onStart(validNames)
        }
        .buttonStyle(PrimaryButtonStyle())
        .disabled(validNames.isEmpty)
        .padding(.top, 6)

        if app.progress.progress.quizRecord > 0 {
          Label(Format.fill(t.record, ["score": Format.number(app.progress.progress.quizRecord)]), systemImage: "trophy")
            .font(.footnote)
            .foregroundStyle(Theme.gris)
            .frame(maxWidth: .infinity)
        }
      }
      .padding(24)
    }
  }
}

// MARK: Round

private struct QuizRound: View {
  @Environment(AppModel.self) private var app
  let model: QuizModel
  let question: QuizQuestion
  @State private var guess = ""
  @FocusState private var focused: Bool

  var body: some View {
    let game = model.game
    let t = app.content.quiz.textes

    Card {
      VStack(spacing: 16) {
        HStack {
          Text(Format.fill(t.round, ["n": String(game.round + 1), "total": String(game.questions.count)]))
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Theme.gris)
          Spacer()
        }

        if case .qcm(let subtitle, let image, _, _, _) = question.kind {
          if image != nil { CelebImage(image: image, name: "", size: 96) }
          Text(question.question).font(.title3.bold()).foregroundStyle(Theme.noir).multilineTextAlignment(.center)
          if let subtitle { Text(subtitle).font(.subheadline).foregroundStyle(Theme.gris) }
        } else {
          Text(question.question).font(.title3.bold()).foregroundStyle(Theme.noir).multilineTextAlignment(.center)
        }

        Text(Format.fill(t.auTourDe, ["joueur": game.players[game.currentPlayer]]))
          .font(.subheadline.bold())
          .foregroundStyle(Theme.bleu)
          .padding(.horizontal, 16)
          .padding(.vertical, 5)
          .background(Theme.bleuClair, in: Capsule())

        if game.answeredCount > 0 {
          Text(game.players.prefix(game.answeredCount).map { "\($0) ✓" }.joined(separator: "  "))
            .font(.footnote)
            .foregroundStyle(Theme.gris)
        }

        switch question.kind {
        case .estimate:
          HStack(spacing: 8) {
            TextField(t.estimation, text: $guess)
              .keyboardType(.numberPad)
              .font(.title3.bold())
              .multilineTextAlignment(.center)
              .focused($focused)
              .padding(.vertical, 12)
              .background(Theme.creme, in: RoundedRectangle(cornerRadius: 12))
              .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.grisClair))
              .accessibilityIdentifier("estimation")
            Button("OK") { submitEstimate() }
              .font(.headline)
              .foregroundStyle(.white)
              .padding(.horizontal, 22)
              .padding(.vertical, 13)
              .background(Theme.noir, in: RoundedRectangle(cornerRadius: 12))
              .disabled(Int(guess.filter(\.isNumber)) == nil)
          }
          .onAppear { focused = true }
        case .qcm(_, _, _, let choices, _):
          LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            ForEach(choices, id: \.self) { choice in
              Button {
                model.answer(choice)
              } label: {
                Text(String(choice))
                  .font(.title3.weight(.semibold))
                  .foregroundStyle(Theme.noir)
                  .frame(maxWidth: .infinity)
                  .padding(.vertical, 14)
                  .background(Theme.blanc, in: RoundedRectangle(cornerRadius: 12))
                  .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.grisClair, lineWidth: 2))
              }
            }
          }
        }
      }
      .padding(24)
    }
  }

  private func submitEstimate() {
    guard let value = Int(guess.filter(\.isNumber)) else { return }
    guess = ""
    model.answer(value)
  }
}

// MARK: Reveal

private struct QuizReveal: View {
  @Environment(AppModel.self) private var app
  let model: QuizModel
  let question: QuizQuestion
  let results: [QuizResult]

  var body: some View {
    let game = model.game
    let quiz = app.content.quiz
    let t = quiz.textes
    let best = results.map(\.score).max() ?? 0

    Card {
      VStack(spacing: 16) {
        switch question.kind {
        case .estimate(let prenom, let actual):
          Text(prenom).font(.title.weight(.black)).foregroundStyle(Theme.noir)
          VStack(spacing: 2) {
            Text(Format.number(actual)).font(.system(size: 32, weight: .black)).monospacedDigit()
            Text(t.enVie).font(.caption).opacity(0.7)
          }
          .foregroundStyle(.white)
          .padding(.horizontal, 24)
          .padding(.vertical, 12)
          .background(Theme.noir, in: RoundedRectangle(cornerRadius: 16))
          .accessibilityElement(children: .combine)
        case .qcm(_, let image, _, _, let explanation):
          if image != nil { CelebImage(image: image, name: "", size: 80) }
          Text(explanation).font(.subheadline).foregroundStyle(Theme.gris).multilineTextAlignment(.center)
        }

        ForEach(Array(game.players.enumerated()), id: \.offset) { i, name in
          let r = results[i]
          let tag = app.rules.scoreLabel(r.score)
          let isBest = r.score == best && game.players.count > 1
          HStack {
            VStack(alignment: .leading, spacing: 2) {
              Text(isBest ? "\(name) 👑" : name).fontWeight(.bold).foregroundStyle(Theme.noir)
              Text(detail(r, t, quiz.scoreMax)).font(.footnote).foregroundStyle(Theme.gris)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
              Text(String(r.score)).font(.title3.weight(.black)).foregroundStyle(Theme.noir)
              Text(tag.text).font(.caption.weight(.medium)).foregroundStyle(Theme.color(tag.couleur))
            }
          }
          .padding(12)
          .background(isBest ? Theme.vertClair : Theme.grisClair, in: RoundedRectangle(cornerRadius: 12))
          .accessibilityElement(children: .combine)
        }

        Button(game.isLastRound ? t.voirClassement : t.suivante) { model.next(progress: app.progress) }
          .buttonStyle(PrimaryButtonStyle())
      }
      .padding(24)
    }
  }

  private func detail(_ r: QuizResult, _ t: Content.QuizContent.Textes, _ scoreMax: Int) -> String {
    if case .estimate = question.kind {
      return Format.fill(t.aDit, ["estimation": Format.number(r.guess)])
    }
    return r.score == scoreMax ? "✓ \(r.guess)" : "✗ \(r.guess)"
  }
}

// MARK: Final

private struct QuizFinal: View {
  @Environment(AppModel.self) private var app
  let model: QuizModel

  var body: some View {
    let game = model.game
    let t = app.content.quiz.textes
    let medals = ["🥇", "🥈", "🥉"]

    Card {
      VStack(spacing: 14) {
        Text(t.classement).font(.title.weight(.black)).foregroundStyle(Theme.noir)
        if model.isNewRecord {
          Label(t.nouveauRecord, systemImage: "trophy.fill")
            .font(.subheadline.bold())
            .foregroundStyle(Theme.ambre)
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(Theme.ambreClair, in: Capsule())
        }
        Text(Format.fill(t.bilan, ["rounds": String(game.questions.count), "max": Format.number(game.questions.count * app.content.quiz.scoreMax)]))
          .font(.subheadline)
          .foregroundStyle(Theme.gris)
          .multilineTextAlignment(.center)

        ForEach(Array(game.ranking.enumerated()), id: \.offset) { i, p in
          HStack {
            Text(i < medals.count ? medals[i] : "\(i + 1).")
            Text(p.name).fontWeight(.bold).foregroundStyle(Theme.noir)
            Spacer()
            Text(Format.number(p.score)).font(.title3.weight(.black)).monospacedDigit().foregroundStyle(Theme.noir)
          }
          .padding(14)
          .background(i == 0 ? Theme.vertClair : Theme.grisClair, in: RoundedRectangle(cornerRadius: 12))
          .accessibilityElement(children: .combine)
        }

        Button(t.rejouer) { model.restart() }
          .buttonStyle(PrimaryButtonStyle())
          .padding(.top, 6)
      }
      .padding(24)
    }
  }
}
