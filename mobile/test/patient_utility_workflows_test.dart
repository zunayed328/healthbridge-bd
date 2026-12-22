import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:healthbridge_bd/core/services/demo_service.dart';
import 'package:healthbridge_bd/core/services/clinical_service.dart';
import 'package:healthbridge_bd/core/services/medicine_cart_service.dart';
import 'package:healthbridge_bd/features/activity/my_activity_screen.dart';
import 'package:healthbridge_bd/features/reminders/medicine_reminder_service.dart';
import 'package:healthbridge_bd/shared/localization/app_locale_controller.dart';

void main() {
  test('locale changes notify listeners and persist across controller loads',
      () async {
    SharedPreferences.setMockInitialValues({});
    final controller = LocaleController();
    var notifications = 0;
    controller.addListener(() => notifications++);

    await controller.setLanguage('en', service: _FakeDemoService());
    final restored = LocaleController();
    await restored.loadLocal();

    expect(controller.languageCode, 'en');
    expect(notifications, greaterThan(0));
    expect(restored.languageCode, 'en');
  });

  test('medicine cart persists multiple items and quantity changes', () async {
    SharedPreferences.setMockInitialValues({});
    final cart = MedicineCartService();
    await cart.add(id: 'medicine-1', name: 'Sample tablet', unitPrice: 12);
    await cart.add(id: 'medicine-2', name: 'Sample syrup', unitPrice: 35);
    await cart.add(id: 'medicine-1', name: 'Sample tablet', unitPrice: 12);
    await cart.setQuantity('medicine-2', 2);

    final restored = MedicineCartService();
    await restored.load();

    expect(restored.items, hasLength(2));
    expect(restored.itemCount, 4);
    expect(restored.total, 94);
  });

  testWidgets('My Activity opens a pharmacy-order digital receipt',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MyActivityScreen(
          demoService: _ActivityDemoService(),
          clinicalService: _EmptyClinicalService(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('ফার্মেসি অর্ডার'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('অর্ডার · ৳50'));
    await tester.pumpAndSettle();

    expect(find.text('ডিজিটাল রসিদ'), findsOneWidget);
    expect(find.text('Medicine ×2'), findsOneWidget);
    expect(
        find.textContaining('ডেলিভারি বা সংগ্রহের সময় নগদ'), findsOneWidget);
  });

  test('medicine reminder stores schedules and daily taken checklist',
      () async {
    SharedPreferences.setMockInitialValues({});
    final service = MedicineReminderService.instance;
    await service.initialize(GlobalKey<NavigatorState>());
    await service.addReminder(
      name: 'Sample medicine',
      doses: const {'Morning': '08:00', 'Night': '21:00'},
    );
    final reminder = service.reminders.single;

    await service.markTaken(reminder.id, 'Morning', taken: true);

    expect(service.isTaken(reminder.id, 'Morning'), isTrue);
    expect(service.isTaken(reminder.id, 'Night'), isFalse);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('medicine_reminders'),
        contains('Sample medicine'));
    expect(
      preferences.getStringList(
        'medicine_taken_${DateTime.now().toIso8601String().substring(0, 10)}',
      ),
      contains('${reminder.id}|Morning'),
    );
    service.dispose();
  });
}

class _FakeDemoService extends DemoService {
  @override
  Future<void> setLanguage(String language) async {}
}

class _ActivityDemoService extends DemoService {
  @override
  Future<List<DemoAppointment>> getAppointments() async => [];

  @override
  Future<List<Map<String, dynamic>>> getOrders() async => [
        {
          'id': 'order-1',
          'items': [
            {'name': 'Medicine', 'quantity': 2},
          ],
          'total': 50,
          'status': 'placed',
          'payment_status': 'unpaid',
          'payment_method': 'cod',
          'delivery_method': 'pickup',
        },
      ];
}

class _EmptyClinicalService extends ClinicalService {
  @override
  Future<List<Map<String, dynamic>>> getMyPrescriptions() async => [];
}
