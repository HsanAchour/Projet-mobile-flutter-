import 'dart:convert';

import 'package:http/http.dart' as http;

/// Configuration fournie au lancement, jamais écrite dans le code :
///   flutter run --dart-define=GEMINI_API_KEY=... [--dart-define=GEMINI_MODEL=...]
/// (voir run_gemini.ps1).
class GeminiConfig {
  static const apiKey = String.fromEnvironment('GEMINI_API_KEY');
  static const model = String.fromEnvironment(
    'GEMINI_MODEL',
    defaultValue: 'gemini-3.5-flash-lite',
  );

  /// Modèles essayés si celui demandé n'existe plus ou est fermé à cette clé
  /// (Google réserve par exemple gemini-2.5-flash aux anciens comptes).
  static const fallbackModels = [
    'gemini-3.5-flash-lite',
    'gemini-flash-lite-latest',
    'gemini-2.5-flash',
  ];
  static bool get isConfigured => apiKey.isNotEmpty;
}

/// Erreur lisible renvoyée par l'API Gemini.
class GeminiException implements Exception {
  final int? statusCode;
  final String message;
  const GeminiException(this.message, {this.statusCode});
  @override
  String toString() => 'GeminiException($statusCode): $message';
}

/// Un appel de fonction demandé par le modèle (function calling).
class GeminiFunctionCall {
  final String name;
  final Map<String, dynamic> args;
  final String? id; // à renvoyer avec le résultat quand Gemini en donne un
  const GeminiFunctionCall(this.name, this.args, [this.id]);
}

/// Réponse d'un tour : soit du texte, soit des appels d'outils.
class GeminiTurn {
  /// Contenu brut du modèle, à renvoyer tel quel dans l'historique
  /// (il peut contenir des « thought signatures » que l'API exige).
  final Map<String, dynamic> content;
  final List<GeminiFunctionCall> calls;
  final String text;
  const GeminiTurn(this.content, this.calls, this.text);
}

/// Client REST minimal pour `generateContent` (API Google AI / Gemini).
/// Pas de SDK ni de plugin : un simple POST JSON avec le package http.
class GeminiService {
  final String apiKey;
  String get model => _model;
  String _model;
  final http.Client _client;
  final Duration timeout;

  /// Attentes avant chaque nouvelle tentative quand Gemini est surchargé.
  final List<Duration> retryDelays;

  GeminiService({
    String? apiKey,
    String? model,
    http.Client? client,
    this.timeout = const Duration(seconds: 40),
    this.retryDelays = const [Duration(seconds: 1), Duration(seconds: 3)],
  }) : apiKey = apiKey ?? GeminiConfig.apiKey,
       _model = model ?? GeminiConfig.model,
       _client = client ?? http.Client();

  bool get isConfigured => apiKey.isNotEmpty;

  Future<GeminiTurn> generate({
    required String systemInstruction,
    required List<Map<String, dynamic>> contents,
    required List<Map<String, dynamic>> functionDeclarations,
  }) async {
    if (!isConfigured) {
      throw const GeminiException('Clé API Gemini manquante');
    }
    final body = {
      'systemInstruction': {
        'parts': [
          {'text': systemInstruction},
        ],
      },
      'contents': contents,
      'tools': [
        {'functionDeclarations': functionDeclarations},
      ],
      'generationConfig': {'temperature': 0.4, 'maxOutputTokens': 4096},
    };
    final payload = jsonEncode(body);
    final untried = [
      for (final m in GeminiConfig.fallbackModels)
        if (m != _model) m,
    ];
    late http.Response res;
    for (var attempt = 0; ;) {
      try {
        res = await _client
            .post(
              Uri.parse(
                'https://generativelanguage.googleapis.com/v1beta/models/$_model:generateContent',
              ),
              headers: {
                'Content-Type': 'application/json',
                'x-goog-api-key': apiKey, // en en-tête, jamais dans l'URL
              },
              body: payload,
            )
            .timeout(timeout);
      } catch (_) {
        throw const GeminiException('connexion impossible, vérifiez Internet.');
      }
      if (res.statusCode == 404 && untried.isNotEmpty) {
        _model = untried.removeAt(0); // modèle fermé : on passe au suivant
        continue;
      }
      // 500 / 503 : surcharge passagère, on retente un peu plus tard
      final overloaded = res.statusCode == 500 || res.statusCode == 503;
      if (!overloaded || attempt >= retryDelays.length) break;
      await Future<void>.delayed(retryDelays[attempt++]);
    }
    final json = _decode(res);
    if (res.statusCode != 200) {
      final msg =
          (json['error'] as Map?)?['message'] ?? 'HTTP ${res.statusCode}';
      throw GeminiException('$msg', statusCode: res.statusCode);
    }
    final candidates = json['candidates'] as List?;
    if (candidates == null || candidates.isEmpty) {
      throw const GeminiException('Réponse vide (contenu bloqué ?)');
    }
    final content = Map<String, dynamic>.from(
      (candidates.first as Map)['content'] as Map? ??
          {'role': 'model', 'parts': []},
    );
    content['role'] = 'model';
    final parts = (content['parts'] as List? ?? const []).cast<Map>();
    final calls = <GeminiFunctionCall>[];
    final text = StringBuffer();
    for (final p in parts) {
      final fc = p['functionCall'] as Map?;
      if (fc != null) {
        calls.add(
          GeminiFunctionCall(
            fc['name'] as String,
            Map<String, dynamic>.from(fc['args'] as Map? ?? const {}),
            fc['id'] as String?,
          ),
        );
      } else if (p['text'] is String && p['thought'] != true) {
        text.write(p['text']);
      }
    }
    return GeminiTurn(content, calls, text.toString().trim());
  }

  Map<String, dynamic> _decode(http.Response res) {
    try {
      return jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      return {};
    }
  }
}
