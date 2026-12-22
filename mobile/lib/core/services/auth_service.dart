import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import '../../features/reminders/medicine_reminder_service.dart';
import '../constants/api_constants.dart';
import '../utils/api_error_message.dart';
import 'api_service.dart';
import 'health_chat_service.dart';
import 'medicine_cart_service.dart';
import '../../shared/localization/tr.dart';

class AuthService {
  static const String _tokenKey = 'auth_token';
  static const String _profileKey = 'auth_user_profile';
  static const String _roleKey = 'auth_user_role';
  static final ValueNotifier<Map<String, dynamic>?> profile =
      ValueNotifier(null);

  final ApiService _api = ApiService();

  static String normalizeRole(String? rawRole) {
    final normalized = (rawRole ?? '').trim().toLowerCase();
    if (normalized == 'pharmacy' ||
        normalized == 'pharmacy_owner' ||
        normalized == 'pharmacy owner') {
      return 'pharmacy_owner';
    }
    if (normalized == 'doctor' || normalized == 'admin') {
      return normalized;
    }
    return 'patient';
  }

  Future<String> login({
    required String email,
    required String password,
    String? role,
  }) async {
    final identifier = email.trim();
    try {
      final response = await _api.dio.post(
        ApiConstants.login,
        data: {
          'email': identifier,
          'identifier': identifier,
          'password': password,
          if (role != null && role.trim().isNotEmpty) 'role': normalizeRole(role),
        },
      );
      final data = response.data as Map<String, dynamic>;
      final token = data['access_token'] as String?;

      if (token == null || token.isEmpty) {
        throw Exception(tr('প্রবেশ করা যায়নি। আবার চেষ্টা করুন।', 'Login response did not include an access token.'));
      }

      await saveToken(token);
      final returnedRole = data['role']?.toString();
      if (returnedRole != null && returnedRole.isNotEmpty) {
        final preferences = await SharedPreferences.getInstance();
        await preferences.setString(_roleKey, normalizeRole(returnedRole));
      }
      return token;
    } on DioException catch (error) {
      throw Exception(
        ApiErrorMessage.fromDio(
          error,
          fallback: tr('প্রবেশ করা যায়নি। আবার চেষ্টা করুন।', 'Could not sign in. Please try again.'),
        ),
      );
    }
  }

  static final RegExp _bangladeshPhonePattern =
      RegExp(r'^(?:\+8801|8801|01)[3-9]\d{8}$');

  static String normalizeBangladeshPhone(String value) {
    final phone = value.trim();
    if (!_bangladeshPhonePattern.hasMatch(phone)) {
      throw Exception(
        tr('বাংলাদেশের বৈধ মোবাইল নম্বর দিন', 'Enter a valid Bangladesh mobile number'),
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
    String role = 'patient',
  }) async {
    try {
      final response = await _api.dio.post(
        ApiConstants.register,
        data: {
          'email': email,
          'password': password,
          'full_name': fullName,
          'phone_number': normalizeBangladeshPhone(phoneNumber ?? ''),
          'role': normalizeRole(role),
        },
      );
      return Map<String, dynamic>.from(response.data as Map);
    } on DioException catch (error) {
      throw Exception(
        ApiErrorMessage.fromDio(
          error,
          fallback: tr('নিবন্ধন করা যায়নি। আবার চেষ্টা করুন।', 'Could not register. Please try again.'),
        ),
      );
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
    await preferences.remove(_profileKey);
    await preferences.remove(_roleKey);
    _api.clearAuthToken();
    profile.value = null;
    // The next person to sign in on this phone must not see this cart.
    await medicineCartService.clear();
    // Nor inherit the choice to send chats to the AI service.
    await preferences.remove(HealthChatService.consentKey);
    // Nor be reminded of someone else's medicines.
    try {
      await MedicineReminderService.instance.clearAll();
    } catch (error) {
      debugPrint('Reminders could not be cleared: $error');
    }
  }

  Future<void> _cacheUser(Map<String, dynamic> user) async {
    final preferences = await SharedPreferences.getInstance();
    final role = user['role'] is Map
        ? normalizeRole(user['role']['name']?.toString())
        : 'patient';
    await preferences.setString(_roleKey, role);
    await preferences.setString(_profileKey, jsonEncode(user));
  }

  Future<({String role, Map<String, dynamic> profile})?>
      getCachedSession() async {
    final preferences = await SharedPreferences.getInstance();
    final rawProfile = preferences.getString(_profileKey);
    final savedRole = preferences.getString(_roleKey);
    if (rawProfile == null || rawProfile.isEmpty) {
      if (savedRole != null && savedRole.isNotEmpty) {
        return (role: normalizeRole(savedRole), profile: <String, dynamic>{});
      }
      return null;
    }
    try {
      final decoded = jsonDecode(rawProfile);
      if (decoded is Map) {
        final userMap = Map<String, dynamic>.from(decoded);
        final role = userMap['role'] is Map
            ? normalizeRole(userMap['role']['name']?.toString() ?? savedRole)
            : normalizeRole(savedRole);
        return (role: role, profile: userMap);
      }
    } catch (_) {}
    return savedRole != null && savedRole.isNotEmpty
        ? (role: normalizeRole(savedRole), profile: <String, dynamic>{})
        : null;
  }

  Future<Map<String, dynamic>> getMe() async {
    final response = await _api.dio.get(ApiConstants.me);
    final user = Map<String, dynamic>.from(response.data as Map);
    profile.value = user;
    await _cacheUser(user);
    return user;
  }

  Future<Map<String, dynamic>> updateProfile(
      Map<String, dynamic> profile) async {
    final response = await _api.dio.patch('/auth/me', data: profile);
    final user = Map<String, dynamic>.from(response.data as Map);
    AuthService.profile.value = user;
    await _cacheUser(user);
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
    await _cacheUser(user);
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
    final response = await _api.dio.post('/auth/change-password', data: {
      'current_password': currentPassword,
      'new_password': newPassword,
    });
    // Changing the password ends every session, so continue with the new token.
    final data = response.data;
    final token = data is Map ? data['access_token']?.toString() : null;
    if (token != null && token.isNotEmpty) await saveToken(token);
  }
}
