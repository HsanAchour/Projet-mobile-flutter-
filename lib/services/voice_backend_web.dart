import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

JSFunction? get _recognitionCtor =>
    (globalContext['SpeechRecognition'] ??
            globalContext['webkitSpeechRecognition'])
        as JSFunction?;

bool get isSupported => _recognitionCtor != null;

web.SpeechRecognition? _current;

Future<String?> listen(String locale) {
  final ctor = _recognitionCtor;
  if (ctor == null) return Future.value(null);
  final completer = Completer<String?>();
  final rec = ctor.callAsConstructor<web.SpeechRecognition>();
  _current = rec;
  rec.lang = locale;
  rec.interimResults = false;
  rec.maxAlternatives = 1;
  rec.onresult = (web.SpeechRecognitionEvent e) {
    final text = e.results.item(0).item(0).transcript;
    if (!completer.isCompleted) completer.complete(text);
  }.toJS;
  rec.onerror = (web.Event _) {
    if (!completer.isCompleted) completer.complete(null);
  }.toJS;
  rec.onend = (web.Event _) {
    if (!completer.isCompleted) completer.complete(null);
  }.toJS;
  rec.start();
  return completer.future;
}

Future<void> speak(String text, String locale) async {
  if (text.isEmpty) return;
  final u = web.SpeechSynthesisUtterance(text)..lang = locale;
  web.window.speechSynthesis
    ..cancel()
    ..speak(u);
}

Future<void> stop() async {
  _current?.abort();
  web.window.speechSynthesis.cancel();
}
