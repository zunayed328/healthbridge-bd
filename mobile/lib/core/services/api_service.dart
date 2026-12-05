import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import '../constants/api_constants.dart';

class ApiService {
  static final ApiService _instance = ApiService._internal();

  factory ApiService() => _instance;

  ApiService._internal() {
    _dio = Dio(
      BaseOptions(
        baseUrl: ApiConstants.baseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );
    _dio.interceptors.add(
      InterceptorsWrapper(
        onResponse: (response, handler) {
          connectionUnavailable.value = false;
          handler.next(response);
        },
        onError: (error, handler) {
          if (error.type != DioExceptionType.cancel && error.response == null) {
            connectionUnavailable.value = true;
          }
          handler.next(error);
        },
      ),
    );
  }

  late final Dio _dio;
  final ValueNotifier<bool> connectionUnavailable = ValueNotifier(false);

  Dio get dio => _dio;

  Future<bool> retryConnection() async {
    final healthUri = Uri.parse(ApiConstants.baseUrl).replace(
      path: '/health',
      query: null,
      fragment: null,
    );
    try {
      final response = await _dio.getUri(healthUri);
      return response.statusCode != null;
    } on DioException catch (error) {
      if (error.response != null) {
        connectionUnavailable.value = false;
        return true;
      }
      connectionUnavailable.value = true;
      return false;
    }
  }

  void setAuthToken(String token) {
    _dio.options.headers['Authorization'] = 'Bearer $token';
  }

  void clearAuthToken() {
    _dio.options.headers.remove('Authorization');
  }
}
