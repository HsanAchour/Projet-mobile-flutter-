import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:minishop/data/products_data.dart';
import 'package:minishop/models/chat_message.dart';
import 'package:minishop/providers/ai_assistant_provider.dart';
import 'package:minishop/providers/cart_provider.dart';
import 'package:minishop/providers/catalog_provider.dart';
import 'package:minishop/providers/favorites_provider.dart';
import 'package:minishop/providers/orders_provider.dart';
import 'package:minishop/services/gemini_service.dart';
import 'package:minishop/services/product_service.dart';
import 'package:minishop/services/shop_agent_tools.dart';
import 'package:minishop/services/storage_service.dart';
import 'package:minishop/services/voice_service.dart';

class LocalProductService extends ProductService {
  @override
  Future<CatalogResult> fetchProducts() async =>
      CatalogResult(List.of(products), CatalogSource.local);
}

Map<String, dynamic> _call(String name, Map<String, dynamic> args) => {
  'candidates': [
    {
      'content': {
        'role': 'model',
        'parts': [
          {
            'functionCall': {'name': name, 'args': args},
            'thoughtSignature': 'sig-$name',
          },
        ],
      },
    },
  ],
};

Map<String, dynamic> _text(String t) => {
  'candidates': [
    {
      'content': {
        'role': 'model',
        'parts': [
          {'text': t},
        ],
      },
    },
  ],
};

void main() {
  late CatalogProvider catalog;
  late CartProvider cart;
  late ShopAgentTools tools;

  setUp(() async {
    final storage = MemoryStorageService();
    catalog = CatalogProvider(LocalProductService());
    await catalog.load();
    cart = CartProvider(storage);
    tools = ShopAgentTools(
      catalog: catalog,
      cart: cart,
      favorites: FavoritesProvider(storage),
      orders: OrdersProvider(storage),
    );
  });

  test('outil search_products : filtre prix et note', () {
    final r = tools.execute('search_products', {
      'max_price': 100,
      'min_rating': 4,
    });
    final found = (r.response['products'] as List).cast<Map>();
    expect(found, isNotEmpty);
    expect(found.every((p) => (p['price_dt'] as double) <= 100), isTrue);
    expect(r.productIds.length, found.length);
  });

  test('outil add_to_cart : respecte le stock', () {
    final r = tools.execute('add_to_cart', {
      'product_id': 4,
      'quantity': 5,
    }); // stock 2
    expect(r.response['quantity_in_cart'], 2);
    final out = tools.execute('add_to_cart', {'product_id': 5}); // rupture
    expect(out.response['result'], 'outOfStock');
    expect(cart.quantityOf(5), 0);
  });

  test('boucle agentique : appel d\'outils puis réponse finale', () async {
    final requests = <Map<String, dynamic>>[];
    final replies = [
      _call('search_products', {'query': 'coffee'}),
      _call('add_to_cart', {'product_id': 6, 'quantity': 2}),
      _text('J\'ai ajouté 2 cafés moulus à votre panier (25.00 DT).'),
    ];
    final client = MockClient((req) async {
      expect(req.headers['x-goog-api-key'], 'test-key');
      expect(req.url.query, isEmpty); // la clé n'est jamais dans l'URL
      requests.add(jsonDecode(req.body) as Map<String, dynamic>);
      return http.Response(
        jsonEncode(replies.removeAt(0)),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    final ai = AiAssistantProvider(
      GeminiService(apiKey: 'test-key', model: 'test-model', client: client),
      () => tools,
    );

    await ai.send('Ajoute deux paquets de café au panier');

    expect(cart.quantityOf(6), 2);
    final last = ai.messages.last;
    expect(last.role, ChatRole.assistant);
    expect(last.text, contains('2 cafés'));
    expect(last.actions.length, 2);
    expect(last.productIds, contains(6));
    // 3e requête : l'historique contient le functionCall (avec sa signature) et sa réponse
    final contents = (requests.last['contents'] as List).cast<Map>();
    expect(
      contents.any((c) => jsonEncode(c).contains('sig-add_to_cart')),
      isTrue,
    );
    expect(
      contents.last['parts'][0]['functionResponse']['name'],
      'add_to_cart',
    );
    // l'instruction système limite le domaine
    expect(
      jsonEncode(requests.first['systemInstruction']),
      contains('STRICT SCOPE'),
    );
  });

  test('sans clé API : message clair, aucun appel réseau', () async {
    var called = false;
    final ai = AiAssistantProvider(
      GeminiService(
        apiKey: '',
        client: MockClient((_) async {
          called = true;
          return http.Response('{}', 200);
        }),
      ),
      () => tools,
    );
    await ai.send('Bonjour');
    expect(called, isFalse);
    expect(ai.messages.last.role, ChatRole.error);
    expect(ai.messages.last.text, contains('GEMINI_API_KEY'));
  });

  test('erreur 429 : message de quota et tour annulé', () async {
    final ai = AiAssistantProvider(
      GeminiService(
        apiKey: 'k',
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'error': {'message': 'quota'},
            }),
            429,
          ),
        ),
      ),
      () => tools,
    );
    await ai.send('Un parfum ?');
    expect(ai.messages.last.text, contains('Quota'));
    expect(ai.isBusy, isFalse);
  });

  test('langue de lecture vocale devinée', () {
    expect(guessSpeechLocale('عندي 300 دينار', 'fr-FR'), 'ar-TN');
    expect(guessSpeechLocale('Voici les produits pour vous', 'en-US'), 'fr-FR');
    expect(
      guessSpeechLocale('Here is the best phone for you', 'fr-FR'),
      'en-US',
    );
  });
}
