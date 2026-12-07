import 'dart:io';

import 'package:flutter/services.dart';

const _channel = MethodChannel('minishop/voice');

bool get isSupported => Platform.isAndroid;

Future<String?> listen(String locale) async {
  if (!isSupported) return null;
  return _channel.invokeMethod<String>('listen', {'locale': locale});
}

Future<void> speak(String text, String locale) async {
  if (!isSupported || text.isEmpty) return;
  await _channel.invokeMethod<void>('speak', {'text': text, 'locale': locale});
}

Future<void> stop() async {
  if (!isSupported) return;
  await _channel.invokeMethod<void>('stop');
}
