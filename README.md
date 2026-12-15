# MiniShop — projet Flutter

Boutique mobile Flutter (Material 3, couleur teal) issue des ateliers, enrichie en application e-commerce complète.

## Fonctionnalités

- **Catalogue en ligne** : les 194 produits de `https://dummyjson.com/products` (prix convertis en DT). Sans réseau : dernier catalogue enregistré, sinon `data/products_data.dart`.
- **Panier avec Provider** : quantités bornées par le stock, suppression par glissement + Annuler, codes promo (`IHEC10`, `BIENVENUE`, `FLUTTER20`), livraison offerte dès 300 DT.
- **Favoris, panier, thème et commandes persistants** (sans plugin natif : fichier JSON sur Android, `localStorage` sur le web).
- **Recherche, tri (5 options) et filtres** de catégories combinables.
- **Thème clair / sombre / système**, animations Hero, apparition des cartes, transitions de page.
- **Paiement simulé** : formulaire validé, 3 modes de paiement, écran de confirmation animé.
- **Gestion du stock** : badges « Plus que N » / « Rupture », stock décrémenté après commande.
- **Recommandations** « Vous aimerez aussi » sur la fiche produit.
- Idées originales : **assistant d'achat** (budget → meilleur panier, algorithme glouton) et **club fidélité** (points, niveaux Bronze / Argent / Or avec remise automatique), plus un **tableau de bord** d'achats dans le profil.
- **Assistant IA agentique « Mini » (Gemini)** : chat multilingue (français, arabe / tunisien en arabe ou arabizi, anglais…) limité au domaine de la boutique. L'agent appelle 12 outils de l'app (recherche, comparaison, budget, ajout au panier, favoris, fidélité…) et affiche les produits trouvés sous forme de cartes. Saisie **texte ou vocale** (reconnaissance vocale Android / Web Speech API, sans plugin) et lecture à voix haute optionnelle.

- **RAG** (`services/catalog_rag.dart`) : index local de tout le catalogue (BM25 + synonymes français / anglais / arabe / tunisien). Les fiches les plus proches de chaque question sont jointes au message envoyé à Gemini ; la recherche de la boutique s'en sert aussi.

## Architecture (`lib/`)

| Dossier | Rôle |
|---|---|
| `models/` | `Product`, `CartItem`, `Order`, `ChatMessage` (immuables, `fromJson` / `toJson`) |
| `data/` | produits locaux de secours |
| `services/` | `ProductService` (HTTP), `StorageService` (persistance, import conditionnel), `GeminiService` (REST + function calling), `CatalogIndex` (RAG), `ShopAgentTools` (outils de l'agent), `VoiceService` (MethodChannel Android / Web Speech) |
| `providers/` | `CatalogProvider`, `CartProvider`, `FavoritesProvider`, `OrdersProvider`, `ThemeProvider`, `AiAssistantProvider` (boucle agentique) |
| `screens/` | `MainShell` (4 onglets), accueil, fiche, panier, paiement, confirmation, favoris, profil, assistant budget, assistant IA |
| `widgets/` | tuile produit, image (Hero), étoiles, bouton favori, sélecteur de quantité, état vide |
| `utils/` | fonctions pures : catalogue, prix, fidélité, assistant |

## Lancer le projet

```powershell
flutter pub get
flutter emulators --launch Pixel_8a
flutter run
```

### Avec l'assistant IA (clé Gemini)

La clé n'est **jamais** écrite dans le code : elle est passée à la compilation par `--dart-define`. Créez une clé sur https://aistudio.google.com/apikey puis :

```powershell
$env:GEMINI_API_KEY = "votre-cle"
.\run_gemini.ps1            # = flutter run --dart-define=GEMINI_API_KEY=...
```

Option : `.\run_gemini.ps1 -Model gemini-3.5-flash -Device emulator-5554`. Sans clé, l'app fonctionne normalement et l'écran assistant affiche un message de configuration.

Web : `flutter run -d edge`. Tests : `flutter test` (54 tests). Analyse : `flutter analyze`.

Les captures du projet sont dans `captures_projet/`, la présentation web dans `presentation/`.
