import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/product.dart';
import '../providers/cart_provider.dart';
import '../providers/catalog_provider.dart';
import '../providers/theme_provider.dart';
import '../services/product_service.dart';
import '../utils/catalog_utils.dart';
import '../widgets/empty_state.dart';
import '../widgets/product_tile.dart';
import 'ai_assistant_screen.dart';
import 'assistant_sheet.dart';
import 'product_detail_screen.dart';

/// Ouvre la fiche produit (utilisé par la grille, les favoris, les recos…).
void openProduct(BuildContext context, Product product) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (context) => ProductDetailScreen(productId: product.id),
    ),
  );
}

class HomeScreen extends StatefulWidget {
  final VoidCallback? onOpenCart;
  const HomeScreen({super.key, this.onOpenCart});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Widget _chip(CatalogProvider catalog, String label, String? value) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: catalog.selectedCategory == value,
        onSelected: (_) => catalog.selectCategory(value),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogProvider>();
    final scheme = Theme.of(context).colorScheme;
    final visibleProducts = catalog.visibleProducts;
    final cartCount = context.select<CartProvider, int>((c) => c.itemCount);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'MiniShop',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Assistant budget',
            onPressed: () => showAssistantSheet(context),
            icon: const Icon(Icons.savings_outlined),
          ),
          IconButton(
            tooltip: 'Thème clair / sombre',
            onPressed: () => context.read<ThemeProvider>().toggle(
              Theme.of(context).brightness,
            ),
            icon: Icon(
              Theme.of(context).brightness == Brightness.dark
                  ? Icons.light_mode
                  : Icons.dark_mode,
            ),
          ),
          IconButton(
            tooltip: 'Panier',
            onPressed: widget.onOpenCart,
            icon: Badge(
              isLabelVisible: cartCount > 0,
              label: Text('$cartCount'),
              child: const Icon(Icons.shopping_cart),
            ),
          ),
        ],
      ),
      // compact et entre les deux colonnes : la version large, à droite,
      // masquait le prix et le bouton d'ajout au panier
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: FloatingActionButton.small(
        heroTag: 'ai',
        tooltip: 'Assistant IA',
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const AiAssistantScreen()),
        ),
        child: const Icon(Icons.auto_awesome),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
            child: SearchBar(
              controller: _searchController,
              hintText: 'Rechercher un produit, une marque…',
              leading: const Icon(Icons.search),
              elevation: const WidgetStatePropertyAll(0),
              onChanged: catalog.setQuery,
              trailing: [
                if (catalog.query.isNotEmpty)
                  IconButton(
                    tooltip: 'Effacer',
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      _searchController.clear();
                      catalog.setQuery('');
                    },
                  ),
                PopupMenuButton<SortOption>(
                  tooltip: 'Trier',
                  icon: const Icon(Icons.sort),
                  initialValue: catalog.sort,
                  onSelected: catalog.setSort,
                  itemBuilder: (_) => [
                    for (final o in SortOption.values)
                      CheckedPopupMenuItem(
                        value: o,
                        checked: o == catalog.sort,
                        child: Text(sortLabel(o)),
                      ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              children: [
                _chip(catalog, 'Tous', null),
                for (final c in catalog.categories)
                  _chip(catalog, categoryLabel(c), c),
              ],
            ),
          ),
          if (catalog.isOffline)
            Container(
              width: double.infinity,
              color: scheme.tertiaryContainer,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                children: [
                  Icon(
                    Icons.cloud_off,
                    size: 16,
                    color: scheme.onTertiaryContainer,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      catalog.source == CatalogSource.cache
                          ? 'Hors ligne : dernier catalogue enregistré'
                          : 'Hors ligne : catalogue réduit',
                      style: TextStyle(color: scheme.onTertiaryContainer),
                    ),
                  ),
                  TextButton(
                    onPressed: catalog.load,
                    child: const Text('Réessayer'),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
            child: Row(
              children: [
                Text(
                  '${visibleProducts.length} produit(s)',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
                const Spacer(),
                Text(
                  sortLabel(catalog.sort),
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          Expanded(
            child: catalog.isLoading && catalog.products.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: catalog.load,
                    child: visibleProducts.isEmpty
                        ? ListView(
                            children: const [
                              SizedBox(height: 40),
                              EmptyState(
                                icon: Icons.search_off,
                                title: 'Aucun résultat',
                                message: 'Essayez un autre mot-clé ou une autre catégorie.',
                              ),
                            ],
                          )
                        : GridView.builder(
                            padding: const EdgeInsets.fromLTRB(12, 8, 12, 88),
                            gridDelegate:
                                const SliverGridDelegateWithMaxCrossAxisExtent(
                                  maxCrossAxisExtent:
                                      220, // 2 colonnes sur téléphone
                                  mainAxisSpacing: 12,
                                  crossAxisSpacing: 12,
                                  childAspectRatio: 0.68,
                                ),
                            itemCount: visibleProducts.length,
                            itemBuilder: (context, index) {
                              final product = visibleProducts[index];
                              // Apparition en fondu + glissement, décalée par index
                              return TweenAnimationBuilder<double>(
                                key: ValueKey(product.id),
                                tween: Tween(begin: 0, end: 1),
                                duration: Duration(
                                  milliseconds: 300 + (index % 6) * 70,
                                ),
                                curve: Curves.easeOutCubic,
                                builder: (_, t, child) => Opacity(
                                  opacity: t,
                                  child: Transform.translate(
                                    offset: Offset(0, 24 * (1 - t)),
                                    child: child,
                                  ),
                                ),
                                child: ProductTile(
                                  product: product,
                                  onTap: () => openProduct(context, product),
                                ),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}
