import 'dart:math';

import 'package:dio/dio.dart';

import 'api_service.dart';

class HealthChatService {
  /// The user's choice about AI answers. Removed when they sign out.
  static const consentKey = 'health_chat_ai_consent';

  final ApiService _api;

  HealthChatService({ApiService? api}) : _api = api ?? ApiService();

  /// Chats are only saved for a signed-in user.
  bool get canSaveChats => _api.dio.options.headers['Authorization'] != null;

  /// One question and answer, without history.
  Future<Map<String, dynamic>> sendMessage(String message) async {
    final response = await _api.dio.post(
      '/ai/health-chat',
      data: {'message': message},
    );
    return Map<String, dynamic>.from(response.data as Map);
  }

  /// Sends the next message of a saved chat. Reuse [clientMessageId] when
  /// retrying, so that the same message is never answered twice.
  Future<Map<String, dynamic>> sendChatMessage({
    required String message,
    required String clientMessageId,
    required bool aiConsent,
    String? sessionId,
  }) async {
    final response = await _api.dio.post(
      '/ai/chat/messages',
      data: {
        'message': message,
        'client_message_id': clientMessageId,
        'ai_consent': aiConsent,
        if (sessionId != null) 'session_id': sessionId,
      },
      // An AI answer takes longer than an ordinary request.
      options: Options(receiveTimeout: const Duration(seconds: 30)),
    );
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<List<Map<String, dynamic>>> getChats() async {
    final response = await _api.dio.get('/ai/chat/sessions');
    return ((response.data as Map)['sessions'] as List<dynamic>? ?? [])
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<Map<String, dynamic>> getChat(String sessionId) async {
    final response = await _api.dio.get('/ai/chat/sessions/$sessionId');
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<void> deleteChat(String sessionId) async {
    await _api.dio.delete('/ai/chat/sessions/$sessionId');
  }

  Future<void> deleteAllChats() async {
    await _api.dio.delete('/ai/chat/sessions');
  }

  /// A random version 4 UUID.
  static String newMessageId() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex =
        bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
        '${hex.substring(20)}';
  }
}
