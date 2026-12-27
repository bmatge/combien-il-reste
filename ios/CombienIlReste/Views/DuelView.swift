import Charts
import CombienKit
import SwiftUI

extension Theme {
  /// Couleurs des deux camps, sur fond clair puis sur fond sombre.
  static let camps = [bleu, duel]
  static let campsSombres = [Color(hex: 0x7AA5FF), Color(hex: 0xFBBF24)]
}

/// Onglet « Duel » : choix de deux prénoms, puis résultat sur un seul écran.
struct DuelView: View {
  @Environment(AppModel.self) private var app
  @State private var model = DuelModel()
  @State private var partage = false

  var body: some View {
    NavigationStack {
      ScrollViewReader { defilement in
        ScrollView {
          Group {
            if let r = model.resultat {
              DuelResultatView(resultat: r, partager: { partage = true }) {
                withAnimation { model.recommencer(store: app.store) }
              }
            } else {
              DuelChoixView(model: model)
            }
          }
          .id("haut")
          .padding(.horizontal, 16)
          .padding(.vertical, 12)
          .frame(maxWidth: model.resultat == nil ? 560 : 1100)
          .frame(maxWidth: .infinity)
        }
        .onChange(of: model.resultat) { defilement.scrollTo("haut", anchor: .top) }
      }
      .background(Theme.creme)
      .scrollDismissesKeyboard(.immediately)
      .navigationTitle(app.content.app.onglets.duel)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .principal) { BrandTitle(title: app.content.app.titre) }
        if model.resultat != nil {
          ToolbarItem(placement: .topBarLeading) {
            Button { withAnimation { model.recommencer(store: app.store) } } label: {
              Label(app.content.duel.autre, systemImage: "chevron.backward")
            }
          }
          ToolbarItem(placement: .topBarTrailing) {
            Button { partage = true } label: { Label(app.content.duel.partager, systemImage: "square.and.arrow.up") }
          }
        }
      }
      .toolbarBackground(Theme.creme, for: .navigationBar)
      .toolbarBackground(.visible, for: .navigationBar)
      .onChange(of: app.duelDemande, initial: true) { ouvrir() }
      #if DEBUG
      .onChange(of: model.resultat) { if UserDefaults.standard.bool(forKey: "partage") { partage = model.resultat != nil } }
      #endif
      .sheet(isPresented: $partage) {
        if let r = model.resultat { DuelPartageView(resultat: r) }
      }
    }
  }

  private func ouvrir() {
    guard let demande = app.duelDemande else { return }
    app.duelDemande = nil
    partage = false
    if let b = demande.second {
      model.lancer(demande.premier, b, app)
    } else {
      model.recommencer(avec: demande.premier, store: app.store)
    }
  }
}

struct DuelChoixView: View {
  @Environment(AppModel.self) private var app
  @Bindable var model: DuelModel
  @FocusState private var champ: Int?

  var body: some View {
    let d = app.content.duel
    VStack(spacing: 14) {
      Text(d.titre)
        .font(.largeTitle.weight(.black))
        .multilineTextAlignment(.center)
        .foregroundStyle(Theme.noir)
        .padding(.vertical, 8)
        .accessibilityAddTraits(.isHeader)
      saisie(0, d.premier)
      Text(d.contre).font(.headline.weight(.black)).foregroundStyle(Theme.gris)
      saisie(1, d.second)
      if let erreur = model.erreur {
        Text(erreur).font(.subheadline).foregroundStyle(Theme.rouge).multilineTextAlignment(.center)
      }
      Button(d.lancer) { valider() }
        .buttonStyle(PrimaryButtonStyle())
        .disabled(!model.complet)
        .accessibilityIdentifier("lancer-duel")
      Button(d.hasard) { auHasard() }
        .buttonStyle(SecondaryButtonStyle())

      if let s = model.premier {
        etiquettes(d.adversairesTitre, adversaires(s))
      }
      etiquettes(d.exemplesTitre, d.exemples.map { e in
        (Format.fill(d.exemple, ["a": Format.prenom(e[0]), "b": Format.prenom(e[1])]), e[0], e[1])
      })
    }
  }

  private func valider() {
    champ = nil
    model.lancer(app)
  }

  private func auHasard() {
    champ = nil
    let deux = (app.widgetData?.prenoms.map(\.prenom) ?? app.content.samplePrenoms).shuffled().prefix(2)
    if let a = deux.first, let b = deux.last, a != b { model.lancer(a, b, app) }
  }

