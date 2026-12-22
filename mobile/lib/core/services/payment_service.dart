import 'package:dio/dio.dart';

import 'api_service.dart';
import 'demo_service.dart';
import '../../shared/localization/tr.dart';

class PaymentService {
  final ApiService _api;

  PaymentService({ApiService? api}) : _api = api ?? ApiService();

  Future<Map<String, dynamic>> initialize({
    required String targetType,
    required String targetId,
  }) async {
    final response = await _api.dio.post(
      '/payments/sslcommerz/init',
      data: {'target_type': targetType, 'target_id': targetId},
    );
    DemoService.orderRevision.value++;
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<Map<String, dynamic>> completeSandbox({
    required String paymentId,
    required String result,
  }) async {
    final response = await _api.dio.post(
      '/payments/sslcommerz/sandbox-simulate',
      queryParameters: {'payment_id': paymentId},
      data: {'result': result},
    );
    DemoService.orderRevision.value++;
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<Map<String, dynamic>> getStatus(String paymentId) async {
    final response = await _api.dio.get('/payments/$paymentId');
    DemoService.orderRevision.value++;
    return Map<String, dynamic>.from(response.data as Map);
  }

  String errorMessage(Object error) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map && data['detail'] != null) {
        return serverText(data['detail']);
      }
      return error.message ??
          tr('পেমেন্টের অনুরোধ সফল হয়নি', 'Payment request failed');
    }
    return error.toString();
  }
}
