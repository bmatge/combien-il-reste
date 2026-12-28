import Foundation

/// Textes, seuils et listes partagés avec le web : `shared/content.fr.json`.
public struct Content: Decodable, Sendable {
  public let app: AppTexts
  public let samplePrenoms: [String]
  public let statuts: [StatutStyle]
  public let statutDefaut: String
  public let easterEggs: EasterEggs
  public let resultat: Resultat
  public let kpis: Kpis
  public let fiche: FicheTextes
  public let graphique: Graphique
  public let duel: DuelContent
  public let palmares: PalmaresTextes
  public let pouvoir: Pouvoir
  public let celebrites: CelebritesContent
  public let methode: Methode
  public let partage: Partage
  public let quiz: QuizContent
  public let accueil: Accueil
  public let defi: Defi
  public let progres: Progres
  public let badges: [Badge]
  public let notifications: Notifications
  public let bienvenue, nouveautes: Nouveautes

  public static func load(from url: URL) throws -> Content {
    try JSONDecoder.combien.decode(Content.self, from: Data(contentsOf: url))
  }

  public struct AppTexts: Decodable, Sendable {
    public let titre, accrocheAvant, accrocheDebut, accrocheApres, recherchePlaceholder, chargement: String
    public let videTitre: String
    public let videLignes: [String]
    public let introuvableTitre, introuvableDetail, indisponible, piedMethode, piedSources: String
    public let onglets: Onglets
    public struct Onglets: Decodable, Sendable { public let consulter, duel, quiz: String }
  }

  public struct StatutStyle: Decodable, Equatable, Sendable {
    public let label, fond, texte, point: String
  }

  // MARK: Easter eggs

  public struct EasterEggs: Decodable, Sendable {
    public let prenoms: [String: Named]
    public let generiques: [Rule]

    public struct Named: Decodable, Sendable {
      public let message: String?
      public let icon: String?
      public let blink: Bool?
      public let si: Conditional?
    }
    public struct Conditional: Decodable, Sendable {
      public let when: [Condition]
      public let message: String
    }
    public struct Rule: Decodable, Sendable {
      public let when: [Condition]
      public let message: String
      public let icon: String?
    }
    public struct Condition: Decodable, Sendable {
      public let field: String
      public let lt, lte, gt, gte, eq: Double?
    }
  }

  public struct Resultat: Decodable, Sendable {
    public let aucun, encore, environ, date, enFrance, nesEnFrance, nesEnFranceF, partager, orthographesProches: String
  }

  // MARK: Indicateurs

  public struct Kpis: Decodable, Sendable {
    public let ageMedian: AgeMedian
    public let naissances, repartition: Label
    public let pic: LabelDetail
    public let survie: Survie

    public struct Label: Decodable, Sendable { public let label: String }
    public struct LabelDetail: Decodable, Sendable { public let label, detail: String }
    public struct AgeMedian: Decodable, Sendable {
      public let label, detail, ans, unAn, moinsUnAn: String
      public let jeuneLt: Int
      public let jeune: String
      public let vieillissantGt: Int
      public let vieillissant: String
    }
    public struct Survie: Decodable, Sendable {
      public let label, detail: String
      public let hautGt: Int
      public let haut: String
      public let basLt: Int
      public let bas: String
    }
  }

  /// « 0 naissance », « 1 naissance », « {n} naissances »
  public struct Compte: Decodable, Sendable { public let zero, un, plusieurs: String }

  public struct FicheTextes: Decodable, Sendable {
    public let solde: Solde
    public let naissances, deces: Compte
    public let dernier: Dernier
    public let rangAfficheMax, rangMax: Int
    public let annee: Annee
    public let rythme: Rythme
    public let reperes: String
    public let caractere: Caractere
    public let jumeaux: Jumeaux
    public let regions: Regions
    public let etymologie: Etymologie
    public let savoir: Savoir

