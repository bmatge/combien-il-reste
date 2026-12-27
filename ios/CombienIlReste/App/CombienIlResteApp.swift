import CombienKit
import Contacts
import SwiftUI

@main
struct CombienIlResteApp: App {
  @State private var app = AppModel()
  @Environment(\.scenePhase) private var phase

  var body: some Scene {
    WindowGroup {
      RootView()
        .environment(app)
        .tint(Theme.bleu)
        .onOpenURL { app.open($0) }
        .onReceive(NotificationCenter.default.publisher(for: .CNContactStoreDidChange).receive(on: RunLoop.main)) { _ in
          Task { await app.fetes?.actualiser() }
        }
    }
    .onChange(of: phase, initial: true) {
      switch phase {
      case .active:
        Task { await app.fetes?.actualiser() }
        Task { await app.annonces.actualiser() }
      case .background: app.fetes?.demanderTacheDeFond()
      default: break
      }
    }
    .backgroundTask(.appRefresh(FetesModel.tacheDeFond)) {
      await app.fetes?.actualiser()
      await app.fetes?.demanderTacheDeFond()
    }
  }
}

struct RootView: View {
  @Environment(AppModel.self) private var app

  var body: some View {
    @Bindable var app = app
    if let error = app.loadError {
      ContentUnavailableView("Données indisponibles", systemImage: "exclamationmark.triangle", description: Text(error))
    } else {
      TabView(selection: $app.tab) {
        ConsulterView()
          .tabItem { Label(app.content.app.onglets.consulter, systemImage: "magnifyingglass") }
          .tag(AppModel.Tab.consulter)
        DuelView()
          .tabItem { Label(app.content.app.onglets.duel, systemImage: "figure.fencing") }
          .tag(AppModel.Tab.duel)
        QuizView()
          .tabItem { Label(app.content.app.onglets.quiz, systemImage: "target") }
          .tag(AppModel.Tab.quiz)
        ProgresView()
          .tabItem { Label(app.content.progres.onglet, systemImage: "trophy") }
          .tag(AppModel.Tab.progres)
      }
      .overlay(alignment: .top) { BadgeBanner() }
    }
  }
}
