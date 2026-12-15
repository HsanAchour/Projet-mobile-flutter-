import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'providers/ai_assistant_provider.dart';
import 'providers/cart_provider.dart';
import 'providers/catalog_provider.dart';
import 'providers/favorites_provider.dart';
import 'providers/orders_provider.dart';
import 'providers/theme_provider.dart';
import 'screens/main_shell.dart';
import 'services/gemini_service.dart';
import 'services/product_service.dart';
import 'services/shop_agent_tools.dart';
import 'services/storage_service.dart';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  final StorageService storage;
  final ProductService? productService;
  final GeminiService? geminiService;

  const MyApp({
    super.key,
    this.storage = const StorageService(),
    this.productService,
    this.geminiService,
  });

  static ThemeData _theme(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: Colors.teal,
      brightness: brightness,
    );
    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        centerTitle: false,
        scrolledUnderElevation: 2,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      // Transition de page moderne (fondu + glissement) sur toutes les plateformes
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.macOS: FadeForwardsPageTransitionsBuilder(),
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider(storage)..load()),
        ChangeNotifierProvider(
          create: (_) => CatalogProvider(
            productService ?? ProductService(storage: storage),
            storage,
          )..load(),
        ),
        ChangeNotifierProvider(create: (_) => CartProvider(storage)..load()),
        ChangeNotifierProvider(
          create: (_) => FavoritesProvider(storage)..load(),
        ),
        ChangeNotifierProvider(create: (_) => OrdersProvider(storage)..load()),
        // L'agent IA agit sur les providers déclarés au-dessus de lui
        ChangeNotifierProvider(
          create: (ctx) => AiAssistantProvider(
            geminiService ?? GeminiService(),
            () => ShopAgentTools(
              catalog: ctx.read<CatalogProvider>(),
              cart: ctx.read<CartProvider>(),
              favorites: ctx.read<FavoritesProvider>(),
              orders: ctx.read<OrdersProvider>(),
            ),
          ),
        ),
      ],
      child: Builder(
        builder: (context) => MaterialApp(
          title: 'MiniShop',
          debugShowCheckedModeBanner: false,
          // textes système (Retour, Copier, Coller…) en français
          locale: const Locale('fr'),
          supportedLocales: const [Locale('fr')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: _theme(Brightness.light),
          darkTheme: _theme(Brightness.dark),
          themeMode: context.watch<ThemeProvider>().mode,
          home: const MainShell(),
        ),
      ),
    );
  }
}
