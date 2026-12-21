import CombienKit
import SwiftUI
import WidgetKit

/// Widget « Prénom du jour » : un prénom par jour, choisi de façon déterministe
/// dans `widget.json` (généré au build). Ouvre la fiche du prénom dans l'app.
struct PrenomEntry: TimelineEntry {
  let date: Date
  let prenom: WidgetData.Entry?
  let extinctionMax: Int
}

struct PrenomProvider: TimelineProvider {
  // Même seuil que `extinction_unreliable_after` de content.fr.json : le widget
  // n'embarque pas les contenus, seulement ses propres données.
  static let extinctionMax = 2226

  static let data: WidgetData? = Bundle.main.url(forResource: "widget", withExtension: "json")
    .flatMap { try? WidgetData.load(from: $0) }

  private func entry(for date: Date) -> PrenomEntry {
    PrenomEntry(date: date, prenom: Self.data?.prenomDuJour(date), extinctionMax: Self.extinctionMax)
  }

  func placeholder(in context: Context) -> PrenomEntry { entry(for: .now) }

  func getSnapshot(in context: Context, completion: @escaping (PrenomEntry) -> Void) {
    completion(entry(for: .now))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<PrenomEntry>) -> Void) {
    // Une entrée par jour, à minuit, pour la semaine à venir.
    let cal = Calendar.current
    let today = cal.startOfDay(for: .now)
    let entries = (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: today) }.map(entry(for:))
    completion(Timeline(entries: entries, policy: .atEnd))
  }
}

struct PrenomWidgetView: View {
  @Environment(\.widgetFamily) private var family
  let entry: PrenomEntry

  var body: some View {
    Group {
      if let p = entry.prenom {
        content(p).widgetURL(URL(string: "combien://prenom/\(p.prenom)"))
      } else {
        Text("Combien il en reste ?").font(.headline).foregroundStyle(Theme.noir)
      }
    }
    .containerBackground(Theme.creme, for: .widget)
  }

  @ViewBuilder
  private func content(_ p: WidgetData.Entry) -> some View {
    let statut = Rules.statusLabel(p.statut)
    VStack(alignment: .leading, spacing: 4) {
      HStack(spacing: 4) {
        SkullLogo(size: 14, color: Theme.gris)
        Text("PRÉNOM DU JOUR")
          .font(.system(size: 10, weight: .heavy))
          .foregroundStyle(Theme.gris)
      }
      Text(Format.titleCase(p.prenom))
        .font(.system(size: family == .systemSmall ? 24 : 30, weight: .black))
        .foregroundStyle(Theme.noir)
        .minimumScaleFactor(0.5)
        .lineLimit(1)
      Spacer(minLength: 0)
      HStack(alignment: .bottom) {
        VStack(alignment: .leading, spacing: 0) {
          Text(Format.number(p.vivants))
            .font(.system(size: family == .systemSmall ? 26 : 34, weight: .black))
            .monospacedDigit()
            .foregroundStyle(Theme.noir)
            .minimumScaleFactor(0.5)
            .lineLimit(1)
          Text("en vie en France").font(.caption2).foregroundStyle(Theme.gris)
        }
        if family != .systemSmall {
          Spacer()
          VStack(alignment: .trailing, spacing: 2) {
            Text(statut).font(.caption.weight(.semibold)).foregroundStyle(Theme.noir)
            if p.decesParAn > 0 {
              Text("~\(Format.number(p.decesParAn)) décès/an").font(.caption2).foregroundStyle(Theme.gris)
            }
            if let annee = p.anneeExtinction, annee != 0 {
              Text(annee > entry.extinctionMax ? "Extinction lointaine" : "Extinction ~\(annee)")
                .font(.caption2)
                .foregroundStyle(Theme.gris)
            }
          }
        }
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)
  }
}

@main
struct CombienWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "PrenomDuJour", provider: PrenomProvider()) { entry in
      PrenomWidgetView(entry: entry)
    }
    .configurationDisplayName("Prénom du jour")
    .description("Chaque jour, un prénom et le nombre de ses porteurs encore en vie en France.")
    .supportedFamilies([.systemSmall, .systemMedium])
  }
}
