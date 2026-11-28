import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:healthbridge_bd/core/services/auth_service.dart';
import 'package:healthbridge_bd/core/services/demo_service.dart';
import 'package:healthbridge_bd/core/services/inventory_service.dart';
import 'package:healthbridge_bd/core/services/medicine_service.dart';
import 'package:healthbridge_bd/core/services/pharmacy_service.dart';
import 'package:healthbridge_bd/features/appointments/appointments_screen.dart';
import 'package:healthbridge_bd/features/auth/login_screen.dart';
import 'package:healthbridge_bd/features/auth/otp_demo_screen.dart';
import 'package:healthbridge_bd/features/doctor/doctor_screen.dart';
import 'package:healthbridge_bd/features/doctor/doctor_booking_screen.dart';
import 'package:healthbridge_bd/features/doctor/waiting_room_screen.dart';
import 'package:healthbridge_bd/features/doctor/demo_video_call_screen.dart';
import 'package:healthbridge_bd/features/health_records/health_records_screen.dart';
import 'package:healthbridge_bd/features/home/home_screen.dart';
import 'package:healthbridge_bd/features/medicine_finder/medicine_finder_screen.dart';
import 'package:healthbridge_bd/features/payments/demo_checkout_screen.dart';
import 'package:healthbridge_bd/features/payments/payment_history_screen.dart';
import 'package:healthbridge_bd/features/pharmacy/pharmacy_inventory_screen.dart';
import 'package:healthbridge_bd/features/pharmacy/pharmacy_owner_home_screen.dart';
import 'package:healthbridge_bd/features/settings/edit_profile_screen.dart';
import 'package:healthbridge_bd/features/settings/settings_screen.dart';
import 'package:healthbridge_bd/features/sos/blood_request_screen.dart';
import 'package:healthbridge_bd/features/sos/sos_screen.dart';
import 'package:healthbridge_bd/main.dart';
import 'package:healthbridge_bd/shared/theme/app_theme.dart';
import 'package:healthbridge_bd/shared/widgets/list_state.dart';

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
    expect(find.text('Sample doctor'), findsOneWidget);
  });

  testWidgets('Appointments opens the waiting room for a booked appointment',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: AppointmentsScreen(service: _MockDemoService()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('অপেক্ষার কক্ষ'));
    await tester.pumpAndSettle();

    expect(find.text('অপেক্ষার কক্ষ / Waiting room'), findsOneWidget);
    expect(find.text('সারির অবস্থান / Queue position'), findsOneWidget);
    expect(find.text('ডেমোতে লাইভ সারি যুক্ত নেই / Not connected'),
        findsOneWidget);
    expect(find.text('Sample doctor'), findsOneWidget);
  });

  testWidgets('Waiting room camera and sound controls render and toggle',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: WaitingRoomScreen(appointment: _sampleAppointment),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('ক্যামেরা ও শব্দ পরীক্ষা / Camera and sound test'),
        findsOneWidget);
    expect(find.byType(SwitchListTile), findsNWidgets(2));
    await tester.tap(find.byType(SwitchListTile).first);
    await tester.pumpAndSettle();
    expect(find.text('বন্ধ / Off'), findsOneWidget);
  });

  testWidgets('Demo call shows the no-video label, timer, and call controls',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: DemoVideoCallScreen(appointment: _sampleAppointment),
      ),
    );
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Demo call, no real video'), findsOneWidget);
    expect(find.text('00:01'), findsOneWidget);
    expect(find.byKey(const ValueKey('mute-control')), findsOneWidget);
    expect(find.byKey(const ValueKey('camera-control')), findsOneWidget);
    expect(find.byKey(const ValueKey('end-call-control')), findsOneWidget);
  });

  testWidgets('Pharmacy owner home presents the demo stock entry',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const PharmacyOwnerHomeScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('ফার্মেসি হোম / Pharmacy home'), findsOneWidget);
    expect(find.text('স্টক তালিকা / Browse stock'), findsOneWidget);
    expect(find.textContaining('Sample data'), findsOneWidget);
  });

  testWidgets('Completed appointment opens feedback with a mocked service',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: AppointmentsScreen(service: _MockCompletedDemoService()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('সম্পন্ন'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('মতামত'));
    await tester.pumpAndSettle();
    expect(find.text('ডাক্তারের মতামত'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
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

  testWidgets('Payment history groups demo order and appointment entries',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: PaymentHistoryScreen(service: _MockDemoService()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('পেমেন্ট ইতিহাস / Payment history'), findsOneWidget);
    expect(find.text('ওষুধ অর্ডার · Medicine order'), findsOneWidget);
    expect(find.text('Sample doctor'), findsOneWidget);
    expect(find.text('2026-11'), findsOneWidget);
    expect(find.textContaining('DEMO ·'), findsNWidgets(3));
  });

  testWidgets('Medicine search opens details and pharmacy availability',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: MedicineFinderScreen(
          medicineService: _MockMedicineService(),
          inventoryService: _MockInventoryService(),
          demoService: _MockDemoService(),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField).first, 'sample');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('Sample medicine'), findsOneWidget);

    await tester.tap(find.text('Sample medicine'));
    await tester.pumpAndSettle();
    expect(find.text('ওষুধের বিবরণ / Medicine details'), findsOneWidget);
    expect(find.text('৳15.00'), findsOneWidget);

    await tester.tap(find.text('ফার্মেসি / Pharmacies'));
    await tester.pumpAndSettle();
    expect(find.text('মানচিত্রের অবস্থান নেই'), findsOneWidget);
  });

  testWidgets('Doctor booking layout builds with a mocked service',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: DoctorBookingScreen(
          doctor: _sampleDoctor,
          service: _MockDemoService(),
        ),
      ),
    );

    expect(find.text('ডাক্তার ও বুকিং / Doctor & booking'), findsOneWidget);
    expect(find.text('বুকিং করুন'), findsOneWidget);
  });

  testWidgets('Demo checkout can open the demo success layout',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: DemoCheckoutScreen(
          appointmentId: 'appointment-1',
          fee: 500,
          doctorName: 'Sample doctor',
          service: _MockDemoService(),
        ),
      ),
    );
    await tester.tap(find.text('ডেমো পেমেন্ট · ৳500'));
    await tester.pumpAndSettle();

    expect(find.text('পেমেন্ট সফল'), findsOneWidget);
    expect(find.text('DEMO · No real money was charged.'), findsOneWidget);
  });

  testWidgets('Login role and email form builds with a mocked auth service',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: LoginScreen(authService: _MockAuthService()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('ডেমো নির্বাচন'), findsOneWidget);
    expect(find.text('ইমেইল দিয়ে প্রবেশ করুন / Sign in with email'),
        findsOneWidget);
    expect(find.textContaining('Google দিয়ে এগিয়ে যান'), findsOneWidget);
  });

  testWidgets('OTP demo layout builds with a mocked auth service',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: OtpDemoScreen(
          email: 'sample@example.test',
          authService: _MockAuthService(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('DEMO code: 123456'), findsOneWidget);
    expect(find.text('যাচাই করুন'), findsOneWidget);
  });

  testWidgets('Profile edit screen builds with a mocked service',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: EditProfileScreen(service: _MockDemoService()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('প্রোফাইল সম্পাদনা / Edit profile'), findsOneWidget);
  });

  testWidgets('Settings language picker presents both languages',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: SettingsScreen(
          demoService: _MockDemoService(),
          authService: _MockAuthService(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('ভাষা / Language'));
    await tester.pumpAndSettle();

    expect(find.text('বাংলা / Bengali'), findsOneWidget);
    expect(find.text('English / English'), findsOneWidget);
  });

  testWidgets('SOS keeps Call 999 and loads sample alerts',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: SosScreen(service: _MockDemoService()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Call 999'), findsOneWidget);
    expect(find.text('কোন SOS অ্যালার্ট নেই'), findsOneWidget);
  });

  testWidgets('Blood request form and empty state build with a mocked service',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: BloodRequestScreen(service: _MockDemoService()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('রক্তের অনুরোধ'), findsOneWidget);
    expect(find.text('কোনো অনুরোধ নেই / No requests'), findsOneWidget);
  });

  testWidgets('Pharmacy stock dashboard builds with mocked inventory',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: PharmacyInventoryScreen(
          pharmacyId: 'sample-pharmacy',
          pharmacyName: 'Sample pharmacy',
          inventoryService: _MockInventoryService(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('স্টক ড্যাশবোর্ড / Pharmacy stock'), findsOneWidget);
    expect(find.text('No inventory data found'), findsOneWidget);
  });

  testWidgets('Shared error state exposes a working retry action',
      (WidgetTester tester) async {
    var retried = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: ListStateView(
          loading: false,
          error: 'Could not load sample data',
          isEmpty: false,
          onRetry: () => retried = true,
          emptyMessage: 'Empty',
        ),
      ),
    );

    expect(find.text('সংযোগ পরীক্ষা করে আবার চেষ্টা করুন'), findsOneWidget);
    await tester.tap(find.text('আবার চেষ্টা করুন / Retry'));
    expect(retried, isTrue);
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
  Future<List<DemoAppointment>> getAppointments() async => [
        DemoAppointment(
          id: 'appointment-1',
          doctorName: 'Sample doctor',
          specialty: 'General',
          date: '2026-11-25',
          time: '10:30 AM',
          consultationType: 'Video',
          fee: 500,
          status: 'upcoming',
        ),
      ];

  @override
  Future<List<Map<String, dynamic>>> getRecords({String? type}) async => [];

  @override
  Future<Map<String, dynamic>> getProfile() async => {'name': 'Sample user'};

  @override
  Future<Map<String, dynamic>> getSettings() async => {
        'language': 'bn',
        'notifications_enabled': true,
      };

  @override
  Future<List<Map<String, dynamic>>> getOrders() async => [
        {
          'id': 'order-1',
          'total': 150,
          'status': 'placed',
          'created_at': '2026-11-25T01:00:00+00:00',
        },
      ];

  @override
  Future<Map<String, dynamic>> updateProfile(
          Map<String, dynamic> payload) async =>
      payload;

  @override
  Future<Map<String, dynamic>> updateSettings({
    required String language,
    required bool notificationsEnabled,
  }) async =>
      {
        'language': language,
        'notifications_enabled': notificationsEnabled,
      };

  @override
  Future<DemoAppointment> createAppointment({
    required String doctorId,
    required String date,
    required String time,
    required String consultationType,
  }) async =>
      _sampleAppointment;

  @override
  Future<Map<String, dynamic>> createDemoPayment({
    required String appointmentId,
  }) async =>
      {
        'payment_id': 'demo-$appointmentId',
        'status': 'demo_complete',
      };

  @override
  Future<Map<String, dynamic>> getSos() async => {'alerts': []};

  @override
  Future<List<Map<String, dynamic>>> getBlood() async => [];

  @override
  Future<void> createFeedback(
      String appointmentId, int rating, String comment) async {}
}

