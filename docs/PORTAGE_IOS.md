# Brief : portage iOS natif de « Combien il en reste ? »

> Document de passation pour une session Claude Code sur Mac, avec Xcode.
> Il accompagne l'issue [#2](https://github.com/bmatge/combien-il-reste/issues/2), qui sert de check-list. Ce brief donne le contexte, les pièges et l'ordre d'exécution.
> Rédigé le 21/12/2026, sur la base de `main` @ `247faa7`.

## Résumé exécutif

**But.** Une app iOS **SwiftUI 100 % native**, **hors ligne, sans serveur**, qui partage le maximum avec le site. Tout se fait **dans ce même dépôt, sur la même branche**.

**Idée centrale.** Les statistiques des 42 941 prénoms sont **calculées une seule fois, au moment du build**, par le code JS existant. Elles vont dans `data/stats.db` (≈ 19 Mo, JSON compressé en DEFLATE brut). Le site et l'app **lisent cette même base**. Il n'y a **aucun calcul statistique en Swift** : l'app décode du JSON et l'affiche.

Sont aussi partagés : les textes et seuils (`shared/content.fr.json`), les couleurs (`shared/tokens.json`), les photos, et des **fixtures de référence** testées des deux côtés. Seule l'interface est écrite deux fois. C'est voulu : c'est aussi ce qui évite un refus pour la règle App Store 4.2.

**Ordre de travail.**
1. **Phase 1** : mutualisation côté web. Le site ne change pas, et c'est vérifié sur les 42 941 prénoms.
2. **Phase 2** : l'app SwiftUI, avec un projet XcodeGen et un package `CombienKit` testé par `swift test`.
3. Les fonctions natives : widget, liens profonds, accessibilité.
4. La publication. Elle est **bloquée tant que les droits des photos de personnalités ne sont pas vérifiés**.

**Avant de commencer :** `git lfs pull`, puis vérifier que `data/prenoms.db` fait ~90 Mo et non 133 octets.

---

## 1. Décisions déjà prises (ne pas rediscuter)

| Décision | Raison |
|---|---|
| SwiftUI natif, ni Capacitor ni WebView | Règle App Store 4.2 et vraie expérience iOS |
| Monorepo, une seule branche de dev | Une évolution touche le web et iOS dans la même PR |
| Calcul unique en JS au moment du build | Une seule implémentation. La divergence a déjà eu lieu : `scripts/build_stats.py` a une ancienne logique de statut |
| App 100 % hors ligne | L'API actuelle ne fait aucun appel externe : SQLite en lecture seule et calcul pur |
| iOS 17 minimum | `@Observable`, `chartXSelection`, `sensoryFeedback`, `phaseAnimator` |
| Projet Xcode généré par XcodeGen (`ios/project.yml`) | Pas de `.pbxproj` à résoudre lors des merges |
| Aucune valeur personnelle dans le dépôt | Bundle ID et `DEVELOPMENT_TEAM` restent vides ou génériques dans `project.yml` ; chacun les renseigne localement |

## 2. État actuel du dépôt (faits vérifiés)

### Stack
- Front : React 19, Vite 8, Tailwind 4 (`@theme` dans `src/index.css`), Recharts, react-router 7.
- API : `api/prenom.js` (handler au format Vercel, servi en local et en Docker par `scripts/serve-api.js`) avec better-sqlite3, sur `data/prenoms.db` (Git LFS, 89,6 Mo).
- Pipeline de données : `scripts/download_data.sh` puis `scripts/build_db.py`, qui produit `data/prenoms.db`.
- Déploiement : `vercel.json` (`includeFiles: data/prenoms.db`), `Dockerfile` (cibles `build`, `api`, `frontend`), `docker-compose*.yml` (monte `./data/prenoms.db`), `deploy.sh`.
- Node 22 (commit `a17ce06`).

