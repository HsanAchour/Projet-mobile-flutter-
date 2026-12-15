import 'dart:math' as math;

import '../models/product.dart';
import '../utils/catalog_utils.dart';

/// Un produit retrouvé dans l'index, avec son score de pertinence.
class RagHit {
  final int productId;
  final double score;
  const RagHit(this.productId, this.score);
}

/// Index de recherche du catalogue : la partie « Retrieval » du RAG
/// (Retrieval-Augmented Generation).
///
/// 1. Indexation : chaque produit devient un petit document (titre, marque,
///    catégorie, étiquettes, description) découpé en mots pondérés.
/// 2. Recherche : la question est découpée de la même façon, enrichie avec des
///    synonymes (français, anglais, arabe, tunisien), puis chaque document est
///    noté avec la formule BM25, celle des moteurs de recherche classiques.
///
/// Tout est calculé sur l'appareil : pas de réseau, pas de quota consommé.
class CatalogIndex {
  static const _k1 = 1.2, _b = 0.5;

  final List<_Doc> _docs;
  final Map<String, int>
  _docFreq; // mot → nombre de produits qui le contiennent
  final double _avgLength;

  CatalogIndex._(this._docs, this._docFreq, this._avgLength);

  factory CatalogIndex(List<Product> products) {
    final docs = [for (final p in products) _Doc.from(p)];
    final freq = <String, int>{};
    for (final d in docs) {
      for (final t in d.terms.keys) {
        freq[t] = (freq[t] ?? 0) + 1;
      }
    }
    final total = docs.fold<double>(0, (s, d) => s + d.length);
    return CatalogIndex._(docs, freq, docs.isEmpty ? 1 : total / docs.length);
  }

  int get size => _docs.length;

  /// Produits les plus pertinents, du meilleur au moins bon.
  /// Les résultats trop loin du premier ([minRatio]) sont écartés.
  List<RagHit> search(String query, {int limit = 12, double minRatio = 0.3}) {
    final weights = _expand(query);
    if (weights.isEmpty) return const [];
    final exactTitle = tokenize(query).join(' ');
    final hits = <RagHit>[];
    for (final d in _docs) {
      double score = 0;
      weights.forEach((term, weight) {
        final tf = d.terms[term];
        if (tf == null) return;
        final n = _docFreq[term]!;
        final idf = math.log(1 + (_docs.length - n + 0.5) / (n + 0.5));
        final norm = _k1 * (1 - _b + _b * d.length / _avgLength);
        score += weight * idf * tf * (_k1 + 1) / (tf + norm);
      });
      // titre tapé en entier : « Apple » la pomme, avant la marque Apple
      if (d.title == exactTitle) score *= 1.5;
      if (score > 0) hits.add(RagHit(d.id, score));
    }
    hits.sort((a, b) {
      final c = b.score.compareTo(a.score);
      return c != 0 ? c : a.productId.compareTo(b.productId);
    });
    if (hits.isEmpty) return hits;
    final floor = hits.first.score * minRatio;
    return hits.where((h) => h.score >= floor).take(limit).toList();
  }

  /// Mots de la question → mots de l'index, avec un poids.
  Map<String, double> _expand(String query) {
    final out = <String, double>{};
    void add(String term, double weight) {
      if (!_docFreq.containsKey(term)) return;
      out[term] = math.max(out[term] ?? 0, weight);
    }

    for (final word in tokenize(query)) {
      add(word, 1);
      var groups = _groupsByWord[word];
      if (groups == null && !_docFreq.containsKey(word) && word.length >= 4) {
        // mot inconnu : début de mot (« telep ») ou faute de frappe (« samsoung »)
        for (final t in _docFreq.keys) {
          if (t.startsWith('cat:')) continue;
          if (t.startsWith(word)) {
            add(t, 0.7);
          } else if (word.length >= 5 && _oneEditApart(word, t)) {
            add(t, 0.6);
          }
        }
        for (final w in _groupsByWord.keys) {
          if (w.startsWith(word) ||
              (word.length >= 5 && _oneEditApart(word, w))) {
            groups = _groupsByWord[w];
            break;
          }
        }
      }
      for (final g in groups ?? const <_Synonyms>[]) {
        for (final c in g.categories) {
          add('cat:$c', g.weight);
        }
        for (final w in g.words) {
          add(w, 0.5 * g.weight);
        }
      }
    }
    return out;
  }
}

