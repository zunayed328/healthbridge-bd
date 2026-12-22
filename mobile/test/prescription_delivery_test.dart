import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthbridge_bd/core/services/clinical_service.dart';
import 'package:healthbridge_bd/features/doctor/issue_prescription_screen.dart';
import 'package:healthbridge_bd/features/prescriptions/prescriptions_screen.dart';
import 'package:healthbridge_bd/shared/localization/app_locale_controller.dart';
import 'package:healthbridge_bd/shared/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Service extends ClinicalService {
  final List<Map<String, dynamic>> rows = [];

  @override
  Future<List<Map<String, dynamic>>> getMyPrescriptions() async => [...rows];
}

const _prescription = {
  'id': 'rx-1',
  'prescription_number': 'HB-1',
  'doctor_name': 'Dr. A',
  'created_at': '2026-12-23T06:00:00+00:00',
  'diagnosis': 'Viral fever',
  'advice': 'Rest well',
  'items': [
    {
      'brand_name': 'Napa',
      'generic_name': 'Paracetamol',
      'dosage_form': 'Syrup',
      'dosage_schedule': '1+0+1',
      'duration_days': 7,
      'instructions': 'খাবারের পর · After meal · With water',
    },
  ],
};

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await appLocaleController.applyServerLanguage('en');
  });
  tearDown(() => appLocaleController.applyServerLanguage('bn'));

  for (final dark in [false, true]) {
    testWidgets('a new prescription appears by itself (dark: $dark)',
        (tester) async {
      final service = _Service();
      await tester.pumpWidget(
        MaterialApp(
          theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
          home: PrescriptionsScreen(service: service),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('No prescriptions yet'), findsOneWidget);

      service.rows.add(_prescription);
      await tester.pump(const Duration(seconds: 16));
      await tester.pumpAndSettle();
      await tester.tap(find.text('HB-1'));
      await tester.pumpAndSettle();

      for (final line in [
        'Doctor: Dr. A',
        'Date: 2026-12-23',
        'Diagnosis: Viral fever',
        'Napa',
        'Paracetamol · Syrup',
        'Dosage: 1+0+1 (morning 1, noon 0, night 1)',
        'Duration: 7 days',
        'Instructions: After meal · With water',
        'Rest well',
      ]) {
        expect(find.text(line), findsOneWidget, reason: line);
      }
    });
  }

  testWidgets('a complaint is never pre-filled as the diagnosis',
      (tester) async {
    for (final complaint in ['Fever for two days', 'Booked in the app']) {
      await tester.pumpWidget(
        MaterialApp(
          home: IssuePrescriptionScreen(
            key: ValueKey(complaint),
            clinicalService: _Service(),
            chiefComplaint: complaint,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final field = tester.widget<TextField>(
        find.byKey(const ValueKey('prescription-diagnosis')),
      );
      expect(field.controller!.text, isEmpty);
      expect(
        find.text(complaint),
        complaint == 'Booked in the app' ? findsNothing : findsOneWidget,
      );
    }
  });
}
