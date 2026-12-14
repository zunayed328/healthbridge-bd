import 'api_service.dart';

class HealthChatService {
  final ApiService _api;

  HealthChatService({ApiService? api}) : _api = api ?? ApiService();

  Future<Map<String, dynamic>> sendMessage(String message) async {
    final response = await _api.dio.post(
      '/ai/health-chat',
      data: {'message': message},
    );
    return Map<String, dynamic>.from(response.data as Map);
  }
}