  private func adversaires(_ s: PrenomStats) -> [(String, String, String)] {
    let d = app.content.duel
    var out: [(String, String, String)] = []
    func ajouter(_ gabarit: String, _ p: String, _ ans: Int = 0) {
      out.append((Format.fill(gabarit, ["prenom": Format.prenom(p), "ans": "\(ans)"]), s.prenom, p))
    }
    if let j = s.jumeaux.first { ajouter(d.adversaireJumeau, j.prenom) }
    if let x = s.decale { ajouter(d.adversaireDecale, x.prenom, x.ans) }
    if let o = s.oppose { ajouter(d.adversaireOppose, o) }
    return out
  }

  private func saisie(_ i: Int, _ label: String) -> some View {
    VStack(spacing: 6) {
      VStack(alignment: .leading, spacing: 2) {
        Text(label).font(.footnote.weight(.semibold)).foregroundStyle(Theme.gris).accessibilityHidden(true)
        TextField("", text: $model.noms[i])
          .font(.system(size: 30, weight: .black))
          .foregroundStyle(Theme.camps[i])
          .tint(Theme.camps[i])
          .focused($champ, equals: i)
          .autocorrectionDisabled()
          .textInputAutocapitalization(.words)
          .submitLabel(i == 0 ? .next : .go)
          .onSubmit { i == 0 ? (champ = 1) : valider() }
          .onChange(of: model.noms[i]) { if champ == i { model.saisir(i, store: app.store) } }
          .accessibilityLabel(label)
          .accessibilityIdentifier("duel-\(i + 1)")
      }
      .padding(.horizontal, 18)
      .padding(.vertical, 12)
      .background(Theme.blanc, in: RoundedRectangle(cornerRadius: 18))
      .overlay(RoundedRectangle(cornerRadius: 18).stroke(Theme.camps[i], lineWidth: champ == i ? 3 : 2))

      if champ == i, !model.suggestions.isEmpty {
        FlowLayout(spacing: 6) {
          ForEach(model.suggestions, id: \.self) { nom in
            Button(nom) {
              model.choisir(nom, pour: i, store: app.store)
              champ = i == 0 && model.noms[1].isEmpty ? 1 : nil
            }
            .buttonStyle(PuceStyle())
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      }
    }
    .onChange(of: champ) { model.fermerSuggestions() }
  }

  @ViewBuilder private func etiquettes(_ titre: String, _ duels: [(texte: String, a: String, b: String)]) -> some View {
    if !duels.isEmpty {
      VStack(alignment: .leading, spacing: 10) {
        Text(titre).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.gris)
        FlowLayout(spacing: 8) {
          ForEach(duels, id: \.texte) { x in
            Button(x.texte) {
              champ = nil
              model.lancer(x.a, x.b, app)
            }
            .buttonStyle(PuceStyle())
          }
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.top, 8)
    }
  }
}

struct DuelResultatView: View {
  @Environment(AppModel.self) private var app
  @Environment(\.horizontalSizeClass) private var sizeClass
  let resultat: DuelModel.Resultat
  let partager: () -> Void
  let recommencer: () -> Void

  var body: some View {
    let t = resultat.textes
    VStack(spacing: 14) {
      ScoreView(textes: t, taille: sizeClass == .regular ? 56 : 32, couleurs: Theme.camps, score: Theme.noir)
        .padding(.vertical, 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(t.partage)
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("score-duel")
      if sizeClass == .regular {
        HStack(alignment: .top, spacing: 18) {
          VStack(spacing: 14) { manches }
          VStack(spacing: 14) { suite }
        }
      } else {
        manches
        suite
      }
    }
  }

  private var manches: some View {
    ForEach(resultat.textes.manches) { m in
      Carte(titre: m.titre) {
        HStack(alignment: .top) {
          valeur(m, 0)
          valeur(m, 1)
        }
        GeometryReader { geo in
          HStack(spacing: 4) {
            ForEach(0..<2, id: \.self) { i in
              RoundedRectangle(cornerRadius: 4)
                .fill(Theme.camps[i].opacity(m.gagnant == i ? 1 : 0.3))
                .frame(width: (geo.size.width - 4) * CGFloat(i == 0 ? m.part : 100 - m.part) / 100)
            }
          }
        }
        .frame(height: 8)
        .accessibilityHidden(true)
        Text((m.gagnant == nil ? "\(app.content.duel.egalite). " : "") + m.note)
          .font(.footnote)
          .foregroundStyle(Theme.gris)
      }
    }
  }

  private func valeur(_ m: DuelTextes.Manche, _ i: Int) -> some View {
    let gagne = m.gagnant == i
    return VStack(alignment: i == 0 ? .leading : .trailing, spacing: 2) {
      Text(m.valeurs[i])
        .font(.title2.weight(.black))
        .monospacedDigit()
        .foregroundStyle(gagne ? Theme.camps[i] : Theme.gris)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
      Text(app.content.duel.point).font(.footnote.weight(.bold)).foregroundStyle(Theme.camps[i]).opacity(gagne ? 1 : 0)
    }
    .frame(maxWidth: .infinity, alignment: i == 0 ? .leading : .trailing)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("\(resultat.textes.noms[i]) : \(m.valeurs[i])\(gagne ? ", \(app.content.duel.point)" : "")")
  }

  @ViewBuilder private var suite: some View {
    let d = app.content.duel
    let t = resultat.textes
    VStack(alignment: .leading, spacing: 16) {
      Text(t.verdict)
        .font(.title.weight(.black))
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("verdict")
      CourbesDuelView(a: resultat.a, b: resultat.b, textes: t)
        .frame(height: sizeClass == .regular ? 270 : 210)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Format.fill(d.verdict.resume, ["a": t.noms[0], "b": t.noms[1], "verdict": t.verdict]))
      Text(d.verdict.note).font(.caption).foregroundStyle(.white.opacity(0.7))
    }
    .foregroundStyle(.white)
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(20)
    .background(Theme.noir, in: RoundedRectangle(cornerRadius: 24))

    Carte(titre: d.ressemblance.titre) {
      if let r = t.ressemblance {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
          Text(r.valeur).font(.system(size: 30, weight: .black)).foregroundStyle(Theme.noir)
          Text(d.ressemblance.detail).font(.subheadline).foregroundStyle(Theme.gris)
        }
        .accessibilityElement(children: .combine)
        ForEach(r.phrases, id: \.self) { Text($0).font(.subheadline).foregroundStyle(Theme.gris) }
      } else {
        Text(d.ressemblance.tropRare).font(.subheadline).foregroundStyle(Theme.gris)
      }
    }

    Button(d.partager, action: partager).buttonStyle(PrimaryButtonStyle())
    Button(d.autre, action: recommencer).buttonStyle(SecondaryButtonStyle())
    FlowLayout(spacing: 8) {
      ForEach([resultat.a, resultat.b]) { s in
        Button(Format.fill(d.voirFiche, ["de_prenom": Format.de(Format.prenom(s.prenom))])) { app.show(s.prenom) }
          .buttonStyle(PuceStyle())
      }
    }
  }
}

/// « Kevin 3 – 1 Gérard »
struct ScoreView: View {
  let textes: DuelTextes
  let taille: CGFloat
  let couleurs: [Color]
  let score: Color

