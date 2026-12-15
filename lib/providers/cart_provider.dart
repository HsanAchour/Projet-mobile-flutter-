import 'package:flutter/foundation.dart';

import '../models/cart_item.dart';
import '../models/product.dart';
import '../services/storage_service.dart';
import '../utils/pricing.dart';

/// Résultat d'un ajout au panier.
enum AddResult { added, outOfStock, stockLimitReached }

/// Panier persistant. Règle métier : la quantité ne dépasse jamais le stock.
class CartProvider extends ChangeNotifier {
  static const _key = 'cart';
  final StorageService _storage;
  CartProvider(this._storage);

  final Map<int, CartItem> _items = {}; // clé = id du produit
  String? _promoCode;

  List<CartItem> get items => _items.values.toList();
  bool get isEmpty => _items.isEmpty;
  int get itemCount => _items.values.fold(0, (s, i) => s + i.quantity);
  int quantityOf(int productId) => _items[productId]?.quantity ?? 0;
  String? get promoCode => _promoCode;
  double get promoRate =>
      _promoCode == null ? 0 : (Pricing.promoRate(_promoCode!) ?? 0);

  OrderSummary summary({double loyaltyRate = 0}) => OrderSummary.compute(
    items,
    promoRate: promoRate,
    loyaltyRate: loyaltyRate,
  );

  Future<void> load() async {
    final data = await _storage.readJson(_key);
    if (data is Map<String, dynamic>) {
      for (final raw in (data['items'] as List? ?? const [])) {
        final item = CartItem.fromJson(raw as Map<String, dynamic>);
        _items[item.product.id] = item;
      }
      _promoCode = data['promo'] as String?;
      notifyListeners();
    }
  }

  AddResult add(Product product, {int quantity = 1}) {
    if (!product.inStock) return AddResult.outOfStock;
    final current = quantityOf(product.id);
    if (current >= product.stock) return AddResult.stockLimitReached;
    final newQty = (current + quantity).clamp(1, product.stock);
    _items[product.id] = CartItem(product: product, quantity: newQty);
    _save();
    return AddResult.added;
  }

  void setQuantity(int productId, int quantity) {
    final item = _items[productId];
    if (item == null) return;
    if (quantity <= 0) {
      _items.remove(productId);
    } else {
      _items[productId] = item.copyWith(
        quantity: quantity.clamp(1, item.product.stock),
      );
    }
    _save();
  }

  void remove(int productId) {
    _items.remove(productId);
    _save();
  }

  /// Remet une ligne supprimée (bouton « Annuler » du SnackBar).
  void restore(CartItem item) {
    _items[item.product.id] = item;
    _save();
  }

  /// Retourne true si le code est valide.
  bool applyPromo(String code) {
    if (Pricing.promoRate(code) == null) return false;
    _promoCode = code.trim().toUpperCase();
    _save();
    return true;
  }

  void clearPromo() {
    _promoCode = null;
    _save();
  }

  /// Met à jour le stock des produits du panier avec le catalogue frais.
  void syncWithCatalog(Product? Function(int id) lookup) {
    var changed = false;
    for (final entry in _items.entries.toList()) {
      final fresh = lookup(entry.key);
      if (fresh == null) continue;
      if (!fresh.inStock) {
        _items.remove(entry.key);
      } else {
        final old = entry.value;
        final quantity = old.quantity.clamp(1, fresh.stock);
        if (quantity == old.quantity &&
            fresh.price == old.product.price &&
            fresh.stock == old.product.stock) {
          continue; // déjà à jour
        }
        _items[entry.key] = CartItem(product: fresh, quantity: quantity);
      }
      changed = true;
    }
    if (changed) _save();
  }

  void clear() {
    _items.clear();
    _promoCode = null;
    _save();
  }

  void _save() {
    notifyListeners();
    _storage.writeJson(_key, {
      'items': [for (final i in _items.values) i.toJson()],
      'promo': _promoCode,
    });
  }
}
