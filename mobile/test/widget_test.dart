import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:healthbridge_bd/core/services/auth_service.dart';
import 'package:healthbridge_bd/core/services/demo_service.dart';
import 'package:healthbridge_bd/core/services/pharmacy_service.dart';
import 'package:healthbridge_bd/features/appointments/appointments_screen.dart';
import 'package:healthbridge_bd/features/doctor/doctor_screen.dart';
import 'package:healthbridge_bd/features/health_records/health_records_screen.dart';
import 'package:healthbridge_bd/features/home/home_screen.dart';
import 'package:healthbridge_bd/features/medicine_finder/medicine_finder_screen.dart';
import 'package:healthbridge_bd/features/settings/settings_screen.dart';
import 'package:healthbridge_bd/main.dart';
import 'package:healthbridge_bd/shared/theme/app_theme.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('Home opens with the shared five-tab navigation',
      (WidgetTester tester) async {
    await _pumpMainNavigation(tester);

    expect(find.text('HEALTHBRIDGE BD'), findsOneWidget);
    expect(find.text('Doctors'), findsOneWidget);
    expect(find.text('Medicine'), findsOneWidget);
    expect(find.text('Records'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('Scanner'), findsNothing);
  });

  testWidgets('Find Doctor opens from the shared navigation',
      (WidgetTester tester) async {
    await _pumpMainNavigation(tester);
    await tester.tap(find.text('Doctors'));
    await tester.pumpAndSettle();

    expect(find.text('ডাক্তার খুঁজুন'), findsOneWidget);
  });

  testWidgets('Appointments screen builds with a mocked service',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: AppointmentsScreen(service: _MockDemoService()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('আমার অ্যাপয়েন্টমেন্ট'), findsOneWidget);
    expect(find.text('কোন অ্যাপয়েন্টমেন্ট নেই'), findsOneWidget);
  });

  testWidgets('Health records opens from the shared navigation',
      (WidgetTester tester) async {
    await _pumpMainNavigation(tester);
    await tester.tap(find.text('Records'));
    await tester.pumpAndSettle();

    expect(find.text('স্বাস্থ্য রেকর্ড'), findsOneWidget);
    expect(find.text('কোন হেলথ রেকর্ড নেই'), findsOneWidget);
  });

  testWidgets('Settings opens from the shared navigation',
      (WidgetTester tester) async {
    await _pumpMainNavigation(tester);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();

    expect(find.text('প্রোফাইল ও সেটিংস'), findsOneWidget);
  });
}

Future<void> _pumpMainNavigation(WidgetTester tester) async {
  final demoService = _MockDemoService();
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.lightTheme,
      home: MainNavigation(
        screens: [
          HomeScreen(pharmacyService: _MockPharmacyService()),
          DoctorScreen(service: demoService),
          const MedicineFinderScreen(),
          HealthRecordsScreen(service: demoService),
          SettingsScreen(
            demoService: demoService,
            authService: _MockAuthService(),
          ),
        ],
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _MockPharmacyService extends PharmacyService {
  @override
  Future<List<PharmacyModel>> getNearbyPharmacies({
    double lat = 23.7461,
    double lng = 90.3742,
    double radiusKm = 5.0,
  }) async =>
      [];
}

class _MockDemoService extends DemoService {
  @override
  Future<List<DemoDoctor>> getDoctors() async => [];

  @override
  Future<List<DemoAppointment>> getAppointments() async => [];

  @override
  Future<List<Map<String, dynamic>>> getRecords({String? type}) async => [];

  @override
  Future<Map<String, dynamic>> getProfile() async => {};

  @override
  Future<Map<String, dynamic>> getSettings() async => {
        'language': 'bn',
        'notifications_enabled': true,
      };
}

class _MockAuthService extends AuthService {}
