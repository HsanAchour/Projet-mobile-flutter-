import 'package:flutter/foundation.dart';

import '../models/cart_item.dart';
import '../models/order.dart';
import '../services/storage_service.dart';
import '../utils/loyalty.dart';
import '../utils/pricing.dart';

/// Historique des commandes, points fidélité et statistiques d'achat.
class OrdersProvider extends ChangeNotifier {
  static const _key = 'orders';
  final StorageService _storage;
  OrdersProvider(this._storage);

  final List<Order> _orders = [];

  /// Les plus récentes en premier.
  List<Order> get orders => List.unmodifiable(_orders.reversed);
  int get points => _orders.fold(0, (s, o) => s + o.pointsEarned);
  LoyaltyTier get tier => tierFor(points);
  double get totalSpent => _orders.fold(0, (s, o) => s + o.total);
  double get averageBasket => _orders.isEmpty ? 0 : totalSpent / _orders.length;
  int get itemsBought => _orders.fold(0, (s, o) => s + o.itemCount);
  double get totalSaved => _orders.fold(0, (s, o) => s + o.discount);

  /// Dépenses par catégorie, de la plus grosse à la plus petite.
  List<MapEntry<String, double>> get spendingByCategory {
    final map = <String, double>{};
    for (final o in _orders) {
      for (final i in o.items) {
        map[i.product.category] = (map[i.product.category] ?? 0) + i.lineTotal;
      }
    }
    return map.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  }

  Future<void> load() async {
    final data = await _storage.readJson(_key);
    if (data is List) {
      _orders
        ..clear()
        ..addAll(data.map((e) => Order.fromJson(e as Map<String, dynamic>)));
      notifyListeners();
    }
  }

  Order placeOrder({
    required List<CartItem> items,
    required OrderSummary summary,
    required String paymentMethod,
    required String customerName,
  }) {
    final now = DateTime.now();
    final order = Order(
      id: 'CMD-${now.millisecondsSinceEpoch.toString().substring(5)}',
      date: now,
      items: List.of(items),
      subtotal: summary.subtotal,
      discount: summary.discount,
      deliveryFee: summary.deliveryFee,
      total: summary.total,
      pointsEarned: summary.pointsEarned,
      paymentMethod: paymentMethod,
      customerName: customerName,
    );
    _orders.add(order);
    notifyListeners();
    _storage.writeJson(_key, [for (final o in _orders) o.toJson()]);
    return order;
  }
}
