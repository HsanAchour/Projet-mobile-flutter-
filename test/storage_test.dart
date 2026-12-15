import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:minishop/services/storage_service.dart';

void main() {
  // Bug constaté sur l'émulateur : deux écritures simultanées laissaient un
  // fichier « {"items":[]} » suivi de restes de l'ancien contenu.
  test('écritures rapprochées : le fichier garde la dernière valeur', () async {
    const storage = StorageService();
    final key = 'test_${DateTime.now().microsecondsSinceEpoch}';
    await Future.wait([
      for (var i = 30; i >= 0; i--)
        storage.writeJson(key, {'items': List.filled(i * 200, 'x')}),
    ]);
    expect(jsonDecode((await storage.read(key))!), {'items': <String>[]});
  });
}
