import Charts
import CombienKit
import SwiftUI

/// Naissances par décennie (barres) et population vivante (aire + courbe).
struct ExtinctionChartView: View {
  @Environment(AppModel.self) private var app
  let stats: PrenomStats
  @State private var selected: String?
  @Environment(\.horizontalSizeClass) private var sizeClass

  private var hasGender: Bool {
    stats.mixte && stats.courbe.contains { $0.naissancesH > 0 && $0.naissancesF > 0 }
  }

  /// Décennies étiquetées sur l'axe : toutes en grande largeur, une sur trois sinon.
  private var labelled: Set<String> {
    let step = sizeClass == .regular ? 1 : 3
    return Set(stats.courbe.enumerated().filter { $0.offset % step == 0 }.map(\.element.decade))
  }

  var body: some View {
    let g = app.content.graphique

    VStack(alignment: .leading, spacing: 10) {
      SectionTitle(text: g.titre)

      Chart {
        ForEach(stats.courbe) { point in
          if hasGender {
            BarMark(x: .value("Décennie", point.decade), y: .value(g.naissancesH, point.naissancesH))
              .foregroundStyle(Theme.naissancesH)
            BarMark(x: .value("Décennie", point.decade), y: .value(g.naissancesF, point.naissancesF))
              .foregroundStyle(Theme.naissancesF)
          } else {
            BarMark(x: .value("Décennie", point.decade), y: .value(g.naissances, point.naissances))
              .foregroundStyle(Theme.naissancesH)
              .cornerRadius(3)
          }
        }
        ForEach(stats.courbe) { point in
          AreaMark(x: .value("Décennie", point.decade), y: .value(g.vivants, point.vivants))
            .interpolationMethod(.monotone)
            .foregroundStyle(Theme.vivantsFond.opacity(0.5))
          LineMark(x: .value("Décennie", point.decade), y: .value(g.vivants, point.vivants))
            .interpolationMethod(.monotone)
            .lineStyle(StrokeStyle(lineWidth: 2))
            .foregroundStyle(Theme.vert)
        }
        if let selected, let point = stats.courbe.first(where: { $0.decade == selected }) {
          RuleMark(x: .value("Décennie", selected))
            .foregroundStyle(Theme.gris.opacity(0.4))
            .annotation(position: .top, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
              tooltip(point, g)
            }
        }
      }
      .chartXSelection(value: $selected)
      .chartXAxis {
        // Une étiquette par décennie ne tient pas sur un iPhone : on n'en garde qu'une sur trois.
        AxisMarks { value in
          if let decade = value.as(String.self), labelled.contains(decade) {
            AxisValueLabel { Text(decade.dropLast()) }
          }
        }
      }
      .chartYAxis {
        AxisMarks { value in
          AxisGridLine(stroke: StrokeStyle(lineWidth: 1, dash: [3, 3])).foregroundStyle(Theme.bordure)
          AxisValueLabel {
            if let v = value.as(Int.self) { Text(v >= 1000 ? "\(Int((Double(v) / 1000).rounded()))k" : "\(v)") }
          }
        }
      }
      .frame(height: 240)
      .padding(.top, 36) // place pour l'info-bulle
      .accessibilityLabel(g.titre)
      .accessibilityValue(summary(g))

      if hasGender {
        HStack(spacing: 14) {
          legend(g.naissancesH, Theme.naissancesH)
          legend(g.naissancesF, Theme.naissancesF)
          legend(g.vivants, Theme.vert)
        }
        .font(.caption)
        .foregroundStyle(Theme.gris)
        .frame(maxWidth: .infinity)
      }

      Text(caption(g))
        .font(.caption)
        .foregroundStyle(Theme.gris)
        .frame(maxWidth: .infinity)
    }
  }

  private func legend(_ label: String, _ color: Color) -> some View {
    HStack(spacing: 4) {
      RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 10, height: 10)
      Text(label)
    }
  }

  private func tooltip(_ p: CourbePoint, _ g: Content.Graphique) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      Text(p.decade).fontWeight(.semibold).foregroundStyle(Theme.noir)
      if hasGender {
        Text("\(g.naissancesH) : \(Format.number(p.naissancesH))")
        Text("\(g.naissancesF) : \(Format.number(p.naissancesF))")
      } else {
        Text("\(g.naissances) : \(Format.number(p.naissances))")
      }
      Text("\(g.vivants) : \(Format.number(p.vivants))").foregroundStyle(Theme.vert)
    }
    .font(.caption2)
    .foregroundStyle(Theme.gris)
    .padding(8)
    .background(Theme.blanc, in: RoundedRectangle(cornerRadius: 8))
    .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.grisClair))
    .shadow(color: .black.opacity(0.1), radius: 6, y: 2)
  }

  private func caption(_ g: Content.Graphique) -> String {
    var text = "\(g.pic) : \(stats.picAnnee)"
    if let annee = stats.anneeExtinction, annee != 0 {
      text += app.rules.isExtinctionLointaine(annee)
        ? " · \(g.extinctionLointaine)"
        : " · \(g.extinctionEstimee) : ~\(annee)"
    }
    return text
  }

  /// Résumé lu par VoiceOver à la place du graphique.
  private func summary(_ g: Content.Graphique) -> String {
    guard let top = stats.courbe.max(by: { $0.naissances < $1.naissances }),
          let peak = stats.courbe.max(by: { $0.vivants < $1.vivants })
    else { return "" }
    return "Le plus de naissances dans les années \(top.decade.dropLast()) : \(Format.number(top.naissances)). "
      + "\(g.vivants) au plus haut dans les années \(peak.decade.dropLast()) : \(Format.number(peak.vivants))."
  }
}
