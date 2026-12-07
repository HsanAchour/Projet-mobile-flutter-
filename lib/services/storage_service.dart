import 'dart:convert';

import 'storage_backend_io.dart'
    if (dart.library.js_interop) 'storage_backend_web.dart'
    as backend;

/// Persistance locale clé → JSON, sans plugin natif :
/// - Web : `window.localStorage`
/// - Android / desktop : un petit fichier JSON par clé dans le dossier de l'app.
class StorageService {
  const StorageService();

  Future<String?> read(String key) => backend.readValue(key);

  Future<void> write(String key, String value) =>
      backend.writeValue(key, value);

  Future<dynamic> readJson(String key) async {
    final raw = await read(key);
    if (raw == null || raw.isEmpty) return null;
    try {
      return jsonDecode(raw);
    } catch (_) {
      return null; // donnée corrompue : on repart de zéro
    }
  }

  Future<void> writeJson(String key, Object? value) =>
      write(key, jsonEncode(value));
}

/// Version en mémoire, utilisée dans les tests.
class MemoryStorageService extends StorageService {
  MemoryStorageService();
  final Map<String, String> _data = {};

  @override
  Future<String?> read(String key) async => _data[key];

  @override
  Future<void> write(String key, String value) async => _data[key] = value;
}
