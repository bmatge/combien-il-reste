import CombienKit
import SwiftUI

/// Onglet « Quiz » : quiz du jour et partie libre (équivalent de `Quiz.jsx`).
struct QuizView: View {
  @Environment(AppModel.self) private var app
  @State private var model = QuizModel()

  var body: some View {
    NavigationStack {
      ScrollViewReader { defilement in
        ScrollView {
          VStack(spacing: 16) {
            if let game = model.game {
              if game.finie {
                QuizFinal(model: model, game: game)
              } else {
                QuizRound(model: model, game: game)
              }
            } else {
              QuizDuJourCard { model.jouerDuJour(app) }
              QuizLibreCard(model: model)
            }
          }
          .id("haut")
          .padding(16)
          .frame(maxWidth: 560)
          .frame(maxWidth: .infinity)
        }
        .onChange(of: model.game?.manche) { defilement.scrollTo("haut", anchor: .top) }
        .onChange(of: model.game?.finie) { defilement.scrollTo("haut", anchor: .top) }
      }
      .background(Theme.creme)
      .scrollDismissesKeyboard(.interactively)
      .navigationTitle(app.content.app.onglets.quiz)
      .navigationBarTitleDisplayMode(.inline)
    }
    .sensoryFeedback(.success, trigger: model.goodAnswers)
    .sensoryFeedback(.error, trigger: model.badAnswers)
    .onChange(of: app.quizDemande, initial: true) {
      guard app.quizDemande else { return }
      app.quizDemande = false
      // Une partie déjà ouverte n'est pas interrompue
      if model.game?.finie ?? true { model.jouerDuJour(app) }
    }
  }
}

// MARK: Accueil du quiz

/// Quiz du jour : à jouer, à reprendre, ou déjà joué. Aussi sur l'accueil de l'app.
struct QuizDuJourCard: View {
  @Environment(AppModel.self) private var app
  let onJouer: () -> Void

  var body: some View {
    let t = app.content.quiz.textes
    let progress = app.progress.progress
    let serie = progress.streak(today: Horloge.now)
    let partie = progress.quizDuJour(on: Horloge.now)

    if let questions = app.quiz?.duJour(Horloge.now), !questions.isEmpty {
      Card {
        VStack(alignment: .leading, spacing: 12) {
          HStack {
            Text(t.jourTitre).font(.title2.weight(.black)).foregroundStyle(Theme.noir).accessibilityAddTraits(.isHeader)
            Spacer()
            if serie > 0 {
              Label(serie == 1 ? t.serieUn : Format.fill(t.serie, ["n": String(serie)]), systemImage: "flame.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.orange)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Theme.orangeClair, in: Capsule())
            }
          }
          if let partie, partie.fini {
            let score = app.rules.scorer(questions, partie.reponses)
            GrilleQuiz(detail: score.detail)
            Text(app.rules.resume(score)).font(.headline).foregroundStyle(Theme.noir)
            Text(t.jourRevenir).font(.footnote).foregroundStyle(Theme.gris)
            BoutonPartageQuiz(score: score, jour: Horloge.now)
          } else {
            Text(Format.fill(t.jourDetail, ["total": String(questions.count)]))
              .font(.subheadline)
              .foregroundStyle(Theme.gris)
            Button(partie == nil ? t.jourJouer : t.jourReprendre, action: onJouer).buttonStyle(PrimaryButtonStyle())
          }
        }
        .padding(18)
      }
    }
  }
}

private struct QuizLibreCard: View {
  @Environment(AppModel.self) private var app
  @Bindable var model: QuizModel
  @FocusState private var focused: Int?

  /// Liaison protégée : retirer un joueur ne doit pas lire un indice disparu.
  private func nom(_ i: Int) -> Binding<String> {
    Binding(
      get: { model.noms.indices.contains(i) ? model.noms[i] : "" },
      set: { if model.noms.indices.contains(i) { model.noms[i] = String($0.prefix(20)) } }
    )
  }

