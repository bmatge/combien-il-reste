# Fiche App Store

Tout ce qu'il faut saisir dans App Store Connect pour la version 1.2.0.

## Textes

Un fichier par champ dans `metadata/fr-FR/` (disposition compatible avec `fastlane deliver`, sans en dépendre).

| Champ | Fichier | Limite |
|---|---|---|
| Nom | `name.txt` | 30 |
| Sous-titre | `subtitle.txt` | 30 |
| Texte promotionnel | `promotional_text.txt` | 170 |
| Description | `description.txt` | 4 000 |
| Mots-clés | `keywords.txt` | 100 |
| Nouveautés | `release_notes.txt` | 4 000 |
| URL d'assistance | `support_url.txt` | |
| URL de confidentialité | `privacy_url.txt` | |

Le nom de la fiche est « Combien il en reste ? ». Le nom sous l'icône (`CFBundleDisplayName`) reste
« Combien il reste » : plus long, iOS le tronquerait.

## Captures d'écran

`scripts/store_screenshots.sh` les régénère dans `screenshots/` : il crée un simulateur par format,
y joue le parcours `CombienIlResteUITests/StoreScreenshots`, puis le supprime.

| Dossier | Appareil | Taille |
|---|---|---|
| `iphone-6.9/` | iPhone 17 Pro Max | 1320 × 2868 |
| `iphone-6.3/` | iPhone 17 Pro | 1206 × 2622 |
| `ipad-13/` | iPad Pro 13 pouces | 2064 × 2752 |

Ordre : fiche, duel, prénoms jumeaux, accueil, carte à partager, quiz, quotient de pouvoir, trophées, notifications,
fêtes des contacts (carnet fictif). Le parcours fige la date au 19 février (`-jour 2027-02-19`) : le prénom du jour est
Berthe, et le quiz du jour est toujours le même. `SORTIE=<dossier>` fait un essai sans remplacer les captures versionnées.

## Bannières

`header/make_header.py` (Pillow) dessine les bannières dans `header/` : en-tête de page produit
(5244 × 2950 et 3840 × 1646) et visuel des résultats de recherche (3840 × 2560 et 1920 × 1280). Elles montrent
la fiche d'un prénom, reprise de `screenshots/iphone-6.9/01-fiche.png` : relancer le script après de nouvelles captures.

## Informations sur l'app

| Rubrique | Réponse |
|---|---|
| Langue principale | Français (France) |
| Identifiant de lot | `com.matge.combienilreste` |
| Catégorie principale | Références |
| Catégorie secondaire | Divertissement |
| Prix | Gratuit, sans achat intégré |
| Droits sur le contenu | Contient du contenu tiers : données publiques sous Licence Ouverte 2.0 (Insee, ministère de l'Intérieur, geo.api.gouv.fr), Wikidata (CC0) et Wiktionnaire (CC BY-SA 4.0), réutilisation autorisée avec mention de la source |
| Chiffrement | Aucun (`ITSAppUsesNonExemptEncryption = false`) |
| Copyright | Année et nom du titulaire du compte développeur |

## Confidentialité de l'app

Ce que l'app fait :

- **Contacts** : prénoms et surnoms lus sur l'appareil, si l'utilisateur l'active. Rien n'en sort : Apple ne les
  compte donc pas comme « collectés ».
- **Annonces « Un de moins »** : l'app lit une base publique CloudKit et, sur demande, y enregistre un abonnement.
  Elle n'envoie aucune donnée de l'utilisateur. CloudKit crée toutefois, pour chaque compte iCloud, un identifiant
  aléatoire propre à cette app, visible dans la console du développeur.
- **« Tout savoir »** (depuis la 1.2.0) : au toucher du bouton seulement, l'app envoie le prénom affiché à
  `combien.matge.com`, sans cookie ni identifiant. Le serveur répond et n'en garde rien (journal coupé dans
  `nginx.conf`) : Apple ne compte pas comme « collecté » ce qui ne sert qu'à répondre. Un appel en erreur peut
  rester, avec l'adresse IP, dans le journal du répartiteur placé devant.
- **Progression et réglages** : dans `UserDefaults`, motif `CA92.1`.

Apple demande de déclarer ce que l'éditeur collecte par CloudKit, sans trancher le cas de cet identifiant. Réponse
retenue, par prudence, et reprise dans `PrivacyInfo.xcprivacy` :

| Question | Réponse |
|---|---|
| Collectez-vous des données ? | Oui |
| Type de données | Identifiants → **ID utilisateur**, rien d'autre |
| Utilisation | **Fonctionnalité de l'app** seulement |
| Associées à l'identité de l'utilisateur ? | Non |
| Utilisées pour le suivi ? | Non |

La politique de confidentialité en ligne doit décrire les contacts, les annonces et « Tout savoir » **avant** la soumission.

## Classification par âge

Toutes les rubriques à « Aucun » : pas de violence, de contenu sexuel, de jeux d'argent, de contenu
généré par les utilisateurs ni d'accès au Web. La mort n'y est abordée que sous forme de statistiques
et d'années de décès de personnalités publiques. Résultat attendu : 4+.

## Notes pour la vérification

```
L'app ne demande pas de compte. Les statistiques sont embarquées et se consultent hors ligne ; seuls
les annonces « Un de moins » (CloudKit) et le bouton « Tout savoir » (serveur combien.matge.com) utilisent le réseau.

Elle présente des statistiques par prénom, calculées à partir de données publiques françaises
diffusées sous Licence Ouverte 2.0 (fichier des prénoms, estimations de population et fichier des
personnes décédées de l'Insee ; Répertoire national des élus du ministère de l'Intérieur). Les
sources et la méthode sont rappelées en bas de chaque fiche. L'origine des prénoms cite le Wiktionnaire (CC BY-SA 4.0).

Les personnalités citées sont des personnalités publiques décédées, avec leurs années de naissance
et de décès. L'app n'affiche aucune photo.

Nouveau dans la version 1.2.0 : l'onglet « Duel » compare deux prénoms, la fiche est plus complète, et la carte
« Tout savoir », en bas de la fiche, demande au serveur des totaux par prénom (rues, communes, personnalités, entrepreneurs, personnages).
Pour l'essayer : ouvrir la fiche « Marie », puis toucher « Tout savoir ».

Depuis la version 1.1.0 : deux notifications facultatives, désactivées par défaut. Pour les
essayer, toucher la cloche en haut de l'accueil.

1. « Fêtes de vos contacts » : notification locale le jour de la fête. L'app lit seulement les prénoms
et surnoms, sur l'appareil ; rien n'est transmis. Un contact prénommé « Philippe » apparaît dans
« Prochaines fêtes », au 3 mai.

2. « Un de moins » : quand une personnalité publique décède, l'éditeur publie une annonce dans la base
publique CloudKit de l'app, et Apple l'envoie aux abonnés. L'abonnement demande que l'appareil soit
connecté à iCloud. Les annonces sont rédigées par l'éditeur seul ; les utilisateurs ne peuvent rien
publier. Elles sont occasionnelles : il est normal de n'en recevoir aucune pendant la vérification.

Pour essayer le reste : saisir « Gérard » dans la recherche, jouer le quiz du jour depuis l'accueil, puis
lancer une partie libre dans l'onglet Quiz.
```
