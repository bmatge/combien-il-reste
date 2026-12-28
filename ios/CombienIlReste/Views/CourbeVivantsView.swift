import Charts
import CombienKit
import SwiftUI

/// Vivants depuis 1900 ou 1975, puis en pointillés si le prénom n'était plus donné.
/// `echelle` agrandit traits et textes pour l'image à partager, sans interaction.
struct CourbeVivantsView: View {
  let stats: PrenomStats
  let textes: Content.Graphique
  /// Description pour VoiceOver.
  let resume: String
  var echelle: CGFloat = 1
  @State private var selection: Int?
  @Environment(\.horizontalSizeClass) private var sizeClass

  private var passe: [Trajectoire.Point] { stats.trajectoire.pointsPasse }
  private var futur: [Trajectoire.Point] { stats.trajectoire.suite(stable: false) }
  private var fin: Int { futur.last?.annee ?? 2080 }
  private var maxi: Double { max(1, passe.map(\.vivants).max() ?? 1) }

  private var moitie: Trajectoire.Point? {
    guard let a = stats.anneeMoitie, a < min(fin, stats.anneeExtinction ?? fin), let v = Trajectoire.vivants(en: a, futur) else { return nil }
    return .init(annee: a, vivants: v)
  }

  /// Sur iPhone, la place manque pour « 2038 : moitié » : l'année suffit, la note l'explique.
  private var court: Bool { echelle == 1 && sizeClass != .regular }

  /// Reste-t-il la place d'écrire à droite de ce point ? Sur l'image à partager, le texte peut entamer la marge.
  private func aDroite(_ annee: Int) -> Bool {
    let debut = stats.trajectoire.debut
    return Double(annee - debut) / Double(fin - debut) < (echelle > 1 ? 0.78 : 0.89)
  }

  /// Point de la courbe le plus proche du doigt.
  private var choisi: Trajectoire.Point? {
    guard let selection else { return nil }
    return (passe + futur.dropFirst()).min { abs($0.annee - selection) < abs($1.annee - selection) }
  }

  var body: some View {
    let haut = Trajectoire.sommet(passe)
    let auj = passe.last
    Chart {
      ForEach(passe) { p in
        AreaMark(x: .value("Année", p.annee), y: .value("Vivants", p.vivants))
          .foregroundStyle(Theme.vivantsFond.opacity(0.65))
      }
      ForEach(passe) { p in
        LineMark(x: .value("Année", p.annee), y: .value("Vivants", p.vivants), series: .value("Suite", "passé"))
          .foregroundStyle(Theme.vert)
          .lineStyle(StrokeStyle(lineWidth: 2.5 * echelle, lineJoin: .round))
      }
      ForEach(futur) { p in
        LineMark(x: .value("Année", p.annee), y: .value("Vivants", p.vivants), series: .value("Suite", "futur"))
          .foregroundStyle(Theme.vert)
          .lineStyle(StrokeStyle(lineWidth: 2.5 * echelle, lineCap: .round, dash: [2 * echelle, 6 * echelle]))
      }
      if let haut {
        PointMark(x: .value("Année", haut.annee), y: .value("Vivants", haut.vivants))
          .symbolSize(0)
          // Sommet récent (Kevin) : à gauche, pour ne pas toucher « Aujourd'hui »
          .annotation(position: (auj?.annee ?? fin) - haut.annee < 25 ? .topLeading : .top, spacing: 4 * echelle, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
            etiquette(Format.vivants(Int(haut.vivants))).opacity(choisi == nil ? 1 : 0)
          }
      }
      if let auj {
        PointMark(x: .value("Année", auj.annee), y: .value("Vivants", auj.vivants))
          .symbolSize(80 * echelle * echelle)
          .foregroundStyle(Theme.noir)
          .annotation(position: .topTrailing, spacing: 2 * echelle, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
            Text(textes.aujourdhui)
              .font(.system(size: 13 * echelle, weight: .heavy))
              .foregroundStyle(Theme.noir)
              .opacity(choisi == nil ? 1 : 0)
          }
      }
      if let moitie {
        PointMark(x: .value("Année", moitie.annee), y: .value("Vivants", moitie.vivants))
          .symbol {
            Circle().fill(Theme.blanc).stroke(Theme.vert, lineWidth: 2.5 * echelle)
              .frame(width: 8 * echelle, height: 8 * echelle)
          }
          .annotation(position: aDroite(moitie.annee) ? .topTrailing : .bottomLeading, spacing: 3 * echelle,
                      overflowResolution: .init(x: echelle > 1 ? .disabled : .fit(to: .chart), y: .disabled)) {
            etiquette(court ? "\(moitie.annee)" : Format.fill(textes.moitie, ["annee": "\(moitie.annee)"])).opacity(choisi == nil ? 1 : 0)
          }
      }
      if let choisi {
        RuleMark(x: .value("Année", choisi.annee))
          .foregroundStyle(Theme.gris.opacity(0.4))
          .annotation(position: .top, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) { bulle(choisi) }
      }
    }
    .chartLegend(.hidden)
    .chartXScale(domain: stats.trajectoire.debut...fin)
    .chartYScale(domain: 0...(maxi * 1.02))
    .chartYAxis(.hidden)
    .chartXAxis {
      let annees = Trajectoire.graduations(debut: stats.trajectoire.debut, fin: fin)
      AxisMarks(values: annees) { v in
        let derniere = v.index == annees.count - 1
        // Faute de place, 2050 s'efface devant la première et la dernière année
        AxisValueLabel(anchor: v.index == 0 ? .topLeading : derniere ? .topTrailing : .top,
                       collisionResolution: .greedy(priority: v.index == 0 || derniere ? 1 : 0, minimumSpacing: 4 * echelle)) {
          if let a = v.as(Int.self) {
            Text(verbatim: "\(a)").font(.system(size: 12 * echelle)).foregroundStyle(Theme.gris)
          }
        }
      }
    }
    .chartXSelection(value: $selection)
    .padding(.top, 24 * echelle) // place pour l'étiquette du sommet
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(resume)
  }

  private func etiquette(_ texte: String) -> some View {
    Text(texte).font(.system(size: 12 * echelle, weight: .semibold)).foregroundStyle(Theme.gris)
  }

  private func bulle(_ p: Trajectoire.Point) -> some View {
    let projete = p.annee > (passe.last?.annee ?? 0)
    return VStack(alignment: .leading, spacing: 1) {
      Text(verbatim: "\(p.annee)").fontWeight(.bold).foregroundStyle(Theme.noir)
      Text(Format.fill(projete ? textes.pointProjete : textes.point, ["n": Format.vivants(Int(p.vivants))]))
    }
    .font(.caption2)
    .foregroundStyle(Theme.gris)
    .padding(8)
    .background(Theme.blanc, in: RoundedRectangle(cornerRadius: 8))
    .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.bordure))
  }
}
