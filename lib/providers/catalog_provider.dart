import 'package:flutter/foundation.dart';

import '../models/cart_item.dart';
import '../models/product.dart';
import '../services/product_service.dart';
import '../utils/catalog_utils.dart' as utils;
import '../utils/catalog_utils.dart' show SortOption;

/// État du catalogue : chargement, filtres (catégorie, recherche, tri) et stock.
class CatalogProvider extends ChangeNotifier {
  final ProductService _service;
  CatalogProvider(this._service);

  List<Product> _products = [];
  bool _isLoading = false;
  CatalogSource? _source;
  String? _selectedCategory; // null = toutes les catégories
  String _query = '';
  SortOption _sort = SortOption.pertinence;

  List<Product> get products => _products;
  bool get isLoading => _isLoading;
  CatalogSource? get source => _source;
  bool get isOffline => _source == CatalogSource.local;
  String? get selectedCategory => _selectedCategory;
  String get query => _query;
  SortOption get sort => _sort;

  List<String> get categories => utils.categories(_products);

  /// Produits visibles = catégorie ∩ recherche, puis tri.
  List<Product> get visibleProducts {
    var list = _selectedCategory == null
        ? _products
        : utils.byCategory(_products, _selectedCategory!);
    list = utils.searchProducts(list, _query);
    return utils.sortProducts(list, _sort);
  }

  Product? byId(int id) {
    for (final p in _products) {
      if (p.id == id) return p;
    }
    return null;
  }

  Future<void> load() async {
    _isLoading = true;
    notifyListeners();
    final result = await _service.fetchProducts();
    _products = result.products;
    _source = result.source;
    if (_selectedCategory != null && !categories.contains(_selectedCategory)) {
      _selectedCategory = null;
    }
    _isLoading = false;
    notifyListeners();
  }

  void selectCategory(String? category) {
    _selectedCategory = category;
    notifyListeners();
  }

  void setQuery(String value) {
    _query = value;
    notifyListeners();
  }

  void setSort(SortOption option) {
    _sort = option;
    notifyListeners();
  }

  /// Après une commande : on retire les quantités achetées du stock.
  void decrementStock(List<CartItem> items) {
    final bought = {for (final i in items) i.product.id: i.quantity};
    _products = [
      for (final p in _products)
        bought.containsKey(p.id)
            ? p.copyWith(stock: (p.stock - bought[p.id]!).clamp(0, p.stock))
            : p,
    ];
    notifyListeners();
  }
}
