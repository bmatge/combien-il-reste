import CombienKit
import ContactsUI
import SwiftUI

/// Écran « Notifications » : activation, heure, prochaines fêtes et prénoms à confirmer.
struct NotificationsView: View {
  let fetes: FetesModel
  @Environment(AppModel.self) private var app
  @Environment(\.dismiss) private var dismiss
  @Environment(\.openURL) private var openURL
  @State private var choisirContacts = false

  var body: some View {
    let t = app.content.notifications
    let actifs = fetes.prenoms.filter { !fetes.estExclu($0) }
    let aConfirmer = fetes.prenoms.filter { $0.lien == .composee && fetes.estExclu($0) }
    let exclus = fetes.prenoms.filter { $0.lien != .composee && fetes.estExclu($0) }

    NavigationStack {
      List {
        Section {
          Toggle(isOn: Binding(get: { fetes.reglages.active }, set: { v in Task { await fetes.activer(v) } })) {
            VStack(alignment: .leading, spacing: 2) {
              Text(t.fetesTitre).font(.body.weight(.semibold))
              Text(t.fetesDetail).font(.footnote).foregroundStyle(Theme.gris)
            }
          }
          .tint(Theme.bleu)
          .accessibilityIdentifier("fetes-actives")
          exemple(t)
          if fetes.reglages.active {
            DatePicker(t.heure, selection: heure, displayedComponents: .hourAndMinute)
          }
        } footer: {
          Text(t.confidentialite)
        }

        if fetes.reglages.active {
          if fetes.notificationsRefusees { alerte(t.refusNotifications, t.reglages) }
          switch fetes.accesContacts {
          case .refuse: alerte(t.refusContacts, t.reglages)
          case .limite: accesLimite(t)
          case .complet, .inconnu: EmptyView()
          }

          if fetes.accesContacts == .complet || fetes.accesContacts == .limite {
            Section {
              if fetes.jours.isEmpty { Text(t.aucune).foregroundStyle(Theme.gris) }
              ForEach(ordonnes(actifs)) { ligne($0) }
            } header: {
              Text(t.prochaines)
            } footer: {
              if fetes.sansFete > 0 {
                Text(fetes.sansFete == 1 ? t.sansFeteUn : Format.fill(t.sansFete, ["n": Format.number(fetes.sansFete)]))
              }
            }
          }

          if !aConfirmer.isEmpty {
            Section {
              ForEach(aConfirmer) { p in
                Toggle(isOn: Binding(get: { !fetes.estExclu(p) }, set: { fetes.feter(p, $0) })) {
                  VStack(alignment: .leading, spacing: 2) {
                    Text(p.nom)
                    Text(Format.fill(t.aConfirmerLigne, ["fete": p.fete.nom, "date": DateFete.longue(p.jour)]))
                      .font(.footnote).foregroundStyle(Theme.gris)
                  }
                }
                .tint(Theme.bleu)
              }
            } header: {
              Text(t.aConfirmer)
            } footer: {
              Text(t.aConfirmerDetail)
            }
          }

          if !exclus.isEmpty {
            Section(t.exclus) {
              ForEach(exclus) { p in
                HStack {
                  Text(p.nom)
                  Spacer()
                  Button(t.retablir) { fetes.feter(p, true) }.buttonStyle(.borderless)
                }
              }
            }
          }
        }

        Section {} footer: { Text(t.sources) }
      }
      .navigationTitle(t.titre)
      .navigationBarTitleDisplayMode(.inline)
      .navigationDestination(for: String.self) { PrenomFeteView(fetes: fetes, cle: $0) }
      .toolbar {
        ToolbarItem(placement: .confirmationAction) { Button("Fermer") { dismiss() } }
      }
      .choixDesContacts(isPresented: $choisirContacts) { Task { await fetes.actualiser() } }
    }
  }

  private var heure: Binding<Date> {
    Binding {
      Calendar.current.date(bySettingHour: fetes.reglages.heure, minute: fetes.reglages.minute, second: 0, of: .now) ?? .now
    } set: { date in
      let c = Calendar.current.dateComponents([.hour, .minute], from: date)
      fetes.modifier {
        $0.heure = c.hour ?? 9
        $0.minute = c.minute ?? 0
      }
    }
  }

  /// Les fêtes à venir d'abord, puis celles déjà passées cette année.
  private func ordonnes(_ prenoms: [PrenomFete]) -> [PrenomFete] {
    let c = Calendar(identifier: .gregorian).dateComponents([.month, .day], from: Horloge.now)
    let aujourdhui = String(format: "%02d-%02d", c.month!, c.day!)
    return prenoms.filter { $0.jour >= aujourdhui } + prenoms.filter { $0.jour < aujourdhui }
  }

  private func exemple(_ t: Content.Notifications) -> some View {
    let vivants = app.widgetData?.prenoms.first { $0.prenom == "PHILIPPE" }?.vivants
    return VStack(alignment: .leading, spacing: 4) {
      Text(t.exemple.uppercased()).font(.caption2.weight(.semibold)).foregroundStyle(Theme.gris)
      Text(t.exempleTitre).font(.subheadline.weight(.semibold))
      Text(Format.fill(t.exempleCorps, ["n": Format.number(vivants)])).font(.subheadline)
    }
    .accessibilityElement(children: .combine)
  }

