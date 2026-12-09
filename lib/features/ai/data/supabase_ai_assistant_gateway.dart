import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../../core/backend/supabase_config.dart';
import '../domain/ai_writing_request.dart';

class SupabaseAiAssistantGateway {
  static const _uuid = Uuid();

  Future<String> generate(AiWritingRequest request) async {
    if (!SupabaseConfig.isConfigured) {
      throw StateError(
        'AI servisi henüz yapılandırılmadı. Supabase proje bilgileri gereklidir.',
      );
    }

    final client = Supabase.instance.client;
    if (client.auth.currentSession == null) {
      throw StateError('AI asistanını kullanmak için giriş yapmalısın.');
    }

    final response = await client.functions.invoke(
      'novelis-ai',
      body: {
        'requestId': _uuid.v4(),
        'projectId': request.projectId,
        'action': request.action.backendValue,
        'instruction': request.instruction,
        'selectedText': request.selectedText,
        'contextText': request.contextText,
      },
    );

    if (response.status < 200 || response.status >= 300) {
      throw StateError('AI isteği başarısız oldu (${response.status}).');
    }

    final data = response.data;
    if (data is! Map) {
      throw StateError('AI sunucusundan geçersiz yanıt alındı.');
    }
    final text = data['text'];
    if (text is! String || text.trim().isEmpty) {
      throw StateError('AI yanıtında metin bulunamadı.');
    }
    return text.trim();
  }
}
