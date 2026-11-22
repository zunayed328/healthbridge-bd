import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/api_constants.dart';
import 'api_service.dart';

class AuthService {
  static const String _tokenKey = 'auth_token';

  final ApiService _api = ApiService();

  Future<String> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _api.dio.post(
        ApiConstants.login,
        data: {
          'email': email,
          'password': password,
        },
      );
      final data = response.data as Map<String, dynamic>;
      final token = data['access_token'] as String?;

      if (token == null || token.isEmpty) {
        throw Exception('Login response did not include an access token.');
      }

      await saveToken(token);
      return token;
    } on DioException catch (error) {
      final detail = error.response?.data is Map<String, dynamic>
          ? (error.response?.data['detail'] as String?)
          : null;
      throw Exception(detail ?? 'Login failed: ${error.message}');
    }
  }

  Future<void> register({
    required String email,
    required String password,
    String? fullName,
    String? phoneNumber,
  }) async {
    try {
      await _api.dio.post(
        ApiConstants.register,
        data: {
          'email': email,
          'password': password,
          'full_name': fullName,
          'phone_number': phoneNumber,
        },
      );
    } on DioException catch (error) {
      final detail = error.response?.data is Map<String, dynamic>
          ? (error.response?.data['detail'] as String?)
          : null;
      throw Exception(detail ?? 'Registration failed: ${error.message}');
    }
  }

  Future<void> saveToken(String token) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_tokenKey, token);
    _api.dio.options.headers['Authorization'] = 'Bearer $token';
  }

  Future<String?> getToken() async {
    final preferences = await SharedPreferences.getInstance();
    final token = preferences.getString(_tokenKey);
    if (token != null && token.isNotEmpty) {
      _api.dio.options.headers['Authorization'] = 'Bearer $token';
    }
    return token;
  }

  Future<void> logout() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_tokenKey);
    _api.clearAuthToken();
  }

  Future<Map<String, dynamic>> getMe() async {
    final response = await _api.dio.get(ApiConstants.me);
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<Map<String, dynamic>> sendDemoOtp(String email) async {
    final response =
        await _api.dio.post('/auth/otp/send', data: {'email': email});
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<void> verifyDemoOtp(String email, String code) async {
    await _api.dio
        .post('/auth/otp/verify', data: {'email': email, 'code': code});
  }

  Future<void> changePassword(
      String currentPassword, String newPassword) async {
    await _api.dio.post('/auth/password/change', data: {
      'current_password': currentPassword,
      'new_password': newPassword,
    });
  }
}
