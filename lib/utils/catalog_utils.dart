import '../models/product.dart';

// Garde seulement les produits de la catégorie demandée
List<Product> byCategory(List<Product> products, String category) {
  List<Product> resultat = [];
  for (final p in products) {
    if (p.category == category) {
      resultat.add(p);
    }
  }
  return resultat;
}

// Additionne les prix, puis divise par le nombre de produits
double averagePrice(List<Product> products) {
  if (products.isEmpty) return 0;
  double total = 0;
  for (final p in products) {
    total += p.price;
  }
  return total / products.length;
}

//le moin cher produit
Product? cheapest(List<Product> products) {
  if (products.isEmpty) return null;
  Product result = products[0];
  for (final p in products) {
    if (p.price < result.price) {
      result = p;
    }
  }
  return result;
}

//retourne la liste de produit sans doublon
List<String> categories(List<Product> products) {
  List<String> result = [];
  for (final p in products) {
    if (!result.contains(p.category)) {
      result.add(p.category);
    }
  }
  return result;
}

// ---------------------------------------------------------------------------
// Recherche, tri et recommandations (projet)
// ---------------------------------------------------------------------------

/// Les différentes façons de trier la grille.
enum SortOption { pertinence, priceAsc, priceDesc, rating, name }

String sortLabel(SortOption option) {
  switch (option) {
    case SortOption.pertinence:
      return 'Pertinence';
    case SortOption.priceAsc:
      return 'Prix croissant';
    case SortOption.priceDesc:
      return 'Prix décroissant';
    case SortOption.rating:
      return 'Mieux notés';
    case SortOption.name:
      return 'Nom (A → Z)';
  }
}

/// Minuscules, sans accents ni variantes de lettres arabes : « Épicerie » et
/// « epicerie » deviennent identiques.
String foldText(String text) {
  const from = 'àáâäãåçèéêëìíîïñòóôöõùúûüýÿœæأإآىة';
  const to = [
    'a', 'a', 'a', 'a', 'a', 'a', 'c', 'e', 'e', 'e', 'e', 'i', 'i', 'i', //
    'i', 'n', 'o', 'o', 'o', 'o', 'o', 'u', 'u', 'u', 'u', 'y', 'y', 'oe',
    'ae', 'ا', 'ا', 'ا', 'ي', 'ه',
  ];
  final out = StringBuffer();
  for (final ch in text.toLowerCase().split('')) {
    final i = from.indexOf(ch);
    out.write(i < 0 ? ch : to[i]);
  }
  return out.toString();
}

/// Recherche dans le titre, la marque et la catégorie, sans tenir compte de la
/// casse ni des accents. Tous les mots tapés doivent être présents.
List<Product> searchProducts(List<Product> products, String query) {
  final words = foldText(query.trim()).split(RegExp(r'\s+'));
  if (words.first.isEmpty) return products;
  return [
    for (final p in products)
      if (words.every(
        foldText(
          '${p.title} ${p.brand ?? ''} ${p.category} '
          '${categoryLabel(p.category)}',
        ).contains,
      ))
        p,
  ];
}

/// Retourne une nouvelle liste triée (la liste d'origine n'est pas modifiée).
List<Product> sortProducts(List<Product> products, SortOption option) {
  final list = List.of(products);
  switch (option) {
    case SortOption.pertinence:
      // produits disponibles d'abord ; on garde l'ordre d'origine
      // (List.sort n'est pas stable, d'où les deux listes concaténées)
      return [
        ...products.where((p) => p.inStock),
        ...products.where((p) => !p.inStock),
      ];
    case SortOption.priceAsc:
      list.sort((a, b) => a.price.compareTo(b.price));
    case SortOption.priceDesc:
      list.sort((a, b) => b.price.compareTo(a.price));
    case SortOption.rating:
      list.sort((a, b) => (b.rating ?? 0).compareTo(a.rating ?? 0));
    case SortOption.name:
      list.sort(
        (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
      );
  }
  return list;
}

/// « Vous aimerez aussi » : score = même catégorie + prix proche + bonne note
/// + bonus si la catégorie fait partie des favoris de l'utilisateur.
List<Product> recommendations(
  Product current,
  List<Product> all, {
  Set<int> favoriteIds = const {},
  int limit = 6,
}) {
  final favoriteCategories = {
    for (final p in all)
      if (favoriteIds.contains(p.id)) p.category,
  };
  double score(Product p) {
    double s = 0;
    if (p.category == current.category) s += 3;
    final maxPrice = p.price > current.price ? p.price : current.price;
    if (maxPrice > 0) s += 2 * (1 - (p.price - current.price).abs() / maxPrice);
    s += (p.rating ?? 2.5) / 5;
    if (favoriteCategories.contains(p.category)) s += 1;
    return s;
  }

  final candidates = [
    for (final p in all)
      if (p.id != current.id && p.inStock) p,
  ]..sort((a, b) => score(b).compareTo(score(a)));
  return candidates.take(limit).toList();
}

/// Nom lisible d'une catégorie (« home-decoration » → « Décoration »).
String categoryLabel(String category) {
  const labels = {
    'smartphones': 'Smartphones',
    'laptops': 'Ordinateurs',
    'tablets': 'Tablettes',
    'mobile-accessories': 'Accessoires',
    'furniture': 'Mobilier',
    'home-decoration': 'Décoration',
    'groceries': 'Épicerie',
    'beauty': 'Beauté',
    'fragrances': 'Parfums',
    'kitchen-accessories': 'Cuisine',
    'mens-shirts': 'Chemises homme',
    'mens-shoes': 'Chaussures homme',
    'mens-watches': 'Montres homme',
    'womens-dresses': 'Robes',
    'womens-shoes': 'Chaussures femme',
    'womens-watches': 'Montres femme',
    'womens-bags': 'Sacs',
    'womens-jewellery': 'Bijoux',
    'skin-care': 'Soins',
    'sports-accessories': 'Sport',
    'sunglasses': 'Lunettes',
    'tops': 'Hauts',
    'vehicle': 'Véhicules',
    'motorcycle': 'Motos',
  };
  final known = labels[category];
  if (known != null) return known;
  final text = category.replaceAll('-', ' ');
  return text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
}
