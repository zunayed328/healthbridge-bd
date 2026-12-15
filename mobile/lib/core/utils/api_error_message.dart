import 'package:dio/dio.dart';

class ApiErrorMessage {
  static String fromDio(
    DioException error, {
    required String fallback,
  }) {
    final responseData = error.response?.data;
    if (responseData is Map) {
      final detail = responseData['detail'];
      if (detail is String && detail.trim().isNotEmpty) {
        return detail.trim();
      }
    }

    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
      case DioExceptionType.connectionError:
        return fallback;
      case DioExceptionType.badResponse:
      case DioExceptionType.cancel:
      case DioExceptionType.badCertificate:
      case DioExceptionType.unknown:
        return fallback;
    }
  }

  static String clean(
    Object error, {
    required String fallback,
  }) {
    if (error is DioException) {
      return fromDio(error, fallback: fallback);
    }
    final message = error.toString().replaceFirst('Exception: ', '').trim();
    return message.isEmpty || message.startsWith('DioException')
        ? fallback
        : message;
  }
}
