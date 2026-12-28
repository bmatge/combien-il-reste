import Foundation

/// Textes de la fiche d'un prénom, à l'identique de `src/utils/fiche.js`
/// (résultats attendus dans `shared/fixtures/fiche.json`).
public struct Fiche: Equatable, Sendable {
  public struct Cle: Codable, Equatable, Sendable {
    public let label, valeur, detail: String
  }
  public struct Rang: Codable, Equatable, Sendable {
    public let valeur, detail: String
  }
  public struct Annee: Codable, Equatable, Sendable {
    public let titre: String
    public let rangDeces, rangNaissances: Rang
    public let phrases: [String]
  }
  public struct Repere: Codable, Equatable, Sendable, Identifiable {
    public let label, valeur: String
    public let detail: String?
    public var id: String { label }
  }
  public struct Jumeaux: Codable, Equatable, Sendable {
    public struct Ligne: Codable, Equatable, Sendable, Identifiable {
      public let cle, nom: String
      public let score: Int
      public let valeur: String
      public var id: String { cle }
    }
    public let intro: String
    public let liste: [Ligne]
    public let phrases: [String]
  }
  public struct Regions: Codable, Equatable, Sendable {
    public let titre, niveau, phrase, taux: String
  }

  /// « en France » ou « nés en France »
  public let enFrance: String
  public let solde, dernier: Cle
  public let annee: Annee
  public let reperes: [Repere]
  public let jumeaux: Jumeaux?
  public let regions: Regions?
}

extension Fiche: Codable {}

extension Format {
  /// 3931 → « +3 931 », -67 → « −67 »
  public static func solde(_ n: Int) -> String {
    n == 0 ? "0" : (n > 0 ? "+" : "\u{2212}") + number(abs(n))
  }

  /// 1 → « 1er », 12 → « 12e »
  public static func rang(_ n: Int) -> String { n == 1 ? "1er" : "\(number(n))e" }

  /// « 1 naissance », « 6 629 décès »
  public static func compte(_ t: Content.Compte, _ n: Int) -> String {
    if n == 0 { return t.zero }
    return n == 1 ? t.un : fill(t.plusieurs, ["n": number(n)])
  }
}

extension Rules {
  private static let minutesParAn = 365.0 * 24 * 60
  private static let jour = 24.0 * 60
  private static let mois = minutesParAn / 12

  private static func arrondi(_ x: Double) -> Int { Int((x + 0.5).rounded(.down)) }

  /// Temps moyen entre deux décès, ou nil s'ils sont trop peu nombreux.
  public func rythme(_ deces: Int) -> String? {
    guard deces >= 4 else { return nil }
    let t = content.fiche.rythme
    let min = Self.minutesParAn / Double(deces)
    let m = Self.arrondi(min)
    if m < 60 { return Format.fill(t.minutes, ["n": "\(m)"]) }
    if min < 2 * Self.jour {
      return Format.fill(t.heures, ["h": "\(m / 60)", "m": m % 60 < 10 ? "0\(m % 60)" : "\(m % 60)"])
    }
    if min < 2 * Self.mois { return Format.fill(t.jours, ["n": "\(Self.arrondi(min / Self.jour))"]) }
    return Format.fill(t.mois, ["n": "\(Self.arrondi(min / Self.mois))"])
  }

  /// « en France », ou « nés en France » quand beaucoup de porteurs sont nés ailleurs.
  public func enFrance(_ s: PrenomStats) -> String {
    let r = content.resultat
    guard s.nesAilleurs != nil else { return r.enFrance }
    return s.sexeMajoritaire == "F" && !s.mixte ? r.nesEnFranceF : r.nesEnFrance
  }

  /// Jumeaux, même courbe à une autre époque et opposé ; nil s'il n'y a rien à en dire.
  private func jumeaux(_ s: PrenomStats, _ nom: (String) -> String) -> Fiche.Jumeaux? {
    if s.jumeaux.isEmpty, s.decale == nil, s.oppose == nil { return nil }
    let t = content.fiche.jumeaux
    let decale = s.decale.map {
      Format.fill(t.decale, ["prenom": nom(s.prenom), "de_modele": Format.de(nom($0.prenom)), "ans": "\($0.ans)"])
    }
    let oppose = s.oppose.map { Format.fill(t.oppose, ["prenom": nom($0)]) }
    return .init(
      intro: s.jumeaux.isEmpty ? t.aucun : t.intro,
      liste: s.jumeaux.map {
        .init(cle: $0.prenom, nom: nom($0.prenom), score: $0.score, valeur: Format.fill(t.score, ["n": "\($0.score)"]))
      },
      phrases: [decale, oppose].compactMap { $0 }
    )
  }

  private func regions(_ s: PrenomStats, _ prenom: String) -> Fiche.Regions? {
    guard let r = s.regionalite else { return nil }
    let t = content.fiche.regions
    let ou = t.departements[r.departement]
    return .init(
      titre: Format.fill(t.titre, ["prenom": prenom]),
      niveau: t.niveaux.first { r.taux <= $0.max }?.label ?? "",
      phrase: r.rapport >= t.rapportMin && ou != nil
        ? Format.fill(t.phare, ["n": Format.number(r.rapport), "ou": ou ?? ""]) : t.aucun,
      taux: Format.fill(t.taux, ["n": "\(r.taux)"])
    )
  }

