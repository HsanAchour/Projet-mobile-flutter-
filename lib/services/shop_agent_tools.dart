import '../models/product.dart';
import '../providers/cart_provider.dart';
import '../providers/catalog_provider.dart';
import '../providers/favorites_provider.dart';
import '../providers/orders_provider.dart';
import '../utils/catalog_utils.dart';
import '../utils/loyalty.dart';
import '../utils/pricing.dart';
import '../utils/shopping_assistant.dart';

/// Résultat de l'exécution d'un outil par l'agent.
class ToolResult {
  /// Données renvoyées à Gemini (functionResponse).
  final Map<String, dynamic> response;

  /// Produits à montrer à l'utilisateur sous forme de cartes.
  final List<int> productIds;

  /// Libellé court affiché dans la conversation (« Ajout au panier : … »).
  final String label;

  const ToolResult(
    this.response, {
    this.productIds = const [],
    required this.label,
  });
}

/// Les « mains » de l'agent : des outils que Gemini peut appeler
/// (function calling) et qui agissent réellement dans l'application
/// à travers les providers existants.
class ShopAgentTools {
  final CatalogProvider catalog;
  final CartProvider cart;
  final FavoritesProvider favorites;
  final OrdersProvider orders;

  ShopAgentTools({
    required this.catalog,
    required this.cart,
    required this.favorites,
    required this.orders,
  });

  /// Déclarations au format OpenAPI attendu par Gemini.
  static final List<Map<String, dynamic>> declarations = [
    {
      'name': 'search_products',
      'description':
          'Search the MiniShop catalog. Product titles are in English: translate the user\'s words '
          'to English keywords. All filters are optional. Prices are in Tunisian dinars (DT).',
      'parameters': {
        'type': 'object',
        'properties': {
          'query': {
            'type': 'string',
            'description': 'English keywords (title, brand or category)',
          },
          'category': {
            'type': 'string',
            'description': 'Exact category slug from list_categories',
          },
          'max_price': {'type': 'number', 'description': 'Maximum price in DT'},
          'min_price': {'type': 'number', 'description': 'Minimum price in DT'},
          'min_rating': {
            'type': 'number',
            'description': 'Minimum rating from 0 to 5',
          },
          'sort': {
            'type': 'string',
            'enum': ['relevance', 'price_asc', 'price_desc', 'rating'],
          },
          'limit': {
            'type': 'integer',
            'description': 'Max results, default 6, max 10',
          },
        },
      },
    },
    {
      'name': 'list_categories',
      'description':
          'List the catalog categories (slug, label, number of products).',
      'parameters': {'type': 'object', 'properties': {}},
    },
    {
      'name': 'get_product_details',
      'description':
          'Full details of one product: description, brand, stock, discount.',
      'parameters': {
        'type': 'object',
        'properties': {
          'product_id': {'type': 'integer'},
        },
        'required': ['product_id'],
      },
    },
    {
      'name': 'compare_products',
      'description': 'Compare 2 to 4 products side by side (price, rating, stock, discount).',
      'parameters': {
        'type': 'object',
        'properties': {
          'product_ids': {
            'type': 'array',
            'items': {'type': 'integer'},
          },
        },
        'required': ['product_ids'],
      },
    },
    {
      'name': 'recommend_similar',
      'description': 'Products similar to a given product (same category, close price, good rating).',
      'parameters': {
        'type': 'object',
        'properties': {
          'product_id': {'type': 'integer'},
        },
        'required': ['product_id'],
      },
    },
    {
      'name': 'suggest_bundle_for_budget',
      'description': 'Build the best set of products that fits a budget in DT (greedy algorithm, max 2 per category).',
      'parameters': {
        'type': 'object',
        'properties': {
          'budget': {'type': 'number'},
          'category': {
            'type': 'string',
            'description': 'Optional category slug',
          },
          'goal': {
            'type': 'string',
            'enum': ['best_rated', 'most_items'],
          },
        },
        'required': ['budget'],
      },
    },
    {
      'name': 'add_to_cart',
      'description': 'Add a product to the cart. Only call it when the user clearly asked to add/buy this product.',
      'parameters': {
        'type': 'object',
        'properties': {
          'product_id': {'type': 'integer'},
          'quantity': {'type': 'integer', 'description': 'Default 1'},
        },
        'required': ['product_id'],
      },
    },
    {
      'name': 'remove_from_cart',
      'description': 'Remove a product from the cart.',
      'parameters': {
        'type': 'object',
        'properties': {
          'product_id': {'type': 'integer'},
        },
        'required': ['product_id'],
      },
    },
    {
      'name': 'view_cart',
      'description': 'Current cart: lines, subtotal, discounts, delivery fee, total and loyalty points to earn.',
      'parameters': {'type': 'object', 'properties': {}},
    },
    {
      'name': 'view_favorites',
      'description': 'Products the user marked as favorites.',
      'parameters': {'type': 'object', 'properties': {}},
    },
    {
      'name': 'toggle_favorite',
      'description':
          'Add or remove a product from favorites (only when the user asks).',
      'parameters': {
        'type': 'object',
        'properties': {
          'product_id': {'type': 'integer'},
        },
        'required': ['product_id'],
      },
    },
    {
      'name': 'get_loyalty_status',
      'description': 'Loyalty points, tier (Bronze/Argent/Or), its discount, and order history summary.',
      'parameters': {'type': 'object', 'properties': {}},
    },
  ];

