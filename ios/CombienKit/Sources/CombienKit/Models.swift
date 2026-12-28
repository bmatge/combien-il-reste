import Foundation

/// Statistiques d'un prénom : le JSON stocké dans `stats.db`, identique à la
/// réponse de l'API web `/api/prenom?q=`. Aucun calcul statistique côté Swift.
public struct PrenomStats: Codable, Equatable, Sendable, Identifiable {
  public let prenom: String
  public let vivants: Int
  public let vivantsH: Int
  public let vivantsF: Int
  public let totalNaissances: Int
  public let decesParAn: Int
  /// Années où le dernier porteur, puis la moitié, auront disparu sans nouvelles naissances.
  public let anneeExtinction: Int?
  public let anneeMoitie: Int?
  public let statut: String
  public let sexeMajoritaire: String
  public let mixte: Bool
  public let picAnnee: Int
  public let picNaissances: Int
  public let ageMedian: Int?
  public let ageMoyenDeces: Int?
  public let ageDistribDeces: [AgeTranche]
  public let quotientPouvoir: Double?
  public let qpParNiveau: [String: Double]
  public let nbElusTotal: Int
  public let annee: AnneeStats
  public let enHausse: Bool
  public let bascule: Bascule?
  public let trajectoire: Trajectoire
  /// Présent quand beaucoup de porteurs sont nés à l'étranger, hors du champ des vivants.
  public let nesAilleurs: NesAilleurs?
  /// Courbe des naissances depuis 1900, de 0 à 255 ; nil si le prénom est trop rare pour être comparé.
  public let profil: [Int]?
  public let jumeaux: [Jumeau]
  public let decale: JumeauDecale?
  public let oppose: String?
  public let opposeFeminin: Bool
  public let vague: Vague
  /// nil : trop rare, ou trop peu publié par département.
  public let regionalite: Regionalite?
  public let celebrites: [Celebrite]

  public var id: String { prenom }

  /// Statut à afficher, ou nil : sans les porteurs nés à l'étranger, Fatima serait « Rare ».
  public var statutAffiche: String? { nesAilleurs == nil ? statut : nil }

  /// Valeur numérique d'un champ, par son nom JSON (règles déclaratives des easter eggs).
  public func number(_ field: String) -> Double? {
    switch field {
    case "vivants": return Double(vivants)
    case "vivants_h": return Double(vivantsH)
    case "vivants_f": return Double(vivantsF)
    case "total_naissances": return Double(totalNaissances)
    case "deces_par_an": return Double(decesParAn)
    case "annee_extinction": return anneeExtinction.map(Double.init)
    case "annee_moitie": return anneeMoitie.map(Double.init)
    case "pic_annee": return Double(picAnnee)
    case "pic_naissances": return Double(picNaissances)
    case "age_median": return ageMedian.map(Double.init)
    case "age_moyen_deces": return ageMoyenDeces.map(Double.init)
    case "quotient_pouvoir": return quotientPouvoir
    case "nb_elus_total": return Double(nbElusTotal)
    default: return nil
    }
  }
}

public struct AgeTranche: Codable, Equatable, Sendable {
  public let tranche: String
  public let total: Int
}

/// Prénom donné aux mêmes années, avec sa ressemblance en %.
public struct Jumeau: Codable, Equatable, Sendable, Identifiable {
  public let prenom: String
  public let score: Int
  public let feminin: Bool
  public var id: String { prenom }
}

/// Prénom qui a suivi la même courbe `ans` années plus tôt.
public struct JumeauDecale: Codable, Equatable, Sendable {
  public let prenom: String
  public let ans, score: Int
}

/// Années les plus courtes qui réunissent la moitié des naissances.
public struct Vague: Codable, Equatable, Sendable {
  public let duree, debut: Int
  /// feu | intemporel | mohicans, ou nil
  public let caractere: String?
}

/// Part des naissances à déplacer pour retrouver la répartition du pays, et département le plus marqué.
public struct Regionalite: Codable, Equatable, Sendable {
  public let taux: Int
  public let departement: String
  public let rapport: Double
}

/// Décès de la dernière année, tous lieux de naissance confondus.
public struct NesAilleurs: Codable, Equatable, Sendable { public let deces: Int }

/// Dernière année complète.
public struct AnneeStats: Codable, Equatable, Sendable {
  public let annee: Int
  /// nil : moins de 3, non publié par l'Insee.
  public let naissances: Int?
  public let deces, solde: Int
  public let rangNaissances, rangDeces: Int?
}

/// Début de la période actuelle : « baisse » ou « hausse ».
public struct Bascule: Codable, Equatable, Sendable {
  public let annee: Int
  public let sens: String
}

/// Plus fortes hausses et pertes de l'année (table `meta` de stats.db).
public struct Palmares: Codable, Equatable, Sendable {
  public struct Ligne: Codable, Equatable, Sendable, Identifiable {
    public let prenom: String
    public let solde: Int
    public var id: String { prenom }
  }
  public let annee: Int
  public let hausses, pertes: [Ligne]
}

public struct Celebrite: Codable, Equatable, Sendable {
  public let nomComplet: String
  public let categorie: String?
  public let anneeNaissance: Int?
  public let anneeDeces: Int?
  public let ageDeces: Int?
  /// Nom du fichier dans `celebrites/`, ou nil si la photo n'existe pas.
  public let image: String?
}

extension JSONDecoder {
  /// Décodeur des JSON partagés (clés en snake_case).
  public static var combien: JSONDecoder {
    let d = JSONDecoder()
    d.keyDecodingStrategy = .convertFromSnakeCase
    return d
  }
}