  var body: some View {
    HStack(spacing: taille * 0.3) {
      nom(0, .leading)
      Text(textes.score).foregroundStyle(score).fixedSize()
      nom(1, .trailing)
    }
    .font(.system(size: taille, weight: .black))
  }

  private func nom(_ i: Int, _ cote: Alignment) -> some View {
    Text(textes.noms[i])
      .foregroundStyle(couleurs[i])
      .lineLimit(1)
      .minimumScaleFactor(0.35)
      .frame(maxWidth: .infinity, alignment: cote)
  }
}

/// Les deux courbes de vivants, sur fond sombre, et leur croisement.
struct CourbesDuelView: View {
  let a, b: PrenomStats
  let textes: DuelTextes
  var echelle: CGFloat = 1

  var body: some View {
    let t = TraceDuel(a, b, textes.depassement)
    Chart {
      ForEach(0..<2, id: \.self) { i in
        ForEach(t.passe[i]) { p in
          LineMark(x: .value("Année", p.annee), y: .value("Vivants", p.vivants), series: .value("Suite", "passé \(i)"))
            .lineStyle(StrokeStyle(lineWidth: 3.5 * echelle, lineCap: .round, lineJoin: .round))
            .foregroundStyle(Theme.campsSombres[i])
        }
        ForEach(t.futur[i]) { p in
          LineMark(x: .value("Année", p.annee), y: .value("Vivants", p.vivants), series: .value("Suite", "futur \(i)"))
            .lineStyle(StrokeStyle(lineWidth: 3.5 * echelle, lineCap: .round, dash: [3 * echelle, 8 * echelle]))
            .foregroundStyle(Theme.campsSombres[i])
        }
        PointMark(x: .value("Année", t.etiquettes[i].annee), y: .value("Vivants", t.etiquettes[i].vivants))
          .symbolSize(0)
          .annotation(position: position(t.etiquettes[i]), spacing: 5 * echelle,
                      overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
            Text(textes.noms[i])
              .font(.system(size: 14 * echelle, weight: .bold))
              .foregroundStyle(Theme.campsSombres[i])
          }
      }
      if let c = t.croisement {
        PointMark(x: .value("Année", c.annee), y: .value("Vivants", c.vivants))
          .symbol {
            Circle().fill(Theme.noir).stroke(.white, lineWidth: 3 * echelle).frame(width: 14 * echelle, height: 14 * echelle)
          }
          .annotation(position: .top, spacing: 4 * echelle) {
            Text(verbatim: "\(c.annee)").font(.system(size: 15 * echelle, weight: .heavy)).foregroundStyle(.white)
          }
      }
    }
    .chartLegend(.hidden)
    .chartXScale(domain: t.debut...t.fin)
    .chartYScale(domain: 0...(t.maxi * 1.02))
    .chartYAxis(.hidden)
    .chartXAxis {
      AxisMarks(values: [1950, 2000, 2050]) { v in
        AxisValueLabel(anchor: .top) {
          if let annee = v.as(Int.self) {
            Text(verbatim: "\(annee)").font(.system(size: 12 * echelle)).foregroundStyle(.white.opacity(0.75))
          }
        }
      }
    }
    .padding(.top, 22 * echelle)
  }

