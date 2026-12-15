import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../data/products_data.dart' as local;
import '../models/product.dart';
import 'storage_service.dart';

/// D'où viennent les produits affichés.
/// [cache] = dernier catalogue en ligne, enregistré sur l'appareil.
enum CatalogSource { api, cache, local }

class CatalogResult {
  final List<Product> products;
  final CatalogSource source;
  const CatalogResult(this.products, this.source);
}

/// Récupère le catalogue depuis https://dummyjson.com/products.
/// En cas d'erreur réseau (hors ligne, timeout…), on reprend le dernier
/// catalogue enregistré ; à défaut (tout premier lancement sans réseau), les
/// produits locaux : l'app reste toujours utilisable.
class ProductService {
  static const _url =
      'https://dummyjson.com/products'
      '?limit=0&select=title,' // limit=0 : tout le catalogue
      'description,category,price,rating,stock,'
      'thumbnail,brand,discountPercentage,images,tags';
  static const _cacheKey = 'catalog';

  /// Décalage des numéros locaux : sans lui, le produit local n° 1 prendrait la
  /// place du produit n° 1 de l'API dans le panier et les favoris.
  static const int localIdOffset = 100000;

  /// Les prix de l'API sont en USD : conversion approximative en dinars.
  static const double usdToDt = 3.0;

  final http.Client _client;
  final StorageService? _storage;
  final Duration timeout;

  ProductService({
    http.Client? client,
    this._storage,
    this.timeout = const Duration(seconds: 8),
  }) : _client = client ?? http.Client();

  Future<CatalogResult> fetchProducts() async {
    try {
      final response = await _client.get(Uri.parse(_url)).timeout(timeout);
      if (response.statusCode != 200) {
        throw http.ClientException('HTTP ${response.statusCode}');
      }
      final body =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      final products = [
        for (final json in body['products'] as List)
          _fromApi(json as Map<String, dynamic>),
      ];
      if (products.isEmpty) throw const FormatException('catalogue vide');
      unawaited(
        _storage?.writeJson(_cacheKey, [for (final p in products) p.toJson()]),
      );
      return CatalogResult(products, CatalogSource.api);
    } catch (_) {
      return await _fromCache() ??
          CatalogResult([
            for (final p in local.products)
              p.copyWith(id: p.id + localIdOffset),
          ], CatalogSource.local);
    }
  }

  Future<CatalogResult?> _fromCache() async {
    try {
      final data = await _storage?.readJson(_cacheKey);
      if (data is! List || data.isEmpty) return null;
      return CatalogResult([
        for (final p in data) Product.fromJson(p as Map<String, dynamic>),
      ], CatalogSource.cache);
    } catch (_) {
      return null; // cache illisible : on l'ignore
    }
  }

  Product _fromApi(Map<String, dynamic> json) {
    final usd = (json['price'] as num).toDouble();
    return Product.fromJson({
      ...json,
      'price': double.parse((usd * usdToDt).toStringAsFixed(2)),
    });
  }
}
