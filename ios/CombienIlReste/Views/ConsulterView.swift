import CombienKit
import SwiftUI

/// Onglet « Consulter » : recherche d'un prénom et fiche résultat.
struct ConsulterView: View {
  @Environment(AppModel.self) private var app
  @State private var model = ConsulterModel()
  @FocusState private var isSearching: Bool
  @State private var showMethode = false
  @State private var showNotifications = false
  @State private var presentation: AppModel.Presentation?
  /// « Choisir mes notifications » : à ouvrir une fois la présentation refermée.
  @State private var versNotifications = false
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
            ResultView(stats: stats, proches: model.proches) { choose($0) }
          }

          footer
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 24)
        .frame(maxWidth: model.stats == nil ? 760 : 1100)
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
        if model.state == .idle, app.fetes != nil {
          ToolbarItem(placement: .topBarTrailing) {
            Button {
              showNotifications = true
            } label: {
              Label(app.content.notifications.bouton, systemImage: app.fetes?.reglages.active == true || app.annonces.abonne ? "bell.fill" : "bell")
            }
            .accessibilityIdentifier("notifications")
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
      .safeAreaInset(edge: .top, spacing: 0) { searchBar(prompt: texts.recherchePlaceholder) }
      .toolbarBackground(Theme.creme, for: .navigationBar)
      .toolbarBackground(.visible, for: .navigationBar)
      .onChange(of: model.query) { model.queryChanged(store: app.store) }
      // Pas par-dessus une fiche demandée par une notification ou un lien : ce sera au prochain lancement.
      .onAppear {
        if app.pendingPrenom == nil, model.state == .idle { presentation = app.presentation }
      }
      .onChange(of: app.pendingPrenom, initial: true) { openPending() }
      #if DEBUG
      // Captures d'écran : `-partage YES` ouvre la feuille de partage dès la fiche chargée.
      .onChange(of: model.stats) {
        if UserDefaults.standard.bool(forKey: "partage"), shareStats == nil { shareStats = model.stats }
      }
      #endif
      .sheet(isPresented: $showMethode) { MethodeView() }
      .sheet(item: $presentation) {
        if versNotifications { showNotifications = true }
        versNotifications = false
      } content: {
        PresentationView(genre: $0) { versNotifications = true }
          .onAppear { app.presentationVue() }
      }
      .sheet(isPresented: $showNotifications) {
        if let fetes = app.fetes { NotificationsView(fetes: fetes) }
      }
      .sheet(item: $shareStats) { ShareSheetView(stats: $0) }
    }
  }

  /// Champ de recherche opaque, fixé sous la barre de titre, et ses suggestions.
  private func searchBar(prompt: String) -> some View {
    @Bindable var model = model
    return VStack(spacing: 8) {
      HStack(spacing: 10) {
        Image(systemName: "magnifyingglass")
          .font(.body.weight(.semibold))
          .foregroundStyle(Theme.noir)
          .accessibilityHidden(true)
        TextField("", text: $model.query, prompt: Text(prompt).foregroundStyle(Theme.gris))
          .font(.body.weight(.medium))
          .foregroundStyle(Theme.noir)
          .tint(Theme.noir)
          .focused($isSearching)
          .autocorrectionDisabled()
          .textInputAutocapitalization(.words)
          .submitLabel(.search)
          .onSubmit { choose(model.query) }
          .accessibilityLabel(prompt)
          .accessibilityAddTraits(.isSearchField)
          .accessibilityIdentifier("recherche")
        if !model.query.isEmpty {
          Button {
            model.query = ""
            isSearching = true
          } label: {
            Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.gris)
          }
          .accessibilityLabel("Effacer")
        }
      }
      .padding(.horizontal, 14)
      .frame(minHeight: 48)
      .background(Theme.blanc, in: RoundedRectangle(cornerRadius: 14))
      .overlay(
        RoundedRectangle(cornerRadius: 14)
          .stroke(isSearching ? Theme.noir : Theme.gris.opacity(0.45), lineWidth: isSearching ? 2 : 1)
      )

      if isSearching, !model.suggestions.isEmpty {
        VStack(spacing: 0) {
          ForEach(model.suggestions.prefix(6), id: \.self) { prenom in
            Button {
              choose(prenom)
            } label: {
              Text(Format.prenom(prenom))
                .font(.body)
                .foregroundStyle(Theme.noir)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if prenom != model.suggestions.prefix(6).last { Divider().padding(.leading, 14) }
          }
        }
        .background(Theme.blanc, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.bordure))
        .shadow(color: .black.opacity(0.08), radius: 10, y: 4)
      }
    }
    .padding(.horizontal, 16)
    .padding(.top, 6)
    .padding(.bottom, 10)
    .frame(maxWidth: 760)
    .frame(maxWidth: .infinity)
    .background(Theme.creme)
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
    showNotifications = false
    presentation = nil
    choose(prenom)
  }
}

/// « Combien d'Yvette reste-t-il en France ? », avec un prénom qui change.
struct HeaderView: View {
  @Environment(AppModel.self) private var app
  @State private var start = Int.random(in: 0..<1000)

  var body: some View {
    let texts = app.content.app
    let prenoms = app.content.samplePrenoms

    TimelineView(.periodic(from: .now, by: 2.5)) { context in
      let tick = Int(context.date.timeIntervalSinceReferenceDate / 2.5)
      let prenom = prenoms.isEmpty ? "" : Format.prenom(prenoms[(start + tick) % prenoms.count])
      HStack(spacing: 4) {
        Text(texts.accrocheDebut)
        // « de Kevin », « d'Yvette » : seul le prénom est en gras
        (Text(Format.de(prenom).dropLast(prenom.count)) + Text(prenom).fontWeight(.semibold).foregroundStyle(Theme.noir))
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
    .dynamicTypeSize(...DynamicTypeSize.xxLarge) // décor sur une ligne : plus grand, il serait coupé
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