class _Doc {
  final int id;
  final String title;
  final Map<String, double> terms; // mot → fréquence pondérée
  final double length;
  const _Doc(this.id, this.title, this.terms, this.length);

  factory _Doc.from(Product p) {
    final terms = <String, double>{};
    void add(String text, double weight) {
      for (final t in tokenize(text)) {
        terms[t] = (terms[t] ?? 0) + weight;
      }
    }

    add(p.title, 3);
    add(p.brand ?? '', 3);
    add('${p.category.replaceAll('-', ' ')} ${categoryLabel(p.category)}', 1.5);
    add(p.tags.join(' '), 1.5);
    add(p.description, 0.5);
    terms['cat:${p.category}'] = 3;
    final title = tokenize(p.title).join(' ');
    return _Doc(p.id, title, terms, terms.values.fold(0, (s, v) => s + v));
  }
}

/// Découpe un texte en mots comparables : minuscules, sans accents, sans
/// pluriel, sans mots vides ; l'arabe perd son article « ال ».
List<String> tokenize(String text) => [
  for (final raw in foldText(text).split(RegExp('[^a-z0-9\u0621-\u064A]+')))
    if (raw.length > 1 && !_stopWords.contains(raw)) _stem(raw),
];

String _stem(String w) {
  if (w.startsWith('ال') && w.length > 4) return w.substring(2);
  if (w.length > 3 && (w.endsWith('s') || w.endsWith('x'))) {
    return w.substring(0, w.length - 1);
  }
  return w;
}

/// Vrai si une seule lettre sépare les deux mots (ajout, oubli, remplacement).
bool _oneEditApart(String a, String b) {
  if ((a.length - b.length).abs() > 1) return false;
  var i = 0;
  while (i < a.length && i < b.length && a[i] == b[i]) {
    i++;
  }
  final restA = a.substring(i), restB = b.substring(i);
  String skip(String s) => s.isEmpty ? s : s.substring(1);
  return skip(restA) == skip(restB) ||
      skip(restA) == restB ||
      restA == skip(restB);
}

const _stopWords = {
  // français
  'le', 'la', 'les', 'un', 'une', 'des', 'de', 'du', 'et', 'ou', 'en', 'au',
  'aux', 'ce', 'cette', 'ces', 'mon', 'ma', 'mes', 'ton', 'ta', 'tes', 'je',
  'tu', 'il', 'elle', 'on', 'nous', 'vous', 'me', 'te', 'se', 'que', 'qui',
  'quoi', 'quel', 'quelle', 'pour', 'sur', 'avec', 'sans', 'dans', 'par',
  'plus', 'moins', 'est', 'sont', 'ai', 'as', 'avez', 'veux', 'voudrais',
  'cherche', 'comme', 'dt', 'dinars', 'prix', 'ne', 'pas', 'tout', 'tous',
  // anglais
  'the', 'an', 'and', 'or', 'of', 'to', 'in', 'is', 'it', 'its', 'for',
  'with', 'this', 'that', 'are', 'you', 'your', 'my', 'want', 'need',
  'under', 'from', 'by', 'at', 'be', 'can', 'have', 'has', 'do', 'what',
  'some', 'any', 'show', 'find', 'looking',
  // arabe / tunisien
  'في', 'من', 'على', 'عندي', 'نحب', 'دينار', 'n7eb', 'nheb', 'b9al', 'men',
};

/// Famille de mots équivalents, reliée à des catégories du catalogue.
class _Synonyms {
  final List<String> categories;
  final List<String> words;
  final double weight;
  const _Synonyms(this.categories, this.words, [this.weight = 1]);
}

