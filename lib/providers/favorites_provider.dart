import 'package:flutter/foundation.dart';

import '../services/storage_service.dart';

/// Favoris persistants (on stocke seulement les identifiants).
class FavoritesProvider extends ChangeNotifier {
  static const _key = 'favorites';
  final StorageService _storage;
  FavoritesProvider(this._storage);

  final Set<int> _ids = {};
  Set<int> get ids => Set.unmodifiable(_ids);
  int get count => _ids.length;
  bool isFavorite(int id) => _ids.contains(id);

  Future<void> load() async {
    final data = await _storage.readJson(_key);
    if (data is List) {
      _ids.addAll(data.whereType<int>());
      notifyListeners();
    }
  }

  void toggle(int id) {
    if (!_ids.remove(id)) _ids.add(id);
    notifyListeners();
    _storage.writeJson(_key, _ids.toList());
  }
}
