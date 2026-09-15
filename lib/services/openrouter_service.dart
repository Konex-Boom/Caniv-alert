import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../utils/constants.dart';

/// Message échangé avec l'assistant IA
class ChatMessage {
  final String role; // 'user' ou 'assistant'
  final String content;

  ChatMessage({required this.role, required this.content});
}

/// Service d'appel à l'API OpenRouter (modèles gratuits).
/// Pas de backend requis : appel HTTP direct depuis l'app.
class OpenRouterService {
  OpenRouterService._internal();
  static final OpenRouterService instance = OpenRouterService._internal();

  static const String _endpoint = 'https://openrouter.ai/api/v1/chat/completions';

  /// Vérifie qu'une clé API a bien été renseignée
  bool get isConfigured =>
      AppConstants.openRouterApiKey != 'VOTRE_CLE_OPENROUTER' &&
      AppConstants.openRouterApiKey.trim().isNotEmpty;

  /// Envoie l'historique de la conversation et retourne la réponse de l'IA.
  /// [systemPrompt] : contexte (utilisateur, signalements…) injecté comme message système.
  Future<String> sendChat(List<ChatMessage> history,
      {String? systemPrompt}) async {
    if (!isConfigured) {
      return "Assistance IA non configurée : renseigne ta clé OpenRouter dans lib/utils/constants.dart.";
    }

    try {
      final messages = <Map<String, String>>[
        if (systemPrompt != null && systemPrompt.trim().isNotEmpty)
          {'role': 'system', 'content': systemPrompt.trim()},
        ...history
            .map((m) => {'role': m.role, 'content': m.content}),
      ];

      final response = await http
          .post(
            Uri.parse(_endpoint),
            headers: {
              'Authorization': 'Bearer ${AppConstants.openRouterApiKey}',
              'Content-Type': 'application/json',
              'HTTP-Referer': 'https://canivalert.app',
              'X-Title': 'Caniv Alert Assistant',
            },
            body: jsonEncode({
              'model': AppConstants.openRouterModel,
              'messages': messages,
              'max_tokens': 512,
            }),
          )
          .timeout(const Duration(seconds: 45));

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        final content = data['choices'][0]['message']['content'];
        return (content?.toString() ?? '').trim();
      }

      debugPrint("⚠️ [OpenRouter] HTTP ${response.statusCode} : ${response.body}");
      return "Erreur IA (${response.statusCode}). Vérifie ta clé API ou le quota gratuit.";
    } on TimeoutException {
      return "L'IA met trop de temps à répondre. Réessaie dans un instant.";
    } catch (e) {
      debugPrint("❌ [OpenRouter] Erreur : $e");
      return "Impossible de contacter l'assistant IA. Vérifie ta connexion Internet.";
    }
  }
}