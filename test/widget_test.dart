import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:minishop/data/products_data.dart';
import 'package:minishop/main.dart';
import 'package:minishop/models/cart_item.dart';
import 'package:minishop/providers/cart_provider.dart';
import 'package:minishop/services/product_service.dart';
import 'package:minishop/services/storage_service.dart';
import 'package:minishop/utils/catalog_utils.dart';
import 'package:minishop/utils/loyalty.dart';
import 'package:minishop/utils/pricing.dart';
import 'package:minishop/utils/shopping_assistant.dart';
import 'package:minishop/widgets/favorite_button.dart';

/// Service qui renvoie directement le catalogue local (pas de réseau en test).
class LocalProductService extends ProductService {
  @override
  Future<CatalogResult> fetchProducts() async =>
      CatalogResult(List.of(products), CatalogSource.local);
}

void main() {
  group('Logique métier', () {
    test('le panier ne dépasse jamais le stock', () {
      final cart = CartProvider(MemoryStorageService());
      final sofa = products.firstWhere((p) => p.id == 4); // stock 2
      expect(cart.add(sofa), AddResult.added);
      expect(cart.add(sofa), AddResult.added);
      expect(cart.add(sofa), AddResult.stockLimitReached);
      expect(cart.quantityOf(4), 2);
      final lamp = products.firstWhere((p) => p.id == 5); // stock 0
      expect(cart.add(lamp), AddResult.outOfStock);
    });

    test('récapitulatif : promo, fidélité et livraison', () {
      final coffee = products.firstWhere((p) => p.id == 6); // 12.50 DT
      final s = OrderSummary.compute(
        [CartItem(product: coffee, quantity: 4)], // 50 DT
        promoRate: 0.10,
        loyaltyRate: 0.05,
      );
      expect(s.subtotal, 50);
      expect(s.promoDiscount, closeTo(5, 1e-9));
      expect(s.loyaltyDiscount, closeTo(2.25, 1e-9));
      expect(s.deliveryFee, Pricing.deliveryFee);
      expect(s.total, closeTo(49.75, 1e-9));
      expect(s.pointsEarned, 4);
    });

    test('niveaux de fidélité', () {
      expect(tierFor(0), LoyaltyTier.bronze);
      expect(tierFor(150), LoyaltyTier.argent);
      expect(tierFor(300), LoyaltyTier.or);
      expect(progressToNextTier(50), 0.5);
    });

    test('recherche et tri', () {
      expect(searchProducts(products, 'café').single.id, 6);
      final sorted = sortProducts(products, SortOption.priceAsc);
      expect(sorted.first.price <= sorted.last.price, isTrue);
    });

    test('l\'assistant respecte le budget et ignore les ruptures', () {
      final s = suggestBundle(products, budget: 400);
      expect(s.total <= 400, isTrue);
      expect(s.products.every((p) => p.inStock), isTrue);
      expect(s.products, isNotEmpty);
    });

    test('recommandations : jamais le produit lui-même', () {
      final phone = products.first;
      final recos = recommendations(phone, products);
      expect(recos.any((p) => p.id == phone.id), isFalse);
    });
  });

  testWidgets('accueil : grille, favoris et navigation', (tester) async {
    await tester.pumpWidget(
      MyApp(
        storage: MemoryStorageService(),
        productService: LocalProductService(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('MiniShop'), findsOneWidget);
    expect(find.byType(FavoriteButton), findsWidgets);

    // Ajouter un favori met à jour le badge de l'onglet Favoris
    await tester.tap(find.byType(FavoriteButton).first);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.favorite), findsWidgets);

    await tester.tap(find.text('Favoris'));
    await tester.pumpAndSettle();
    expect(find.text('Mes favoris (1)'), findsOneWidget);
  });

  testWidgets('achat complet : total exact puis retour à la boutique', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MyApp(
        storage: MemoryStorageService(),
        productService: LocalProductService(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Ajout rapide au panier').first);
    await tester.pumpAndSettle();
    // laisse disparaître le message « ajouté », posé sur le bouton Commander
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Panier').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Commander • 899.00 DT'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Test Client');
    await tester.enterText(fields.at(1), '20 123 456');
    await tester.enterText(fields.at(2), 'Rue de Carthage 12');
    await tester.tap(find.text('Payer 899.00 DT'));
    await tester.pumpAndSettle(const Duration(seconds: 2));

    expect(find.text('Commande confirmée !'), findsOneWidget);
    expect(find.text('899.00 DT'), findsOneWidget);
    await tester.tap(find.text('Retour à la boutique'));
    await tester.pumpAndSettle();
    expect(find.text('MiniShop'), findsOneWidget);
    expect(find.text('Votre panier est vide'), findsNothing);
  });
}
