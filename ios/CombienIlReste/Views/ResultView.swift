import CombienKit
import SwiftUI

/// Fiche résultat d'un prénom (équivalent de `ResultCard.jsx`).
struct ResultView: View {
  @Environment(AppModel.self) private var app
  @Environment(\.horizontalSizeClass) private var sizeClass
  let stats: PrenomStats
  let proches: [ConsulterModel.Proche]
  let onSelect: (String) -> Void

  var body: some View {
    let egg = app.rules.easterEgg(prenom: stats.prenom, stats: stats)
    let fiche = app.rules.fiche(stats)
    let disparus = app.annonces.liste.completer(stats)

    // Deux colonnes sur iPad ; sur iPhone, l'ordre de lecture : l'essentiel d'abord.
    if sizeClass == .regular {
      HStack(alignment: .top, spacing: 18) {
        VStack(spacing: 18) {
          entete(fiche, egg)
          courbe
          personnalites(disparus)
        }
        VStack(spacing: 18) {
          duel
          annee(fiche.annee)
          reperes(fiche.reperes)
          pouvoir
        }
        .frame(maxWidth: 360)
      }
    } else {
      VStack(spacing: 14) {
        entete(fiche, egg)
        courbe
        duel
        annee(fiche.annee)
        reperes(fiche.reperes)
        pouvoir
        personnalites(disparus)
      }
    }
  }

  private var duel: some View {
    Button(Format.fill(app.content.duel.lancerAvec, ["prenom": Format.prenom(stats.prenom)])) { app.lancerDuel(stats.prenom) }
      .buttonStyle(PrimaryButtonStyle())
      .accessibilityIdentifier("duel-avec")
  }

  private func entete(_ fiche: Fiche, _ egg: Rules.EasterEgg?) -> some View {
    Card {
      VStack(spacing: 18) {
        VStack(spacing: 10) {
          Text(Format.prenom(stats.prenom))
            .font(.system(size: 46, weight: .black))
            .foregroundStyle(Theme.noir)
            .minimumScaleFactor(0.5)
            .lineLimit(1)
            .accessibilityAddTraits(.isHeader)
          StatusBadge(style: app.rules.statusStyle(stats.statut), blink: egg?.blink ?? false)
          HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(app.content.resultat.encore)
            Text(Format.number(stats.vivants))
              .font(.system(size: 32, weight: .black))
              .monospacedDigit()
              .foregroundStyle(Theme.noir)
              .accessibilityIdentifier("vivants")
            Text(app.content.resultat.enFrance)
          }
          .font(.title3)
          .foregroundStyle(Theme.gris)
          .accessibilityElement(children: .combine)
        }
        Divider()
        HStack(alignment: .top, spacing: 14) {
          CleView(label: fiche.solde.label, valeur: fiche.solde.valeur, detail: fiche.solde.detail,
                  couleur: Theme.solde(stats.annee.solde))
            .accessibilityIdentifier("solde")
          CleView(label: fiche.dernier.label, valeur: fiche.dernier.valeur, detail: fiche.dernier.detail)
        }
        if let egg { EasterEggView(egg: egg) }
        if !proches.isEmpty { orthographesProches(app.content.resultat.orthographesProches) }
      }
      .padding(.vertical, 22)
      .padding(.horizontal, 18)
    }
  }

  private var courbe: some View {
    let g = app.content.graphique
    return Carte(titre: stats.enHausse ? g.titreEnHausse : g.titre) {
      CourbeVivantsView(stats: stats, textes: g).frame(height: sizeClass == .regular ? 270 : 210)
      if let dernier = stats.anneeExtinction, let moitie = stats.anneeMoitie {
        Text(Format.fill(g.note, ["moitie": "\(moitie)", "dernier": "\(dernier)"]))
          .font(.footnote)
          .foregroundStyle(Theme.gris)
      }
    }
  }

  private func annee(_ a: Fiche.Annee) -> some View {
    let t = app.content.fiche.annee
    return Carte(titre: a.titre) {
      HStack(alignment: .top, spacing: 14) {
        CleView(label: t.rangDeces, valeur: a.rangDeces.valeur, detail: a.rangDeces.detail)
        CleView(label: t.rangNaissances, valeur: a.rangNaissances.valeur, detail: a.rangNaissances.detail)
      }
      if !a.phrases.isEmpty {
        VStack(alignment: .leading, spacing: 5) {
          ForEach(a.phrases, id: \.self) { Text($0) }
        }
        .font(.subheadline)
        .foregroundStyle(Theme.gris)
      }
    }
  }

  private func reperes(_ lignes: [Fiche.Repere]) -> some View {
    Carte(titre: app.content.fiche.reperes) {
      VStack(spacing: 0) {
        ForEach(lignes) { l in
          Divider()
          HStack(alignment: .firstTextBaseline) {
            Text(l.label).font(.subheadline).foregroundStyle(Theme.gris)
            Spacer(minLength: 12)
            VStack(alignment: .trailing, spacing: 1) {
              Text(l.valeur).font(.subheadline.weight(.heavy)).monospacedDigit().foregroundStyle(Theme.noir)
              if let detail = l.detail { Text(detail).font(.caption).foregroundStyle(Theme.gris) }
            }
          }
          .padding(.vertical, 11)
          .accessibilityElement(children: .combine)
        }
      }
    }
  }

  @ViewBuilder private var pouvoir: some View {
    if stats.quotientPouvoir != nil || stats.nbElusTotal > 0 {
      Carte(titre: app.content.pouvoir.titre) { PouvoirView(stats: stats) }
    }
  }

  @ViewBuilder private func personnalites(_ disparus: [Disparu]) -> some View {
    if !disparus.isEmpty {
      Carte(titre: app.content.celebrites.titre) { CelebritesView(disparus: disparus, ageMedian: stats.ageMedian) }
    }
  }

  /// Sans total : un rapprochement discutable se voit et ne fausse aucun chiffre.
  private func orthographesProches(_ titre: String) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      Text(titre).font(.caption).foregroundStyle(Theme.gris)
      FlowLayout(spacing: 6) {
        ForEach(proches) { p in
          Button { onSelect(p.prenom) } label: {
            HStack(spacing: 5) {
              Text(Format.prenom(p.prenom)).fontWeight(.semibold).foregroundStyle(Theme.noir)
              Text(Format.number(p.vivants)).monospacedDigit().foregroundStyle(Theme.gris)
            }
            .font(.footnote)
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .background(Theme.creme, in: Capsule())
            .overlay(Capsule().stroke(Theme.bordure))
          }
          .buttonStyle(.plain)
          .accessibilityIdentifier("proche-\(p.prenom)")
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.top, 10)
  }
}