    public struct Solde: Decodable, Sendable { public let label, labelNesEnFrance, detail, detailNonPublie: String }
    public struct Dernier: Decodable, Sendable {
      public let labelM, labelF, valeur, moitie, condition, aucun, aucunF, aucunDetail, aucunDetailF: String
      public let enHausseLabel, enHausse, enHausseDetail, enHausseRang: String
    }
    public struct Annee: Decodable, Sendable {
      public let titre, rangDeces, rangNaissances, nonClasse, auDela, nonPublie, nesAilleurs, morts, mortes: String
      public let perte, perteNesEnFrance, perteNesEnFranceF, gain, gainNesEnFrance, gainNesEnFranceF: String
      public let rythmeM, rythmeF, tension, baisse, hausse: String
      public let tensionNaissancesMin: Int
    }
    public struct Rythme: Decodable, Sendable { public let minutes, heures, jours, mois: String }
    public struct Caractere: Decodable, Sendable {
      public let label, feu, intemporel, mohicans, detail, detailMohicans: String
    }
    public struct Jumeaux: Decodable, Sendable { public let titre, intro, aucun, score, decale, oppose, opposeF: String }
    public struct Regions: Decodable, Sendable {
      public let titre, titreF, phare, pharePartout, aucun, aucunAncrage, taux: String
      public let niveaux: [Niveau]
      public let rapportMin: Double
      /// « 2A » → « en Corse-du-Sud »
      public let departements: [String: String]
      public struct Niveau: Decodable, Sendable {
        public let max: Int
        public let label: String
      }
    }
    public struct Etymologie: Decodable, Sendable { public let titre, aucune, source, lien: String }
    public struct Savoir: Decodable, Sendable {
      public let titre, accroche, bouton, chargement, horsLigne, reessayer, rien: String
    }
  }

  public struct DuelContent: Decodable, Sendable {
    public let titre, premier, second, contre, lancer, lancerAvec, hasard: String
    public let exemplesTitre: String
    public let exemples: [[String]]
    public let exemple, adversairesTitre, adversaireDecale: String
    public let adversaireJumeau, adversaireJumeauF, adversaireOppose, adversaireOpposeF: String
    public let identiques, inconnu, point, egalite: String
    public let manches: [String: MancheTextes]
    public let rythme: Rythme
    public let moitieAucune: String
    public let verdict: Verdict
    public let ressemblance: Ressemblance
    public let partager, autre, voirFiche: String
    public let partage: Partage

    public struct MancheTextes: Decodable, Sendable { public let titre, note: String; public let noteUn, noteEgalite, noteProche, nesAilleurs: String? }
    public struct Rythme: Decodable, Sendable {
      public let minutes, heures, joursRonds, mois, an, aucun: String
    }
    public struct Verdict: Decodable, Sendable {
      public let futur, passe, jamais, eteints, rejoints, egalite, nesEnFrance, note, jeunesse, resume: String
    }
    public struct Ressemblance: Decodable, Sendable {
      public let titre, valeur, detail, decalage, jumeau, jumeauF, tropRare: String
    }
    public struct Partage: Decodable, Sendable { public let texte: String }
  }

  public struct PalmaresTextes: Decodable, Sendable { public let titre, note, pertes, hausses: String }

  public struct Graphique: Decodable, Sendable {
    public let titre, titreEnHausse, titreDisparition, titreDepuis, aujourdhui, moitie: String
    public let note, noteF, noteDernier, noteDernierF, noteDebut: String
    public let resume, resumeSommet, resumeDebut, resumeSeul, point, pointProjete: String
  }

  // MARK: Quotient de Pouvoir

  public struct Pouvoir: Decodable, Sendable {
    public let titre, plus, moins, generation, nesAilleurs, detail: String
    public let elus: Compte
    public let barreMax: Double
    public let largeurMin: Double
    public let aucun: Style
    public let paliers: [Palier]
    public let defaut: Style
    public let niveaux: [String: String]

    public struct Style: Decodable, Sendable { public let label, couleur: String }
    public struct Palier: Decodable, Sendable {
      public let gt: Double
      public let label, couleur: String
    }
  }

  // MARK: Personnalités

  public struct CelebritesContent: Decodable, Sendable {
    public let titre, compare, toutAfficher: String
    public let visibles: Int
    public let longevite: Longevite

