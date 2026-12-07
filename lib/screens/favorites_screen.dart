import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/catalog_provider.dart';
import '../providers/favorites_provider.dart';
import '../widgets/empty_state.dart';
import '../widgets/product_tile.dart';
import 'home_screen.dart';

class FavoritesScreen extends StatelessWidget {
  final VoidCallback? onBrowse;
  const FavoritesScreen({super.key, this.onBrowse});

  @override
  Widget build(BuildContext context) {
    final ids = context.watch<FavoritesProvider>().ids;
    final products = context
        .watch<CatalogProvider>()
        .products
        .where((p) => ids.contains(p.id))
        .toList();

    return Scaffold(
      appBar: AppBar(title: Text('Mes favoris (${products.length})')),
      body: products.isEmpty
          ? EmptyState(
              icon: Icons.favorite_border,
              title: 'Aucun favori',
              message:
                  'Touchez le cœur d\'un produit pour le retrouver ici, '
                  'même après avoir fermé l\'application.',
              action: OutlinedButton(
                onPressed: onBrowse,
                child: const Text('Parcourir la boutique'),
              ),
            )
          : GridView.builder(
              padding: const EdgeInsets.all(12),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 220,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.68,
              ),
              itemCount: products.length,
              itemBuilder: (context, i) => ProductTile(
                product: products[i],
                hero: false, // l'onglet Boutique porte déjà ce Hero
                onTap: () => openProduct(context, products[i]),
              ),
            ),
    );
  }
}
