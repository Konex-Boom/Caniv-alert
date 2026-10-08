import '../services/supabase_service.dart';

class ChatMessage {
  final String role;
  final String content;
  ChatMessage({required this.role, required this.content});
}

class OpenRouterService {
  OpenRouterService._internal();
  static final OpenRouterService instance = OpenRouterService._internal();
  bool get isConfigured =>
      SupabaseService.instance.client?.auth.currentSession != null;

  Future<String> sendChat(
    List<ChatMessage> history, {
    String? systemPrompt,
  }) async {
    final sb = SupabaseService.instance.client;
    if (sb == null || sb.auth.currentSession == null)
      return 'Connectez-vous pour utiliser l’assistant.';
    try {
      final response = await sb.functions.invoke(
        'caniv-assistant',
        body: {
          'messages': history
              .map((m) => {'role': m.role, 'content': m.content})
              .toList(),
        },
      );
      if (response.status != 200 || response.data is! Map) {
        return 'L’assistant est temporairement indisponible.';
      }
      return response.data['content']?.toString() ??
          'Aucune réponse disponible.';
    } catch (_) {
      return 'Impossible de contacter l’assistant. Réessayez plus tard.';
    }
  }
}
