import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../data/products_data.dart' as local;
import '../models/product.dart';

/// D'où viennent les produits affichés.
enum CatalogSource { api, local }

class CatalogResult {
  final List<Product> products;
  final CatalogSource source;
  const CatalogResult(this.products, this.source);
}

/// Récupère le catalogue depuis https://dummyjson.com/products.
/// En cas d'erreur réseau (hors ligne, timeout…), on bascule sur les
/// produits locaux : l'app reste toujours utilisable.
class ProductService {
  static const _url =
      'https://dummyjson.com/products'
      '?limit=100&select=title,description,category,price,rating,stock,'
      'thumbnail,brand,discountPercentage,images';

  /// Les prix de l'API sont en USD : conversion approximative en dinars.
  static const double usdToDt = 3.0;

  final http.Client _client;
  final Duration timeout;

  ProductService({
    http.Client? client,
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
      return CatalogResult(products, CatalogSource.api);
    } catch (_) {
      return CatalogResult(List.of(local.products), CatalogSource.local);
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