  private func alerte(_ texte: String, _ bouton: String) -> some View {
    Section {
      Label(texte, systemImage: "exclamationmark.triangle").font(.subheadline)
      Button(bouton) {
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
      }
    }
  }

  private func accesLimite(_ t: Content.Notifications) -> some View {
    Section {
      Text(t.accesLimite).font(.subheadline)
      Button(t.choisirContacts) { choisirContacts = true }
    }
  }

  private func ligne(_ p: PrenomFete) -> some View {
    NavigationLink(value: p.cle) {
      HStack {
        VStack(alignment: .leading, spacing: 2) {
          Text(p.contacts.count > 1 ? "\(p.nom) (\(p.contacts.count))" : p.nom)
          if p.lien != .stricte {
            Text("\(app.content.notifications.approchante) : \(p.fete.nom)").font(.footnote).foregroundStyle(Theme.gris)
          }
        }
        Spacer()
        Text(DateFete.courte(p.jour)).font(.subheadline).foregroundStyle(Theme.gris)
      }
    }
  }
}

/// Réglages d'un prénom : nature de la fête, date et contacts.
struct PrenomFeteView: View {
  let fetes: FetesModel
  let cle: String
  @Environment(AppModel.self) private var app

  var body: some View {
    let t = app.content.notifications
    if let p = fetes.prenoms.first(where: { $0.cle == cle }) {
      List {
        Section {
          Toggle(t.feterPrenom, isOn: Binding(get: { !fetes.estExclu(p) }, set: { fetes.feter(p, $0) }))
            .tint(Theme.bleu)
        } header: {
          Text(p.lien == .stricte ? t.stricte : t.approchante)
        } footer: {
          if p.lien != .stricte {
            Text(Format.fill(t.approchanteDetail, ["prenom": p.nom, "fete": p.fete.nom]))
          }
        }

        let autres = fetes.calendrier.autres[p.fete.cle] ?? []
        Section(t.date) {
          choix(p, jour: p.fete.jour, detail: t.dateUsuelle)
          ForEach(autres, id: \.jour) { choix(p, jour: $0.jour, detail: $0.saint) }
        }

        Section(t.contacts) {
          ForEach(Array(p.contacts.enumerated()), id: \.element.id) { i, c in
            Toggle(isOn: Binding(
              get: { !fetes.reglages.contactsExclus.contains(c.id) },
              set: { oui in fetes.modifier { if oui { $0.contactsExclus.remove(c.id) } else { $0.contactsExclus.insert(c.id) } } }
            )) {
              VStack(alignment: .leading, spacing: 2) {
                Text(c.prenom.isEmpty ? c.surnom : c.prenom)
                if !c.prenom.isEmpty, !c.surnom.isEmpty {
                  Text(c.surnom).font(.footnote).foregroundStyle(Theme.gris)
                }
              }
            }
            .tint(Theme.bleu)
            .accessibilityIdentifier("contact-\(i)")
          }
        }
      }
      .navigationTitle(p.nom)
      .navigationBarTitleDisplayMode(.inline)
    }
  }

  private func choix(_ p: PrenomFete, jour: String, detail: String) -> some View {
    Button {
      fetes.modifier { $0.dates[p.fete.cle] = jour == p.fete.jour ? nil : jour }
    } label: {
      HStack {
        VStack(alignment: .leading, spacing: 2) {
          Text(DateFete.longue(jour)).foregroundStyle(Theme.noir)
          Text(detail).font(.footnote).foregroundStyle(Theme.gris)
        }
        Spacer()
        if p.jour == jour { Image(systemName: "checkmark").foregroundStyle(Theme.bleu) }
      }
    }
    .accessibilityAddTraits(p.jour == jour ? .isSelected : [])
  }
}

/// « 05-03 » → « 3 mai ».
enum DateFete {
  private static let mois = [
    "janvier", "février", "mars", "avril", "mai", "juin",
    "juillet", "août", "septembre", "octobre", "novembre", "décembre",
  ]
  private static let abrege = [
    "janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc.",
  ]

  static func longue(_ jour: String) -> String { texte(jour, mois) }
  static func courte(_ jour: String) -> String { texte(jour, abrege) }

  private static func texte(_ jour: String, _ noms: [String]) -> String {
    let p = jour.split(separator: "-").compactMap { Int($0) }
    guard p.count == 2, (1...12).contains(p[0]) else { return jour }
    return "\(p[1] == 1 ? "1er" : String(p[1])) \(noms[p[0] - 1])"
  }
}

private extension View {
  /// Accès limité (iOS 18) : laisse l'utilisateur ajouter des contacts visibles par l'app.
  @ViewBuilder
  func choixDesContacts(isPresented: Binding<Bool>, fini: @escaping @MainActor () -> Void) -> some View {
    if #available(iOS 18.0, *) {
      contactAccessPicker(isPresented: isPresented) { _ in Task { @MainActor in fini() } }
    } else {
      self
    }
  }
}
