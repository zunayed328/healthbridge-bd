import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import '../constants/api_constants.dart';
import 'api_service.dart';

class AuthService {
  static const String _tokenKey = 'auth_token';
  static final ValueNotifier<Map<String, dynamic>?> profile =
      ValueNotifier(null);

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

  static final RegExp _bangladeshPhonePattern =
      RegExp(r'^(?:\+8801|8801|01)[3-9]\d{8}$');

  static String normalizeBangladeshPhone(String value) {
    final phone = value.trim();
    if (!_bangladeshPhonePattern.hasMatch(phone)) {
      throw Exception(
        'বাংলাদেশের বৈধ মোবাইল নম্বর দিন / '
        'Enter a valid Bangladesh mobile number',
      );
    }
    if (phone.startsWith('+8801')) return phone;
    if (phone.startsWith('8801')) return '+$phone';
    return '+8801${phone.substring(2)}';
  }

  Future<Map<String, dynamic>> register({
    required String email,
    required String password,
    String? fullName,
    String? phoneNumber,
  }) async {
    try {
      final response = await _api.dio.post(
        ApiConstants.register,
        data: {
          'email': email,
          'password': password,
          'full_name': fullName,
          'phone_number': normalizeBangladeshPhone(phoneNumber ?? ''),
        },
      );
      return Map<String, dynamic>.from(response.data as Map);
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
    profile.value = null;
  }

  Future<Map<String, dynamic>> getMe() async {
    final response = await _api.dio.get(ApiConstants.me);
    final user = Map<String, dynamic>.from(response.data as Map);
    profile.value = user;
    return user;
  }

  Future<Map<String, dynamic>> updateProfile(
      Map<String, dynamic> profile) async {
    final response = await _api.dio.patch('/auth/me', data: profile);
    final user = Map<String, dynamic>.from(response.data as Map);
    AuthService.profile.value = user;
    return user;
  }

  Future<Map<String, dynamic>> uploadAvatar(XFile image) async {
    final response = await _api.dio.post(
      '/users/me/avatar',
      data: FormData.fromMap({
        'file': MultipartFile.fromBytes(
          await image.readAsBytes(),
          filename: image.name,
        ),
      }),
    );
    final user = Map<String, dynamic>.from(response.data as Map);
    AuthService.profile.value = user;
    return user;
  }

  Future<void> deleteAccount() async {
    await _api.dio.delete('/users/me');
    await logout();
  }

  Future<void> requestPasswordReset(String email) async {
    await _api.dio.post('/auth/forgot-password', data: {'email': email});
  }

  Future<void> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    await _api.dio.post('/auth/reset-password', data: {
      'email': email,
      'code': code,
      'new_password': newPassword,
    });
  }

  static String? mediaUrl(String? path) {
    if (path == null || path.isEmpty) return null;
    final uri = Uri.parse(path);
    if (uri.hasScheme) return path;
    return Uri.parse(ApiConstants.baseUrl).resolve(path).toString();
  }

  Future<Map<String, dynamic>> sendOtp(String email) async {
    final response =
        await _api.dio.post('/auth/otp/send', data: {'email': email});
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<void> verifyOtp(String email, String code) async {
    await _api.dio
        .post('/auth/otp/verify', data: {'email': email, 'code': code});
  }

  Future<void> changePassword(
      String currentPassword, String newPassword) async {
    await _api.dio.post('/auth/change-password', data: {
      'current_password': currentPassword,
      'new_password': newPassword,
    });
  }
}
