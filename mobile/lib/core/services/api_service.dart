import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';
import '../constants/api_constants.dart';

class ApiService {
  static const _connectivityRequestVersionKey = 'connectivityRequestVersion';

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
        onRequest: (options, handler) {
          options.extra[_connectivityRequestVersionKey] =
              _successfulResponseVersion;
          handler.next(options);
        },
        onResponse: (response, handler) {
          _successfulResponseVersion++;
          connectionUnavailable.value = false;
          handler.next(response);
        },
        onError: (error, handler) {
          final requestVersion =
              error.requestOptions.extra[_connectivityRequestVersionKey];
          if (error.type != DioExceptionType.cancel &&
              error.response == null &&
              requestVersion == _successfulResponseVersion) {
            connectionUnavailable.value = true;
          }
          handler.next(error);
        },
      ),
    );
  }

  late final Dio _dio;
  final ValueNotifier<bool> connectionUnavailable = ValueNotifier(false);
  int _successfulResponseVersion = 0;

  Dio get dio => _dio;

  Future<bool> retryConnection() async {
    final healthUri = Uri.parse(ApiConstants.baseUrl)
        .replace(path: '/health', query: null, fragment: null);
    try {
      final response = await _dio.getUri(
        healthUri,
        options: Options(
          connectTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 5),
          validateStatus: (status) => status != null,
        ),
      );
      final reachable = response.statusCode != null;
      connectionUnavailable.value = !reachable;
      return reachable;
    } on DioException catch (error) {
      final reachable = error.response?.statusCode != null;
      connectionUnavailable.value = !reachable;
      return reachable;
    }
  }

  void setAuthToken(String token) {
    _dio.options.headers['Authorization'] = 'Bearer $token';
  }

  void clearAuthToken() {
    _dio.options.headers.remove('Authorization');
  }
}
