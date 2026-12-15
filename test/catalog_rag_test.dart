import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:minishop/models/cart_item.dart';
import 'package:minishop/models/chat_message.dart';
import 'package:minishop/models/product.dart';
import 'package:minishop/providers/ai_assistant_provider.dart';
import 'package:minishop/providers/cart_provider.dart';
import 'package:minishop/providers/catalog_provider.dart';
import 'package:minishop/providers/favorites_provider.dart';
import 'package:minishop/providers/orders_provider.dart';
import 'package:minishop/services/gemini_service.dart';
import 'package:minishop/services/product_service.dart';
import 'package:minishop/services/shop_agent_tools.dart';
import 'package:minishop/services/storage_service.dart';

/// Copie du vrai catalogue dummyjson (194 produits).
final _json = File('test/fixtures/catalog.json').readAsStringSync();

http.Response _ok(String body) => http.Response.bytes(utf8.encode(body), 200);

String _reply(String text) => jsonEncode({
  'candidates': [
    {
      'content': {
        'role': 'model',
        'parts': [
          {'text': text},
        ],
      },
    },
  ],
});

void main() {
  late MemoryStorageService storage;
  late CatalogProvider catalog;
  late CartProvider cart;
  late bool online;
  late Uri lastUrl;

  ProductService service() => ProductService(
    storage: storage,
    client: MockClient((req) async {
      lastUrl = req.url;
      if (!online) throw http.ClientException('hors ligne');
      return _ok(_json);
    }),
  );

  ShopAgentTools tools() => ShopAgentTools(
    catalog: catalog,
    cart: cart,
    favorites: FavoritesProvider(storage),
    orders: OrdersProvider(storage),
  );

  AiAssistantProvider assistant(MockClientHandler handler) =>
      AiAssistantProvider(
        GeminiService(
          apiKey: 'k',
          client: MockClient(handler),
          retryDelays: const [Duration.zero, Duration.zero],
        ),
        tools,
      );

  setUp(() async {
    storage = MemoryStorageService();
    online = true;
    catalog = CatalogProvider(service(), storage);
    await catalog.load();
    cart = CartProvider(storage);
  });

  test('tout le catalogue est chargé, pas seulement 100 produits', () {
    expect(lastUrl.queryParameters['limit'], '0');
    expect(catalog.products.length, 194);
    expect(catalog.categories, containsAll(['smartphones', 'tablets']));
  });

  group('RAG : la bonne famille arrive en tête', () {
    const cases = {
      'Je cherche un smartphone à moins de 1500 DT': 'smartphones',
      'telephone': 'smartphones',
      'n7eb telifoun b9al men 1500 DT': 'smartphones',
      'نحب تلفون': 'smartphones',
      'samsoung': 'smartphones',
      'un ordinateur pour mes études': 'laptops',
      'parfum': 'fragrances',
      'عطر': 'fragrances',
      'une montre pour homme': 'mens-watches',
      'karhba': 'vehicle',
      'lunettes de soleil': 'sunglasses',
      'une robe rouge': 'womens-dresses',
      'écouteurs': 'mobile-accessories',
      'tablette': 'tablets',
      'bijoux': 'womens-jewellery',
      'running shoes': 'mens-shoes',
      'epicerie': 'groceries',
    };
    cases.forEach((query, category) {
      test(query, () {
        final found = catalog.retrieve(query);
        expect(found, isNotEmpty);
        expect(
          found.take(3).map((p) => p.category),
          everyElement(category),
          reason: [for (final p in found) p.title].join(', '),
        );
      });
    });

    test('produits précis', () {
      String first(String q) => catalog.retrieve(q).first.title.toLowerCase();
      expect(first('café'), contains('coffee'));
      expect(first('iphone 13 pro'), 'iphone 13 pro');
      expect(first('mascara essence'), contains('mascara'));
      expect(first('couteau'), contains('knife'));
    });

    test('chaque produit se retrouve par son propre titre', () {
      for (final p in catalog.products) {
        expect(
          catalog.retrieve(p.title, limit: 5).map((r) => r.id),
          contains(p.id),
          reason: p.title,
        );
      }
    });

    test('question sans rapport : rien n\'est inventé', () {
      expect(catalog.retrieve('zzzz qqqq'), isEmpty);
      expect(catalog.retrieve(''), isEmpty);
    });
  });

  test('recherche de la boutique : accents, mots séparés, français', () {
    int count(String q) {
      catalog.setQuery(q);
      return catalog.visibleProducts.length;
    }

    expect(count('epicerie'), 27);
    expect(count('téléphone'), greaterThanOrEqualTo(16));
    expect(count('pro iphone'), 1);
    expect(count('zzzzzz'), 0);
    expect(count(''), 194);
  });

  test('outil search_products : prix, et catégorie inventée tolérée', () {
    final r = tools().execute('search_products', {
      'query': 'phone',
      'category': 'phones',
      'max_price': 1500,
      'limit': 20,
    });
    final found = (r.response['products'] as List).cast<Map>();
    final expected = catalog.products.where(
      (p) => p.category == 'smartphones' && p.price <= 1500,
    );
    expect(expected, isNotEmpty);
    expect(
      found.map((p) => p['id']),
      containsAll([for (final p in expected) p.id]),
    );
    expect(found.every((p) => (p['price_dt'] as double) <= 1500), isTrue);
  });

  test('le modèle reçoit les fiches et la carte du catalogue', () async {
    final bodies = <Map<String, dynamic>>[];
    final ai = assistant((req) async {
      bodies.add(jsonDecode(req.body) as Map<String, dynamic>);
      return _ok(
        _reply('Je vous conseille le iPhone X.\nPRODUCTS: 124, 99999'),
      );
    });
    await ai.send('Je cherche un iPhone');
    final sent = jsonEncode(bodies.single['contents']);
    expect(sent, contains('CATALOG CONTEXT'));
    expect(sent, contains('#124 iPhone X'));
    final system = jsonEncode(bodies.single['systemInstruction']);
    expect(system, contains('The shop sells 194 products'));
    expect(system, contains('smartphones (Smartphones): 16 products'));

    // ligne technique masquée, numéro inexistant ignoré
    expect(ai.messages.last.text, 'Je vous conseille le iPhone X.');
    expect(ai.messages.last.productIds, [124]);

    // question suivante trop vague : on s'appuie sur la précédente
    await ai.send('et sinon ?');
    final contents = (bodies.last['contents'] as List).cast<Map>();
    expect(jsonEncode(contents.last), contains('iPhone'));
    // les anciennes fiches ne sont pas renvoyées
    expect(jsonEncode(contents.first), isNot(contains('CATALOG CONTEXT')));
  });

  test('Gemini surchargé : nouvelle tentative automatique', () async {
    var calls = 0;
    final ai = assistant(
      (_) async => ++calls < 3 ? http.Response('{}', 503) : _ok(_reply('OK')),
    );
    await ai.send('parfum');
    expect(calls, 3);
    expect(ai.messages.last.role, ChatRole.assistant);
  });

  test('modèle fermé (404) : bascule sur un autre modèle', () async {
    final models = <String>[];
    final gemini = GeminiService(
      apiKey: 'k',
      model: 'ancien-modele',
      client: MockClient((req) async {
        models.add(req.url.pathSegments.last);
        return models.length == 1
            ? http.Response('{}', 404)
            : _ok(_reply('OK'));
      }),
    );
    await AiAssistantProvider(gemini, tools).send('parfum');
    expect(models, [
      'ancien-modele:generateContent',
      'gemini-3.5-flash-lite:generateContent',
    ]);
    expect(gemini.model, 'gemini-3.5-flash-lite');
  });

  test('Gemini injoignable : les produits trouvés restent proposés', () async {
    final ai = assistant((_) async => http.Response('{}', 503));
    await ai.send('parfum');
    expect(ai.messages.last.role, ChatRole.error);
    expect(ai.messages.last.productIds, isNotEmpty);
    expect(ai.isBusy, isFalse);
  });

  test('nouvelle conversation pendant une réponse : pas de plantage', () async {
    final ai = assistant((_) async => _ok(_reply('trop tard')));
    final pending = ai.send('parfum');
    ai.clear();
    await pending;
    expect(ai.messages, isEmpty);
    expect(ai.isBusy, isFalse);
  });

  test('la mémoire de conversation est limitée', () async {
    var last = 0;
    final ai = assistant((req) async {
      last = (jsonDecode(req.body)['contents'] as List).length;
      return _ok(_reply('ok'));
    });
    for (var i = 0; i < 15; i++) {
      await ai.send('question $i');
    }
    expect(last, AiAssistantProvider.maxTurns * 2 - 1);
  });

  test('hors ligne : dernier catalogue enregistré', () async {
    online = false;
    final again = CatalogProvider(service(), storage);
    await again.load();
    expect(again.source, CatalogSource.cache);
    expect(again.isOffline, isTrue);
    expect(again.products.length, 194);
  });

  test('hors ligne sans cache : numéros distincts de ceux de l\'API', () async {
    online = false;
    storage = MemoryStorageService();
    final first = CatalogProvider(service(), storage);
    await first.load();
    expect(first.source, CatalogSource.local);
    expect(first.products.every((p) => p.id > 100000), isTrue);
    // le mascara du panier ne devient plus un smartphone
    cart.add(catalog.byId(1)!);
    cart.syncWithCatalog(first.byId);
    expect(cart.items.single.product.title, contains('Mascara'));
  });

  test('le stock vendu reste déduit après relance', () async {
    final Product p = catalog.byId(1)!;
    catalog.decrementStock([CartItem(product: p, quantity: 3)]);
    final again = CatalogProvider(service(), storage);
    await again.load();
    expect(again.byId(1)!.stock, p.stock - 3);
  });
}