final Map<String, List<_Synonyms>> _groupsByWord = () {
  final map = <String, List<_Synonyms>>{};
  for (final (cats, text, weight) in _synonymSource) {
    final group = _Synonyms(cats, tokenize(text).toSet().toList(), weight);
    for (final w in group.words) {
      map.putIfAbsent(w, () => []).add(group);
    }
  }
  return map;
}();

/// (catégories, mots équivalents, poids)
const _synonymSource = <(List<String>, String, double)>[
  // --- catégories ---
  (
    ['smartphones'],
    'smartphone telephone phone cellphone gsm portable mobile telifoun telifon tilifoun تلفون تليفون هاتف هواتف موبايل',
    1.5,
  ),
  (
    ['laptops'],
    'laptop ordinateur computer pc portable notebook macbook hasoub حاسوب كمبيوتر بيسي لابتوب',
    1.5,
  ),
  (['tablets'], 'tablette tablet ipad لوحة تابلت', 1.5),
  (
    ['mobile-accessories'],
    'accessoire accessory accessories gadget اكسسوار اكسسوارات',
    1,
  ),
  (['furniture'], 'meuble mobilier furniture اثاث', 1.5),
  (['home-decoration'], 'decoration deco decor maison home ديكور', 1),
  (
    ['groceries'],
    'epicerie grocery groceries nourriture aliment food manger makla ماكلة اكل طعام',
    1.5,
  ),
  (
    ['beauty'],
    'maquillage makeup cosmetique cosmetic beaute beauty مكياج ماكياج',
    1.5,
  ),
  (['fragrances'], 'parfum perfume fragrance cologne ri7a عطر عطور ريحة', 1.5),
  (
    ['skin-care'],
    'soin creme lotion skincare peau skin savon soap كريم صابون',
    1.2,
  ),
  (
    ['kitchen-accessories'],
    'cuisine kitchen ustensile utensil cookware kousina كوجينة مطبخ',
    1.2,
  ),
  (
    ['mens-shirts'],
    'chemise shirt tshirt t-shirt souria سورية قميص مريول',
    1.5,
  ),
  (
    ['mens-shoes', 'womens-shoes'],
    'chaussure shoe basket sneaker sabbat سباط حذاء احذية',
    1.5,
  ),
  (
    ['mens-watches', 'womens-watches'],
    'montre watch mongela منقالة ساعة ساعات',
    1.5,
  ),
  (['womens-dresses'], 'robe dress روبة فستان', 1.5),
  (['womens-bags'], 'sac bag handbag sakou ساك حقيبة', 1.5),
  (
    ['womens-jewellery'],
    'bijou bijoux jewelry jewellery joaillerie مجوهرات',
    1.5,
  ),
  (['sports-accessories'], 'sport sports fitness gym riadha رياضة', 1.5),
  (['sunglasses'], 'lunette lunettes sunglasses glasses نظارات مرايات', 1.5),
  (['tops'], 'haut top blouse pull', 1),
  (['vehicle'], 'voiture car auto vehicule vehicle karhba كرهبة سيارة', 1.5),
  (['motorcycle'], 'moto motorcycle motorbike scooter motour موتور دراجة', 1.5),
  // --- produits précis ---
  ([], 'ecouteur casque earphone headphone earbud airpod kit سماعات', 1.4),
  ([], 'enceinte speaker echo homepod haut-parleur', 1.2),
  ([], 'chargeur charger charge شارجور شاحن', 1.4),
  ([], 'coque case etui housse', 1.4),
  ([], 'cafe coffee nescafe kahwa قهوة', 1.4),
  ([], 'lait milk hlib حليب', 1.4),
  ([], 'eau water ماء', 1.4),
  ([], 'jus juice عصير', 1.4),
  ([], 'viande beef meat steak لحم', 1.4),
  ([], 'poulet chicken djej دجاج', 1.4),
  ([], 'poisson fish hout حوت سمك', 1.4),
  ([], 'oeuf egg عظم بيض', 1.4),
  ([], 'riz rice روز ارز', 1.4),
  ([], 'miel honey عسل', 1.4),
  ([], 'huile oil zit زيت', 1.4),
  ([], 'pomme apple تفاح', 1),
  ([], 'fraise strawberry فراولة', 1.4),
  ([], 'citron lemon قارص ليمون', 1.4),
  ([], 'oignon onion بصل', 1.4),
  ([], 'piment poivron pepper فلفل', 1.4),
  ([], 'concombre cucumber فقوس خيار', 1.4),
  ([], 'glace ice cream', 1.2),
  ([], 'couteau knife سكين', 1.4),
  ([], 'assiette plate صحن', 1.4),
  ([], 'verre glass كاس', 1.2),
  ([], 'poele pan casserole wok pot طنجرة', 1.4),
  ([], 'cuillere spoon مغرفة', 1.4),
  ([], 'fourchette fork فرشيطة', 1.4),
  ([], 'mixeur blender batteur', 1.4),
  ([], 'lit bed فرش سرير', 1.4),
  ([], 'canape sofa couch كنبة', 1.4),
  ([], 'chaise chair fauteuil كرسي', 1.4),
  ([], 'lampe lamp light luminaire ضوء', 1.4),
  ([], 'plante plant pot نبتة', 1.2),
  ([], 'cadre frame', 1.2),
  ([], 'levre lipstick احمر', 1.2),
  ([], 'vernis nail polish ongle', 1.4),
  ([], 'cil mascara ماسكارا', 1.4),
  ([], 'ballon balle ball كورة كرة', 1.2),
  ([], 'raquette racket مضرب', 1.4),
  ([], 'bague ring خاتم', 1.4),
  ([], 'boucle earring oreille', 1.2),
  // --- intentions ---
  (
    [
      'fragrances',
      'womens-jewellery',
      'womens-bags',
      'mens-watches',
      'womens-watches',
    ],
    'cadeau gift present offrir kado هدية هدايا',
    0.6,
  ),
  (
    [
      'womens-bags',
      'womens-jewellery',
      'womens-watches',
      'womens-dresses',
      'womens-shoes',
      'fragrances',
      'beauty',
    ],
    'maman mere mom mother femme woman women wife fille soeur ommi ام امي مرا',
    0.6,
  ),
  (
    ['mens-watches', 'mens-shirts', 'mens-shoes'],
    'papa pere dad father homme man husband frere baba بابا راجل',
    0.6,
  ),
  (
    ['laptops', 'tablets'],
    'etudiant etude ecole student study school faculte قراية',
    0.8,
  ),
];