/// Quotient de Pouvoir : valeur, commentaire et détail par mandat.
struct PouvoirView: View {
  @Environment(AppModel.self) private var app
  let stats: PrenomStats

  var body: some View {
    let p = app.content.pouvoir
    let rows = app.rules.qpBreakdown(stats)
    let maxQP = max(rows.map(\.qp).max() ?? 0, p.barreMax)

    if let qp = stats.quotientPouvoir {
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        Text(Format.decimal(qp)).font(.system(size: 30, weight: .black)).monospacedDigit().foregroundStyle(Theme.noir)
        Text(qp >= 1 ? p.plus : p.moins).font(.subheadline).foregroundStyle(Theme.gris)
      }
      .accessibilityElement(children: .combine)
    }
    Text("\(app.rules.qpStyle(stats.quotientPouvoir).label) \(Format.compte(p.elus, stats.nbElusTotal)).")
      .font(.subheadline)
      .foregroundStyle(Theme.gris)

    if !rows.isEmpty {
      DisclosureGroup(p.detail) {
        VStack(spacing: 10) {
          ForEach(rows, id: \.niveau) { row in
            VStack(spacing: 4) {
              HStack {
                Text(row.label).foregroundStyle(Theme.gris)
                Spacer()
                Text(Format.decimal(row.qp)).fontWeight(.semibold).foregroundStyle(Theme.noir)
              }
              .font(.footnote)
              MeterBar(fraction: row.qp / maxQP, color: Theme.color(app.rules.qpBarColor(row.qp)))
            }
            .accessibilityElement(children: .combine)
          }
        }
        .padding(.top, 10)
      }
      .font(.subheadline.weight(.semibold))
      .tint(Theme.noir)
    }
  }
}

/// « Ils nous ont quittés » : personnalités décédées portant ce prénom.
struct CelebritesView: View {
  @Environment(AppModel.self) private var app
  let disparus: [Disparu]
  let ageMedian: Int?
  @State private var showAll = false

  var body: some View {
    let c = app.content.celebrites
    let visible = showAll ? disparus : Array(disparus.prefix(c.visibles))

    VStack(alignment: .leading, spacing: 10) {
      if let ageMedian {
        Text(Format.fill(c.compare, ["age_median": String(ageMedian)]))
          .font(.caption)
          .foregroundStyle(Theme.gris)
      }

      ForEach(Array(visible.enumerated()), id: \.offset) { _, d in
        if let lien = d.lien {
          Link(destination: lien) { ligne(d.celebrite, lien: true) }
            .buttonStyle(.plain)
            .accessibilityIdentifier("disparu-lien")
        } else {
          ligne(d.celebrite, lien: false)
        }
      }

      if disparus.count > c.visibles, !showAll {
        Button("+ \(disparus.count - c.visibles) autres") {
          withAnimation { showAll = true }
        }
        .font(.caption)
      }
    }
  }

  private func ligne(_ celeb: Celebrite, lien: Bool) -> some View {
    HStack(spacing: 12) {
      CelebAvatar(name: celeb.nomComplet)
      VStack(alignment: .leading, spacing: 2) {
        HStack(spacing: 4) {
          Text(celeb.nomComplet)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Theme.noir)
            .lineLimit(1)
          if lien {
            Image(systemName: "arrow.up.right")
              .font(.caption2.weight(.semibold))
              .foregroundStyle(Theme.bleu)
              .accessibilityHidden(true)
          }
        }
        Text(detail(celeb)).font(.caption).foregroundStyle(Theme.gris).lineLimit(1)
      }
      Spacer(minLength: 4)
      if let tag = app.rules.longevity(ageDeces: celeb.ageDeces, ageMedian: ageMedian) {
        Text(tag.text)
          .font(.caption.weight(.medium))
          .foregroundStyle(Theme.color(tag.couleur))
          .fixedSize()
      }
    }
    .contentShape(Rectangle())
    .accessibilityElement(children: .combine)
  }

  private func detail(_ c: Celebrite) -> String {
    var parts: [String] = []
    if let cat = c.categorie, !cat.isEmpty { parts.append(cat) }
    if let age = c.ageDeces, age != 0 { parts.append("\(age) ans") }
    let naissance = c.anneeNaissance.map(String.init) ?? ""
    let deces = c.anneeDeces.map(String.init) ?? ""
    parts.append("\(naissance)–\(deces)")
    return parts.joined(separator: " · ")
  }
}
