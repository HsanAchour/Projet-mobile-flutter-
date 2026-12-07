import 'dart:convert';

import 'package:http/http.dart' as http;

/// Configuration fournie au lancement, jamais écrite dans le code :
///   flutter run --dart-define=GEMINI_API_KEY=... [--dart-define=GEMINI_MODEL=...]
/// (voir run_gemini.ps1).
class GeminiConfig {
  static const apiKey = String.fromEnvironment('GEMINI_API_KEY');
  static const model = String.fromEnvironment(
    'GEMINI_MODEL',
    defaultValue: 'gemini-2.5-flash',
  );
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
  const GeminiFunctionCall(this.name, this.args);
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
  final String model;
  final http.Client _client;
  final Duration timeout;

  GeminiService({
    String? apiKey,
    String? model,
    http.Client? client,
    this.timeout = const Duration(seconds: 40),
  }) : apiKey = apiKey ?? GeminiConfig.apiKey,
       model = model ?? GeminiConfig.model,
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
    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent',
    );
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
      'generationConfig': {'temperature': 0.4, 'maxOutputTokens': 1024},
    };
    final http.Response res;
    try {
      res = await _client
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'x-goog-api-key': apiKey, // en en-tête, jamais dans l'URL
            },
            body: jsonEncode(body),
          )
          .timeout(timeout);
    } catch (e) {
      throw GeminiException('Connexion impossible à Gemini ($e)');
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
