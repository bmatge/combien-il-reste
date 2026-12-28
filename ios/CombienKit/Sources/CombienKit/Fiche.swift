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

  /// « Environ 198 000 en France », et la date de l'estimation.
  public struct Vivants: Codable, Equatable, Sendable {
    public let avant, valeur, apres, date: String
  }
  public struct Courbe: Codable, Equatable, Sendable {
    public let titre: String
    public let note: String?
    /// Description pour VoiceOver.
    public let resume: String
  }

  /// nil : pas de pastille.
  public let statut: String?
  /// « en France » ou « nés en France »
  public let enFrance: String
  public let vivants: Vivants
  public let partage: String
  public let solde, dernier: Cle
  public let courbe: Courbe
  public let annee: Annee
  public let reperes: [Repere]
  public let jumeaux: Jumeaux?
  public let regions: Regions?
  /// Comment lire le Quotient de Pouvoir ; nil s'il n'y en a pas.
  public let pouvoir: String?
  /// À quoi sont comparées les personnalités ; nil : pas d'étiquette de longévité.
  public let longevite: String?
}

extension Fiche: Codable {}

extension Format {
  /// 3931 → « +3 931 », -67 → « −67 »
  public static func solde(_ n: Int) -> String {
    n == 0 ? "0" : (n > 0 ? "+" : "\u{2212}") + number(abs(n))
  }

  /// 1,53 → « 1,5 », 12,4 → « 12 » : une décimale sous 10.
  public static func rapport(_ x: Double) -> String {
    x < 10 ? decimal((x * 10 + 0.5).rounded(.down) / 10) : number(x)
  }

  /// « 1 naissance », « 6 629 décès »
  public static func compte(_ t: Content.Compte, _ n: Int) -> String {
    if n == 0 { return t.zero }
    return n == 1 ? t.un : fill(t.plusieurs, ["n": number(n)])
  }
}

extension Rules {
  /// Première année du fichier des naissances.
  private static let origine = 1900
  private static let minutesParAn = 365.0 * 24 * 60
  private static let heure = 60.0
  private static let jour = 24 * heure
  private static let mois = minutesParAn / 12

  private static func arrondi(_ x: Double) -> Int { Int((x + 0.5).rounded(.down)) }

  /// 1 → « 1er », 12 → « 12e », 6002 → « Au-delà du 1 000e » : plus loin, des milliers d'ex æquo.
  public func rang(_ n: Int) -> String {
    let maxi = content.fiche.rangMax
    if n > maxi { return Format.fill(content.fiche.annee.auDela, ["rang": "\(Format.number(maxi))e"]) }
    return n == 1 ? "1er" : "\(Format.number(n))e"
  }

  /// Temps moyen entre deux décès, ou nil s'ils sont trop peu nombreux.
  public func rythme(_ deces: Int) -> String? {
    guard deces >= 4 else { return nil }
    let t = content.fiche.rythme
    let min = Self.minutesParAn / Double(deces)
    let m = Self.arrondi(min)
    if Double(m) < 2 * Self.heure { return Format.fill(t.minutes, ["n": "\(m)"]) }
    if min < 2 * Self.jour { return Format.fill(t.heures, ["h": "\(Self.arrondi(min / Self.heure))"]) }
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
    let oppose = s.oppose.map { Format.fill(s.opposeFeminin ? t.opposeF : t.oppose, ["prenom": nom($0)]) }
    return .init(
      intro: s.jumeaux.isEmpty ? t.aucun : t.intro,
      liste: s.jumeaux.map {
        .init(cle: $0.prenom, nom: nom($0.prenom), score: $0.score, valeur: Format.fill(t.score, ["n": "\($0.score)"]))
      },
      phrases: [decale, oppose].compactMap { $0 }
    )
  }

