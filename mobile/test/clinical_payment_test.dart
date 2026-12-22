import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthbridge_bd/core/services/health_chat_service.dart';
import 'package:healthbridge_bd/core/services/payment_service.dart';
import 'package:healthbridge_bd/features/ai_assistant/health_assistant_screen.dart';
import 'package:healthbridge_bd/features/payments/payment_checkout_screen.dart';

void main() {
  testWidgets('health assistant displays the emergency warning and 999 action',
      (tester) async {
    final service = _FakeHealthChatService();
    await tester.pumpWidget(
      MaterialApp(home: HealthAssistantScreen(service: service)),
    );

    await tester.tap(find.text('জ্বর ও গায়ে ব্যথা হলে কী করব?'));
    await tester.pumpAndSettle();

    expect(service.lastMessage, 'জ্বর ও গায়ে ব্যথা হলে কী করব?');
    expect(find.text('৯৯৯-এ কল করুন'), findsOneWidget);
    expect(find.textContaining('এটি ডাক্তারের বিকল্প নয়'), findsWidgets);
  });

  testWidgets('built-in sandbox checkout is labeled and updates its status',
      (tester) async {
    final service = _FakePaymentService();
    await tester.pumpWidget(
      MaterialApp(
        home: PaymentCheckoutScreen(
          targetType: 'order',
          targetId: 'order-1',
          amount: 125,
          title: 'Sample medicine',
          service: service,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('স্যান্ডবক্স ডেমো, আসল টাকা নয়'), findsOneWidget);
    expect(
      find.text('সফল স্যান্ডবক্স পেমেন্ট দেখান'),
      findsOneWidget,
    );
    await tester.tap(find.text('সফল স্যান্ডবক্স পেমেন্ট দেখান'));
    await tester.pumpAndSettle();

    expect(service.simulatedResult, 'success');
    expect(find.text('পেমেন্ট নিশ্চিত হয়েছে'), findsOneWidget);
  });
}

class _FakeHealthChatService extends HealthChatService {
  String? lastMessage;

  @override
  Future<Map<String, dynamic>> sendMessage(String message) async {
    lastMessage = message;
    return {
      'answer': 'আপনার বার্তায় জরুরি লক্ষণ থাকতে পারে। Call 999 now.',
      'triage_category': 'emergency',
      'emergency': true,
      'matched_medicines': <Map<String, dynamic>>[],
      'matched_doctors': <Map<String, dynamic>>[],
      'disclaimer': 'এটি ডাক্তারের বিকল্প নয়।',
      'data_label': 'Sample data',
    };
  }
}

class _FakePaymentService extends PaymentService {
  String? simulatedResult;

  @override
  Future<Map<String, dynamic>> initialize({
    required String targetType,
    required String targetId,
  }) async =>
      {
        'payment_id': 'payment-1',
        'amount': 125,
        'status': 'pending',
        'mode': 'sandbox_simulation',
        'checkout_url': null,
        'notice': 'Sandbox - demo, no real money.',
      };

  @override
  Future<Map<String, dynamic>> completeSandbox({
    required String paymentId,
    required String result,
  }) async {
    simulatedResult = result;
    return {
      'payment_id': paymentId,
      'status': 'paid',
      'notice': 'Sandbox - demo, no real money.',
    };
  }
}
