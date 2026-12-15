import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../providers/cart_provider.dart';
import '../providers/catalog_provider.dart';
import '../providers/favorites_provider.dart';
import '../utils/catalog_utils.dart';
import '../widgets/favorite_button.dart';
import '../widgets/product_image.dart';
import '../widgets/product_tile.dart';
import '../widgets/quantity_selector.dart';
import '../widgets/rating_stars.dart';
import 'home_screen.dart';

class ProductDetailScreen extends StatefulWidget {
  final int productId;

  const ProductDetailScreen({super.key, required this.productId});

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  int _quantity = 1;
  int _imageIndex = 0;

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogProvider>();
    final product = catalog.byId(widget.productId);
    if (product == null) {
      return Scaffold(
        appBar: AppBar(), // garde la flèche de retour
        body: const Center(child: Text('Produit introuvable')),
      );
    }
    final scheme = Theme.of(context).colorScheme;
    final inCart = context.select<CartProvider, int>(
      (c) => c.quantityOf(product.id),
    );
    final remaining = product.stock - inCart; // ce qu'on peut encore ajouter
    final qty = _quantity.clamp(1, remaining < 1 ? 1 : remaining);
    final favorites = context.select<FavoritesProvider, Set<int>>((f) => f.ids);
    final recos = recommendations(
      product,
      catalog.products,
      favoriteIds: favorites,
    );
    final images = product.images.isEmpty
        ? <String?>[product.thumbnail]
        : product.images;

    return Scaffold(
      appBar: AppBar(
        title: Text(product.title, overflow: TextOverflow.ellipsis),
        actions: [FavoriteButton(productId: product.id)],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SizedBox(
            height: 260,
            child: images.length == 1
                ? ProductImage(
                    product: product,
                    url: images.first,
                    iconSize: 96,
                  )
                : PageView.builder(
                    itemCount: images.length,
                    onPageChanged: (i) => setState(() => _imageIndex = i),
                    itemBuilder: (_, i) => ProductImage(
                      product: product,
                      url: images[i],
                      hero: i == 0,
                      iconSize: 96,
                    ),
                  ),
          ),
          if (images.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (int i = 0; i < images.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: i == _imageIndex ? 18 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: i == _imageIndex
                            ? scheme.primary
                            : scheme.outlineVariant,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 16),
          Text(
            [
              if (product.brand != null) product.brand!,
              categoryLabel(product.category),
            ].join(' • '),
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
          Text(
            product.title,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                product.formattedPrice,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: scheme.primary,
                ),
              ),
              if (product.hasDiscount) ...[
                const SizedBox(width: 8),
                Text(
                  '${product.oldPrice.toStringAsFixed(2)} DT',
                  style: TextStyle(
                    decoration: TextDecoration.lineThrough,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              const Spacer(),
              RatingStars(rating: product.rating),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              Chip(
                avatar: Icon(
                  product.inStock ? Icons.check_circle : Icons.cancel,
                  size: 18,
                  color: product.inStock ? Colors.green : Colors.red,
                ),
                label: Text(
                  product.inStock
                      ? (product.lowStock
                            ? 'Plus que ${product.stock} en stock'
                            : 'En stock (${product.stock})')
                      : 'Rupture de stock',
                ),
              ),
              if (product.hasDiscount)
                Chip(
                  avatar: const Icon(Icons.local_offer, size: 18),
                  label: Text('-${product.discountPercentage.round()}%'),
                ),
              if (inCart > 0)
                Chip(
                  avatar: const Icon(Icons.shopping_cart, size: 18),
                  label: Text('$inCart dans le panier'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(product.description, style: const TextStyle(fontSize: 16)),
          if (recos.isNotEmpty) ...[
            const SizedBox(height: 24),
            Row(
              children: [
                Icon(Icons.auto_awesome, color: scheme.primary, size: 20),
                const SizedBox(width: 6),
                Text(
                  'Vous aimerez aussi',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 250,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: recos.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) => SizedBox(
                  width: 160,
                  child: ProductTile(
                    product: recos[i],
                    onTap: () => openProduct(context, recos[i]),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              QuantitySelector(
                value: qty,
                max: remaining < 1 ? 1 : remaining,
                onChanged: (v) => setState(() => _quantity = v),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                  icon: const Icon(Icons.add_shopping_cart),
                  label: Text(
                    !product.inStock
                        ? 'Rupture de stock'
                        : remaining < 1
                        ? 'Stock max. au panier'
                        : 'Ajouter au panier',
                  ),
                  // null : le bouton est grisé (rupture ou stock déjà dans le panier)
                  onPressed: product.inStock && remaining > 0
                      ? () => _addToCart(context, product, qty)
                      : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _addToCart(BuildContext context, Product product, int qty) {
    context.read<CartProvider>().add(product, quantity: qty);
    setState(() => _quantity = 1);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text('$qty × ${product.title} ajouté au panier'),
        ),
      );
  }
}