  private func regions(_ s: PrenomStats, _ prenom: String, _ feminin: Bool) -> Fiche.Regions? {
    guard let r = s.regionalite else { return nil }
    let t = content.fiche.regions
    let rang = t.niveaux.firstIndex { r.taux <= $0.max } ?? t.niveaux.count - 1
    // « Partout en France », puis « 2 fois plus fréquent en Corse » : la phrase fait le lien
    let phrase = if r.rapport >= t.rapportMin, let ou = t.departements[r.departement] {
      Format.fill(rang == 0 ? t.pharePartout : t.phare, ["n": Format.rapport(r.rapport), "ou": ou])
    } else {
      rang == 0 ? t.aucun : t.aucunAncrage
    }
    return .init(
      titre: Format.fill(feminin ? t.titreF : t.titre, ["prenom": prenom]),
      niveau: t.niveaux[rang].label,
      phrase: phrase,
      taux: Format.fill(t.taux, ["n": "\(r.taux)"])
    )
  }

  /// Titre, note et description de la courbe des vivants.
  private func courbe(_ s: PrenomStats, _ prenom: String, _ feminin: Bool) -> Fiche.Courbe {
    let g = content.graphique
    let debut = "\(s.trajectoire.debut)"
    let passe = s.trajectoire.pointsPasse
    var notes: [String] = []
    if let dernier = s.anneeExtinction, let moitie = s.anneeMoitie {
      notes.append(moitie < dernier
        ? Format.fill(feminin ? g.noteF : g.note, ["moitie": "\(moitie)", "dernier": "\(dernier)"])
        : Format.fill(feminin ? g.noteDernierF : g.noteDernier, ["dernier": "\(dernier)"]))
    }
    if s.trajectoire.debut > Self.origine { notes.append(Format.fill(g.noteDebut, ["debut": debut])) }
    var valeurs = ["prenom": prenom, "vivants": Format.environ(s.vivants), "annee": "\(s.annee.annee)", "debut": debut]
    let resume: String
    if let haut = Trajectoire.sommet(passe) {
      valeurs["max"] = Format.environ(Int(haut.vivants))
      valeurs["annee_max"] = "\(haut.annee)"
      resume = g.resumeSommet
    } else {
      valeurs["depart"] = Format.environ(s.trajectoire.passe.first ?? 0)
      // 1900 : les seules naissances de l'année, pas les porteurs plus âgés
      resume = s.trajectoire.debut == Self.origine ? g.resumeSeul : g.resumeDebut
    }
    return .init(
      titre: Format.fill(s.enHausse || s.anneeExtinction == nil ? g.titreDepuis : g.titreDisparition, ["debut": debut]),
      note: notes.isEmpty ? nil : notes.joined(separator: " "),
      resume: Format.fill(resume, valeurs)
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
        ? Format.fill(t.detailMohicans, ["n": Format.environ(s.vivants), "naissances": Format.number(s.totalNaissances)])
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
          detail = Format.fill(f.dernier.enHausseRang, ["rang": rang(r), "annee": an])
        }
        dernier = .init(label: f.dernier.enHausseLabel, valeur: f.dernier.enHausse,
                        detail: detail + Format.fill(f.dernier.enHausseDetail, ["annee": "\(extinction)"]))
      } else {
        let moitie = s.anneeMoitie.flatMap { $0 < extinction ? $0 : nil }
        dernier = .init(label: labelDernier, valeur: Format.fill(f.dernier.valeur, ["annee": "\(extinction)"]),
                        detail: moitie.map { Format.fill(f.dernier.moitie, ["annee": "\($0)"]) } ?? f.dernier.condition)
      }
    } else {
      dernier = .init(label: labelDernier, valeur: feminin ? f.dernier.aucunF : f.dernier.aucun,
                      detail: feminin ? f.dernier.aucunDetailF : f.dernier.aucunDetail)
    }

    var phrases: [String] = []
    let phraseRythme = rythme(Duel.decesDuRythme(s)).map {
      Format.fill(feminin ? f.annee.rythmeF : f.annee.rythmeM, ["prenom": prenom, "rythme": $0])
    }
    if let ailleurs = s.nesAilleurs {
      phrases.append(Format.fill(f.annee.nesAilleurs, [
        "n": Format.number(ailleurs.deces), "prenom": prenom, "annee": an, "morts": feminin ? f.annee.mortes : f.annee.morts,
      ]))
      // Tous lieux de naissance ici ; les phrases suivantes ne parlent que des nés en France
      if let phraseRythme { phrases.append(phraseRythme) }
    }
    let solde = s.annee.solde
    // Moins de 3 naissances, non publiées : avec 1 ou 2 décès, le sens du solde est inconnu
    if solde != 0, s.annee.naissances != nil || s.annee.deces > 2 {
      let a = f.annee
      let gabarit = switch (solde < 0, s.nesAilleurs != nil, feminin) {
      case (true, false, _): a.perte
      case (true, true, false): a.perteNesEnFrance
      case (true, true, true): a.perteNesEnFranceF
      case (false, false, _): a.gain
      case (false, true, false): a.gainNesEnFrance
      case (false, true, true): a.gainNesEnFranceF
      }
      phrases.append(Format.fill(gabarit, ["annee": an, "n": Format.number(abs(solde)), "prenom": prenom]))
    }
    if s.nesAilleurs == nil, let phraseRythme { phrases.append(phraseRythme) }
    if let n = s.annee.naissances, n >= f.annee.tensionNaissancesMin, s.annee.deces >= 2 * n {
      phrases.append(Format.fill(f.annee.tension, ["n": Format.number(Double(s.annee.deces) / Double(n))]))
    }
    if let b = s.bascule {
      phrases.append(Format.fill(b.sens == "baisse" ? f.annee.baisse : f.annee.hausse, ["annee": "\(b.annee)"]))
    }

    var reperes: [Fiche.Repere] = []
    if let n = s.ageMedian {
      let age = n > 1 ? Format.fill(k.ageMedian.ans, ["n": "\(n)"]) : k.ageMedian.unAn
      reperes.append(.init(label: k.ageMedian.label, valeur: n > 0 ? age : k.ageMedian.moinsUnAn,
                           detail: n > 0 ? Format.fill(k.ageMedian.detail, ["age": age]) : nil))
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
                           valeur: "\(Format.vivants(s.vivantsH)) / \(Format.vivants(s.vivantsF))", detail: nil))
    }

    let lieu = enFrance(s)
    let v = content.resultat
    let partage = s.vivants > 0 ? content.partage.texte : feminin ? content.partage.aucunF : content.partage.aucun
    let pouvoir = s.quotientPouvoir.map { _ in
      ([content.pouvoir.generation] + (s.nesAilleurs == nil ? [] : [content.pouvoir.nesAilleurs])).joined(separator: " ")
    }
    let longevite = s.ageMedian.flatMap {
      compareLongevite($0) ? Format.fill(content.celebrites.compare, ["age_median": "\($0)"]) : nil
    }

    return Fiche(
      statut: s.statutAffiche,
      enFrance: lieu,
      vivants: .init(
        avant: s.vivants == 0 ? v.aucun : s.vivants < 1000 ? v.encore : v.environ, valeur: Format.vivants(s.vivants), apres: lieu,
        date: Format.fill(v.date, ["annee": an])
      ),
      partage: Format.fill(partage, ["vivants": Format.environ(s.vivants), "prenom": prenom, "en_france": lieu]),
      solde: .init(
        label: Format.fill(s.nesAilleurs == nil ? f.solde.label : f.solde.labelNesEnFrance,
                           ["annee": an, "nes_en_france": lieu]),
        valeur: Format.solde(solde),
        detail: naissances.map { Format.fill(f.solde.detail, ["naissances": $0, "deces": deces]) }
          ?? Format.fill(f.solde.detailNonPublie, ["deces": deces])
      ),
      dernier: dernier,
      courbe: courbe(s, prenom, feminin),
      annee: .init(
        titre: Format.fill(f.annee.titre, ["prenom": prenom, "annee": an]),
        rangDeces: .init(valeur: s.annee.rangDeces.map(rang) ?? f.annee.nonClasse, detail: deces),
        rangNaissances: .init(valeur: s.annee.rangNaissances.map(rang) ?? f.annee.nonClasse,
                              detail: naissances ?? f.annee.nonPublie),
        phrases: phrases
      ),
      reperes: reperes,
      jumeaux: jumeaux(s, nom),
      regions: regions(s, prenom, feminin),
      pouvoir: pouvoir,
      longevite: longevite
    )
  }
}