### Schéma de `prenoms.db`
| Table | Lignes | Colonnes |
|---|---|---|
| `naissances` | 676 138 | `prenom TEXT, sexe TEXT ('1'/'2'), annee INTEGER (1900–2024), nombre INTEGER` |
| `survie` | 208 | `annee_naissance, sexe TEXT, taux_survie REAL` |
| `deces_par_an` | 788 255 | `prenom, annee_deces, nombre, somme_ages REAL` |
| `deces_par_age` | 913 863 | `prenom, age_deces, nombre` |
| `elus` | 22 609 | `prenom, niveau, nombre` (niveaux : municipal, intercommunal, departemental, regional, national, europeen) |
| `celebrites` | 1 094 | `prenom, nom_complet, categorie, annee_naissance, annee_deces, age_deces, image` |
| `meta` | 4 | `total_elus=592521, population_france=68000000, current_year=2026, build_date` |

Les prénoms sont des clés **normalisées** : sans accents, en majuscules, traits d'union conservés.

### API : `api/prenom.js`
- `?search=xx` renvoie au plus 8 prénoms : correspondance exacte d'abord, puis tri par total de naissances décroissant.
- `?q=PRENOM` renvoie l'objet de stats, ou une 404 `{error, prenom}`.

Exemple réel, `?q=YVETTE` (tableaux tronqués) :
```json
{"prenom":"YVETTE","vivants":86347,"vivants_h":0,"vivants_f":86347,"total_naissances":203410,
 "deces_par_an":5185,"annee_extinction":2043,"statut":"🟢 Commun","sexe_majoritaire":"F","mixte":false,
 "pic_annee":1930,"pic_naissances":8025,"age_median":82,"age_moyen_deces":80,
 "age_distrib_deces":[{"tranche":"0-9","total":36}, "…", {"tranche":"100+","total":1604}],
 "quotient_pouvoir":0.42,"qp_par_niveau":{"municipal":0.42,"intercommunal":0.41,"departemental":0.19},
 "nb_elus_total":315,
 "courbe":[{"decade":"1900s","naissances":2965,"naissances_h":5,"naissances_f":2960,"vivants":1070}, "… 13 décennies"],
 "celebrites":[]}
```
Champs pouvant valoir `null` : `annee_extinction`, `age_median`, `age_moyen_deces`, `quotient_pouvoir`. Le champ `celebrites` contient au plus 12 éléments, triés par `annee_deces` décroissante.

`?search=yv` renvoie `["YVONNE","YVES","YVETTE","YVON","YVAN","YVELINE","YVANN","YVONNICK"]`.

### Front : ce qu'il faut porter (≈ 2 200 lignes)
`App.jsx` (152 lignes), `Header.jsx` (57, prénom qui tourne), `NavTabs.jsx` (36), `SearchBar.jsx` (113), `ResultCard.jsx` (220, indicateurs), `StatusBadge.jsx` (23), `EasterEgg.jsx` (16), `ExtinctionChart.jsx` (101), `PouvoirMeter.jsx` (55), `PouvoirBreakdown.jsx` (50), `Celebrites.jsx` (138), `Methode.jsx` (71), `ShareCard.jsx` (362, dessin canvas 1200×630 et 1080×1080), `pages/Quiz.jsx` (503), `utils/prenomUtils.js` (50), `utils/easterEggs.js` (72). `Icons.jsx` (154) est remplacé par des SF Symbols.

### Incohérences déjà présentes (à corriger en phase 1)
- `scripts/build_stats.py` est obsolète : il génère `public/prenoms_stats.json`, qui est ignoré par git et que plus rien n'utilise, et sa logique `get_statut` diffère. **À supprimer.**
- Deux palettes coexistent. `index.css` définit `gris-clair #f3f4f6`, alors que `ShareCard.jsx` utilise `grisClair #e5e7eb` ainsi que `ambre #d97706` / `#fef3c7`. Les couleurs du graphique (`#93c5fd`, `#f9a8d4`, `#bbf7d0`, `#16a34a`, `#e5e7eb`) sont écrites en dur.
- **246 célébrités sur 1 094 référencent une image absente** de `public/celebrites` (867 fichiers, 15 Mo). Le web s'en sort aujourd'hui grâce à `onError`. Rejoué en Python, `isPlaceholderImage` ne détecte aucune image grise parmi les fichiers présents.
- Dans `Quiz.jsx`, `makeDeathAgeQuestion` est défini mais jamais utilisé : seul `makeDeathYearQuestion` sert.
- `RevealScreen` retrouve le prénom en découpant le texte de la question (`split(' de ')`). Côté Swift, stocker plutôt le prénom dans le modèle de question.

