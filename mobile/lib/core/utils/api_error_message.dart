import 'package:dio/dio.dart';

import '../../shared/localization/tr.dart';

class ApiErrorMessage {
  static String fromDio(
    DioException error, {
    required String fallback,
  }) {
    final responseData = error.response?.data;
    if (responseData is Map) {
      final detail = responseData['detail'];
      if (detail is String && detail.trim().isNotEmpty) {
        return _readable(detail, fallback);
      }
      if (detail is Map && detail['message'] is String) {
        return _readable(detail['message'] as String, fallback);
      }
      // FastAPI reports invalid fields as a list of {msg: ...} entries.
      if (detail is List && detail.isNotEmpty && detail.first is Map) {
        final message = (detail.first as Map)['msg']?.toString() ?? '';
        if (message.isNotEmpty) {
          return _readable(
            message.replaceFirst('Value error, ', ''),
            fallback,
          );
        }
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
        : _readable(message, fallback);
  }

  /// The server's own words when they exist in the selected language, and the
  /// screen's message when they do not.
  static String _readable(String message, String fallback) {
    final text = serverText(message);
    return hasBengali(text) == isBengaliApp ||
            hasBengali(fallback) != isBengaliApp
        ? text
        : fallback;
  }

  /// True when the account has no pharmacy yet, in either language.
  static bool isMissingPharmacy(Object error) {
    if (error is DioException) return error.response?.statusCode == 404;
    final text = error.toString().toLowerCase();
    return text.contains('no pharmacy is assigned') ||
        text.contains('এই অ্যাকাউন্টে কোনো ফার্মেসি নেই');
  }
}