    public struct Longevite: Decodable, Sendable {
      public let ageMedianGt: Int
      public let paliers: [Palier]
      public let defaut: Tag
    }
    public struct Palier: Decodable, Sendable {
      public let lte, gte: Int?
      public let text, couleur: String
    }
  }

  /// Libellé coloré (couleur = nom de jeton de `shared/tokens.json`).
  public struct Tag: Decodable, Equatable, Sendable {
    public let text, couleur: String
    public init(text: String, couleur: String) {
      self.text = text
      self.couleur = couleur
    }
  }

  public struct Methode: Decodable, Sendable {
    public let titre, fermer: String
    public let sections: [Section]
    public let conclusionTitre, conclusionTexte: String
    public struct Section: Decodable, Sendable, Identifiable {
      public let titre: String
      public let texte: String?
      public let liste: [String]?
      public var id: String { titre }
    }
  }

  public struct Partage: Decodable, Sendable {
    public let pied, texte, aucun, aucunF: String
  }

  // MARK: Quiz

  public struct QuizContent: Decodable, Sendable {
    public let rounds, scoreMax, nbCommuns, nbRares, nbCelebrites, vivantsMin, ecartAnneeMax: Int
    public let prenomsCommuns, prenomsRares: [String]
    public let paliersScore: [PalierScore]
    public let scoreDefaut: Tag
    public let textes: Textes

    public struct PalierScore: Decodable, Sendable {
      public let gte: Int
      public let text, couleur: String
    }
    public struct Textes: Decodable, Sendable {
      public let quiJoue, consigne, joueur, ajouter, demarrer, preparation, round, auTourDe: String
      public let estimation, questionCombien, questionCombienDe, questionAnnee, explicationAnnee: String
      public let questionAge, explicationAge, enVie, aDit: String
      public let suivante, voirClassement, classement, bilan, rejouer: String
      public let record, nouveauRecord: String
    }
  }

  // MARK: Accueil, défi du jour, trophées (app iOS)

  public struct Accueil: Decodable, Sendable {
    public let prenomDuJour, recents, essayer, hasard: String
  }

  public struct Defi: Decodable, Sendable {
    public let titre, question, questionDe, consigne, placeholder, valider, jouer: String
    public let resultat, points, revenir, voirFiche, serieUn, serie: String
  }

  public struct Progres: Decodable, Sendable {
    public let onglet, serie, recordSerie, consultes, defis, recordQuiz, badges, debloque, compteur: String
  }

  /// Un badge et sa règle de déblocage (évaluée par `Progress.isUnlocked`).
  public struct Badge: Decodable, Equatable, Sendable, Identifiable {
    public let id: String
    /// Nom de symbole SF.
    public let icone: String
    public let titre, description: String
    /// consultes | statut | statuts | eggs | defis | serie | defi_score | quiz_record
    public let type: String
    public let seuil: Int?
    public let valeur: String?
  }

  // MARK: Notifications (app iOS)

  public struct Nouveautes: Decodable, Sendable {
    public let titre, intro, choisir, plusTard, rappel: String
    public let lignes: [Ligne]

    public struct Ligne: Decodable, Sendable {
      public let icone, titre, detail: String
    }
  }

  public struct Notifications: Decodable, Sendable {
    public let titre, bouton, fetesTitre, fetesDetail, exemple, exempleTitre, exempleCorps: String
    public let confidentialite, heure, refusNotifications, refusContacts, reglages: String
    public let accesLimite, choisirContacts, prochaines, aucune: String
    public let aConfirmer, aConfirmerDetail, aConfirmerLigne, exclus, retablir, sansFete, sansFeteUn: String
    public let stricte, approchante, approchanteDetail, date, dateUsuelle, contacts, feterPrenom, sources: String
    public let maintenant, voirFetes, aConfirmerNombre: String
    public let unDeMoins: UnDeMoins
    public let message: Message

    public struct UnDeMoins: Decodable, Sendable {
      public let titre, detail, exempleTitre, exempleCorps, note, sansCompte, echec: String
    }

    public struct Message: Decodable, Sendable {
      public let titreUn, titreDeux, titrePlus, titreApprochant: String
      public let reste, resteNomme, sansCompte, approchant, resteApprochant, appel: String
    }
  }
}
