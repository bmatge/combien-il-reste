# Fiche App Store

Tout ce qu'il faut saisir dans App Store Connect pour la version 1.1.0.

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

Ordre : accueil, fiche d'un prénom, quotient de pouvoir et personnalités, trophées, quiz, carte à partager, fêtes des contacts (carnet fictif). Le parcours fige la date au
19 février (`-jour 2027-02-19`) : le prénom du jour est Bertrand, le défi porte sur Manon.

## Bannières

`header/make_header.py` (Pillow) dessine les bannières dans `header/` : en-tête de page produit
(5244 × 2950 et 3840 × 1646) et visuel des résultats de recherche (3840 × 2560 et 1920 × 1280).

## Informations sur l'app

| Rubrique | Réponse |
|---|---|
| Langue principale | Français (France) |
| Identifiant de lot | `com.matge.combienilreste` |
| Catégorie principale | Références |
| Catégorie secondaire | Divertissement |
| Prix | Gratuit, sans achat intégré |
| Droits sur le contenu | Contient du contenu tiers : données publiques sous Licence Ouverte 2.0 (INSEE, ministère de l'Intérieur), réutilisation autorisée avec mention de la source |
| Chiffrement | Aucun (`ITSAppUsesNonExemptEncryption = false`) |
| Copyright | Année et nom du titulaire du compte développeur |

## Confidentialité de l'app

Réponse au questionnaire : **aucune donnée collectée**. L'app n'ouvre aucune connexion réseau ; la
progression reste dans `UserDefaults` (déclaré dans `PrivacyInfo.xcprivacy`, motif `CA92.1`).

Depuis la 1.1.0, l'app peut lire les prénoms et surnoms des contacts, si l'utilisateur l'active. La réponse
ne change pas : Apple ne compte comme « collectées » que les données qui sortent de l'appareil.

La politique de confidentialité en ligne doit être mise à jour **avant** la soumission de la 1.1.0. Section à
ajouter après « Ce qui reste sur votre appareil » :

> **Fêtes de vos contacts**
>
> Cette fonction est facultative et désactivée par défaut. Si vous l'activez, l'app demande l'accès à vos
> contacts et lit seulement leurs prénoms et surnoms, pour vous rappeler leur fête. La lecture et le calcul se
> font sur votre appareil ; rien n'est envoyé à l'éditeur de l'app ni à un tiers. L'app ne garde pas de copie de
> votre carnet : elle conserve vos réglages (heure, dates choisies, prénoms et contacts à ne pas fêter) et iOS
> garde les prochaines notifications, qui contiennent des prénoms.
>
> Vous pouvez désactiver la fonction dans l'app, ou retirer l'accès aux contacts dans les Réglages d'iOS.

## Classification par âge

Toutes les rubriques à « Aucun » : pas de violence, de contenu sexuel, de jeux d'argent, de contenu
généré par les utilisateurs ni d'accès au Web. La mort n'y est abordée que sous forme de statistiques
et d'années de décès de personnalités publiques. Résultat attendu : 4+.

## Notes pour la vérification

```
L'app ne demande ni compte ni connexion : elle fonctionne entièrement hors ligne.

Elle présente des statistiques par prénom, calculées à partir de données publiques françaises
diffusées sous Licence Ouverte 2.0 (fichier des prénoms, estimations de population et fichier des
personnes décédées de l'INSEE ; Répertoire national des élus du ministère de l'Intérieur). Les
sources et la méthode sont rappelées en bas de chaque fiche.

Les personnalités citées sont des personnalités publiques décédées, avec leurs années de naissance
et de décès. L'app n'affiche aucune photo.

Nouveau dans la version 1.1.0 : une notification locale le jour de la fête des contacts. Elle est
désactivée par défaut. Pour l'essayer : toucher la cloche en haut de l'accueil, activer « Fêtes de
vos contacts », puis accepter les notifications et l'accès aux contacts. L'app lit seulement les
prénoms et surnoms, sur l'appareil ; rien n'est transmis. Un contact prénommé « Philippe » apparaît
dans les prochaines fêtes, au 3 mai.

Pour essayer le reste : saisir « Gérard » dans la recherche, relever le défi du jour sur l'accueil, puis
lancer une partie de quiz à un joueur.
```
