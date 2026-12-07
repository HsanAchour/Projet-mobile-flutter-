import 'package:flutter/material.dart';

import '../services/storage_service.dart';

/// Thème clair / sombre / système, mémorisé entre deux lancements.
class ThemeProvider extends ChangeNotifier {
  static const _key = 'theme';
  final StorageService _storage;
  ThemeProvider(this._storage);

  ThemeMode _mode = ThemeMode.system;
  ThemeMode get mode => _mode;

  Future<void> load() async {
    final saved = await _storage.read(_key);
    _mode = ThemeMode.values.firstWhere(
      (m) => m.name == saved,
      orElse: () => ThemeMode.system,
    );
    notifyListeners();
  }

  void setMode(ThemeMode mode) {
    _mode = mode;
    notifyListeners();
    _storage.write(_key, mode.name);
  }

  /// Bascule rapide clair ↔ sombre (bouton de l'AppBar).
  void toggle(Brightness current) =>
      setMode(current == Brightness.dark ? ThemeMode.light : ThemeMode.dark);
}
