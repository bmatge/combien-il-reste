import CombienKit
import SwiftUI

/// Fiche résultat d'un prénom (équivalent de `ResultCard.jsx`).
struct ResultView: View {
  @Environment(AppModel.self) private var app
  @Environment(\.horizontalSizeClass) private var sizeClass
  let stats: PrenomStats
  let proches: [ConsulterModel.Proche]
  let onSelect: (String) -> Void
  @ScaledMetric(relativeTo: .subheadline) private var largeurNom = 92.0
  @ScaledMetric(relativeTo: .title3) private var tailleVivants = 32.0

  var body: some View {
    let egg = app.rules.easterEgg(prenom: stats.prenom, stats: stats)
    let fiche = app.rules.fiche(stats)
    let disparus = app.annonces.liste.completer(stats)

    // Deux colonnes sur iPad ; sur iPhone, l'ordre de lecture : l'essentiel d'abord.
    if sizeClass == .regular {
      HStack(alignment: .top, spacing: 18) {
        VStack(spacing: 18) {
          entete(fiche, egg)
          courbe(fiche.courbe)
          // Côte à côte s'il y a la place : pas sur un petit iPad.
          ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 18) { origines(fiche, largeur: 240) }
            VStack(spacing: 18) { origines(fiche) }
          }
          personnalites(disparus, fiche.longevite)
        }
        // Hauteur naturelle : sinon le prénom peut rétrécir pour égaliser les colonnes.
        .fixedSize(horizontal: false, vertical: true)
        VStack(spacing: 18) {
          duel
          annee(fiche.annee)
          reperes(fiche.reperes)
          jumeaux(fiche.jumeaux)
          pouvoir(fiche.pouvoir)
          savoir
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: 360)
      }
    } else {
      VStack(spacing: 14) {
        entete(fiche, egg)
        courbe(fiche.courbe)
        duel
        annee(fiche.annee)
        reperes(fiche.reperes)
        jumeaux(fiche.jumeaux)
        origines(fiche)
        savoir
        pouvoir(fiche.pouvoir)
        personnalites(disparus, fiche.longevite)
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
          if let statut = fiche.statut { StatusBadge(style: app.rules.statusStyle(statut), blink: egg?.blink ?? false) }
          VStack(spacing: 4) {
            vivants(fiche.vivants).accessibilityIdentifier("vivants")
            Text(fiche.vivants.date).font(.footnote).foregroundStyle(Theme.gris)
          }
          .multilineTextAlignment(.center)
        }
        Divider()
        ClesView {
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

  /// « Environ 198 000 en France » : un seul texte, qui passe à la ligne en grands caractères.
  private func vivants(_ v: Fiche.Vivants) -> Text {
    (Text("\(v.avant) ")
      + Text(v.valeur).font(.system(size: tailleVivants, weight: .black).monospacedDigit()).foregroundStyle(Theme.noir)
      + Text(" " + v.apres.replacingOccurrences(of: " ", with: "\u{A0}")))
      .font(.title3)
      .foregroundStyle(Theme.gris)
  }

  private func courbe(_ c: Fiche.Courbe) -> some View {
    Carte(titre: c.titre) {
      CourbeVivantsView(stats: stats, textes: app.content.graphique, resume: c.resume)
        .frame(height: sizeClass == .regular ? 270 : 210)
      if let note = c.note { Text(note).font(.footnote).foregroundStyle(Theme.gris) }
    }
  }

  private func annee(_ a: Fiche.Annee) -> some View {
    let t = app.content.fiche.annee
    return Carte(titre: a.titre) {
      ClesView {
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
          LigneView(label: l.label, valeur: l.valeur, detail: l.detail)
        }
      }
    }
  }

  @ViewBuilder private func jumeaux(_ j: Fiche.Jumeaux?) -> some View {
    if let j {
      Carte(titre: app.content.fiche.jumeaux.titre) {
        Text(j.intro).font(.subheadline).foregroundStyle(Theme.gris)
        if !j.liste.isEmpty {
          VStack(spacing: 0) {
            ForEach(j.liste) { l in
              Button { onSelect(l.cle) } label: {
                HStack(spacing: 12) {
                  Text(l.nom).lineLimit(1).minimumScaleFactor(0.6).frame(width: largeurNom, alignment: .leading)
                  MeterBar(fraction: Double(l.score) / 100, color: Theme.noir, hauteur: 8)
                  Text(l.valeur).monospacedDigit().fixedSize()
                }
                .font(.subheadline.weight(.heavy))
                .foregroundStyle(Theme.noir)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
              }
              .buttonStyle(.plain)
              .accessibilityElement(children: .combine)
              .accessibilityIdentifier("jumeau-\(l.cle)")
            }
          }
          .padding(.vertical, -8)
        }
        if !j.phrases.isEmpty {
          VStack(alignment: .leading, spacing: 5) {
            ForEach(j.phrases, id: \.self) { Text($0) }
          }
          .font(.subheadline)
          .foregroundStyle(Theme.gris)
        }
      }
    }
  }

  /// Étymologie et régions. `largeur` : largeur minimale de chaque carte.
  @ViewBuilder private func origines(_ fiche: Fiche, largeur: CGFloat? = nil) -> some View {
    etymologie.frame(minWidth: largeur, idealWidth: largeur, maxWidth: .infinity)
    if let r = fiche.regions {
      Carte(titre: r.titre) {
        Text(r.niveau).font(.title3.weight(.black)).foregroundStyle(Theme.noir)
        Text(r.phrase).font(.subheadline).foregroundStyle(Theme.noir)
        Text(r.taux).font(.caption).foregroundStyle(Theme.gris)
      }
      .frame(minWidth: largeur, idealWidth: largeur, maxWidth: .infinity)
    }
  }

  private var etymologie: some View {
    let t = app.content.fiche.etymologie
    return Carte(titre: Format.fill(t.titre, ["prenom": Format.prenom(stats.prenom)])) {
      if let o = Etymologies.origine(de: stats.prenom) {
        Text(o.texte).font(.subheadline).foregroundStyle(Theme.noir)
        let source = Text(Format.fill(t.source, ["article": o.article])).font(.caption)
        if let lien = o.lien(t.lien) {
          Link(destination: lien) { source.underline().multilineTextAlignment(.leading) }
            .tint(Theme.gris)
            .accessibilityIdentifier("etymologie-lien")
        } else {
          source.foregroundStyle(Theme.gris)
        }
      } else {
        Text(t.aucune).font(.subheadline).foregroundStyle(Theme.gris)
      }
    }
  }

  /// Un autre prénom repart de zéro, et annule la demande en cours.
  private var savoir: some View {
    SavoirView(prenom: stats.prenom).id(stats.prenom)
  }

  @ViewBuilder private func pouvoir(_ explication: String?) -> some View {
    if stats.quotientPouvoir != nil || stats.nbElusTotal > 0 {
      Carte(titre: app.content.pouvoir.titre) { PouvoirView(stats: stats, explication: explication) }
    }
  }

  @ViewBuilder private func personnalites(_ disparus: [Disparu], _ longevite: String?) -> some View {
    if !disparus.isEmpty {
      Carte(titre: app.content.celebrites.titre) { CelebritesView(disparus: disparus, ageMedian: stats.ageMedian, comparaison: longevite) }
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
              Text(Format.vivants(p.vivants)).monospacedDigit().foregroundStyle(Theme.gris)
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
  /// Comment lire le quotient.
  let explication: String?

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
    if let explication { Text(explication).font(.footnote).foregroundStyle(Theme.gris) }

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
  /// À quoi l'âge au décès est comparé ; nil : pas d'étiquette de longévité.
  let comparaison: String?
  @State private var showAll = false

  var body: some View {
    let c = app.content.celebrites
    let visible = showAll ? disparus : Array(disparus.prefix(c.visibles))

    VStack(alignment: .leading, spacing: 10) {
      if let comparaison { Text(comparaison).font(.caption).foregroundStyle(Theme.gris) }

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
        Button(Format.fill(c.toutAfficher, ["n": Format.number(disparus.count)])) {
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
        Text(detail(celeb)).font(.caption).foregroundStyle(Theme.gris).fixedSize(horizontal: false, vertical: true)
      }
      Spacer(minLength: 4)
      if comparaison != nil, let tag = app.rules.longevity(ageDeces: celeb.ageDeces, ageMedian: ageMedian) {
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