  var body: some View {
    let quiz = app.content.quiz
    let t = quiz.textes
    let plusieurs = model.noms.count > 1

    Card {
      VStack(alignment: .leading, spacing: 12) {
        Text(t.libreTitre).font(.title3.weight(.heavy)).foregroundStyle(Theme.noir).accessibilityAddTraits(.isHeader)
        Text(plusieurs ? t.consigne : Format.fill(t.libreDetail, ["total": String(quiz.rounds)]))
          .font(.subheadline)
          .foregroundStyle(Theme.gris)

        if plusieurs {
          ForEach(model.noms.indices, id: \.self) { i in
            HStack {
              TextField(Format.fill(t.joueur, ["n": String(i + 1)]), text: nom(i))
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .focused($focused, equals: i)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Theme.creme, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.grisClair))
                .accessibilityIdentifier("joueur-\(i + 1)")
              Button {
                focused = nil
                if model.noms.indices.contains(i) { model.noms.remove(at: i) }
              } label: {
                Image(systemName: "xmark").foregroundStyle(Theme.gris).frame(width: 44, height: 44)
              }
              .accessibilityLabel(Format.fill(t.retirer, ["n": String(i + 1)]))
            }
          }
          Button(t.ajouter) { model.noms.append("") }.font(.subheadline).frame(minHeight: 44)
        }

        Button(t.jouer) {
          focused = nil
          model.jouerLibre(app)
        }
        .buttonStyle(PrimaryButtonStyle())

        Button(plusieurs ? t.seul : t.aPlusieurs) {
          focused = nil
          model.noms = plusieurs ? [""] : ["", ""]
        }
        .font(.subheadline.weight(.semibold))
        .frame(maxWidth: .infinity, minHeight: 44)

        if app.progress.progress.quizRecord > 0 {
          Label(Format.fill(t.record, ["score": Format.number(app.progress.progress.quizRecord)]), systemImage: "trophy")
            .font(.footnote)
            .foregroundStyle(Theme.gris)
            .frame(maxWidth: .infinity)
        }
      }
      .padding(18)
    }
  }
}

/// Une case par question : verte si la réponse est juste.
private struct GrilleQuiz: View {
  let detail: [QuizScore.Detail]
  var restantes = 0

  var body: some View {
    HStack(spacing: 6) {
      ForEach(Array(detail.enumerated()), id: \.offset) { _, d in
        Capsule().fill(d.juste ? Theme.vert : Theme.rouge)
      }
      ForEach(0..<restantes, id: \.self) { _ in Capsule().fill(Theme.grisClair) }
    }
    .frame(height: 10)
    .accessibilityHidden(true)
  }
}

private struct BoutonPartageQuiz: View {
  @Environment(AppModel.self) private var app
  let score: QuizScore
  let jour: Date?

  var body: some View {
    ShareLink(item: app.rules.textePartage(score, jour: jour) + "\nhttps://combien.matge.com/quiz") {
      Text(app.content.quiz.textes.partager)
    }
    .buttonStyle(PrimaryButtonStyle())
  }
}

// MARK: Question

private struct QuizRound: View {
  @Environment(AppModel.self) private var app
  let model: QuizModel
  let game: QuizGame
  @AccessibilityFocusState private var titre: Bool

  var body: some View {
    let quiz = app.content.quiz
    let t = quiz.textes
    let q = game.question
    let scores = game.reponses.map { app.rules.scorer(game.questions, $0) }

    Card {
      VStack(spacing: 14) {
        GrilleQuiz(
          detail: game.seul ? scores[0].detail : [],
          restantes: game.questions.count - (game.seul ? game.reponses[0].count : game.manche)
        )
        HStack {
          Text(Format.fill(t.round, ["n": String(game.manche + 1), "total": String(game.questions.count)]))
          Spacer()
          Text(Format.fill(t.valeur, ["n": Format.number(quiz.points[q.niveau - 1])]))
        }
        .font(.subheadline.weight(.medium))
        .foregroundStyle(Theme.gris)

        Text(q.texte)
          .font(.title3.bold())
          .foregroundStyle(Theme.noir)
          .multilineTextAlignment(.center)
          .fixedSize(horizontal: false, vertical: true)
          .accessibilityAddTraits(.isHeader)
          .accessibilityFocused($titre)
          .accessibilityIdentifier("quiz-question")

        if !game.seul, !game.revelee {
          Text(Format.fill(t.auTourDe, ["joueur": game.joueurs[game.joueur]]))
            .font(.subheadline.bold())
            .foregroundStyle(Theme.bleu)
            .padding(.horizontal, 16)
            .padding(.vertical, 5)
            .background(Theme.bleuClair, in: Capsule())
        }

        VStack(spacing: 10) {
          ForEach(Array(q.choix.enumerated()), id: \.offset) { i, texte in
            choix(i, texte)
          }
        }

        if game.revelee { reponse(q, scores, t) }

        if !game.seul { bandeau }

        Button(t.quitter) { model.quitter() }
          .font(.footnote)
          .foregroundStyle(Theme.gris)
          .frame(minHeight: 44)
      }
      .padding(18)
    }
    .onChange(of: game.manche) { titre = true }
  }

