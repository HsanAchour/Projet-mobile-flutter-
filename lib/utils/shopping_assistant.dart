import '../models/product.dart';

/// Stratégie de l'assistant d'achat.
enum AssistantGoal { bestRated, mostItems }

class AssistantSuggestion {
  final List<Product> products;
  final double budget;
  const AssistantSuggestion(this.products, this.budget);

  double get total => products.fold(0, (s, p) => s + p.price);
  double get remaining => budget - total;
  double get averageRating {
    final rated = products.where((p) => p.rating != null).toList();
    if (rated.isEmpty) return 0;
    return rated.fold<double>(0, (s, p) => s + p.rating!) / rated.length;
  }
}

/// Assistant d'achat : compose un panier qui respecte un budget.
///
/// Algorithme glouton (variante du problème du sac à dos) :
/// 1. on garde les produits en stock, de la catégorie voulue, sous le budget ;
/// 2. on les classe selon l'objectif (meilleure note ou meilleur rapport
///    note/prix pour maximiser le nombre d'articles) ;
/// 3. on ajoute chaque produit tant que le budget le permet
///    (au plus [maxPerCategory] produits d'une même catégorie pour varier).
AssistantSuggestion suggestBundle(
  List<Product> products, {
  required double budget,
  String? category,
  AssistantGoal goal = AssistantGoal.bestRated,
  int maxPerCategory = 2,
}) {
  final candidates = [
    for (final p in products)
      if (p.inStock &&
          p.price <= budget &&
          (category == null || p.category == category))
        p,
  ];
  double score(Product p) {
    final rating = p.rating ?? 2.5;
    return goal == AssistantGoal.bestRated ? rating : rating / p.price;
  }

  candidates.sort((a, b) => score(b).compareTo(score(a)));

  final chosen = <Product>[];
  final perCategory = <String, int>{};
  var remaining = budget;
  final limit = category == null ? maxPerCategory : 1 << 30;
  for (final p in candidates) {
    final count = perCategory[p.category] ?? 0;
    if (p.price <= remaining && count < limit) {
      chosen.add(p);
      perCategory[p.category] = count + 1;
      remaining -= p.price;
    }
  }
  return AssistantSuggestion(chosen, budget);
}
