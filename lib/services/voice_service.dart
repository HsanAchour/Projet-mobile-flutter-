import 'voice_backend_io.dart'
    if (dart.library.js_interop) 'voice_backend_web.dart'
    as backend;

/// Langues proposées pour la dictée vocale.
const voiceLocales = <(String, String)>[
  ('fr-FR', 'Français'),
  ('ar-TN', 'العربية / تونسي'),
  ('en-US', 'English'),
];

/// Reconnaissance et synthèse vocales SANS plugin :
/// - Android : SpeechRecognizer / TextToSpeech appelés depuis MainActivity.kt
///   via un MethodChannel (« minishop/voice ») ;
/// - Web : Web Speech API du navigateur (Edge, Chrome).
class VoiceService {
  const VoiceService();

  bool get isSupported => backend.isSupported;

  /// Écoute une phrase et renvoie le texte reconnu (null si annulé / rien).
  Future<String?> listen(String locale) => backend.listen(locale);

  Future<void> speak(String text, String locale) =>
      backend.speak(cleanForSpeech(text), locale);

  Future<void> stop() => backend.stop();
}

/// Langue à utiliser pour lire une réponse : arabe si le texte contient
/// de l'écriture arabe, sinon devinée à partir de mots fréquents.
String guessSpeechLocale(String text, String fallback) {
  if (RegExp(r'[؀-ۿ]').hasMatch(text)) return 'ar-TN';
  final t = ' ${text.toLowerCase()} ';
  int score(List<String> words) =>
      words.where((w) => t.contains(' $w ')).length;
  final fr = score([
    'le',
    'la',
    'les',
    'des',
    'est',
    'pour',
    'vous',
    'et',
    'une',
    'avec',
  ]);
  final en = score([
    'the',
    'is',
    'for',
    'you',
    'and',
    'with',
    'this',
    'are',
    'your',
  ]);
  if (fr == 0 && en == 0) return fallback;
  return fr >= en ? 'fr-FR' : 'en-US';
}

/// Retire le markdown et les symboles que la synthèse lirait à voix haute.
String cleanForSpeech(String text) => text
    .replaceAll(RegExp(r'[*_#`>|]'), '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();