  private func position(_ e: TraceDuel.Etiquette) -> AnnotationPosition {
    switch (e.dessus, e.pente) {
    case (true, 0): return .top
    case (true, let p): return p > 0 ? .topLeading : .topTrailing
    case (false, 0): return .bottom
    case (false, let p): return p > 0 ? .bottomTrailing : .bottomLeading
    }
  }
}

/// Image à partager, et sa feuille.
struct DuelPartageView: View {
  @Environment(AppModel.self) private var app
  let resultat: DuelModel.Resultat

  var body: some View {
    let t = resultat.textes
    let adresse = [resultat.a, resultat.b].compactMap { $0.prenom.lowercased().addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) }
    PartageView(titre: Format.fill(app.content.duel.exemple, ["a": t.noms[0], "b": t.noms[1]]), texte: t.partage,
                lien: URL(string: "https://combien.matge.com/duel/\(adresse.joined(separator: "/"))")) { format in
      CarteDuelView(resultat: resultat, pied: app.content.partage.pied, format: format)
    }
  }
}

struct CarteDuelView: View {
  let resultat: DuelModel.Resultat
  let pied: String
  let format: FormatImage

  var body: some View {
    let t = resultat.textes
    let courbes = CourbesDuelView(a: resultat.a, b: resultat.b, textes: t, echelle: 2.4)
    Group {
      if format == .square {
        VStack(alignment: .leading, spacing: 44) {
          ScoreView(textes: t, taille: 100, couleurs: Theme.campsSombres, score: .white)
          courbes
          verdict(68)
          signature
        }
        .padding(80)
      } else {
        VStack(alignment: .leading, spacing: 30) {
          ScoreView(textes: t, taille: 80, couleurs: Theme.campsSombres, score: .white)
          HStack(alignment: .top, spacing: 50) {
            VStack(alignment: .leading) {
              verdict(50)
              Spacer(minLength: 10)
              signature
            }
            .frame(width: 490, alignment: .leading)
            courbes
          }
        }
        .padding(56)
      }
    }
    .frame(width: format.size.width, height: format.size.height)
    .background(Theme.noir)
    .foregroundStyle(.white)
    .environment(\.colorScheme, .light)
  }

  private func verdict(_ taille: CGFloat) -> some View {
    Text(resultat.textes.verdict).font(.system(size: taille, weight: .black)).minimumScaleFactor(0.5).lineLimit(5)
  }

  private var signature: some View {
    HStack(spacing: 14) {
      SkullLogo(size: 44, color: .white)
      Text(pied).font(.system(size: 30, weight: .bold))
    }
  }
}
