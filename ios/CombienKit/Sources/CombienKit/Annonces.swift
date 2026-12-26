import Foundation

/// Annonce « Un de moins » : une personnalité disparue, lue dans la base publique CloudKit.
/// Seuls `titre` et `texte` sont toujours remplis.
public struct Annonce: Codable, Equatable, Sendable, Identifiable {
  public let id, titre, texte: String
  /// Clé du prénom dans la base (GERARD).
  public let prenom: String?
  public let nom, profession: String?
  /// « AAAA-MM-JJ », ou « AAAA » si seule l'année est connue.
  public let naissance, deces: String?
  public let lien: URL?

  public init(
    id: String, titre: String, texte: String, prenom: String? = nil, nom: String? = nil, profession: String? = nil,
    naissance: String? = nil, deces: String? = nil, url: String? = nil
  ) {
    func rempli(_ s: String?) -> String? {
      let t = s?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
      return t.isEmpty ? nil : t
    }
    self.id = id
    self.titre = titre
    self.texte = texte
    self.prenom = rempli(prenom).map(Format.normalize)
    self.nom = rempli(nom)
    self.profession = rempli(profession)
    self.naissance = rempli(naissance)
    self.deces = rempli(deces)
    lien = rempli(url).flatMap(URL.init(string:)).flatMap { $0.scheme == "https" ? $0 : nil }
  }

  /// Ligne de « Ils nous ont quittés », ou nil s'il manque le nom ou l'année du décès.
  public var celebrite: Celebrite? {
    guard let nom, let annee = Self.date(deces)?.annee else { return nil }
    return Celebrite(
      nomComplet: nom, categorie: profession, anneeNaissance: Self.date(naissance)?.annee, anneeDeces: annee,
      ageDeces: Self.age(naissance: naissance, deces: deces), image: nil)
  }

  /// Âge exact avec deux dates complètes ; sinon, l'écart entre les années.
  static func age(naissance: String?, deces: String?) -> Int? {
    guard let n = date(naissance), let d = date(deces), d.annee >= n.annee else { return nil }
    let ecart = d.annee - n.annee
    guard let jn = n.jour, let jd = d.jour else { return ecart }
    return jd < jn ? ecart - 1 : ecart
  }

  /// `jour` : mois × 100 + jour, nil si la date n'est pas complète.
  private static func date(_ s: String?) -> (annee: Int, jour: Int?)? {
    let p = (s ?? "").split(separator: "-").map { Int($0) }
    guard let premier = p.first, let annee = premier, (1000...9999).contains(annee) else { return nil }
    guard p.count == 3, let m = p[1], let j = p[2] else { return (annee, nil) }
    return (annee, m * 100 + j)
  }
}

/// Une personnalité affichée sur la fiche, avec un lien si elle vient d'une annonce.
public struct Disparu: Equatable, Sendable {
  public let celebrite: Celebrite
  public let lien: URL?
}

extension [Annonce] {
  /// Les annonces de ce prénom en tête, puis les personnalités embarquées, sans doublon de nom.
  public func completer(_ stats: PrenomStats) -> [Disparu] {
    var vus = Set<String>()
    let recents = filter { $0.prenom == stats.prenom }
      .compactMap { a in a.celebrite.map { Disparu(celebrite: $0, lien: a.lien) } }
    return (recents + stats.celebrites.map { Disparu(celebrite: $0, lien: nil) })
      .filter { vus.insert(Format.normalize($0.celebrite.nomComplet)).inserted }
  }
}