## 3. Mesures (pré-calcul complet effectué le 21/12/2026)

| | |
|---|---|
| Prénoms | 42 941 |
| Durée | 178 s (handler actuel, appelé une fois par prénom) |
| JSON cumulé | 65,6 Mo (moyenne 1,5 Ko, max 3,8 Ko pour `JEAN-PIERRE`) |
| SQLite avec JSON en clair, table rowid, après `VACUUM` | 89,0 Mo, aucun gain |
| SQLite avec JSON en clair, `WITHOUT ROWID` | **201 Mo, à éviter** (lignes trop grosses pour ce mode) |
| SQLite avec JSON en **DEFLATE brut** (niveau 9) | **18,8 Mo** |
| Taille de l'app estimée | ≈ 19 Mo + 15 Mo de photos + binaire, soit < 50 Mo |

## 4. Pièges connus

### Données et compression
- **Git LFS** : sans `git lfs pull`, `data/prenoms.db` n'est qu'un fichier texte de 133 octets.
- **DEFLATE brut (RFC 1951)**, sans en-tête zlib ni gzip. Sur les plateformes Apple, `NSData.decompressed(using: .zlib)` attend justement ce format. Côté Node, utiliser `zlib.deflateRawSync` / `zlib.inflateRawSync`. **Ne pas utiliser** `deflateSync` (qui ajoute l'en-tête zlib) ni `gzipSync`.
- **Recherche avec LIKE** : `LIKE` est insensible à la casse et interprète `%` et `_`. Échapper la saisie et ajouter `ESCAPE '\'`. Toujours normaliser la saisie avant (NFD, suppression des diacritiques U+0300–U+036F, majuscules, `trim`).

### Sémantique du calcul (déjà reproduite à l'identique si on réutilise le JS)
- `pic_annee` : `Object.entries` parcourt les années par ordre croissant et la comparaison est stricte (`>`). En cas d'égalité, c'est donc la première année qui l'emporte.
- La courbe utilise **toujours** Gompertz, alors que `vivants` et `age_median` utilisent le taux INSEE de la table `survie`, avec Gompertz en repli.
- `CURRENT_YEAR = 2026` est écrit en dur. À lire dans `meta.current_year`.

### Interface
- `ResultCard` calcule `yearsLeft` avec l'année du jour (`new Date()`) et non avec `CURRENT_YEAR`. Garder ce comportement.
- `statut` contient un emoji en préfixe (`"🟢 Commun"`), que `StatusBadge` retire. **Ne pas modifier le JSON** : retirer le préfixe à l'affichage, de la même manière des deux côtés.

### Formatage (à reproduire à l'identique en Swift)
- `formatNumber` utilise `toLocaleString('fr-FR')`, dont le séparateur de milliers est l'**espace fine insécable U+202F**. En Swift, l'imposer explicitement avec `groupingSeparator = "\u{202F}"` : ne pas compter sur la locale de l'appareil. `Math.round` arrondit les demis vers +∞, ce qui revient au même que Swift pour les nombres positifs.
- `titleCase` : `\w` en JS ne couvre que l'ASCII. On ne met en majuscule qu'en début de chaîne ou après `-`, `'` ou un espace.

### Côté Swift
- **Swift Charts** : on peut mêler `BarMark` empilées et `AreaMark` sur un axe X catégoriel (`"1900s"`…). Une seule `chartForegroundStyleScale` relie les noms de séries aux couleurs.
- **`ImageRenderer`** doit tourner sur `@MainActor`. Fixer `scale = 1` pour obtenir exactement 1200×630 ou 1080×1080, et utiliser la police système : on ne bundle pas Inter.
- **Swift 6 en mode strict** : le handle SQLite (`OpaquePointer`) n'est pas `Sendable`. L'encapsuler dans un `actor`. Si la concurrence stricte freine trop au début, passer temporairement `SWIFT_VERSION` à `5`.

## 5. Plan d'exécution

Faire **un commit par étape**, sur la branche de dev. Chaque étape a son critère de fin.

### Phase 1 : mutualisation (le site ne change pas)

**Étape 1. Extraire le calcul dans `shared/stats/`.**
Déplacer `normalize`, `gompertzSurvival`, `computeStats`, `getCelebrites` et `searchPrenoms` dans un module ESM pur, qui reçoit `db` en paramètre. Mettre en cache `survie`, `meta` et les totaux d'élus par niveau. `api/prenom.js` importe ce module.
*Terminé quand* l'API répond à l'identique (voir le script de l'étape 3).

**Étape 2. `scripts/build_app_db.js`, qui produit `data/stats.db`.**
```sql
CREATE TABLE stats (prenom TEXT PRIMARY KEY, total_naissances INTEGER NOT NULL, data BLOB NOT NULL);
CREATE TABLE meta  (key TEXT PRIMARY KEY, value TEXT);
-- meta : schema_version=1, build_date, current_year, source_sha256 (sha256 de prenoms.db)
```
- `data` contient le JSON de la réponse actuelle (sans le champ `prenom`, qui est déjà la clé), compressé avec `deflateRawSync`, niveau 9.
- Dans les célébrités, mettre `image = null` si `public/celebrites/<image>` n'existe pas.
- Pas de `WITHOUT ROWID`, et un `VACUUM` à la fin.
- Script npm : `"build:appdb": "node scripts/build_app_db.js"`.
- Ajouter `data/stats.db filter=lfs diff=lfs merge=lfs -text` à `.gitattributes`.

Le script qui a servi aux mesures (point de départ, à brancher sur `shared/stats/` une fois l'étape 1 faite) :
```js
import Database from 'better-sqlite3'
import zlib from 'node:zlib'
import fs from 'node:fs'
import handler from '../api/prenom.js'   // → remplacer par computeStats depuis shared/stats

const src = new Database('data/prenoms.db', { readonly: true })
const rows = src.prepare('SELECT prenom, SUM(nombre) AS total FROM naissances GROUP BY prenom').all()
fs.rmSync('data/stats.db', { force: true })
const db = new Database('data/stats.db')
db.exec('CREATE TABLE stats (prenom TEXT PRIMARY KEY, total_naissances INTEGER NOT NULL, data BLOB NOT NULL)')
const ins = db.prepare('INSERT INTO stats VALUES (?,?,?)')
db.transaction(() => {
  for (const { prenom, total } of rows) {
    let payload
    handler({ query: { q: prenom } }, { setHeader() {}, status() { return this }, json(d) { payload = d } })
    ins.run(prenom, total, zlib.deflateRawSync(Buffer.from(JSON.stringify(payload)), { level: 9 }))
  }
})()
db.exec('VACUUM'); db.close()
```
*Terminé quand* `stats.db` fait ~19 Mo et contient 42 941 lignes.

**Étape 3. L'API lit `stats.db`.**
- `?q=` fait un `SELECT data`, puis `inflateRawSync` et `JSON.parse`, et renvoie `{prenom, ...data}`.
- `?search=` :
  ```sql
  SELECT prenom FROM stats WHERE prenom LIKE ? || '%' ESCAPE '\'
  ORDER BY (prenom = ?) DESC, total_naissances DESC, prenom LIMIT 8
  ```
- Mettre à jour `vercel.json`, `docker-compose*.yml`, `DB_PATH` et `deploy.sh`.
- Ajouter `scripts/compare_api.js`, qui compare l'ancienne et la nouvelle implémentation sur **les 42 941 prénoms** (égalité profonde, sauf pour `image` quand le fichier est absent) et sur environ 200 requêtes de recherche.

*Terminé quand* il n'y a aucune différence inattendue.

**Étape 4. `shared/content.fr.json`, branché sur le web.**
Il regroupe :
- les easter eggs, **en règles déclaratives** (pas de fonctions JS) ;
- les libellés de statut, du Quotient de Pouvoir, des niveaux de mandat et de longévité ;
- les seuils des sous-titres des indicateurs, et `extinctionUnreliableAfter: 2226` ;
- le texte de la méthode ;
- la configuration du quiz (listes de prénoms, `rounds: 6`, `scoreMax: 1000`, répartition 3/2/1, paliers de `scoreLabel`, écarts des choix) ;
- `samplePrenoms`.

Forme proposée pour les easter eggs :
```json
{"easterEggs": {
  "byPrenom": {
    "YVETTE": {"icon": "🚨", "message": "Alerte espèce en danger critique.", "blink": true},
    "JEAN-MARIE": {"icon": "🏛️", "when": {"field": "quotient_pouvoir", "op": ">", "value": 3}, "message": "Le Sénat apprécie ce prénom."},
    "MARINE": null
  },
  "generic": [
    {"all": [{"field": "vivants", "op": "<", "value": 1000}, {"field": "vivants", "op": ">", "value": 0}], "icon": "🆘", "message": "Prénom en voie d'extinction — signalez-le à l'INSEE."},
    {"all": [{"field": "vivants", "op": ">", "value": 100000}, {"field": "nb_elus_total", "op": "==", "value": 0}], "icon": "😶", "message": "{vivants}+ vivants, 0 élu. La République ne vous a pas encore trouvés."},
    {"all": [{"field": "pic_annee", "op": ">=", "value": 2015}], "icon": "👶", "message": "Il est trop tôt pour s'inquiéter. Revenez en 2090."}
  ]}}
```
Respecter l'ordre d'évaluation de `getEasterEgg` : si le prénom a son propre easter egg, les règles génériques ne s'appliquent pas. `MARINE: null` signifie « pas d'easter egg, et pas de règle générique non plus ».

*Terminé quand* le rendu web est identique (comparer des captures sur 5 prénoms).

**Étape 5. `shared/tokens.json` et `scripts/gen_tokens.js`.**
- Trancher entre les deux gris (le choix est à faire).
- Le script génère le bloc `@theme` (dans un fichier CSS importé par `index.css`) et `ios/CombienIlReste/Theme.generated.swift`.
- `ShareCard` et `ExtinctionChart` lisent ces couleurs.

**Étape 6. Fixtures : `shared/fixtures/` et `scripts/gen_fixtures.js`.**
- `stats/<PRENOM>.json` pour environ 20 prénoms : JEAN, MARIE, YVETTE, KEVIN, CLAUDE, JEAN-MARIE, MARINE, NAPOLEON, JESUS, JADE, GERARD, CAMILLE (mixte), un prénom avec moins de 1 000 vivants, un prénom à plus de 100 000 vivants sans élu, un prénom avec `pic_annee >= 2015`, un prénom avec plus de 6 célébrités, un prénom sans célébrité, un prénom avec `annee_extinction > 2226`, un prénom avec `annee_extinction` à `null`.
- `search.json` (avec accents, minuscules, trait d'union, `%`, `_`), `easter_eggs.json`, `quiz_score.json` (cas 0, ×1, ×10, ×100, ÷10), `format.json` (`formatNumber`, `titleCase`).
- Tests web avec `node:test` (`npm test`), sans nouvelle dépendance.

**Étape 7. Ménage.**
Supprimer `scripts/build_stats.py`. Dans le README, documenter la nouvelle architecture et la commande `npm run build:appdb` à lancer après `build:db`.

### Phase 2 : app iOS

**Étape 8. Squelette.**
```
ios/
├── project.yml
├── CombienKit/               # Package.swift (iOS 17, macOS 14 pour pouvoir lancer `swift test` sur le Mac)
│   ├── Sources/CombienKit/   # StatsStore (actor SQLite), modèles Codable, Content, Formatters, QuizEngine
│   └── Tests/CombienKitTests/
├── CombienIlReste/           # App, Views/, Theme.generated.swift, PrivacyInfo.xcprivacy, Assets.xcassets
└── CombienWidget/
```
Exemple de `project.yml` :
```yaml
name: CombienIlReste
options:
  bundleIdPrefix: com.example        # à surcharger localement
  deploymentTarget: { iOS: "17.0" }
packages:
  CombienKit: { path: CombienKit }
settings:
  base: { SWIFT_VERSION: "6.0", DEVELOPMENT_TEAM: "", MARKETING_VERSION: "1.0.0", CURRENT_PROJECT_VERSION: "1" }
targets:
  CombienIlReste:
    type: application
    platform: iOS
    sources:
      - CombienIlReste
      - { path: ../data/stats.db, buildPhase: resources }
      - { path: ../shared/content.fr.json, buildPhase: resources }
      - { path: ../public/celebrites, type: folder, buildPhase: resources }
    dependencies: [ { package: CombienKit }, { target: CombienWidget } ]
    preBuildScripts:
      - name: Vérifier stats.db
        basedOnDependencyAnalysis: false
        script: |
          DB="${SRCROOT}/../data/stats.db"
          if [ ! -f "$DB" ] || [ "$(stat -f%z "$DB")" -lt 1000000 ]; then
            echo "error: data/stats.db absent ou pointeur LFS → git lfs pull (ou npm run build:appdb)"; exit 1
          fi
    info:
      path: CombienIlReste/Info.plist
      properties:
        CFBundleDisplayName: "Combien il en reste ?"
        UILaunchScreen: {}
        UIUserInterfaceStyle: Light          # provisoire : décider du mode sombre
        ITSAppUsesNonExemptEncryption: false
        CFBundleURLTypes: [ { CFBundleURLSchemes: [combien] } ]
  CombienWidget:
    type: app-extension
    platform: iOS
    sources: [ CombienWidget ]
    dependencies: [ { package: CombienKit } ]
    info:
      path: CombienWidget/Info.plist
      properties:
        NSExtension: { NSExtensionPointIdentifier: com.apple.widgetkit-extension }
```
*Terminé quand* `xcodegen generate` passe, l'app se lance sur le simulateur et `swift test` passe dans `ios/CombienKit`.

**Étape 9. `CombienKit`.**
- `StatsStore` est un `actor`. Il ouvre la base avec `sqlite3_open_v2("file:\(path)?immutable=1", &db, SQLITE_OPEN_READONLY | SQLITE_OPEN_URI, nil)`, puis expose `stats(for:) async throws -> PrenomStats?` et `search(_:) async -> [String]`. Il décompresse avec `(data as NSData).decompressed(using: .zlib)` et décode avec `JSONDecoder` en `.convertFromSnakeCase`.
- `PrenomStats` : modèles `Codable` (voir l'exemple JSON au §2). `qpParNiveau` est un `[String: Double]`.
- `Content` : décodage de `content.fr.json`, et évaluation des règles d'easter eggs.
- `Formatters` : `formatNumber` (U+202F imposé), `titleCase`, `normalize`, `statusLabel` (retrait de l'emoji).
- `QuizEngine` : générateur aléatoire injectable (pour des tests déterministes), `computeScore`, `scoreLabel`, `yearChoices`, construction des 6 questions. Les données sont locales, donc les questions se construisent instantanément.
- Tests sur `../../shared/fixtures`.

*Terminé quand* les 20 fixtures de stats se décodent, et que recherche, easter eggs, score et formatage sont conformes.

**Étape 10. Écrans.**

| Web | SwiftUI |
|---|---|
| `NavTabs` | `TabView` : Consulter (`magnifyingglass`), Quiz (`target`) |
| `Header` | titre et prénom qui tourne toutes les 2,5 s (transition opacité + décalage) |
| `SearchBar` | `.searchable` et `.searchSuggestions`, attente de 150 ms, validation de la saisie libre |
| `ResultCard` | `ScrollView` ; indicateurs en `LazyVGrid` (2 colonnes, 3 sur iPad) ; mêmes règles d'affichage que `buildKpis` |
| `StatusBadge`, `EasterEgg` | capsule ; `blink` remplacé par une pulsation via `phaseAnimator` |
| `ExtinctionChart` | `BarMark` empilées H/F ou barre unique (si `mixte` et données H et F présentes), `AreaMark` + `LineMark` en `.monotone`, info-bulle via `chartXSelection` + `RuleMark`, axe Y en « k », légende si mixte, et la ligne « Pic : … · Extinction … » |
| `PouvoirMeter`, `PouvoirBreakdown` | barres personnalisées, mêmes seuils (via `Content`) |
| `Celebrites` | photo ronde 40 pt chargée depuis `Bundle.main` (`celebrites/<image>`), initiale si `nil`, 6 visibles puis « + N autres », libellé de longévité |
| `Methode` | `.sheet` |
| `ShareCard` | vue rendue par `ImageRenderer` en paysage 1200×630 et carré 1080×1080, `ShareLink` (propose aussi « Enregistrer l'image ») et « Copier » (`UIPasteboard.general.image`) |
| `Quiz` | machine à états `@Observable` (setup → round → reveal → final), clavier `.numberPad`, grille de 4 choix, `sensoryFeedback(.success/.error)`, classement final |

**Étape 11. Fonctions natives.**
- **Widget « Prénom du jour »**, petit et moyen format. Il choisit un prénom selon la date, dans un petit `shared/widget.json` (environ 365 entrées : prénom, vivants, statut, extinction) généré à l'étape 2. Ne pas embarquer `stats.db` dans l'extension.
- Liens profonds `combien://prenom/GERARD` (`onOpenURL`). Le widget ouvre la fiche du prénom.
- Dynamic Type, VoiceOver (`accessibilityChartDescriptor` pour le graphique), mise en page iPad.

**Étape 12. Publication.**
- **Point bloquant :** vérifier la provenance et la licence des photos (`data/celebrities/images_celebrites_francaises.zip`). À défaut, publier sans photos, avec les initiales seulement.
- `PrivacyInfo.xcprivacy` : aucun suivi, aucune donnée collectée, aucune API à justifier.
- Icône 1024 px, captures iPhone 6,9″ et iPad 13″, classification d'âge, description (ton humoristique sur la mort et des personnes réelles décédées : rédiger avec soin).

## 6. Critères d'acceptation globaux
- Les réponses de l'API web sont identiques avant et après pour les 42 941 prénoms (hors `image` absente).
- Plus aucun calcul statistique hors de `shared/stats/`.
- Textes, seuils et couleurs ne sont définis qu'à un seul endroit.
- Le web (`npm test`) et iOS (`swift test`) passent sur les **mêmes** fixtures.
- L'app iOS fonctionne en mode avion : recherche, fiche, partage, quiz et widget.
- L'app installée fait moins de 60 Mo.

## 7. Questions ouvertes (à trancher en cours de route)
1. Quel gris garder : `#f3f4f6` ou `#e5e7eb` ?
2. Mode sombre dès la v1, ou mode clair imposé ?
3. Universal Links vers le site (il faut publier `apple-app-site-association` sur le domaine) ?
4. Photos : licence confirmée, ou v1 sans photos ?

## 8. Prompt de démarrage pour Claude Code

> Lis `docs/PORTAGE_IOS.md` et l'issue #2 (`gh api repos/bmatge/combien-il-reste/issues/2`). Vérifie d'abord que `data/prenoms.db` n'est pas un pointeur LFS (sinon `git lfs pull`), puis lance `npm ci`. Enchaîne les étapes de la phase 1 dans l'ordre, avec un commit par étape, et montre-moi le résultat de `scripts/compare_api.js` avant de passer à l'étape 4. Arrête-toi avant la phase 2 pour me poser les questions ouvertes du §7.