class _MockCompletedDemoService extends _MockDemoService {
  @override
  Future<List<DemoAppointment>> getAppointments() async => [
        DemoAppointment(
          id: 'appointment-complete',
          doctorName: 'Sample doctor',
          specialty: 'General',
          date: '2026-11-25',
          time: '10:30 AM',
          consultationType: 'Video',
          fee: 500,
          status: 'completed',
        ),
      ];
}

class _MockAuthService extends AuthService {
  @override
  Future<Map<String, dynamic>> sendDemoOtp(String email) async =>
      {'demo_code': '123456'};

  @override
  Future<void> verifyDemoOtp(String email, String code) async {}
}

class _MockMedicineService extends MedicineService {
  @override
  Future<List<MedicineModel>> searchMedicines(String query) async => [
        MedicineModel(
          id: 'medicine-1',
          brandName: 'Sample medicine',
          genericName: 'Sample generic',
          manufacturer: 'Sample manufacturer',
          strength: '10 mg',
          dosageForm: 'Tablet',
          mrp: 15,
          requiresPrescription: false,
        ),
      ];
}

class _MockInventoryService extends InventoryService {
  @override
  Future<List<MedicineAvailability>> getMedicineAvailability(
    String medicineId, {
    double lat = 23.7461,
    double lng = 90.3742,
    double radiusKm = 10.0,
  }) async =>
      [
        MedicineAvailability(
          pharmacyName: 'Sample pharmacy',
          stockStatus: StockStatus.inStock,
          stockStatusLabel: 'In stock',
          distanceKm: 1.2,
        ),
      ];

  @override
  Future<PharmacyInventoryData> getPharmacyInventory(
    String pharmacyId, {
    String? stockStatusFilter,
  }) async =>
      PharmacyInventoryData(
        pharmacyId: pharmacyId,
        pharmacyName: 'Sample pharmacy',
        totalItems: 0,
        inStockCount: 0,
        lowStockCount: 0,
        outOfStockCount: 0,
        unknownCount: 0,
        items: [],
      );
}

final _sampleDoctor = DemoDoctor(
  id: 'doctor-1',
  name: 'Sample doctor',
  specialty: 'General',
  hospital: 'Sample hospital',
  experienceYears: 5,
  rating: 4.5,
  fee: 500,
  distanceKm: 1.2,
  available: true,
);

final _sampleAppointment = DemoAppointment(
  id: 'appointment-1',
  doctorName: 'Sample doctor',
  specialty: 'General',
  date: '2026-11-25',
  time: '10:30 AM',
  consultationType: 'Video',
  fee: 500,
  status: 'upcoming',
);