  private func choix(_ i: Int, _ texte: String) -> some View {
    let bonne = game.revelee && i == game.question.bonne
    let ratee = game.revelee && !bonne && game.seul && game.reponses[0][game.manche] == i
    let couleur = bonne ? Theme.vert : ratee ? Theme.rouge : Theme.noir
    return Button { model.repondre(i, app) } label: {
      Text(texte)
        .font(.body.weight(.semibold))
        .foregroundStyle(couleur)
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, minHeight: 54)
        .background(bonne ? Theme.vertClair : ratee ? Theme.rougeClair : Theme.blanc, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(bonne || ratee ? couleur : Theme.grisClair, lineWidth: 2))
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .opacity(game.revelee && !bonne && !ratee ? 0.5 : 1)
    .allowsHitTesting(!game.revelee)
    .accessibilityIdentifier("choix-\(i)")
    .accessibilityValue(bonne ? "✓" : ratee ? "✗" : "")
  }

  @ViewBuilder
  private func reponse(_ q: QuizQuestion, _ scores: [QuizScore], _ t: Content.QuizContent.Textes) -> some View {
    VStack(alignment: .leading, spacing: 10) {
      if game.seul {
        let d = scores[0].detail[game.manche]
        let gain = Format.fill(d.bonus > 0 ? t.gainSerie : t.gain, ["n": Format.number(d.points), "bonus": Format.number(d.bonus)])
        VStack(alignment: .leading, spacing: 2) {
          Text(d.juste ? t.juste : t.faux).font(.headline.weight(.heavy))
          if d.juste { Text(gain).font(.subheadline.weight(.semibold)) }
        }
        .foregroundStyle(d.juste ? Theme.vert : Theme.rouge)
        .accessibilityElement(children: .combine)
      } else {
        ForEach(Array(game.joueurs.enumerated()), id: \.offset) { k, nom in
          let d = scores[k].detail[game.manche]
          HStack {
            VStack(alignment: .leading, spacing: 1) {
              Text(nom).fontWeight(.bold).foregroundStyle(Theme.noir)
              Text("\(d.juste ? "✓" : "✗") \(q.choix[game.reponses[k][game.manche]])").font(.footnote).foregroundStyle(Theme.gris)
            }
            Spacer()
            Text(d.juste ? "+\(Format.number(d.points))" : "0").fontWeight(.black).monospacedDigit().foregroundStyle(Theme.noir)
          }
          .padding(.horizontal, 12)
          .padding(.vertical, 8)
          .background(d.juste ? Theme.vertClair : Theme.grisClair, in: RoundedRectangle(cornerRadius: 12))
          .accessibilityElement(children: .combine)
        }
      }
      Text(q.anecdote).font(.subheadline).foregroundStyle(Theme.noir).fixedSize(horizontal: false, vertical: true)
      if let prenom = q.prenom {
        // La partie reste ouverte dans son onglet
        Button(Format.fill(t.voirFiche, ["de_prenom": Format.de(Format.prenom(prenom))])) { app.show(prenom) }
          .font(.subheadline.weight(.semibold))
          .frame(minHeight: 44)
      }
      Button(game.derniere ? t.voirResultat : t.suivante) { model.suite(app) }.buttonStyle(PrimaryButtonStyle())
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  /// Scores des joueurs ; pendant la question, sans celle en cours : ils trahiraient une réponse.
  private var bandeau: some View {
    FlowLayout(spacing: 8) {
      ForEach(Array(game.joueurs.enumerated()), id: \.offset) { k, nom in
        let connues = Array(game.reponses[k].prefix(game.revelee ? game.manche + 1 : game.manche))
        HStack(spacing: 4) {
          Text(nom).fontWeight(.medium).foregroundStyle(Theme.noir)
          Text(Format.number(app.rules.scorer(game.questions, connues).points)).foregroundStyle(Theme.gris)
        }
        .font(.footnote)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .overlay(Capsule().stroke(Theme.grisClair))
        .accessibilityElement(children: .combine)
      }
    }
  }
}

// MARK: Résultat

private struct QuizFinal: View {
  @Environment(AppModel.self) private var app
  let model: QuizModel
  let game: QuizGame

  var body: some View {
    let t = app.content.quiz.textes
    let scores = game.reponses.map { app.rules.scorer(game.questions, $0) }

    Card {
      VStack(spacing: 14) {
        if game.seul { seul(scores[0], t) } else { classement(scores, t) }

        if game.jour == nil {
          Button(t.rejouer) { model.jouerLibre(app) }
            .font(.headline)
            .foregroundStyle(Theme.noir)
            .frame(maxWidth: .infinity, minHeight: 48)
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.noir, lineWidth: 1.5))
        }
        Button(t.retour) { model.quitter() }
          .font(.subheadline.weight(.semibold))
          .frame(minHeight: 44)
      }
      .padding(20)
    }
  }

