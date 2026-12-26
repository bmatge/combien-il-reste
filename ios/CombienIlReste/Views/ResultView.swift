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
    let rules = app.rules
    let content = app.content
    let egg = rules.easterEgg(prenom: stats.prenom, stats: stats)
    let lointaine = rules.isExtinctionLointaine(stats.anneeExtinction)
    let disparus = app.annonces.liste.completer(stats)
    let hasPouvoir = stats.quotientPouvoir != nil || stats.nbElusTotal > 0

    VStack(spacing: 16) {
      // En-tête : prénom, statut, nombre de vivants
      Card {
        VStack(spacing: 10) {
          Text(Format.prenom(stats.prenom))
            .font(.system(size: 40, weight: .black))
            .foregroundStyle(Theme.noir)
            .minimumScaleFactor(0.5)
            .lineLimit(1)
            .accessibilityAddTraits(.isHeader)
          StatusBadge(style: rules.statusStyle(stats.statut), blink: egg?.blink ?? false)
          HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(content.resultat.encore)
            Text(Format.number(stats.vivants))
              .font(.system(size: 30, weight: .black))
              .monospacedDigit()
              .foregroundStyle(Theme.noir)
              .accessibilityIdentifier("vivants")
            Text(content.resultat.enFrance)
          }
          .font(.title3)
          .foregroundStyle(Theme.gris)
          .accessibilityElement(children: .combine)
          if !proches.isEmpty { orthographesProches(content.resultat.orthographesProches) }
        }
        .padding(.vertical, 22)
        .padding(.horizontal, 16)
      }

      // Indicateurs, easter egg, graphique
      Card {
        VStack(spacing: 14) {
          LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), alignment: .topLeading), count: sizeClass == .regular ? 3 : 2),
            alignment: .leading,
            spacing: 14
          ) {
            ForEach(kpis(lointaine: lointaine)) { KpiCell(kpi: $0) }
          }

          if let egg { EasterEggView(egg: egg) }

          if lointaine {
            Text(Format.fill(content.resultat.noteExtinctionLointaine, ["deces_par_an": Format.number(stats.decesParAn)]))
              .font(.caption.italic())
              .foregroundStyle(Theme.gris)
              .frame(maxWidth: .infinity, alignment: .leading)
          }

          ExtinctionChartView(stats: stats)
        }
        .padding(16)
      }

      if hasPouvoir {
        Card { PouvoirView(stats: stats).padding(16) }
      }

      if !disparus.isEmpty {
        Card { CelebritesView(disparus: disparus, ageMedian: stats.ageMedian).padding(16) }
      }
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

  private func kpis(lointaine: Bool) -> [Kpi] {
    let k = app.content.kpis
    let rules = app.rules
    var out: [Kpi] = []

    if let age = stats.ageMedian {
      out.append(Kpi(icon: "calendar", label: k.ageMedian.label, value: "\(age) ans", sub: rules.ageMedianSub(age)))
    }
    if stats.picAnnee != 0 {
      out.append(Kpi(icon: "chart.line.uptrend.xyaxis", label: k.pic.label, value: "\(stats.picAnnee)",
                     sub: "\(Format.number(stats.picNaissances))/an"))
    }
    if stats.totalNaissances > 0 {
      out.append(Kpi(icon: "figure.and.child.holdinghands", label: k.naissances.label,
                     value: Format.number(stats.totalNaissances), sub: nil))
    }
    if let rate = Rules.survivalRate(stats) {
      out.append(Kpi(icon: "percent", label: k.survie.label, value: "\(rate) %", sub: rules.survivalSub(rate)))
    }
    if stats.decesParAn > 0 {
      out.append(Kpi(icon: "chart.line.downtrend.xyaxis", label: k.deces.label,
                     value: "~\(Format.number(stats.decesParAn))/an", sub: nil))
    }
    if let annee = stats.anneeExtinction, annee != 0, !lointaine {
      let yearsLeft = annee - Calendar.current.component(.year, from: .now)
      out.append(Kpi(icon: "clock", label: k.extinction.label, value: "~\(annee)",
                     sub: yearsLeft > 0 ? "dans ~\(yearsLeft) ans" : nil))
    }
    if lointaine {
      out.append(Kpi(icon: "clock", label: k.extinctionLointaine.label, value: k.extinctionLointaine.valeur,
                     sub: k.extinctionLointaine.sousTitre))
    }
    if stats.mixte, stats.vivantsH > 0, stats.vivantsF > 0 {
      out.append(Kpi(icon: "person.2", label: k.repartition.label,
                     value: "\(Format.number(stats.vivantsH)) / \(Format.number(stats.vivantsF))", sub: "H / F"))
    }
    return out
  }
}

struct Kpi: Identifiable {
  let icon: String
  let label: String
  let value: String
  let sub: String?
  var id: String { label }
}

struct KpiCell: View {
  let kpi: Kpi

  var body: some View {
    HStack(alignment: .top, spacing: 10) {
      Image(systemName: kpi.icon)
        .font(.subheadline)
        .foregroundStyle(Theme.gris)
        .frame(width: 20)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 2) {
        Text(kpi.label).font(.caption).foregroundStyle(Theme.gris)
        Text(kpi.value).font(.subheadline.weight(.bold)).foregroundStyle(Theme.noir)
        if let sub = kpi.sub { Text(sub).font(.caption).foregroundStyle(Theme.gris) }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)
  }
}

/// Quotient de Pouvoir : jauge globale et détail par niveau de mandat.
struct PouvoirView: View {
  @Environment(AppModel.self) private var app
  let stats: PrenomStats

  var body: some View {
    let p = app.content.pouvoir
    let style = app.rules.qpStyle(stats.quotientPouvoir)
    let rows = app.rules.qpBreakdown(stats)
    let maxQP = max(rows.map(\.qp).max() ?? 0, p.barreMax)
    let n = stats.nbElusTotal

    VStack(alignment: .leading, spacing: 10) {
      SectionTitle(text: p.titre, systemImage: "building.columns")
      Text(p.description).font(.caption).foregroundStyle(Theme.gris)
      Text("\u{201C}\(style.label)\u{201D}")
        .font(.subheadline.weight(.medium).italic())
        .foregroundStyle(Theme.noir)

      if let qp = stats.quotientPouvoir {
        VStack(spacing: 4) {
          MeterBar(fraction: style.width, color: Theme.color(style.couleur))
          HStack {
            Text("0x")
            Spacer()
            Text(Format.qp(qp)).fontWeight(.bold).foregroundStyle(Theme.noir)
            Spacer()
            Text(Format.qp(p.barreMax))
          }
          .font(.caption)
          .foregroundStyle(Theme.gris)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(p.titre) : \(Format.qp(qp))")
      }

      Text("\(Format.number(n)) élu\(n > 1 ? "s" : "") recensé\(n > 1 ? "s" : "")")
        .font(.caption)
        .foregroundStyle(Theme.gris)

      if !rows.isEmpty {
        Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 8) {
          ForEach(rows, id: \.niveau) { row in
            GridRow {
              Text(row.label)
                .font(.caption)
                .foregroundStyle(Theme.gris)
                .gridColumnAlignment(.trailing)
              MeterBar(fraction: row.qp / maxQP, color: Theme.color(app.rules.qpBarColor(row.qp)))
              Text(Format.qp(row.qp))
                .font(.caption.monospaced().weight(.medium))
                .foregroundStyle(Theme.noir)
                .gridColumnAlignment(.trailing)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(row.label) : \(Format.qp(row.qp))")
          }
        }
        .padding(.top, 4)
      }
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
      SectionTitle(text: c.titre)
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
