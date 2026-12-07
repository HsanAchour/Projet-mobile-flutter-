import 'package:flutter/material.dart';

import '../models/product.dart';

// Retourne l'icône qui correspond à la catégorie
IconData iconForCategory(String category) {
  switch (category) {
    case 'smartphones':
      return Icons.smartphone;
    case 'laptops':
      return Icons.laptop;
    case 'tablets':
      return Icons.tablet_mac;
    case 'mobile-accessories':
      return Icons.headphones;
    case 'furniture':
      return Icons.chair;
    case 'home-decoration':
      return Icons.light;
    case 'groceries':
      return Icons.local_grocery_store;
    case 'beauty':
    case 'skin-care':
      return Icons.face_retouching_natural;
    case 'fragrances':
      return Icons.spa;
    case 'kitchen-accessories':
      return Icons.kitchen;
    default:
      return Icons.shopping_bag;
  }
}

/// Image du produit : photo réseau si disponible, sinon l'icône de catégorie.
/// Enveloppée dans un [Hero] pour l'animation grille → fiche produit.
class ProductImage extends StatelessWidget {
  final Product product;
  final String? url; // image à afficher (par défaut la miniature)
  final bool hero;
  final double iconSize;

  const ProductImage({
    super.key,
    required this.product,
    this.url,
    this.hero = true,
    this.iconSize = 48,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final src = url ?? product.thumbnail;
    final fallback = Center(
      child: Icon(
        iconForCategory(product.category),
        size: iconSize,
        color: scheme.primary,
      ),
    );

    Widget content = Container(
      width: double.infinity, // prend toute la largeur disponible
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: src == null
          ? fallback
          : Image.network(
              src,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => fallback,
              loadingBuilder: (context, child, progress) => progress == null
                  ? child
                  : Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: scheme.primary,
                        ),
                      ),
                    ),
            ),
    );
    if (hero) {
      content = Hero(tag: 'product-${product.id}', child: content);
    }
    return content;
  }
}
