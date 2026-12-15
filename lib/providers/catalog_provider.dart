import 'package:flutter/foundation.dart';

import '../models/cart_item.dart';
import '../models/product.dart';
import '../services/catalog_rag.dart';
import '../services/product_service.dart';
import '../services/storage_service.dart';
import '../utils/catalog_utils.dart' as utils;
import '../utils/catalog_utils.dart' show SortOption;

/// État du catalogue : chargement, filtres (catégorie, recherche, tri) et stock.
class CatalogProvider extends ChangeNotifier {
  static const _soldKey = 'sold';
  final ProductService _service;
  final StorageService? _storage;
  CatalogProvider(this._service, [this._storage]);

  /// Quantités déjà achetées par produit. L'API renvoie toujours le stock
  /// d'origine : on les retire à chaque chargement.
  Map<int, int> _sold = {};

  /// Index de recherche (RAG), reconstruit à chaque chargement du catalogue.
  CatalogIndex _index = CatalogIndex(const []);

  List<Product> _products = [];
  bool _isLoading = false;
  CatalogSource? _source;
  String? _selectedCategory; // null = toutes les catégories
  String _query = '';
  SortOption _sort = SortOption.pertinence;

  List<Product> get products => _products;
  bool get isLoading => _isLoading;
  CatalogSource? get source => _source;
  bool get isOffline => _source != null && _source != CatalogSource.api;
  String? get selectedCategory => _selectedCategory;
  String get query => _query;
  SortOption get sort => _sort;

  List<String> get categories => utils.categories(_products);

  /// Produits visibles = catégorie ∩ recherche, puis tri.
  List<Product> get visibleProducts {
    var list = _selectedCategory == null
        ? _products
        : utils.byCategory(_products, _selectedCategory!);
    final exact = utils.searchProducts(list, _query);
    if (exact.isEmpty) {
      // aucun titre ne correspond : recherche par le sens (« téléphone »)
      final ids = {for (final p in list) p.id};
      list = [
        for (final p in retrieve(_query, limit: 60))
          if (ids.contains(p.id)) p,
      ];
    } else {
      list = exact;
    }
    return utils.sortProducts(list, _sort);
  }

  /// Produits les plus pertinents pour une phrase libre (RAG).
  List<Product> retrieve(String query, {int limit = 12}) => [
    for (final hit in _index.search(query, limit: limit)) ?byId(hit.productId),
  ];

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
    final sold = await _storage?.readJson(_soldKey);
    if (sold is Map) {
      _sold = {
        for (final e in sold.entries)
          int.parse('${e.key}'): (e.value as num).toInt(),
      };
    }
    _products = [
      for (final p in result.products)
        _sold.containsKey(p.id)
            ? p.copyWith(stock: (p.stock - _sold[p.id]!).clamp(0, p.stock))
            : p,
    ];
    _index = CatalogIndex(_products);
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
    bought.forEach((id, qty) => _sold[id] = (_sold[id] ?? 0) + qty);
    _storage?.writeJson(_soldKey, {
      for (final e in _sold.entries) '${e.key}': e.value,
    });
    notifyListeners();
  }
}
