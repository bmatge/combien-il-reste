import CombienKit
import SwiftUI

/// Onglet « Consulter » : recherche d'un prénom et fiche résultat.
struct ConsulterView: View {
  @Environment(AppModel.self) private var app
  @State private var model = ConsulterModel()
  @State private var isSearching = false
  @State private var showMethode = false
  @State private var shareStats: PrenomStats?

  var body: some View {
    @Bindable var model = model
    let texts = app.content.app

    NavigationStack {
      ScrollView {
        VStack(spacing: 20) {
          if model.state != .idle { HeaderView() }

          switch model.state {
          case .idle:
            HomeView { choose($0) }
          case .loading:
            ProgressView(texts.chargement).padding(.top, 32)
          case .notFound:
            VStack(spacing: 6) {
              Text(texts.introuvableTitre).font(.title3)
              Text(texts.introuvableDetail).font(.footnote)
            }
            .multilineTextAlignment(.center)
            .foregroundStyle(Theme.gris)
            .padding(.top, 24)
          case .found(let stats):
            ResultView(stats: stats)
          }

          footer
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 24)
        .frame(maxWidth: 760)
        .frame(maxWidth: .infinity)
      }
      .background(Theme.creme)
      .scrollDismissesKeyboard(.immediately)
      .navigationTitle(texts.titre)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .principal) { BrandTitle(title: texts.titre) }
        if model.state != .idle {
          ToolbarItem(placement: .topBarLeading) {
            Button {
              withAnimation { model.clear() }
            } label: {
              Label("Accueil", systemImage: "house")
            }
          }
        }
        if let stats = model.stats {
          ToolbarItem(placement: .topBarTrailing) {
            Button {
              shareStats = stats
            } label: {
              Label(app.content.resultat.partager, systemImage: "square.and.arrow.up")
            }
          }
        }
      }
      .searchable(
        text: $model.query,
        isPresented: $isSearching,
        placement: .navigationBarDrawer(displayMode: .always),
        prompt: texts.recherchePlaceholder
      )
      .searchSuggestions {
        ForEach(model.suggestions, id: \.self) { prenom in
          Button {
            choose(prenom)
          } label: {
            Text(Format.titleCase(prenom)).foregroundStyle(Theme.noir)
          }
        }
      }
      .autocorrectionDisabled()
      .textInputAutocapitalization(.words)
      .onSubmit(of: .search) { choose(model.query) }
      .onChange(of: model.query) { model.queryChanged(store: app.store) }
      .onChange(of: app.pendingPrenom, initial: true) { openPending() }
      #if DEBUG
      // Captures d'écran : `-partage YES` ouvre la feuille de partage dès la fiche chargée.
      .onChange(of: model.stats) {
        if UserDefaults.standard.bool(forKey: "partage"), shareStats == nil { shareStats = model.stats }
      }
      #endif
      .sheet(isPresented: $showMethode) { MethodeView() }
      .sheet(item: $shareStats) { ShareSheetView(stats: $0) }
    }
  }

  private var footer: some View {
    VStack(spacing: 8) {
      Divider()
      Button(app.content.app.piedMethode) { showMethode = true }
        .font(.footnote)
        .foregroundStyle(Theme.gris)
      Text(app.content.app.piedSources)
        .font(.caption2)
        .foregroundStyle(Theme.gris.opacity(0.7))
        .multilineTextAlignment(.center)
    }
    .padding(.top, 16)
  }

  private func choose(_ prenom: String) {
    model.select(prenom, store: app.store) { app.progress.consulted($0, rules: app.rules) }
    isSearching = false
  }

  private func openPending() {
    guard let prenom = app.pendingPrenom else { return }
    app.pendingPrenom = nil
    choose(prenom)
  }
}

/// « Combien de <prénom qui tourne> reste-t-il en France ? »
struct HeaderView: View {
  @Environment(AppModel.self) private var app
  @State private var start = Int.random(in: 0..<1000)

  var body: some View {
    let texts = app.content.app
    let prenoms = app.content.samplePrenoms

    TimelineView(.periodic(from: .now, by: 2.5)) { context in
      let tick = Int(context.date.timeIntervalSinceReferenceDate / 2.5)
      let prenom = prenoms.isEmpty ? "" : Format.titleCase(prenoms[(start + tick) % prenoms.count])
      HStack(spacing: 4) {
        Text(texts.accrocheAvant)
        Text(prenom)
          .fontWeight(.semibold)
          .foregroundStyle(Theme.noir)
          .id(prenom)
          .transition(.opacity.combined(with: .offset(y: -4)))
        Text(texts.accrocheApres)
      }
      .animation(.easeInOut(duration: 0.3), value: prenom)
    }
    .font(.subheadline.italic())
    .foregroundStyle(Theme.gris)
    .lineLimit(1)
    .minimumScaleFactor(0.7)
    .padding(.top, 8)
    .accessibilityHidden(true)
  }
}

/// Modale « Méthode de calcul ».
struct MethodeView: View {
  @Environment(AppModel.self) private var app
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    let m = app.content.methode
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 18) {
          ForEach(m.sections) { section in
            VStack(alignment: .leading, spacing: 4) {
              Text(section.titre).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.noir)
              if let texte = section.texte { Text(texte) }
              if let liste = section.liste {
                ForEach(liste, id: \.self) { item in
                  HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("•")
                    Text(item)
                  }
                }
              }
            }
          }
          Divider()
          VStack(alignment: .leading, spacing: 4) {
            Text(m.conclusionTitre).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.noir)
            Text(m.conclusionTexte)
          }
        }
        .font(.subheadline)
        .foregroundStyle(Theme.gris)
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
      }
      .navigationTitle(m.titre)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .confirmationAction) {
          Button("Fermer") { dismiss() }
        }
      }
    }
    .presentationDetents([.medium, .large])
  }
}
