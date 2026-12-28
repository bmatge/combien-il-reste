# 💀 Combien il en reste ?

> **Vous connaissez un Gérard ? Profitez-en. Il n'en reste plus beaucoup.**

App web qui répond à la question que personne ne se posait : *combien de porteurs d'un prénom sont encore en vie en France aujourd'hui ?*

Croisement du fichier des naissances Insee depuis 1900, des tables de mortalité, du fichier des personnes décédées et du Répertoire National des Élus.

Résultat : vous tapez **YVETTE**, vous apprenez qu'il en reste environ 75 400, qu'elles disparaissent à raison de 5 000 par an, et que la dernière Yvette est attendue vers 2122.

Les chiffres viennent de données officielles de la République française (Licence Ouverte v2). L'origine des prénoms vient du Wiktionnaire, « Tout savoir » de la Base Adresse Nationale, de geo.api.gouv.fr, de Sirene et de Wikidata.

---

## Stack technique

- **Web** : React + Vite + Tailwind CSS, API serverless (Vercel) ou conteneur Node
- **iOS** : app native SwiftUI (iOS 17+), statistiques embarquées, annonces par CloudKit — voir [App iOS](#app-ios)
- **Données** : 4 sources Insee/Intérieur pré-traitées, puis **statistiques pré-calculées** dans une base SQLite compacte lue par le web **et** par iOS

## Architecture

Les statistiques de chaque prénom sont calculées **une seule fois, au build**, par `shared/stats/compute.js`, et stockées dans `data/stats.db` (≈ 20 Mo). L'API web et l'app iOS lisent cette même base : il n'y a aucun calcul statistique ailleurs, ni en Swift.

```
sources Insee ──build_db.py──▶ data/prenoms.db ──build_app_db.js──▶ data/stats.db ──▶ API web (api/prenom.js)
                                (90 Mo, source)   (shared/stats)     (19 Mo)       └─▶ app iOS (ios/)
```

```
combien-il-reste/
├── shared/                      # partagé entre le web et iOS
│   ├── stats/                   # calcul (compute.js), lecture de stats.db (store.js), normalize
│   ├── content.fr.json          # textes, seuils, easter eggs, règles du quiz, « Méthode »
│   ├── quiz.json                # questions du quiz et quiz du jour (npm run build:quiz)
│   ├── fetes/                   # calendrier usuel, alias et autres dates (sources de fetes.json)
│   ├── fetes.json               # fêtes embarquées dans l'app iOS (généré)
│   ├── tokens.json              # couleurs (une seule palette)
│   └── fixtures/                # résultats attendus, vérifiés par les tests web ET iOS
├── scripts/
│   ├── download_data.sh         # téléchargement des 4 sources
│   ├── build_db.py              # sources → data/prenoms.db
│   ├── build_app_db.js          # prenoms.db → data/stats.db + data/widget.json
│   ├── gen_tokens.js            # tokens.json → CSS Tailwind, JS et Swift
│   ├── gen_fixtures.js          # stats.db + règles JS → shared/fixtures
│   ├── check_parity.js          # non-régression : deux versions de l'API sur tous les prénoms
│   ├── dev-api.js / serve-api.js
├── data/
│   ├── prenoms.db               # base source (Git LFS)
│   ├── stats.db                 # stats pré-calculées (Git LFS), lue par le web et iOS
│   ├── widget.json              # 366 prénoms pour le widget iOS
│   └── …                        # données brutes (.gitignore)
├── api/prenom.js                # API : lit stats.db, aucun calcul
├── api/compteur.js              # compteur d'usage : totaux par jour
├── src/                         # front React (textes et couleurs lus dans shared/)
├── tests/                       # tests web (node:test) sur shared/fixtures
├── public/celebrites/           # photos des personnalités (web seulement)
└── ios/                         # app SwiftUI (projet XcodeGen)
    ├── CombienKit/              # package Swift : modèles, base, contenus, règles, quiz + tests
    ├── CombienIlReste/          # vues SwiftUI
    ├── CombienWidget/           # widget « Prénom du jour »
    └── CombienIlResteUITests/
```

### Qui lit quoi

| | Web | iOS |
|---|---|---|
| Statistiques | `data/stats.db` via `shared/stats/store.js` | `data/stats.db` via `CombienKit/StatsStore.swift` |
| Textes, seuils, easter eggs, règles du quiz | `shared/content.fr.json` | `shared/content.fr.json` |
| Questions du quiz, quiz du jour | `shared/quiz.json` | `shared/quiz.json` |
| Couleurs | `src/tokens.generated.css` / `.js` | `ios/CombienIlReste/Theme.generated.swift` |
| Photos | `public/celebrites/` | non embarquées (initiales à la place) |
| Tests | `npm test` | `swift test` (mêmes fixtures) |

Seule l'interface est écrite deux fois (React et SwiftUI).

### Titres, aperçus de liens et plan de site

`index.html` contient une inclusion SSI : nginx y insère les balises renvoyées par `/api/entete` (titre, description, aperçu, bandeau App Store), propres à chaque prénom. Si l'API ne répond pas en 1 à 2 secondes, la page garde ses balises par défaut. En développement, l'inclusion n'est qu'un commentaire. Logique : `shared/stats/seo.js` ; textes : bloc `site` de `content.fr.json` ; plan de site : 2 000 prénoms les plus donnés ; image `public/apercu.png` : `ios/AppStore/header/make_header.py`.

## Sources de données

| Source | Description | Taille | Fréquence |
|--------|------------|--------|-----------|
| **A** — [Prénoms depuis 1900](https://www.data.gouv.fr/datasets/fichier-des-prenoms-depuis-1900) | Naissances par prénom, sexe, année (1900-2025) | ~16 Mo | Annuelle |
| **B** — [Fichier des personnes décédées](https://www.data.gouv.fr/datasets/fichier-des-personnes-decedees) | Décès individuels avec prénom, dates, lieu (1970-2025) | ~5 Go | Mensuelle |
| **C** — [Quotients de mortalité](https://www.insee.fr/fr/statistiques/8999019) | Risque de décès par sexe et âge (1901-2025) | ~200 Ko | Annuelle |
| **D** — [Répertoire National des Élus](https://www.data.gouv.fr/datasets/repertoire-national-des-elus-1) | ~592 000 mandats de ~487 000 élus | ~75 Mo | Trimestrielle |
| **F** — [Saints et fêtes du calendrier](https://www.data.gouv.fr/datasets/les-saints-et-fetes-du-calendrier) | Autres dates de fête (iOS) ; la date usuelle est saisie à la main dans `shared/fetes/calendrier.txt` | 40 Ko | Fixe |
| **E** — Personnalités décédées | 1 120 personnalités françaises avec photos (2000-2026) | ~14 Mo | Manuelle |

## Logique de calcul

Champ unique, pour les naissances comme pour les décès : les **personnes nées en France** (métropole et cinq départements d'outre-mer, hors Algérie d'avant 1962).

### Vivants estimés
```
survie(génération, sexe) = Π (1 − quotient_mortalité(année, sexe, âge atteint dans l'année)), jusqu'à fin 2025
vivants(PRENOM) = Σ naissances(PRENOM, génération, sexe) × survie(génération, sexe)
```
- Avant 1946, le fichier ne contient guère que les personnes encore en vie cette année-là : leur survie ne court qu'à partir de 1946 (`DEBUT_REPERTOIRE`).
- Affichage arrondi à trois chiffres significatifs, à partir de 1 000 ; les calculs ne sont pas arrondis. Au duel, les vivants se comparent sur les valeurs affichées.
- Années non publiées par l'Insee (1914-1919, 1938, 1943-1945) : interpolées âge par âge, la surmortalité de guerre n'est donc pas prise en compte.
- Après 100 ans : +2 points par an, plafonné à 60 %.
- Départs à l'étranger ignorés.
- `nes_ailleurs` : quand beaucoup de porteurs sont nés à l'étranger (Mohamed, Maria), la fiche écrit « nés en France » et donne les décès de l'année tous lieux de naissance confondus (table `deces_tous`). Leur nombre de vivants n'est pas connu : ni pastille de statut, ni comparaison sans réserve. Seul le lieu de naissance des personnes décédées décide, jamais le prénom. Seuils : `NES_AILLEURS` dans `compute.js`.

La population résidente par génération ne convient pas : elle inclut les personnes nées à l'étranger et surestimait les vivants (Gérard : 231 936 au lieu de 197 948).

### Décès par an
Moyenne sur 2020-2025 (fichier des personnes décédées).

### Extinction
Les porteurs actuels vieillissent avec la mortalité moyenne de 2023-2025, sans nouvelles naissances. `annee_moitie` : la moitié a disparu. `annee_extinction` : il en reste moins d'un.

### Contrôle
`npm test` compare les décès prévus en 2025 aux décès réels de huit prénoms (écart maximal de 10 %). Par génération, le rapport réel/prévu vaut 1,00 pour les naissances des années 1950, et 0,98 à 1,05 pour celles de 1925 à 1945.

### Quotient de Pouvoir
```
QP = (nb_élus_prénom / total_élus) / (vivants_prénom / vivants_tous_prénoms)
```
Un élu qui a plusieurs mandats compte une fois (table `elus_personnes` : nom, prénom, date de naissance). Un QP de 2 = ce prénom est 2× plus représenté chez les élus que dans la population. Il mesure surtout la génération, et la fiche le dit : à âge et sexe égaux, Gérard serait proche de 1.

### Jumeaux
Corrélation des courbes de naissances depuis 1900 (`shared/stats/jumeaux.js`), seuils dans `JUMEAUX`. `jumeaux` : les prénoms donnés aux mêmes années ; `decale` : même courbe des années plus tôt ; `oppose` : la courbe la plus différente. Les variantes d'orthographe sont écartées, les prénoms trop rares n'ont pas de jumeau.

### Trajectoire du prénom
`vague` : plus courte période réunissant la moitié des naissances. « Feu de paille » jusqu'à 8 ans pour un prénom retombé, « Intemporel » à partir de 35 ans ; « Derniers des Mohicans » quand il reste moins de 10 % des porteurs. Seuils : `VAGUE` dans `compute.js`.

### Régionalité
Part des naissances à déplacer pour qu'un prénom soit réparti entre départements comme l'ensemble des naissances des mêmes années ; l'écart dû au hasard est retiré (`scripts/regions.py`). Rien sous 1 000 naissances, ni quand plus de 10 % d'entre elles ne sont pas publiées par département.

### Étymologie et « Tout savoir »
- `scripts/build_etymologies.py` → `shared/etymologies.json` : textes du Wiktionnaire, **sous CC BY-SA 4.0** et non sous la licence du code. Une étymologie vide ou creuse est écartée, et la fiche le dit.
- `scripts/build_annuaires.py <BAN> <Sirene>` → `data/annuaires.json` : totaux par prénom. Les deux fichiers (1,7 Go) se téléchargent à la main, adresses dans l'en-tête du script ; il faut le paquet Python `duckdb`.
  - Rues : voies au nom d'une personne ou d'un saint, une fois par commune. « Rue Victor » seul est écarté (prénom ou nom ?), comme « rue de la Rose Blanche ».
  - Entrepreneurs individuels en activité, nom public seulement (30 % sont masqués). Loueurs de logements, producteurs d'électricité et fiches dormantes sont écartés. Les dirigeants de sociétés n'y figurent pas.
- `scripts/build_savoir.py` → `data/savoir.json` : totaux par prénom (communes « Saint-… », Wikidata), jamais de nom de personne. Lus par `/api/savoir` au toucher du bouton seulement, sur le web comme dans l'app ; le serveur met les lignes en forme, une nouvelle source n'exige donc pas de nouvelle version de l'app.

### Duel
Quatre manches : vivants, solde de l'année, rythme des décès, année où la moitié aura disparu. Le verdict est l'année de **dépassement**, lue sur les courbes projetées à naissances stables jusqu'en 2080 (`shared/stats/duel.js`). Calcul et textes sont portés dans `CombienKit/Duel.swift` et vérifiés par `shared/fixtures/duel.json`.

### Courbe des vivants
Un point tous les cinq ans, avec la même table de survie, puis deux projections jusqu'en 2080. Le fichier ignore les personnes nées avant 1900 : la courbe part de 1900 si le prénom était presque inconnu alors (naissances de 1900-1909 sous 5 % du sommet, en moyenne), de 1975 sinon. Seuils : `TRAJECTOIRE`.

## Bases SQLite

### `data/stats.db` (lue par le web et iOS)

```sql
stats(prenom TEXT PRIMARY KEY, total_naissances INTEGER, data BLOB)
meta(key TEXT PRIMARY KEY, value TEXT)  -- schema_version, build_date, current_year, source_sha256, nb_prenoms
```

`data` est le JSON de la réponse `/api/prenom?q=`, compressé en **DEFLATE brut** (RFC 1951, sans en-tête zlib ni gzip) : `zlib.inflateRawSync` côté Node, `NSData.decompressed(using: .zlib)` côté Apple. Une photo de personnalité absente de `public/celebrites` y vaut `null`.

À régénérer après chaque `build_db.py` ou changement dans `shared/stats/compute.js` :

```bash
npm run build:appdb     # prenoms.db → stats.db + widget.json (~5 s)
npm run gen:fixtures    # met à jour shared/fixtures (relire le diff)
npm test
```

### `data/prenoms.db` (source du pré-calcul)

Tables :
- `naissances` (prenom, sexe, annee, nombre)
- `mortalite` (annee, sexe, age, quotient)
- `deces_par_an` (prenom, annee_deces, nombre, somme_ages)
- `deces_par_age` (prenom, age_deces, nombre)
- `deces_tous` (prenom, annee_deces, nombre) : tous lieux de naissance
- `elus` (prenom, niveau, nombre) : mandats
- `elus_personnes` (prenom, nombre) : élus, comptés une fois
- `regions` (prenom, taux, departement, rapport)
- `celebrites` (prenom, nom_complet, categorie, annee_naissance, annee_deces, age_deces, image)

Le script `build_db.py` supporte le rebuild incrémental :
```bash
python scripts/build_db.py celebrites     # rebuild une seule table
python scripts/build_db.py elus celebrites # rebuild plusieurs tables
python scripts/build_db.py                 # auto-détecte les tables manquantes
python scripts/build_db.py --full          # full rebuild
```

### Veille mensuelle

`scripts/build_veille.py` calcule, pour un mois, les décès enregistrés et les naissances **estimées** de chaque prénom. L'Insee ne publie pas les naissances mensuelles par prénom : on applique la part du prénom dans la dernière année connue au total mensuel des naissances.

```bash
python scripts/build_veille.py veille --nb 12   # douze derniers mois complets → veille/AAAA-MM.json
```

- Même périmètre des deux côtés : les décès de personnes nées à l'étranger, dans une collectivité d'outre-mer ou une ancienne colonie sont écartés.
- Le fichier nominatif n'est jamais écrit sur le disque, et les décès du [fichier des oppositions](https://www.data.gouv.fr/datasets/fichier-des-personnes-decedees) sont exclus.
- En cas d'anomalie (plus de 40 % d'écart avec le mois précédent, format modifié), rien n'est publié et le script renvoie le code 2.

## API

| Endpoint | Description |
|----------|-------------|
| `GET /api/prenom?q=BERNARD` | Stats complètes pour un prénom |
| `GET /api/palmares` | Plus fortes hausses et pertes de la dernière année |
| `GET /api/savoir?q=BERNARD` | « Tout savoir » : lignes prêtes à afficher et sources |
| `GET /api/hasard` | Deux prénoms parmi les 300 plus donnés |
| `POST /api/compteur` | Ajoute 1 à un événement de la liste (corps : son nom) |
| `GET /api/prenom?search=BER` | Autocomplete (8 résultats max) |

L'API ne calcule rien : elle lit `data/stats.db`, `shared/etymologies.json`, `data/savoir.json` et `data/annuaires.json`.

Réponse `?q=` :
```json
{
  "prenom": "GERARD",
  "vivants": 197948,
  "total_naissances": 379640,
  "deces_par_an": 6441,
  "annee_extinction": 2121,
  "annee_moitie": 2038,
  "statut": "🟢 Commun",
  "age_median": 74,
  "age_moyen_deces": 67,
  "quotient_pouvoir": 2.23,
  "nb_elus_total": 3494,
  "qp_par_niveau": { "municipal": 2.23, "national": 1.01, ... },
  "annee": { "annee": 2025, "naissances": 5, "deces": 6629, "solde": -6624, "rang_naissances": 6002, "rang_deces": 12 },
  "en_hausse": false,
  "bascule": null,
  "nes_ailleurs": null,
  "vague": { "duree": 12, "debut": 1943, "caractere": null },
  "regionalite": { "taux": 6, "departement": "75", "rapport": 1.2 },
  "jumeaux": [ { "prenom": "BERNARD", "score": 98, "feminin": false }, ... ],
  "decale": { "prenom": "DENISE", "ans": 19, "score": 96 },
  "oppose": "ELISE",
  "etymologie": { "article": "Gérard", "texte": "..." },
  "trajectoire": { "debut": 1900, "pas": 5, "passe": [135, 1135, ...], "sans_naissances": [...], "stable": [...] },
  "celebrites": [ { "nom_complet": "Gérard Collomb", "categorie": "Homme politique", ... } ],
  ...
}
```

### Compteur d'usage

Pages vues, duels, partages et clics vers l'App Store : un total par jour et par événement dans `usage.db` (volume Docker `usage`, `data/usage/` en local). Ni cookie, ni identifiant, ni adresse IP, ni prénom consulté. Les appels s'écrivent par paquets toutes les 10 secondes, et nginx plafonne l'ensemble des visiteurs à 20 par seconde. Aucune adresse ne publie ces chiffres ; sur le serveur : `docker compose exec api node scripts/usage.js 30`.

Le journal de nginx garde l'heure, la page et le code de réponse, sans adresse IP ni navigateur ; `/api/savoir` et `/api/compteur` n'y figurent pas. Un répartiteur placé devant (Traefik en production) a son propre journal.

## Installation

### Prérequis
- Node.js 22+
- Python 3.9+ avec pandas, numpy, openpyxl
- ~6 Go d'espace disque (données brutes)

Pour simplement lancer le site ou l'app, les étapes 2 à 5 sont inutiles : `data/stats.db` est versionnée (Git LFS, `git lfs pull`).

### Setup
```bash
# 1. Installer les dépendances
npm install
pip install pandas numpy openpyxl

# 2. Télécharger les données (~5 Go, ~30 min)
bash scripts/download_data.sh

# 3. Construire la base SQLite (~20 min pour le full build)
python scripts/build_db.py --full

# 4. Extraire les images célébrités
unzip data/celebrities/images_celebrites_francaises.zip -d public/celebrites/

# 5. Pré-calculer les statistiques (après les images : les photos absentes sont mises à null)
npm run build:appdb

# 6. Lancer en dev
npm run dev
```

### Commandes
```bash
npm run dev          # API + Vite en parallèle (dev local)
npm run dev:api      # API seule (port 3001)
npm run dev:front    # Vite seul (port 5173)
npm run build        # Build production
npm run build:db     # Alias pour python scripts/build_db.py
npm run build:appdb  # prenoms.db → stats.db + widget.json
npm run build:fetes  # shared/fetes/ → shared/fetes.json
npm run build:variantes  # orthographes proches, après build:appdb → shared/variantes.json
python scripts/build_graphies.py  # accents affichés par l'app iOS → shared/graphies.json
npm run gen:tokens   # shared/tokens.json → CSS, JS et Swift
npm run usage -- 30  # usage du site, 30 derniers jours
npm run gen:fixtures # régénère shared/fixtures
npm test             # tests web sur shared/fixtures
python3 -m pytest tests  # lecture du fichier des décès, veille mensuelle
```

## Déploiement (Vercel)

Le projet est configuré pour Vercel :
- Le frontend est buildé par Vite
- `api/prenom.js` et `api/savoir.js` sont déployés comme serverless functions
- `data/stats.db` et les fichiers JSON lus par l'API sont inclus dans le bundle serverless (via `vercel.json`)

```bash
vercel deploy
```

## App iOS

App native SwiftUI. Les statistiques se consultent hors ligne : la base `stats.db` et les contenus sont embarqués. Les photos des personnalités ne le sont pas : leurs droits de diffusion ne sont pas établis, l'app affiche des initiales.

```bash
brew install xcodegen
git lfs pull                      # data/stats.db
cd ios && xcodegen                # génère CombienIlReste.xcodeproj (non versionné)
open CombienIlReste.xcodeproj
```

- **Signature** : copier `ios/Config/Local.example.xcconfig` en `Local.xcconfig` (ignoré par git) et y mettre l'identifiant de bundle et l'équipe.
- **Tests** : `cd ios/CombienKit && swift test` (mêmes fixtures que le web), et le scheme `CombienIlReste` pour les tests d'interface.
- **Liens profonds** : `combien://prenom/GERARD`, `combien://duel/KEVIN/GERARD`.
- **Widget** « Prénom du jour » (petit et moyen) : lit `data/widget.json`.
- **Jeu** : quiz du jour (un essai par jour, série de jours consécutifs), parties libres, badges et record. Le quiz du jour remplace le défi du jour de la 1.1, dont les séries et les badges sont conservés. Les règles sont dans `CombienKit/Progression.swift`, les badges et leurs seuils dans `shared/content.fr.json`. La progression reste sur l'appareil (UserDefaults).
- **Fêtes des contacts** : une notification locale le jour J, désactivée par défaut. Prénoms et surnoms sont lus sur l'appareil et n'en sortent pas. Rapprochement et planification dans `CombienKit/Fetes.swift`. Une variante (Cathy) est annoncée comme fête « approchante » ; un prénom composé sans fête propre est à confirmer.
- **Un de moins** : annonces de disparitions lues dans la base publique CloudKit de l'app, et notifiées par Apple aux abonnés (`App/AnnoncesModel.swift`). Désactivé par défaut ; l'abonnement demande un compte iCloud. Sans réseau, la dernière liste lue reste affichée.
- **Présentation** : « Bienvenue » à la première installation, « Du nouveau » après une mise à jour depuis la 1.0, une seule fois (`Views/PresentationView.swift`).
- **Icône** : `python3 scripts/gen_app_icon.py` (tête de mort du logo, même tracé que le site).
- En debug, `-prenom GERARD`, `-duel KEVIN/GERARD`, `-onglet duel|quiz|progres`, `-partage YES` et `-reset YES` (progression vierge) en arguments de lancement ouvrent directement un écran (captures d'écran) ; `-contacts "Philippe,Cathy"` remplace le carnet d'adresses, `-annonces YES` la base CloudKit par une annonce fictive, `-savoir exemple|vide|panne|attente` la réponse de « Tout savoir », et `-nouveautes.1.2 YES` écarte l'écran de présentation.

Une évolution fonctionnelle touche d'abord `shared/` (calcul, contenus, couleurs), puis les deux interfaces dans la même PR.

**Publication sur l'App Store** : textes de la fiche et captures d'écran dans `ios/AppStore/`.

## Quiz

`/quiz` sur le site, onglet « Quiz » dans l'app : mêmes questions, mêmes règles.

- **Quiz du jour** : six questions identiques pour tout le monde, un seul essai, un résultat à partager (🟩🟥) qui ne dévoile rien. Une partie interrompue reprend où elle en était.
- **Partie libre** : six questions au hasard, seul ou à plusieurs sur le même appareil. À plusieurs, les réponses restent cachées jusqu'à la dernière.
- **Points** : 500, 1 000 puis 1 500 selon la difficulté, plus 100 par bonne réponse consécutive déjà acquise.
- La progression reste sur l'appareil. Le site compte seulement les partages.

Les questions sont préparées par `npm run build:quiz`, qui écrit `shared/quiz.json` à partir des données du site : seize thèmes (vivants, époque, régions, rues, prénoms jumeaux, origines, personnalités…). Le tirage est reproductible, mais **régénérer le fichier après une mise à jour des données change les quiz du jour à venir** : le site et l'app doivent alors être publiés avec le même fichier, sinon leurs quiz diffèrent. Lancer ensuite `npm run gen:fixtures`.

## Easter eggs

| Prénom | Réaction |
|--------|----------|
| CLAUDE | "Claude est un prénom épicène — et visiblement immortel." |
| KEVIN | "Le prénom Kevin en a encore pour un siècle. Le Sénat peut attendre." |
| YVETTE | "Moins de 3 naissances par an : prénom à protéger d'urgence." (badge clignotant) |
| Prénom < 1 000 vivants | "Moins de 1 000 en vie. En croiser relève de l'exploit." |
| Prénom > 100 000 + 0 élu | "La République ne les a pas encore trouvés." |
| Prénom pic > 2015 | "Il est trop tôt pour s'inquiéter. Revenez en 2090." |

## Biais et limites

- L'Insee ne diffuse un prénom que s'il a été donné au moins 3 fois dans l'année, et arrondit les effectifs au multiple de 5
- L'état civil est partiellement exhaustif avant 1946
- Les décès à l'étranger sont partiellement couverts
- Le fichier des naissances ne recense que les naissances en France (pas l'immigration)
- Seul le premier prénom compte, tel qu'il est écrit : un composé saisi sans tiret (JEAN PIERRE) dans le fichier des décès est compté au prénom simple

## Licence

- **Code** : MIT
- **Données** : Licence Ouverte v2.0 (Etalab)
- **Origine des prénoms** (`shared/etymologies.json`) : extraits du Wiktionnaire, CC BY-SA 4.0
- **Rues et entrepreneurs** (`data/annuaires.json`) : Base Adresse Nationale et Insee, Licence Ouverte v2.0
- **Personnalités et personnages** (`data/savoir.json`) : Wikidata, CC0
