# Rapport : projet Flutter MiniShop

> Dépôt : https://github.com/HsanAchour/Projet-mobile-flutter- (branche `main`, commit `a9ead30` « Publish MiniShop Flutter project »)
> Module : Développement mobile, 3BI (IHEC). Source du TP : livre interactif, chapitre « Ateliers MiniShop (TP 1 à 3) ».
> Rapport rédigé le 14/12/2026 à partir de la lecture du code. 
> **Mise à jour du 15/12/2026** : les sections 1 à 8 décrivent le projet **tel que reçu**. Les corrections et l'assistant amélioré sont dans les sections [9](#9-réglage-de-lassistant-ia--le-rag-15122026) et [10](#10-défauts-trouvés-pendant-le-parcours-et-corrections).

---

## Sommaire

1. [Le TP d'origine (TP 1 à 3)](#1-le-tp-dorigine-tp-1-à-3)
2. [Vue d'ensemble du projet final](#2-vue-densemble-du-projet-final)
3. [Ce qui a été ajouté, et comment](#3-ce-qui-a-été-ajouté-et-comment)
4. [Architecture du code](#4-architecture-du-code)
5. [Configuration et exécution](#5-configuration-et-exécution)
6. [Tests](#6-tests)
7. [Points d'attention et limites](#7-points-dattention-et-limites)
8. [Tableau récapitulatif TP → projet](#8-tableau-récapitulatif-tp--projet)
9. [Réglage de l'assistant IA : le RAG](#9-réglage-de-lassistant-ia--le-rag-15122026)
10. [Défauts trouvés et corrections](#10-défauts-trouvés-pendant-le-parcours-et-corrections)

---

## 1. Le TP d'origine (TP 1 à 3)

MiniShop est le fil rouge des ateliers du module. Une petite boutique en ligne, couleur **teal**, construite pas à pas en trois TP.

### TP 1 : le premier écran
- **Objectifs** : `MaterialApp`, `Scaffold`, `AppBar` ; mise en page avec `Column`, `Row`, `SizedBox` ; décoration d'un `Container` avec `BoxDecoration` ; premier widget réutilisable (`ProductCard`) ; premier `StatefulWidget` avec `setState()` (`FavoriteButton`, le cœur qui passe du gris au rouge).
- **Écran** : fond `Colors.grey[200]`, AppBar teal avec titre blanc et icône panier dans `actions`, bannière promo « -20 % », trois `ProductCard` séparées par des `SizedBox(height: 12)`.
- **Règle** : une classe par fichier, écrans dans `screens/`, composants dans `widgets/`.
- **Expérience** : différence entre hot reload (`r`, l'état est conservé) et hot restart (`R`, l'état est réinitialisé).

### TP 2 : le modèle de données
- **Objectifs** : classe `Product` avec attributs `final`, constructeur nommé et getters ; null safety (`double?`, `??`, `?.`) ; boucles `for-in`, `switch`, ternaire ; séparation `models/`, `data/`, `utils/`.
- `Product` : `rating` nullable, `stock` à 0 par défaut, `thumbnail` optionnel ; getters `inStock` et `formattedPrice` (« 12.50 DT »).
- `utils/catalog_utils.dart` : `byCategory`, `averagePrice`, `cheapest`, `categories`.
- `playground.dart` : petit programme console qui affiche des statistiques sur les produits (il est encore dans le dépôt : `bin/Hassen_Achour/playground.dart`).

### TP 3 : listes, filtres et navigation
- **Grille** avec `GridView.builder` et un widget `ProductTile` (`InkWell`, `onTap` de type `VoidCallback`).
- **Filtres par catégorie** : `HomeScreen` devient Stateful avec `String? selectedCategory` (null = toutes) et une `ListView` horizontale de `ChoiceChip`.
- **Écran de détail** `ProductDetailScreen(product: product)` ouvert avec `Navigator.push` et `MaterialPageRoute`.
- **Bouton « Ajouter au panier »** : `onPressed: product.inStock ? () {...SnackBar...} : null` (null grise le bouton).
- Nouveaux widgets : `ProductImage` (avec `iconForCategory`) et `RatingStars`.
- **Structure de `lib/` à la fin du TP 3** : `main.dart`, `models/product.dart`, `data/products_data.dart` (6 produits), `utils/catalog_utils.dart`, `screens/home_screen.dart`, `screens/product_detail_screen.dart`, `widgets/favorite_button.dart`, `product_image.dart`, `rating_stars.dart`, `product_tile.dart`.

Les captures de cet état « fin du TP 3 » sont dans `captures_tp3/` (grille, filtre Laptops, détail, SnackBar, bouton grisé).

> À la fin du TP 3, le panier n'existe pas vraiment : le bouton n'affiche qu'une SnackBar, et les données sont 6 produits écrits en dur.

---

## 2. Vue d'ensemble du projet final

Ton ami a transformé l'exercice en **application e-commerce complète** :

| | Fin du TP 3 | Projet final |
|---|---|---|
| Fichiers Dart dans `lib/` | ~10 | **41** (~5 000 lignes) |
| Produits | 6 en dur | **100 via une API HTTP**, repli local (10 produits) |
| Écrans | 2 | **10** (4 onglets + détail, paiement, confirmation, assistants) |
| Gestion d'état | `setState` | **Provider** (6 `ChangeNotifier`) |
| Persistance | aucune | panier, favoris, commandes, thème |
| Tests | 0 | **20 tests** (unitaires + widget) |
| Extra | | Assistant IA **Gemini** agentique + **voix** |

Navigation principale (`MainShell`) : une `NavigationBar` Material 3 à 4 onglets, **Boutique**, **Favoris**, **Panier**, **Profil**, avec des badges de compteur sur Favoris et Panier. Les onglets sont dans un `IndexedStack`, donc chaque onglet garde son état (scroll, recherche) quand on passe à un autre.

---

## 3. Ce qui a été ajouté, et comment

### 3.1 Catalogue en ligne (API REST)
- **Fichier** : `lib/services/product_service.dart`
- **Comment** : requête `GET` avec le package `http` vers `https://dummyjson.com/products?limit=100&select=...`, délai maximal 8 s. Le JSON est décodé (`jsonDecode`) puis transformé en `Product` via la nouvelle factory `Product.fromJson`.
- Les prix de l'API sont en USD : ils sont **convertis en DT** (×3, constante `usdToDt`).
- **Mode hors ligne** : n'importe quelle erreur (pas de réseau, timeout, code ≠ 200, liste vide) bascule sur `data/products_data.dart`. L'enum `CatalogSource { api, local }` permet à l'interface d'indiquer qu'on est hors ligne.
- Le modèle `Product` a été enrichi : `brand`, `discountPercentage`, `images`, getters `lowStock` (stock ≤ 5), `hasDiscount` (≥ 5 %), `oldPrice` (prix barré), `copyWith`, `toJson`.

### 3.2 Gestion d'état avec Provider
- **Package** : `provider`. Dans `main.dart`, un `MultiProvider` déclare 6 `ChangeNotifierProvider` :

| Provider | Rôle |
|---|---|
| `CatalogProvider` | chargement des produits, catégorie choisie, recherche, tri, décrément du stock |
| `CartProvider` | panier, quantités, code promo |
| `FavoritesProvider` | ensemble des ids favoris |
| `OrdersProvider` | historique des commandes, points fidélité, statistiques |
| `ThemeProvider` | clair / sombre / système |
| `AiAssistantProvider` | conversation et boucle agentique avec Gemini |

- Les écrans lisent l'état avec `context.watch`, `context.read` et `context.select` (dans `MainShell`, `select` ne reconstruit la barre que si le nombre d'articles change).
- Cela remplace le `setState` local du TP : le filtre de catégorie du TP 3 vit maintenant dans `CatalogProvider`.
- Le constructeur de `MyApp` accepte un `StorageService`, un `ProductService` et un `GeminiService` optionnels : c'est de l'**injection de dépendances**, qui permet aux tests de remplacer le réseau et le disque par des faux.

### 3.3 Panier réel
- **Fichiers** : `providers/cart_provider.dart`, `screens/cart_screen.dart`, `utils/pricing.dart`, `widgets/quantity_selector.dart`
- `Map<int, CartItem>` indexée par id produit.
- **Règle métier** : la quantité ne dépasse **jamais** le stock. `add()` renvoie un `AddResult` (`added`, `outOfStock`, `stockLimitReached`) que l'interface transforme en message.
- **Suppression par glissement** (`Dismissible`) avec bouton **« Annuler »** dans la SnackBar (`SnackBarAction` → `restore()`).
- **Codes promo** : `IHEC10` (-10 %), `BIENVENUE` (-5 %), `FLUTTER20` (-20 %), insensibles à la casse.
- **Livraison** : 7 DT, **offerte dès 300 DT**, avec une `LinearProgressIndicator` qui montre ce qu'il reste pour l'atteindre.
- `OrderSummary.compute` calcule le sous-total, puis la remise promo, puis la remise fidélité **sur le montant restant**, puis la livraison. C'est une fonction pure, donc facile à tester.

### 3.4 Persistance locale, sans plugin
- **Fichiers** : `services/storage_service.dart`, `storage_backend_io.dart`, `storage_backend_web.dart`
- Ton ami n'a **pas** utilisé `shared_preferences`. Il a utilisé un **import conditionnel** Dart :
  ```dart
  import 'storage_backend_io.dart'
      if (dart.library.js_interop) 'storage_backend_web.dart' as backend;
  ```
  - **Web** : `window.localStorage` (package `web`).
  - **Android / desktop** : un fichier `minishop_<clé>.json` par clé. Sur Android, il remonte depuis le dossier temporaire jusqu'au dossier privé `files/` de l'app, qui est conservé entre deux lancements.
- Ce qui est sauvegardé : `cart`, `favorites`, `orders`, `theme`.
- Un JSON corrompu est ignoré (on repart de zéro), et une erreur d'écriture ne bloque pas l'app.
- `MemoryStorageService` : une version en mémoire utilisée par les tests.

### 3.5 Recherche, tri et filtres
- **Fichiers** : `utils/catalog_utils.dart`, `screens/home_screen.dart`
- `SearchBar` Material 3 (recherche dans le titre, la marque et la catégorie).
- **5 tris** (`SortOption`) : pertinence, prix croissant, prix décroissant, note, nom.
- Les `ChoiceChip` de catégorie du TP 3 sont gardées. `visibleProducts` = catégorie ∩ recherche, puis tri.
- `RefreshIndicator` : tirer vers le bas recharge le catalogue.
- `categoryLabel()` traduit les catégories de l'API en français (« home-decoration » → « Décoration »).

### 3.6 Fiche produit enrichie et recommandations
- **Fichier** : `screens/product_detail_screen.dart`
- Image avec **animation Hero** depuis la grille, prix barré si promo, badges **« Plus que N »** / **« Rupture »**, sélecteur de quantité.
- Le bouton garde le principe du TP 3 (`onPressed: null` pour griser), mais il tient aussi compte de ce qui est **déjà dans le panier**.
- **« Vous aimerez aussi »** (`recommendations()` dans `catalog_utils.dart`) : score = +3 si même catégorie, jusqu'à +2 si prix proche, + note/5, +1 si la catégorie fait partie des favoris. Le produit lui-même et les ruptures sont exclus.

### 3.7 Paiement simulé et gestion du stock
- **Fichiers** : `screens/checkout_screen.dart`, `screens/order_success_screen.dart`, `models/order.dart`
- `Form` avec validateurs : nom (≥ 3 caractères), téléphone (**8 chiffres**, format tunisien, `RegExp(r'^\d{8}$')`), adresse (≥ 8 caractères). Les erreurs se mettent à jour pendant la saisie après une première tentative.
- **3 modes de paiement**, tous simulés : aucune donnée bancaire n'est saisie.
- Un `Future.delayed` simule l'« appel bancaire ». Puis : vérification finale du stock → `OrdersProvider.placeOrder()` → `CatalogProvider.decrementStock()` (le **stock baisse réellement**) → panier vidé.
- Écran de confirmation animé (`TweenAnimationBuilder`) avec les points gagnés et un éventuel **passage de niveau**.

### 3.8 Club fidélité (idée originale)
- **Fichier** : `utils/loyalty.dart`
- **1 point par tranche de 10 DT payés.**
- Niveaux (enum `LoyaltyTier` + extension) : **Bronze** (0 pt, 0 %), **Argent** (100 pts, **-5 %**), **Or** (300 pts, **-10 %**). La remise est appliquée automatiquement au paiement.
- `progressToNextTier()` alimente la barre de progression du profil.

### 3.9 Assistant d'achat par budget (idée originale, sans IA)
- **Fichiers** : `utils/shopping_assistant.dart`, `screens/assistant_sheet.dart` (`showModalBottomSheet`)
- L'utilisateur choisit un **budget** (`Slider`), une catégorie facultative (`ChoiceChip`) et un **objectif** (`SegmentedButton`) : « meilleures notes » ou « le plus d'articles ».
- **Algorithme glouton**, une variante du problème du sac à dos :
  1. garder les produits en stock, de la bonne catégorie, moins chers que le budget ;
  2. les trier par note, ou par rapport **note / prix** ;
  3. les ajouter tant que le budget le permet, au maximum 2 par catégorie pour varier.
- Un bouton ajoute tout le panier proposé d'un coup.

### 3.10 Profil et tableau de bord
- **Fichier** : `screens/profile_screen.dart`
- Carte fidélité (niveau, points, progression).
- **KPI** calculés par `OrdersProvider` : total dépensé, panier moyen, articles achetés, économies réalisées, dépenses par catégorie.
- Historique des commandes et réglage du thème (clair / sombre / système, `SegmentedButton`).

### 3.11 Interface et animations
- **Material 3** avec `ColorScheme.fromSeed(seedColor: Colors.teal)`, un thème clair et un thème sombre générés tous les deux.
- Transition de page `FadeForwardsPageTransitionsBuilder` sur toutes les plateformes.
- Apparition des cartes de la grille en fondu et glissement, **décalée selon l'index** (`TweenAnimationBuilder`).
- `EmptyState` : un écran vide illustré pour un panier ou des favoris vides.

### 3.12 Assistant IA agentique « Mini » (Gemini), l'ajout principal
**Fichiers** : `services/gemini_service.dart`, `services/shop_agent_tools.dart`, `providers/ai_assistant_provider.dart`, `screens/ai_assistant_screen.dart`, `models/chat_message.dart`

**a) Client Gemini (sans SDK)**
- Un simple `POST` JSON vers `https://generativelanguage.googleapis.com/v1beta/models/<modèle>:generateContent`.
- Modèle par défaut : `gemini-2.5-flash`, température 0.4, 1 024 tokens maximum.
- La **clé n'est jamais dans le code**. Elle est lue à la compilation par `String.fromEnvironment('GEMINI_API_KEY')`, fournie avec `--dart-define`, et envoyée dans l'en-tête `x-goog-api-key` (jamais dans l'URL).

**b) Function calling : 12 outils** (`ShopAgentTools.declarations`, au format OpenAPI)

| Outil | Action dans l'app |
|---|---|
| `search_products` | recherche avec filtres prix, note, catégorie et tri |
| `list_categories` | liste des catégories |
| `get_product_details` | détail d'un produit |
| `compare_products` | comparaison (le moins cher, le mieux noté) |
| `recommend_similar` | produits similaires |
| `suggest_bundle_for_budget` | réutilise l'algorithme glouton du §3.9 |
| `add_to_cart` / `remove_from_cart` | modifie **vraiment** le panier, en respectant le stock |
| `view_cart` / `view_favorites` | lecture du panier et des favoris |
| `toggle_favorite` | ajoute ou retire un favori |
| `get_loyalty_status` | points et niveau |

Les outils passent par les **providers existants** : quand l'IA ajoute un article, le badge du panier se met à jour comme si l'utilisateur l'avait fait.

**c) Boucle agentique** (`AiAssistantProvider.send`)
1. On envoie à Gemini l'historique et la liste des outils.
2. Si Gemini demande des appels de fonction, on les exécute dans l'app et on lui renvoie les résultats (`functionResponse`).
3. On recommence jusqu'à obtenir une réponse texte, au maximum **6 tours** (`maxSteps`).
4. Les actions s'affichent **en direct** pendant que l'agent travaille. Les produits renvoyés par les outils s'affichent sous forme de **cartes cliquables** (8 au maximum).
5. En cas d'erreur, le tour est retiré de l'historique pour pouvoir réessayer proprement. Les messages sont adaptés au code HTTP (400/401/403 clé refusée, 404 modèle introuvable, 429 quota dépassé).

**d) Instruction système** (le « prompt » de l'agent)
- Répondre **dans la langue de l'utilisateur** : français, anglais, arabe standard, **tunisien en arabe ou en arabizi** (« 3aslema, n7eb telifoun »).
- **Périmètre strict** : uniquement la boutique. Pour tout autre sujet, un refus poli en une phrase.
- Ne jamais inventer de produit ni de prix, toujours passer par les outils.
- Ne modifier le panier que sur demande explicite. Ne jamais payer : la commande se finalise dans l'onglet Panier.
- Les règles de la boutique (livraison, codes promo, fidélité, catégories) sont **injectées dynamiquement** depuis les constantes du code, donc elles restent toujours à jour.

**e) Voix, sans plugin**
- `services/voice_service.dart` avec, encore une fois, un **import conditionnel** :
  - **Android** : un `MethodChannel('minishop/voice')` vers du code **Kotlin** écrit à la main dans `android/app/src/main/kotlin/com/example/minishop/MainActivity.kt`. `RecognizerIntent` pour la dictée, `TextToSpeech` pour la lecture, avec repli sur l'arabe standard si l'arabe tunisien (`ar-TN`) n'est pas installé.
  - **Web** : la **Web Speech API** du navigateur (`SpeechRecognition`, `speechSynthesis`) via `dart:js_interop`.
- Langues de dictée : `fr-FR`, `ar-TN`, `en-US`. La langue de lecture est **devinée** d'après le texte (`guessSpeechLocale`). Le markdown est retiré avant la lecture.
- `AndroidManifest.xml` : permission `INTERNET` et bloc `<queries>` pour `RECOGNIZE_SPEECH` et `TTS_SERVICE` (obligatoire depuis Android 11 pour trouver ces services).
- L'affichage du texte arabe de droite à gauche était annoncé dans le code, mais pas réalisé (corrigé, voir §9.4).

**f) Sans clé** : l'app fonctionne normalement, et l'écran de l'assistant affiche un message de configuration au lieu de planter (testé).

### 3.13 Livrables annexes
- `captures_projet/` : 23 captures de l'app (accueil, détail, panier, paiement, profil, thème sombre, IA…).
- `presentation/index.html` : une présentation web du projet (images en `.webp`). Ouvre-la dans un navigateur.
- `run_gemini.ps1` : script PowerShell de lancement avec la clé.
- `README.md` : résumé du projet.

---

## 4. Architecture du code

```
lib/
├── main.dart                 MultiProvider + thèmes clair/sombre + MainShell
├── models/                   classes de données immuables (fromJson / toJson)
│   ├── product.dart          (TP 2, enrichi)
│   ├── cart_item.dart  order.dart  chat_message.dart
├── data/products_data.dart   produits de secours hors ligne
├── services/                 accès au monde extérieur
│   ├── product_service.dart          HTTP dummyjson
│   ├── storage_service.dart (+ _io / _web)   persistance
│   ├── gemini_service.dart           API Gemini REST
│   ├── shop_agent_tools.dart         les 12 outils de l'agent
│   └── voice_service.dart (+ _io / _web)     voix
├── providers/                état de l'app (ChangeNotifier)
├── screens/                  10 écrans
├── widgets/                  product_tile, product_image (Hero), rating_stars,
│                             favorite_button, quantity_selector, empty_state
└── utils/                    fonctions PURES, testables sans interface :
    catalog_utils, pricing, loyalty, shopping_assistant
```

**Principe** : interface (`screens/`, `widgets/`) → état (`providers/`) → logique pure (`utils/`) et accès externes (`services/`). C'est l'« étape 2 » d'organisation vue dans le cours (`screens/`, `widgets/`, `models/`), complétée par `services/` et `providers/`.

**Dépendances** (`pubspec.yaml`) : `provider`, `http`, `web`, `cupertino_icons`. Aucun plugin natif : la persistance et la voix sont faites à la main.

---

## 5. Configuration et exécution

### 5.1 Prérequis
- **Flutter SDK** avec **Dart ≥ 3.13.5** (`environment: sdk: ^3.13.5`). Sur ta machine : Flutter 3.47.7 / Dart 3.13.5, c'est compatible.
- **Android Studio** + un émulateur (tu as déjà `Pixel_8a`), ou un téléphone Android en mode débogage USB.
- Facultatif : **Edge ou Chrome** pour la version web, et une **clé API Gemini** pour l'assistant IA.
- Vérifier l'installation :
  ```powershell
  flutter doctor
  ```

### 5.2 Récupérer le projet
Déjà fait dans `devmobile/projet`. Pour récupérer plus tard les mises à jour de ton ami :
```powershell
git pull origin main
```

### 5.3 Installer les dépendances
```powershell
flutter pub get
```

### 5.4 Lancer sans l'IA (le plus simple)
```powershell
flutter emulators --launch Pixel_8a
```
```powershell
flutter run
```
S'il y a plusieurs appareils : `flutter devices`, puis `flutter run -d <id>` (par exemple `-d emulator-5554`, `-d edge`, `-d chrome`, `-d windows`).

Pendant l'exécution : `r` = hot reload, `R` = hot restart, `q` = quitter (cf. l'expérience du TP 1).

### 5.5 Lancer avec l'assistant IA Gemini
1. Crée une clé gratuite sur https://aistudio.google.com/apikey.
2. Dans le terminal (PowerShell), à la racine du projet :
   ```powershell
   $env:GEMINI_API_KEY = "ta-cle"
   ```
   ```powershell
   .\run_gemini.ps1
   ```
   Le script lance `flutter run -d emulator-5554 --dart-define=GEMINI_API_KEY=...`. Options :
   ```powershell
   .\run_gemini.ps1 -Device edge -Model gemini-3.5-flash
   ```
3. Sans le script :
   ```powershell
   flutter run --dart-define=GEMINI_API_KEY=ta-cle
   ```
- Si PowerShell refuse d'exécuter le script (politique d'exécution) :
  ```powershell
  powershell -ExecutionPolicy Bypass -File .\run_gemini.ps1
  ```
- La variable `$env:` ne vaut que pour le terminal ouvert : il faut la redéfinir dans chaque nouveau terminal.
- **Ne commite jamais ta clé.**

### 5.6 Tester les fonctionnalités clés (scénario de démo)
1. Boutique : recherche « phone », tri par prix, filtre par catégorie.
2. Ouvrir un produit (animation Hero), voir « Vous aimerez aussi », ajouter 2 unités.
3. Bouton assistant budget : 500 DT, « le plus d'articles », tout ajouter.
4. Panier : code `FLUTTER20`, glisser une ligne pour la supprimer puis « Annuler ».
5. Paiement : téléphone à 8 chiffres, valider. Retourner sur le produit : le stock a baissé.
6. Profil : points, niveau, KPI, passage en thème sombre.
7. Fermer puis relancer l'app : panier, favoris et commandes sont conservés.
8. (avec la clé) Assistant IA : « 3aslema, n7eb telifoun b9al men 1500 DT » ou « Ajoute le parfum le mieux noté au panier », puis vérifier le badge du panier. Tester le micro.

### 5.7 Autres commandes utiles
| Commande | Rôle |
|---|---|
| `flutter test` | lance les 54 tests |
| `flutter analyze` | analyse statique (lints) |
| `dart run bin/Hassen_Achour/playground.dart` | programme console du TP 2 |
| `flutter build apk` | APK pour tester sur un téléphone (ajouter `--dart-define=GEMINI_API_KEY=...` pour l'IA) |
| `flutter clean` | en cas de souci de compilation, puis `flutter pub get` |

---

## 6. Tests

`flutter test` : **20 tests, tous réussis** sur ta machine.

- `test/widget_test.dart` (7) : le panier ne dépasse jamais le stock ; récapitulatif promo + fidélité + livraison ; niveaux de fidélité ; recherche et tri ; l'assistant respecte le budget et ignore les ruptures ; les recommandations n'incluent jamais le produit lui-même ; **test de widget** de l'accueil (grille, favoris, navigation).
- `test/shop_agent_tools_test.dart` (7) : noms d'outils uniques, chacun avec un exécuteur ; tri et limite ; id inconnu → erreur sans planter ; comparaison cohérente ; le panier proposé ne dépasse jamais le budget ; arguments JSON envoyés sous forme de texte acceptés.
- `test/ai_assistant_test.dart` (6) : boucle agentique complète avec un **faux client HTTP** (appel d'outil puis réponse) ; aucun appel réseau sans clé ; erreur 429 → message de quota et tour annulé ; langue de lecture devinée.

Tous les tests tournent **sans réseau ni clé**, grâce à l'injection de dépendances (`MemoryStorageService`, faux `http.Client`).

---

## 7. Points d'attention et limites

- **Taux de change fixe** (1 USD = 3 DT) : approximatif. Les produits de l'API ont des titres en anglais.
- **Paiement 100 % simulé** : pas de vraie banque, ce qui est voulu.
- Le **stock décrémenté** n'est pas sauvegardé côté catalogue : au rechargement depuis l'API, le stock d'origine revient (pas de serveur).
- **Clé Gemini et APK** : une valeur passée par `--dart-define` est intégrée au binaire, donc récupérable dans un APK distribué. C'est acceptable pour un projet d'école, mais en production il faudrait passer par un serveur intermédiaire.
- **Voix** : sur Android, il faut un service de reconnaissance vocale (Google) sur l'émulateur ou le téléphone. Sur le web, la dictée marche dans Edge et Chrome, mais pas dans Firefox. Sur Windows desktop, la voix n'est pas supportée.
- `flutter analyze` signale 5 remarques **mineures** : des `print` dans le `playground.dart` du TP 2. C'est normal pour un programme console.
- Le `.gitignore` exclut `.idea/` et `*.iml` : ouvre le dossier dans VS Code ou Android Studio, la configuration sera recréée.

---

## 8. Tableau récapitulatif TP → projet

| Notion du TP | Où on la retrouve, et comment elle a évolué |
|---|---|
| `Scaffold` / `AppBar` teal (TP 1) | thème Material 3 généré depuis `Colors.teal`, clair et sombre |
| `FavoriteButton` + `setState` (TP 1) | `FavoritesProvider` partagé et persistant, onglet Favoris avec badge |
| `ProductCard` (TP 1) | remplacé par `ProductTile` (TP 3), enrichi de badges promo et stock |
| Classe `Product` (TP 2) | + `fromJson` / `toJson`, `copyWith`, promo, stock faible |
| `catalog_utils` (TP 2) | + recherche, 5 tris, recommandations, libellés FR |
| Données en dur (TP 2) | API dummyjson (100 produits) + repli local |
| `GridView.builder` (TP 3) | grille animée, `RefreshIndicator`, `SearchBar` |
| `ChoiceChip` + `selectedCategory` (TP 3) | déplacé dans `CatalogProvider`, combiné avec recherche et tri |
| `Navigator.push` vers détail (TP 3) | + Hero, recommandations, transitions de page |
| Bouton grisé via `onPressed: null` (TP 3) | conservé, et tient compte de la quantité déjà au panier |
| SnackBar « ajouté au panier » (TP 3) | vrai panier avec Provider, promo, livraison, paiement, commandes |
| Aucun | fidélité, assistant budget, tableau de bord, **IA Gemini agentique**, **voix**, **20 tests** |

---

## 9. Réglage de l'assistant IA : le RAG (15/12/2026)

### 9.1 Le problème, et sa vraie cause
À la question « Je cherche un smartphone à moins de 1500 DT », Mini répondait qu'il n'y avait aucun smartphone et ne proposait que l'Amazon Echo et les AirPods.

L'IA n'était pas en cause : l'application demandait `limit=100` à l'API, qui contient **194 produits**. Les 94 suivants n'arrivaient jamais, ni à l'assistant ni à la boutique :

| Catégorie | Dans l'API | Visible avant | Visible maintenant |
|---|---|---|---|
| Smartphones | 16 | **0** | 16 |
| Accessoires mobiles | 14 | **2** (Echo, AirPods) | 14 |
| Tablettes | 3 | **0** | 3 |
| Sport | 17 | **0** | 17 |
| 10 autres (robes, sacs, bijoux, motos, lunettes...) | 46 | **0** | 46 |

### 9.2 Le RAG expliqué simplement
**RAG** = *Retrieval-Augmented Generation*, « génération augmentée par la recherche ».

On n'**entraîne pas** l'IA sur le catalogue : ce serait cher, et à refaire à chaque changement de prix. À la place, on lui donne un « examen à livre ouvert » : à chaque question, l'application cherche les bonnes fiches produits et les joint au message.

```
Question : « n7eb telifoun b9al men 1500 DT »
   │
   ├─ 1. RETRIEVAL    l'index local trouve les 12 fiches les plus proches
   ├─ 2. AUGMENTATION les fiches (prix, stock, note) sont jointes au message
   └─ 3. GENERATION   Gemini répond à partir de ces fiches, et peut encore
                      appeler search_products sur les 194 produits
```

### 9.3 Ce qui a été ajouté

| Élément | Fichier | Rôle |
|---|---|---|
| Index du catalogue | `services/catalog_rag.dart` (nouveau) | Transforme chaque produit en document : titre et marque comptent le plus, puis catégorie et étiquettes, puis description |
| Classement **BM25** | idem | Formule classique des moteurs de recherche : un mot rare et bien placé rapporte plus de points |
| Synonymes multilingues | idem | « téléphone », « telifoun », « تلفون » et « phone » mènent aux smartphones. Les intentions aussi : « cadeau », « maman », « étudiant » |
| Tolérance aux fautes | idem | Accents ignorés, pluriels, début de mot, une lettre d'écart (« samsoung ») |
| Carte du catalogue | `ai_assistant_provider.dart` | Mini connaît toujours les 24 catégories, leur nombre de produits et leurs prix |
| Cartes fidèles | idem | Les cartes affichées sont les produits **cités** par la réponse ; un numéro inventé est ignoré |
| Questions de suite | idem | « et sinon ? » s'appuie sur la question précédente |
| Réponse de secours | idem | Si Gemini est injoignable, les produits trouvés localement s'affichent quand même |

**Pourquoi pas d'« embeddings » ?** Beaucoup de RAG comparent des vecteurs calculés par une IA. Pour 194 produits, l'index local suffit : il est instantané, gratuit, marche sans réseau et ne consomme pas le quota Gemini. Sa limite : il ne connaît que les synonymes de sa liste. Pour des milliers de produits, les embeddings deviendraient intéressants.

### 9.4 Autres défauts de l'assistant corrigés
- **Modèle fermé aux nouveaux comptes.** Google refuse `gemini-2.5-flash` aux clés récentes. Le modèle par défaut est maintenant `gemini-3.5-flash-lite`, avec bascule automatique si un modèle est refusé.
- **Surcharge de Gemini** (erreur 503, rencontrée pendant les tests) : deux nouvelles tentatives automatiques.
- **Réponses tronquées possibles** : limite passée de 1 024 à 4 096 tokens.
- **Texte arabe** : il s'affiche maintenant de droite à gauche. La première version de ce rapport disait que c'était déjà le cas, c'était faux : seul un commentaire du code l'annonçait.
- **Alphabet** : une question en lettres arabes reçoit une réponse en lettres arabes.
- **« Nouvelle conversation » pendant une réponse** : pouvait provoquer une erreur.
- **Mémoire** limitée aux 10 dernières questions, pour ne pas gonfler chaque requête.

### 9.5 Vérifié en vrai sur l'émulateur

| Demande | Résultat |
|---|---|
| « Je cherche un smartphone à moins de 1500 DT » | Realme XT, Vivo X21, Realme C35, tous sous 1500 DT |
| « Et les moins chers chez Samsung » | Galaxy S7 et S8, rupture du S8 signalée |
| « 3aslema n7eb telifoun b9al men 1000 DT » | 4 téléphones sous 1000 DT, réponse en arabizi |
| « Tu as quoi comme accessoires Apple » | 6 accessoires, au lieu des seuls AirPods |
| « Ajoute le Realme C35 au panier » | Produit réellement ajouté |
| « Quelle est la capitale de la France » | Refus poli, hors sujet |
| Mode avion | Message clair et parfums proposés depuis l'index local |

---

## 10. Défauts trouvés pendant le parcours, et corrections

Chaque défaut « constaté » a été reproduit sur l'émulateur avant correction, sauf mention « lu dans le code ».

### 10.1 Graves

| # | Défaut | Correction |
|---|---|---|
| 1 | **Mauvais montant facturé hors ligne.** Le bouton affichait « Payer 36.97 DT », la commande a été enregistrée à **899.00 DT** avec un smartphone à la place du mascara. Les produits locaux avaient les mêmes numéros (1 à 10) que ceux de l'API. | Numéros locaux distincts. Et si le total change au moment de payer, le paiement s'arrête et prévient l'utilisateur. |
| 2 | **Favoris remplacés hors ligne** : la palette de maquillage devenait un ordinateur portable (même cause). | Même correction. |
| 3 | **Catalogue tronqué** : 100 produits sur 194. | `limit=0` charge tout. |
| 4 | **Fichier du panier corrompu** lors de deux sauvegardes rapprochées. Trouvé réellement sur l'émulateur ; un fichier illisible fait perdre le panier. | Écritures l'une après l'autre, dans un fichier temporaire puis renommé. |
| 5 | **Stock remis à zéro** : après un achat, relancer l'application rendait le stock d'origine (99). | Quantités vendues enregistrées et déduites à chaque chargement (97 après 2 achats, même après relance). |

### 10.2 Moyens

| # | Défaut | Correction |
|---|---|---|
| 6 | Recherche : « telephone », « smartphone » et « epicerie » donnaient **0 résultat**. | Accents ignorés, mots dans n'importe quel ordre, puis recherche RAG si aucun titre ne correspond. |
| 7 | Hors ligne, la boutique tombait à 10 produits. | Le dernier catalogue en ligne est enregistré : 194 produits hors ligne. |
| 8 | « Retour à la boutique » après une commande ouvrait le panier vide. | Ouvre bien la boutique. |
| 9 | La barre « retiré du panier / Annuler » ne disparaissait jamais. | Disparaît après quelques secondes. |
| 10 | Le bouton « Assistant IA » cachait le prix et le bouton d'ajout d'un produit. | Bouton compact, placé entre les deux colonnes. |
| 11 | Le panier enregistré gardait d'anciens prix et stocks (lu dans le code). | Aligné sur le catalogue à chaque chargement. |

### 10.3 Petits

| # | Défaut | Correction |
|---|---|---|
| 12 | Textes système en anglais (« Back », « Show menu », « Tab 1 of 4 »). | En français, avec `flutter_localizations`. |
| 13 | « Code invalide » restait affiché pendant la nouvelle saisie. | S'efface dès qu'on retape. |
| 14 | « Produit introuvable » sans flèche de retour (lu dans le code). | Flèche ajoutée. |
| 15 | Profil : « hors ligne » affiché pendant le chargement (lu dans le code). | Ligne « Source du catalogue » retirée (voir 10.7). |
| 16 | Application nommée « minishop » sur le téléphone. | « MiniShop ». |

### 10.4 Ce qui marchait déjà bien
Formulaire de paiement et ses messages d'erreur, codes promo, livraison offerte, calcul des points, niveaux de fidélité, tableau de bord, assistant budget, thème sombre, recommandations.

### 10.5 Tests automatiques
**54 tests, tous réussis** (20 avant). Les 34 nouveaux couvrent le RAG sur une copie du vrai catalogue (dont : *chacun des 194 produits se retrouve par son titre*), le mode hors ligne, le stock, la sauvegarde, les pannes de Gemini et un achat complet.

### 10.6 Non vérifié, et limites restantes
- **Micro et lecture à voix haute** : non testés, il faut parler dans un vrai micro.
- **Version web, iPhone et APK de production** : non testés. Seul Android en mode debug l'a été.
- **Tunisien** : Mini comprend bien, mais ses phrases en derja sont parfois maladroites, et il lui arrive de mélanger les alphabets. C'est la limite du modèle léger ; `.\run_gemini.ps1 -Model gemini-3.5-flash` peut être essayé (non testé).
- **Mode paysage** : utilisable, mais peu de place pour les produits.
- **Descriptions en anglais** : elles viennent de l'API.
- **Stock** : il baisse seulement sur ce téléphone, puisqu'il n'y a pas de serveur.

### 10.7 Réglages d'affichage demandés ensuite
- **Chat** : le nom du modèle n'apparaît plus sous « Mini • Assistant IA », ni dans les messages d'erreur du chat. Le détail technique reste dans la console de développement.
- **Profil** : les lignes « Source du catalogue » et « MiniShop • Projet Flutter / IHEC Carthage » sont retirées sous « Apparence ».
