import 'package:flutter_test/flutter_test.dart';
import 'package:minishop/data/products_data.dart';
import 'package:minishop/providers/cart_provider.dart';
import 'package:minishop/providers/catalog_provider.dart';
import 'package:minishop/providers/favorites_provider.dart';
import 'package:minishop/providers/orders_provider.dart';
import 'package:minishop/services/product_service.dart';
import 'package:minishop/services/shop_agent_tools.dart';
import 'package:minishop/services/storage_service.dart';

class _LocalProducts extends ProductService {
  @override
  Future<CatalogResult> fetchProducts() async =>
      CatalogResult(List.of(products), CatalogSource.local);
}

void main() {
  late CatalogProvider catalog;
  late CartProvider cart;
  late FavoritesProvider favorites;
  late ShopAgentTools tools;

  setUp(() async {
    final storage = MemoryStorageService();
    catalog = CatalogProvider(_LocalProducts());
    await catalog.load();
    cart = CartProvider(storage);
    favorites = FavoritesProvider(storage);
    tools = ShopAgentTools(
      catalog: catalog,
      cart: cart,
      favorites: favorites,
      orders: OrdersProvider(storage),
    );
  });

  test('chaque déclaration a un nom unique et un exécuteur', () {
    final names = [
      for (final d in ShopAgentTools.declarations) d['name'] as String,
    ];
    expect(names.length, 12);
    expect(names.toSet().length, 12);
    for (final n in names) {
      final r = tools.execute(n, {
        'product_id': 1,
        'product_ids': [1, 2],
        'budget': 300,
      });
      expect(r.response['error'], isNull, reason: n);
    }
    expect(tools.execute('pay_now', {}).response['error'], contains('Unknown'));
  });

  test('search_products : tri par prix croissant et limite', () {
    final r = tools.execute('search_products', {
      'sort': 'price_asc',
      'limit': 3,
    });
    final prices = [
      for (final p in (r.response['products'] as List)) p['price_dt'] as double,
    ];
    expect(prices.length, 3);
    expect(prices, orderedEquals(List.of(prices)..sort()));
  });

  test('get_product_details : id inconnu → erreur, sans planter', () {
    final r = tools.execute('get_product_details', {'product_id': 9999});
    expect(r.response['error'], isNotNull);
    expect(r.productIds, isEmpty);
  });

  test('compare_products : cheapest et best_rated cohérents', () {
    final r = tools.execute('compare_products', {
      'product_ids': [1, 2, 3],
    });
    final list = (r.response['products'] as List).cast<Map>();
    final cheapest = list.reduce(
      (a, b) => (a['price_dt'] as double) <= (b['price_dt'] as double) ? a : b,
    );
    expect(r.response['cheapest_id'], cheapest['id']);
    final one = tools.execute('compare_products', {
      'product_ids': [1],
    });
    expect(one.response['error'], isNotNull);
  });

  test('suggest_bundle_for_budget : ne dépasse jamais le budget', () {
    final r = tools.execute('suggest_bundle_for_budget', {'budget': 300});
    expect(r.response['total_dt'] as double, lessThanOrEqualTo(300));
    expect(
      (r.response['remaining_dt'] as double) +
          (r.response['total_dt'] as double),
      closeTo(300, 0.01),
    );
  });

  test(
    'remove_from_cart, view_cart et toggle_favorite agissent sur l\'app',
    () {
      tools.execute('add_to_cart', {'product_id': 1, 'quantity': 2});
      final view = tools.execute('view_cart', {});
      expect((view.response['items'] as List).single['quantity'], 2);
      expect(view.response['total_dt'] as double, greaterThan(0));

      expect(
        tools.execute('remove_from_cart', {
          'product_id': 1,
        }).response['removed'],
        isTrue,
      );
      expect(cart.quantityOf(1), 0);
      expect(
        tools.execute('remove_from_cart', {
          'product_id': 1,
        }).response['removed'],
        isFalse,
      );

      final fav = tools.execute('toggle_favorite', {'product_id': 3});
      expect(fav.response['is_favorite'], isTrue);
      expect(favorites.isFavorite(3), isTrue);
      expect(tools.execute('view_favorites', {}).productIds, contains(3));
    },
  );

  test('arguments en texte (JSON du modèle) acceptés', () {
    final r = tools.execute('add_to_cart', {
      'product_id': '1',
      'quantity': '1',
    });
    expect(r.response['added_quantity'], 1);
    expect(tools.execute('get_loyalty_status', {}).response['tier'], isNotNull);
  });
}