  private func caractere(_ s: PrenomStats) -> Fiche.Repere? {
    let t = content.fiche.caractere
    let valeur: String
    switch s.vague.caractere {
    case "feu": valeur = t.feu
    case "intemporel": valeur = t.intemporel
    case "mohicans": valeur = t.mohicans
    default: return nil
    }
    return .init(
      label: t.label, valeur: valeur,
      detail: s.vague.caractere == "mohicans"
        ? Format.fill(t.detailMohicans, ["n": Format.number(s.vivants), "naissances": Format.number(s.totalNaissances)])
        : Format.fill(t.detail, ["n": "\(s.vague.duree)"])
    )
  }

  /// Tout ce que la fiche affiche, déjà mis en forme.
  public func fiche(_ s: PrenomStats, nom: (String) -> String = { Format.prenom($0) }) -> Fiche {
    let f = content.fiche
    let k = content.kpis
    let prenom = nom(s.prenom)
    let feminin = s.sexeMajoritaire == "F" && !s.mixte
    let an = "\(s.annee.annee)"
    let deces = Format.compte(f.deces, s.annee.deces)
    let naissances = s.annee.naissances.map { Format.compte(f.naissances, $0) }

    let labelDernier = Format.fill(feminin ? f.dernier.labelF : f.dernier.labelM, ["prenom": prenom])
    let dernier: Fiche.Cle
    if let extinction = s.anneeExtinction {
      if s.enHausse {
        var detail = ""
        if let r = s.annee.rangNaissances, r <= f.rangAfficheMax {
          detail = Format.fill(f.dernier.enHausseRang, ["rang": Format.rang(r), "annee": an])
        }
        dernier = .init(label: f.dernier.enHausseLabel, valeur: f.dernier.enHausse,
                        detail: detail + Format.fill(f.dernier.enHausseDetail, ["annee": "\(extinction)"]))
      } else {
        dernier = .init(label: labelDernier, valeur: Format.fill(f.dernier.valeur, ["annee": "\(extinction)"]),
                        detail: Format.fill(f.dernier.moitie, ["annee": s.anneeMoitie.map(String.init) ?? "—"]))
      }
    } else {
      dernier = .init(label: labelDernier, valeur: feminin ? f.dernier.aucunF : f.dernier.aucun,
                      detail: feminin ? f.dernier.aucunDetailF : f.dernier.aucunDetail)
    }

    var phrases: [String] = []
    if let ailleurs = s.nesAilleurs {
      phrases.append(Format.fill(f.annee.nesAilleurs, [
        "n": Format.number(ailleurs.deces), "prenom": prenom, "annee": an, "morts": feminin ? f.annee.mortes : f.annee.morts,
      ]))
    }
    let solde = s.annee.solde
    if solde != 0 {
      phrases.append(Format.fill(solde < 0 ? f.annee.perte : f.annee.gain,
                                 ["annee": an, "n": Format.number(abs(solde)), "prenom": prenom]))
    }
    if let r = rythme(s.annee.deces) {
      phrases.append(Format.fill(feminin ? f.annee.rythmeF : f.annee.rythmeM, ["prenom": prenom, "rythme": r]))
    }
    if let n = s.annee.naissances, n >= f.annee.tensionNaissancesMin, s.annee.deces >= 2 * n {
      phrases.append(Format.fill(f.annee.tension, ["n": Format.number(Double(s.annee.deces) / Double(n))]))
    }
    if let b = s.bascule {
      let t = b.sens == "baisse"
        ? (feminin ? f.annee.baisseF : f.annee.baisse)
        : (feminin ? f.annee.hausseF : f.annee.hausse)
      phrases.append(Format.fill(t, ["annee": "\(b.annee)"]))
    }

    var reperes: [Fiche.Repere] = []
    if let age = s.ageMedian {
      reperes.append(.init(label: k.ageMedian.label, valeur: Format.fill(k.ageMedian.ans, ["n": "\(age)"]), detail: nil))
    }
    reperes.append(.init(label: k.pic.label, valeur: "\(s.picAnnee)",
                         detail: Format.fill(k.pic.detail, ["n": Format.number(s.picNaissances)])))
    reperes.append(.init(label: k.naissances.label, valeur: Format.number(s.totalNaissances), detail: nil))
    if let taux = Self.survivalRate(s) {
      reperes.append(.init(label: k.survie.label, valeur: "\(taux)\u{A0}%", detail: nil))
    }
    if let c = caractere(s) { reperes.append(c) }
    if s.mixte, s.vivantsH > 0, s.vivantsF > 0 {
      reperes.append(.init(label: k.repartition.label,
                           valeur: "\(Format.number(s.vivantsH)) / \(Format.number(s.vivantsF))", detail: nil))
    }

    return Fiche(
      enFrance: enFrance(s),
      solde: .init(
        label: Format.fill(f.solde.label, ["annee": an]),
        valeur: Format.solde(solde),
        detail: naissances.map { Format.fill(f.solde.detail, ["naissances": $0, "deces": deces]) }
          ?? Format.fill(f.solde.detailNonPublie, ["deces": deces])
      ),
      dernier: dernier,
      annee: .init(
        titre: Format.fill(f.annee.titre, ["prenom": prenom, "annee": an]),
        rangDeces: .init(valeur: s.annee.rangDeces.map(Format.rang) ?? f.annee.nonClasse, detail: deces),
        rangNaissances: .init(valeur: s.annee.rangNaissances.map(Format.rang) ?? f.annee.nonClasse,
                              detail: naissances ?? f.annee.nonPublie),
        phrases: phrases
      ),
      reperes: reperes,
      jumeaux: jumeaux(s, nom),
      regions: regions(s, prenom)
    )
  }
}