  @ViewBuilder
  private func seul(_ score: QuizScore, _ t: Content.QuizContent.Textes) -> some View {
    if game.jour != nil { Text(t.jourTitre).font(.subheadline.bold()).foregroundStyle(Theme.gris) }
    Text(bilan(score, t)).font(.system(size: 48, weight: .black)).foregroundStyle(Theme.noir)
    Text(app.rules.verdict(justes: score.justes)).font(.headline).foregroundStyle(Theme.noir)
    GrilleQuiz(detail: score.detail)
    Text(Format.fill(t.total, ["n": Format.number(score.points)])).monospacedDigit().foregroundStyle(Theme.gris)
    if model.isNewRecord {
      Label(t.nouveauRecord, systemImage: "trophy.fill")
        .font(.subheadline.bold())
        .foregroundStyle(Theme.ambre)
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .background(Theme.ambreClair, in: Capsule())
    }
    if game.jour != nil { Text(t.jourRevenir).font(.footnote).foregroundStyle(Theme.gris) }
    BoutonPartageQuiz(score: score, jour: game.jour)
  }

  @ViewBuilder
  private func classement(_ scores: [QuizScore], _ t: Content.QuizContent.Textes) -> some View {
    let medailles = ["🥇", "🥈", "🥉"]
    let ordre = game.joueurs.indices.sorted { scores[$0].points > scores[$1].points }
    Text(t.classement).font(.title.weight(.black)).foregroundStyle(Theme.noir)
    ForEach(ordre, id: \.self) { k in
      // Ex æquo : même médaille
      let rang = ordre.firstIndex { scores[$0].points == scores[k].points } ?? 0
      HStack {
        Text(rang < medailles.count ? medailles[rang] : "\(rang + 1).")
        Text(game.joueurs[k]).fontWeight(.bold).foregroundStyle(Theme.noir)
        Spacer()
        VStack(alignment: .trailing, spacing: 1) {
          Text(Format.number(scores[k].points)).font(.title3.weight(.black)).monospacedDigit().foregroundStyle(Theme.noir)
          Text(bilan(scores[k], t)).font(.caption).foregroundStyle(Theme.gris)
        }
      }
      .padding(14)
      .background(rang == 0 ? Theme.vertClair : Theme.grisClair, in: RoundedRectangle(cornerRadius: 12))
      .accessibilityElement(children: .combine)
    }
  }

  private func bilan(_ score: QuizScore, _ t: Content.QuizContent.Textes) -> String {
    Format.fill(t.bilan, ["justes": String(score.justes), "total": String(score.detail.count)])
  }
}