/// La partie « Augmentation » du RAG : fiches produits ajoutées à la question
/// envoyée au modèle, pour qu'il réponde à partir du vrai catalogue.
String buildRagContext(List<Product> products, int catalogSize) {
  if (products.isEmpty) return '';
  String short(String s) => s.length <= 110 ? s : '${s.substring(0, 110)}...';
  return [
    '[CATALOG CONTEXT: ${products.length} most relevant of $catalogSize products, '
        'retrieved automatically for this message. Not exhaustive.]',
    for (final p in products)
      '#${p.id} ${p.title} | ${p.brand ?? 'no brand'} | ${p.category} | '
          '${p.price.toStringAsFixed(2)} DT | '
          'rating ${p.rating?.toStringAsFixed(1) ?? 'none'} | '
          '${p.inStock ? 'stock ${p.stock}' : 'OUT OF STOCK'}'
          '${p.hasDiscount ? ' | -${p.discountPercentage.round()}%' : ''} | '
          '${short(p.description)}',
  ].join('\n');
}

/// Carte du catalogue complet : catégories, nombre de produits et prix.
/// Le modèle sait ainsi tout ce qui existe, même hors du contexte retrouvé.
String buildCatalogMap(List<Product> products) => [
  for (final c in categories(products))
    () {
      final prices = [for (final p in byCategory(products, c)) p.price]..sort();
      return '$c (${categoryLabel(c)}): ${prices.length} products, '
          '${prices.first.toStringAsFixed(0)}-${prices.last.toStringAsFixed(0)} DT';
    }(),
].join('\n');
