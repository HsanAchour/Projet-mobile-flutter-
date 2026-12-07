import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../providers/cart_provider.dart';
import 'favorite_button.dart';
import 'product_image.dart';
import 'rating_stars.dart';

class ProductTile extends StatelessWidget {
  final Product product;
  final VoidCallback onTap;

  /// Animation Hero vers la fiche : à désactiver quand le même produit peut
  /// apparaître deux fois dans la même route (onglets de l'IndexedStack).
  final bool hero;

  const ProductTile({
    super.key,
    required this.product,
    required this.onTap,
    this.hero = true,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        // rend la carte cliquable (effet d'onde)
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: ProductImage(product: product, hero: hero),
                    ),
                    if (product.hasDiscount)
                      Positioned(
                        top: 6,
                        left: 6,
                        child: _Badge(
                          text: '-${product.discountPercentage.round()}%',
                          color: scheme.error,
                          textColor: scheme.onError,
                        ),
                      ),
                    if (!product.inStock)
                      const Positioned(
                        bottom: 6,
                        left: 6,
                        child: _Badge(
                          text: 'Rupture',
                          color: Colors.black87,
                          textColor: Colors.white,
                        ),
                      )
                    else if (product.lowStock)
                      Positioned(
                        bottom: 6,
                        left: 6,
                        child: _Badge(
                          text: 'Plus que ${product.stock}',
                          color: Colors.orange.shade700,
                          textColor: Colors.white,
                        ),
                      ),
                    Positioned(
                      top: -4,
                      right: -4,
                      child: FavoriteButton(productId: product.id),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                product.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: RatingStars(rating: product.rating, size: 14),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      product.formattedPrice,
                      style: TextStyle(
                        color: scheme.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton.filledTonal(
                    visualDensity: VisualDensity.compact,
                    iconSize: 18,
                    tooltip: 'Ajout rapide au panier',
                    onPressed: product.inStock
                        ? () => quickAdd(context, product)
                        : null,
                    icon: const Icon(Icons.add_shopping_cart),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ajoute un produit au panier et affiche un SnackBar adapté au résultat.
void quickAdd(BuildContext context, Product product) {
  final result = context.read<CartProvider>().add(product);
  final message = switch (result) {
    AddResult.added => '${product.title} ajouté au panier',
    AddResult.outOfStock => '${product.title} est en rupture de stock',
    AddResult.stockLimitReached =>
      'Stock maximum atteint (${product.stock}) pour ${product.title}',
  };
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
}

class _Badge extends StatelessWidget {
  final String text;
  final Color color;
  final Color textColor;
  const _Badge({
    required this.text,
    required this.color,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: textColor,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
