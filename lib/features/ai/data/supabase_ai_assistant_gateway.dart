import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../../core/backend/supabase_config.dart';
import '../domain/ai_writing_action.dart';
import '../domain/ai_writing_request.dart';
import '../domain/ai_writing_result.dart';

class SupabaseAiAssistantGateway {
  static const _uuid = Uuid();

  Future<AiWritingResult> generate(AiWritingRequest request) async {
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
      if (response.status == 429) {
        throw StateError('Günlük AI kullanım limitine ulaştın. Pro planında daha yüksek günlük kota bulunur.');
      }
      if (response.status == 503) {
        throw StateError('AI sunucu ayarları henüz tamamlanmamış.');
      }
      final errorData = response.data;
      final message = errorData is Map && errorData['error'] is String
          ? errorData['error'] as String
          : 'AI isteği başarısız oldu (${response.status}).';
      throw StateError(message);
    }

    final data = response.data;
    if (data is! Map) {
      throw StateError('AI sunucusundan geçersiz yanıt alındı.');
    }
    final text = data['text'];
    if (text is! String || text.trim().isEmpty) {
      throw StateError('AI yanıtında metin bulunamadı.');
    }
    final usage = data['usage'];
    final usedValue = usage is Map ? usage['used'] : null;
    final limitValue = usage is Map ? usage['dailyLimit'] : null;
    final planValue = usage is Map ? usage['plan'] : null;

    return AiWritingResult(
      text: text.trim(),
      plan: planValue is String ? planValue : null,
      used: usedValue is num ? usedValue.toInt() : null,
      dailyLimit: limitValue is num ? limitValue.toInt() : null,
    );
  }
}
