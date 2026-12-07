import 'package:web/web.dart' as web;

Future<String?> readValue(String key) async =>
    web.window.localStorage.getItem('minishop_$key');

Future<void> writeValue(String key, String value) async =>
    web.window.localStorage.setItem('minishop_$key', value);