  Map<String, dynamic> _brief(Product p) => {
    'id': p.id,
    'title': p.title,
    if (p.brand != null) 'brand': p.brand,
    'category': p.category,
    'price_dt': p.price,
    'rating': p.rating,
    'stock': p.stock,
    if (p.hasDiscount) 'discount_percent': p.discountPercentage.round(),
  };

  int? _int(Object? v) => v is num ? v.toInt() : int.tryParse('$v');
  double? _num(Object? v) => v is num ? v.toDouble() : double.tryParse('$v');

  ToolResult _notFound(Object? id) => ToolResult({
    'error': 'No product with id $id',
  }, label: 'Produit introuvable');

  /// Exécute l'outil demandé par le modèle.
  ToolResult execute(String name, Map<String, dynamic> args) {
    switch (name) {
      case 'search_products':
        var list = catalog.products;
        final category = args['category'] as String?;
        if (category != null && category.isNotEmpty) {
          list = byCategory(list, category);
        }
        final query = (args['query'] as String?) ?? '';
        if (query.trim().isNotEmpty) {
          // chaque mot doit correspondre (recherche « ET »), puis repli « OU »
          final words = query
              .toLowerCase()
              .split(RegExp(r'\s+'))
              .where((w) => w.length > 1);
          final all = list
              .where(
                (p) => words.every((w) => searchProducts([p], w).isNotEmpty),
              )
              .toList();
          list = all.isNotEmpty
              ? all
              : list
                    .where(
                      (p) =>
                          words.any((w) => searchProducts([p], w).isNotEmpty),
                    )
                    .toList();
        }
        final maxP = _num(args['max_price']), minP = _num(args['min_price']);
        final minR = _num(args['min_rating']);
        list = list
            .where(
              (p) =>
                  (maxP == null || p.price <= maxP) &&
                  (minP == null || p.price >= minP) &&
                  (minR == null || (p.rating ?? 0) >= minR),
            )
            .toList();
        list = sortProducts(list, switch (args['sort']) {
          'price_asc' => SortOption.priceAsc,
          'price_desc' => SortOption.priceDesc,
          'rating' => SortOption.rating,
          _ => SortOption.pertinence,
        });
        final limit = (_int(args['limit']) ?? 6).clamp(1, 10);
        final found = list.take(limit).toList();
        return ToolResult(
          {
            'count': list.length,
            'products': [for (final p in found) _brief(p)],
          },
          productIds: [for (final p in found) p.id],
          label:
              'Recherche${query.isEmpty ? '' : ' : $query'} (${list.length})',
        );

      case 'list_categories':
        return ToolResult({
          'categories': [
            for (final c in catalog.categories)
              {
                'slug': c,
                'label': categoryLabel(c),
                'count': byCategory(catalog.products, c).length,
              },
          ],
        }, label: 'Catégories');

      case 'get_product_details':
        final p = catalog.byId(_int(args['product_id']) ?? -1);
        if (p == null) return _notFound(args['product_id']);
        return ToolResult(
          {
            ..._brief(p),
            'description': p.description,
            'old_price_dt': p.hasDiscount
                ? double.parse(p.oldPrice.toStringAsFixed(2))
                : null,
            'in_cart': cart.quantityOf(p.id),
            'is_favorite': favorites.isFavorite(p.id),
          },
          productIds: [p.id],
          label: 'Fiche : ${p.title}',
        );

      case 'compare_products':
        final ids = [
          for (final v in (args['product_ids'] as List? ?? const [])) _int(v),
        ];
        final prods = [
          for (final id in ids)
            if (id != null && catalog.byId(id) != null) catalog.byId(id)!,
        ].take(4).toList();
        if (prods.length < 2) {
          return const ToolResult({
            'error': 'Need at least 2 valid product ids',
          }, label: 'Comparaison impossible');
        }
        return ToolResult(
          {
            'products': [
              for (final p in prods)
                {..._brief(p), 'description': p.description},
            ],
            'cheapest_id': (List.of(
              prods,
            )..sort((a, b) => a.price.compareTo(b.price))).first.id,
            'best_rated_id':
                (List.of(
                      prods,
                    )..sort((a, b) => (b.rating ?? 0).compareTo(a.rating ?? 0)))
                    .first
                    .id,
          },
          productIds: [for (final p in prods) p.id],
          label: 'Comparaison de ${prods.length} produits',
        );

      case 'recommend_similar':
        final p = catalog.byId(_int(args['product_id']) ?? -1);
        if (p == null) return _notFound(args['product_id']);
        final recos = recommendations(
          p,
          catalog.products,
          favoriteIds: favorites.ids,
          limit: 5,
        );
        return ToolResult(
          {
            'similar': [for (final r in recos) _brief(r)],
          },
          productIds: [for (final r in recos) r.id],
          label: 'Produits similaires',
        );

      case 'suggest_bundle_for_budget':
        final budget = _num(args['budget']) ?? 0;
        final s = suggestBundle(
          catalog.products,
          budget: budget,
          category: (args['category'] as String?)?.isEmpty ?? true
              ? null
              : args['category'] as String,
          goal: args['goal'] == 'most_items'
              ? AssistantGoal.mostItems
              : AssistantGoal.bestRated,
        );
        return ToolResult(
          {
            'budget_dt': budget,
            'total_dt': double.parse(s.total.toStringAsFixed(2)),
            'remaining_dt': double.parse(s.remaining.toStringAsFixed(2)),
            'products': [for (final p in s.products) _brief(p)],
          },
          productIds: [for (final p in s.products) p.id],
          label: 'Panier pour ${formatDt(budget)}',
        );

      case 'add_to_cart':
        final p = catalog.byId(_int(args['product_id']) ?? -1);
        if (p == null) return _notFound(args['product_id']);
        final qty = (_int(args['quantity']) ?? 1).clamp(1, 99);
        final before = cart.quantityOf(p.id);
        final result = cart.add(p, quantity: qty);
        final added = cart.quantityOf(p.id) - before;
        return ToolResult(
          {
            'result': result.name,
            'added_quantity': added,
            'quantity_in_cart': cart.quantityOf(p.id),
            'stock': p.stock,
            'cart_items': cart.itemCount,
          },
          productIds: [p.id],
          label: result == AddResult.added
              ? 'Ajout au panier : $added × ${p.title}'
              : 'Ajout refusé (${p.inStock ? 'stock max.' : 'rupture'})',
        );

      case 'remove_from_cart':
        final id = _int(args['product_id']) ?? -1;
        final had = cart.quantityOf(id);
        cart.remove(id);
        return ToolResult({
          'removed': had > 0,
          'cart_items': cart.itemCount,
        }, label: had > 0 ? 'Retiré du panier' : 'Pas dans le panier');

      case 'view_cart':
        final sum = cart.summary(loyaltyRate: orders.tier.discountRate);
        return ToolResult(
          {
            'items': [
              for (final i in cart.items)
                {
                  ..._brief(i.product),
                  'quantity': i.quantity,
                  'line_total_dt': i.lineTotal,
                },
            ],
            'promo_code': cart.promoCode,
            'subtotal_dt': sum.subtotal,
            'discount_dt': double.parse(sum.discount.toStringAsFixed(2)),
            'delivery_dt': sum.deliveryFee,
            'total_dt': double.parse(sum.total.toStringAsFixed(2)),
            'points_to_earn': sum.pointsEarned,
            'free_delivery_from_dt': Pricing.freeDeliveryThreshold,
          },
          productIds: [for (final i in cart.items) i.product.id],
          label: 'Panier consulté',
        );

      case 'view_favorites':
        final favs = catalog.products
            .where((p) => favorites.isFavorite(p.id))
            .toList();
        return ToolResult(
          {
            'favorites': [for (final p in favs) _brief(p)],
          },
          productIds: [for (final p in favs) p.id],
          label: 'Favoris (${favs.length})',
        );

      case 'toggle_favorite':
        final p = catalog.byId(_int(args['product_id']) ?? -1);
        if (p == null) return _notFound(args['product_id']);
        favorites.toggle(p.id);
        final fav = favorites.isFavorite(p.id);
        return ToolResult(
          {'is_favorite': fav},
          productIds: [p.id],
          label: fav ? 'Ajouté aux favoris' : 'Retiré des favoris',
        );

      case 'get_loyalty_status':
        final next = orders.tier.next;
        return ToolResult({
          'points': orders.points,
          'tier': orders.tier.label,
          'tier_discount_percent': (orders.tier.discountRate * 100).round(),
          'next_tier': next?.label,
          'points_to_next_tier': next == null
              ? 0
              : next.minPoints - orders.points,
          'orders_count': orders.orders.length,
          'total_spent_dt': double.parse(orders.totalSpent.toStringAsFixed(2)),
        }, label: 'Fidélité consultée');

      default:
        return ToolResult({
          'error': 'Unknown tool $name',
        }, label: 'Outil inconnu');
    }
  }
}
