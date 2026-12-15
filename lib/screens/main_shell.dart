import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/cart_provider.dart';
import '../providers/catalog_provider.dart';
import '../providers/favorites_provider.dart';
import 'cart_screen.dart';
import 'favorites_screen.dart';
import 'home_screen.dart';
import 'profile_screen.dart';

/// Squelette de l'app : barre de navigation Material 3 à 4 onglets.
/// IndexedStack garde l'état de chaque onglet (scroll, recherche…).
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  late final CatalogProvider _catalog;
  late final CartProvider _cart;

  @override
  void initState() {
    super.initState();
    // Le panier enregistré garde une copie des produits : on l'aligne sur le
    // catalogue (prix, stock) dès que l'un ou l'autre change.
    _catalog = context.read<CatalogProvider>()..addListener(_syncCart);
    _cart = context.read<CartProvider>()..addListener(_syncCart);
  }

  @override
  void dispose() {
    _catalog.removeListener(_syncCart);
    _cart.removeListener(_syncCart);
    super.dispose();
  }

  void _syncCart() => _cart.syncWithCatalog(_catalog.byId);

  void _goTo(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) {
    final cartCount = context.select<CartProvider, int>((c) => c.itemCount);
    final favCount = context.select<FavoritesProvider, int>((f) => f.count);

    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          HomeScreen(onOpenCart: () => _goTo(2)),
          FavoritesScreen(onBrowse: () => _goTo(0)),
          CartScreen(onBrowse: () => _goTo(0)),
          const ProfileScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _goTo,
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.storefront_outlined),
            selectedIcon: Icon(Icons.storefront),
            label: 'Boutique',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: favCount > 0,
              label: Text('$favCount'),
              child: const Icon(Icons.favorite_border),
            ),
            selectedIcon: const Icon(Icons.favorite),
            label: 'Favoris',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: cartCount > 0,
              label: Text('$cartCount'),
              child: const Icon(Icons.shopping_cart_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: cartCount > 0,
              label: Text('$cartCount'),
              child: const Icon(Icons.shopping_cart),
            ),
            label: 'Panier',
          ),
          const NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}
