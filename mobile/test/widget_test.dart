import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:healthbridge_bd/core/services/auth_service.dart';
import 'package:healthbridge_bd/core/services/admin_service.dart';
import 'package:healthbridge_bd/core/services/api_service.dart';
import 'package:healthbridge_bd/core/services/clinical_service.dart';
import 'package:healthbridge_bd/core/services/demo_service.dart';
import 'package:healthbridge_bd/core/services/global_search_service.dart';
import 'package:healthbridge_bd/core/services/inventory_service.dart';
import 'package:healthbridge_bd/core/services/location_service.dart';
import 'package:healthbridge_bd/core/services/medicine_service.dart';
import 'package:healthbridge_bd/core/services/pharmacy_service.dart';
import 'package:healthbridge_bd/core/services/payment_service.dart';
import 'package:healthbridge_bd/features/appointments/appointments_screen.dart';
import 'package:healthbridge_bd/features/admin/admin_navigation.dart';
import 'package:healthbridge_bd/features/auth/login_screen.dart';
import 'package:healthbridge_bd/features/auth/otp_demo_screen.dart';
import 'package:healthbridge_bd/features/auth/register_screen.dart';
import 'package:healthbridge_bd/features/doctor/doctor_screen.dart';
import 'package:healthbridge_bd/features/doctor/doctor_workspace_screen.dart';
import 'package:healthbridge_bd/features/doctor/issue_prescription_screen.dart';
import 'package:healthbridge_bd/features/doctor/doctor_booking_screen.dart';
import 'package:healthbridge_bd/features/doctor/doctor_profile_screen.dart';
import 'package:healthbridge_bd/features/doctor/waiting_room_screen.dart';
import 'package:healthbridge_bd/features/doctor/demo_video_call_screen.dart';
import 'package:healthbridge_bd/features/health_records/health_records_screen.dart';
import 'package:healthbridge_bd/features/home/home_screen.dart';
import 'package:healthbridge_bd/features/medicine_finder/medicine_finder_screen.dart';
import 'package:healthbridge_bd/features/search/global_search_screen.dart';
import 'package:healthbridge_bd/features/payments/demo_checkout_screen.dart';
import 'package:healthbridge_bd/features/payments/payment_history_screen.dart';
import 'package:healthbridge_bd/features/pharmacy/pharmacy_inventory_screen.dart';
import 'package:healthbridge_bd/features/pharmacy/nearby_pharmacies_screen.dart';
import 'package:healthbridge_bd/features/pharmacy/pharmacy_profile_screen.dart';
import 'package:healthbridge_bd/features/pharmacy/pharmacy_owner_home_screen.dart';
import 'package:healthbridge_bd/features/pharmacy/pharmacy_owner_navigation.dart';
import 'package:healthbridge_bd/features/pharmacy/pharmacy_owner_orders_screen.dart';
import 'package:healthbridge_bd/features/pharmacy/pharmacy_owner_stock_screen.dart';
import 'package:healthbridge_bd/features/pharmacy/pharmacy_owner_sos_screen.dart';
import 'package:healthbridge_bd/features/prescription/prescription_scan_demo_screen.dart';
import 'package:healthbridge_bd/features/settings/edit_profile_screen.dart';
import 'package:healthbridge_bd/features/settings/settings_screen.dart';
import 'package:healthbridge_bd/features/sos/blood_request_screen.dart';
import 'package:healthbridge_bd/features/sos/sos_screen.dart';
import 'package:healthbridge_bd/main.dart';
import 'package:healthbridge_bd/shared/theme/app_theme.dart';
import 'package:healthbridge_bd/shared/theme/app_theme_controller.dart';
import 'package:healthbridge_bd/shared/widgets/list_state.dart';
import 'package:healthbridge_bd/shared/widgets/live_location_map.dart';
import 'package:healthbridge_bd/shared/widgets/api_connectivity_banner.dart';
import 'package:healthbridge_bd/shared/widgets/glass_components.dart';
import 'package:healthbridge_bd/shared/localization/app_locale_controller.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await appThemeController.setDarkMode(false);
    ApiService().connectionUnavailable.value = false;
    await appLocaleController.applyServerLanguage('bn');
  });

  test('Bangladesh mobile formats normalize to the canonical form', () {
    expect(
        AuthService.normalizeBangladeshPhone('01712345678'), '+8801712345678');
    expect(AuthService.normalizeBangladeshPhone('8801712345678'),
        '+8801712345678');
    expect(AuthService.normalizeBangladeshPhone('+8801712345678'),
        '+8801712345678');
    expect(
      () => AuthService.normalizeBangladeshPhone('01112345678'),
      throwsException,
    );
  });

  testWidgets('Registration language toggle localizes phone validation',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const RegisterScreen(),
      ),
    );

    await tester.tap(find.text('বাংলা'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Sample Patient');
    await tester.enterText(
        find.byType(TextFormField).at(1), 'patient@example.com');
    await tester.enterText(find.byType(TextFormField).at(2), '01112345678');
    await tester.enterText(find.byType(TextFormField).at(3), 'password123');
    await tester.ensureVisible(find.text('Register'));
    await tester.tap(find.text('Register'));
    await tester.pumpAndSettle();

    expect(
      find.text('Enter a valid Bangladesh mobile number'),
      findsOneWidget,
    );
  });

  testWidgets('Root back button navigates to the home route',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        routes: {
          '/home': (_) => const Scaffold(body: Text('Home route')),
        },
        home: Scaffold(
          appBar: AppBar(leading: const HealthBridgeBackButton()),
          body: const Text('Current route'),
        ),
      ),
    );

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    expect(find.text('Home route'), findsOneWidget);
    expect(find.text('Current route'), findsNothing);
  });

  test('Haversine distance and sample location use the Mirpur-1 fallback', () {
    expect(UserLocation.sample.latitude, 23.7985);
    expect(UserLocation.sample.longitude, 90.3537);
    expect(
      haversineDistanceKm(
        fromLatitude: 23.7985,
        fromLongitude: 90.3537,
        toLatitude: 23.8012,
        toLongitude: 90.3537,
      ),
      closeTo(0.3, 0.005),
    );
    expect(
      haversineDistanceKm(
        fromLatitude: 23.7985,
        fromLongitude: 90.3537,
        toLatitude: 23.8057,
        toLongitude: 90.3537,
      ),
      closeTo(0.8, 0.005),
    );
  });

  testWidgets('Home opens with the shared five-tab navigation',
      (WidgetTester tester) async {
    await _pumpMainNavigation(tester);

    expect(find.text('HEALTHBRIDGE BD'), findsOneWidget);
    expect(_navLabel('ডাক্তার'), findsOneWidget);
    expect(_navLabel('ওষুধ'), findsOneWidget);
    expect(_navLabel('রেকর্ড'), findsOneWidget);
    expect(_navLabel('আরও'), findsOneWidget);
    expect(find.text('Scanner'), findsNothing);
  });

  testWidgets('Login has MaterialLocalizations in Bangla and English',
      (WidgetTester tester) async {
    await tester.pumpWidget(const HealthBridgeApp());
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(tester.takeException(), isNull);

    for (final language in ['bn', 'en']) {
      await appLocaleController.applyServerLanguage(language);
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('Find Doctor opens from the shared navigation',
      (WidgetTester tester) async {
    await _pumpMainNavigation(tester);
    await tester.tap(_navLabel('ডাক্তার'));
    await tester.pumpAndSettle();

    expect(find.text('ডাক্তার খুঁজুন'), findsOneWidget);
  });

  testWidgets('Home tiles show labels and Orders tile opens the order list',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    final service = _MockDemoService();
    await tester.pumpWidget(
      AppLocaleBuilder(
        builder: (_) => MaterialApp(
          theme: AppTheme.lightTheme,
          home: HomeScreen(
            pharmacyService: _MockPharmacyService(),
            demoService: service,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('ডাক্তার'), findsOneWidget);
    expect(find.text('ওষুধ'), findsOneWidget);
    expect(find.text('জরুরি SOS'), findsOneWidget);
    expect(find.text('প্রেসক্রিপশন'), findsOneWidget);
    expect(find.text('অর্ডার'), findsOneWidget);
    expect(find.byKey(const ValueKey('home.orders')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('home.orders')));
    await tester.tap(find.byKey(const ValueKey('home.orders')));
    await tester.pumpAndSettle();
    expect(find.text('ওষুধ অর্ডার'), findsOneWidget);

    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  });

  testWidgets('Find Doctor search and specialty chips filter sample cards',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: DoctorScreen(
          service: _MockDoctorsDemoService(),
          locationService: _MockLocationService(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sample general doctor'), findsOneWidget);
    expect(find.text('Sample child doctor'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'General');
    await tester.pumpAndSettle();
    expect(find.text('Sample general doctor'), findsOneWidget);
    expect(find.text('Sample child doctor'), findsNothing);

    await tester.enterText(find.byType(TextField), '');
    await tester.ensureVisible(find.text('শিশু'));
    await tester.tap(find.text('শিশু'));
    await tester.pumpAndSettle();
    expect(find.text('Sample child doctor'), findsOneWidget);
    expect(find.text('Sample general doctor'), findsNothing);
  });

  testWidgets('Home opens global search and searches all categories',
      (WidgetTester tester) async {
    final searchService = _MockGlobalSearchService();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: HomeScreen(
          pharmacyService: _MockPharmacyService(),
          demoService: _MockDemoService(),
          searchService: searchService,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField).first);
    await tester.pumpAndSettle();

    expect(find.byType(GlobalSearchScreen), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('global-search-input')),
      'sample',
    );
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(searchService.callCount, 1);
    expect(find.text('Sample result doctor'), findsOneWidget);
    expect(find.textContaining('ডাক্তার (1)'), findsOneWidget);
  });

  testWidgets('Find Doctor map shows current or labelled sample location',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: DoctorScreen(
          service: _MockDoctorsDemoService(),
          locationService: _MockLocationService(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('doctor-map-toggle')));
    await tester.pumpAndSettle();

    expect(find.byType(LiveLocationMap), findsOneWidget);
    expect(find.textContaining('নমুনা অবস্থান'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Nearby pharmacy map filters by API stock and Haversine distance',
      (WidgetTester tester) async {
    final pharmacyService = _NearbyMockPharmacyService();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: NearbyPharmaciesScreen(
          pharmacyService: pharmacyService,
          inventoryService: _NearbyMockInventoryService(),
          locationService: _MockLocationService(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(pharmacyService.requestedLatitude, UserLocation.mirpur1Latitude);
    expect(pharmacyService.requestedLongitude, UserLocation.mirpur1Longitude);
    expect(find.text('Sample in-stock pharmacy'), findsOneWidget);
    expect(find.text('0.3 কিমি দূরে'), findsOneWidget);

    await tester.tap(find.text('কম মজুত'));
    await tester.pumpAndSettle();

    expect(find.text('Sample in-stock pharmacy'), findsNothing);
    expect(find.text('Sample low-stock pharmacy'), findsOneWidget);
    expect(find.text('Sample medicine: কম মজুত'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('OSM pharmacy displays community status and no-stock actions',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: NearbyPharmaciesScreen(
          pharmacyService: _OsmMockPharmacyService(),
          inventoryService: _NearbyMockInventoryService(),
          locationService: _MockLocationService(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Community Map Pharmacy'), findsOneWidget);
    expect(find.text('স্টক তথ্য নেই'), findsNWidgets(2));
    expect(find.text('রাস্তা দেখুন'), findsOneWidget);
    expect(find.text('Google Maps-এ যান'), findsOneWidget);
    expect(find.text('কল'), findsOneWidget);
    final callButton = tester.widget<TextButton>(
      find.ancestor(
        of: find.text('কল'),
        matching: find.byType(TextButton),
      ),
    );
    expect(callButton.onPressed, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Pharmacist can open self-registration with GPS pin controls',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: PharmacyProfileScreen(
          pharmacyService: _NewPharmacyProfileService(),
          locationService: _MockLocationService(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('ফার্মেসি নিবন্ধন'), findsOneWidget);
    expect(
      find.text('DGDA লাইসেন্স নম্বর'),
      findsOneWidget,
    );
    final gpsButton = find.textContaining('বর্তমান অবস্থান ব্যবহার করুন');
    await tester.scrollUntilVisible(
      gpsButton,
      350,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      gpsButton,
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Nearby pharmacies shows same-generic in-stock alternatives',
      (WidgetTester tester) async {
    final selectedMedicine = MedicineModel(
      id: 'medicine-sample',
      brandName: 'Sample selected medicine',
      genericName: 'Paracetamol 500mg',
      manufacturer: 'Sample manufacturer',
      dosageForm: 'Tablet',
      mrp: 5,
      requiresPrescription: false,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: NearbyPharmaciesScreen(
          pharmacyService: _NearbyMockPharmacyService(),
          inventoryService: _NearbyMockInventoryService(),
          locationService: _MockLocationService(),
          medicineService: _NearbyMockMedicineService(),
          medicine: selectedMedicine,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('একই জেনেরিকের বিকল্প ওষুধ'),
      findsOneWidget,
    );
    expect(find.text('Sample alternative brand'), findsOneWidget);
    expect(find.textContaining('৳২.০০ কম'), findsOneWidget);
    expect(find.textContaining('Sample in-stock pharmacy'), findsWidgets);
    expect(tester.takeException(), isNull);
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

    expect(find.text('অপেক্ষার কক্ষ'), findsOneWidget);
    expect(find.text('সারির অবস্থান / Queue position'), findsOneWidget);
    expect(find.text('ডেমোতে লাইভ সারি যুক্ত নেই'), findsOneWidget);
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

    expect(find.text('ক্যামেরা ও শব্দ পরীক্ষা'), findsOneWidget);
    expect(find.byType(SwitchListTile), findsNWidgets(2));
    await tester.tap(find.byType(SwitchListTile).first);
    await tester.pumpAndSettle();
    expect(find.text('বন্ধ'), findsOneWidget);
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

    expect(find.text('ডেমো কল, আসল ভিডিও নেই'), findsOneWidget);
    expect(find.text('00:01'), findsOneWidget);
    expect(find.byKey(const ValueKey('mute-control')), findsOneWidget);
    expect(find.byKey(const ValueKey('camera-control')), findsOneWidget);
    expect(find.byKey(const ValueKey('end-call-control')), findsOneWidget);
  });

  testWidgets('Pharmacy owner dashboard shows daily activity counts',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: PharmacyOwnerHomeScreen(
          service: _MockDemoService(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('ফার্মেসি হোম'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('ভিউ'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('ভিউ'), findsOneWidget);
    expect(find.text('অর্ডার'), findsOneWidget);
    expect(find.textContaining('নমুনা'), findsNothing);
    expect(find.textContaining('WhatsApp'), findsNothing);
    expect(find.byKey(const ValueKey('owner-kpi-low_stock')), findsOneWidget);
  });

  testWidgets('Pharmacy owner navigation exposes its five role tabs',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: PharmacyOwnerNavigation(
          screens: const [
            Text('Owner home tab'),
            Text('Owner stock tab'),
            Text('Owner orders tab'),
            Text('Owner SOS tab'),
            Text('Owner settings tab'),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Owner home tab'), findsOneWidget);
    for (final label in [
      'হোম',
      'স্টক',
      'অর্ডার',
      'SOS',
      'সেটিংস',
    ]) {
      expect(_ownerNavLabel(label), findsOneWidget);
    }
    await tester.tap(_ownerNavLabel('স্টক'));
    await tester.pumpAndSettle();
    expect(find.text('Owner stock tab'), findsOneWidget);
  });

  testWidgets('Admin navigation loads overview and can review a report',
      (WidgetTester tester) async {
    final service = _MockAdminService();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: AdminNavigation(service: service),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('অ্যাডমিন ওভারভিউ'), findsOneWidget);
    expect(find.text('পর্যালোচনা বাকি'), findsOneWidget);
    await tester.tap(find.text('প্রতিবেদন').last);
    await tester.pumpAndSettle();

    expect(find.text('প্রতিবেদন পর্যালোচনা'), findsOneWidget);
    expect(find.text('Sample medicine'), findsOneWidget);
    await tester.tap(find.text('সন্দেহজনক চিহ্নিত'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('নিশ্চিত'));
    await tester.pumpAndSettle();

    expect(service.reviewedReportId, 'report-1');
    expect(service.lastReviewMarkedSuspicious, isTrue);
    expect(find.text('সন্দেহজনক'), findsOneWidget);
  });

  testWidgets('Doctor role workspace shows sample availability read-only',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: DoctorWorkspaceScreen(service: _MockDoctorsDemoService()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('ডাক্তারের ওয়ার্কস্পেস'), findsOneWidget);
    expect(find.text('Sample general doctor'), findsNWidgets(2));
    expect(find.text('খালি'), findsNWidgets(4));
    expect(find.textContaining('শুধু দেখার জন্য'), findsOneWidget);
  });

  testWidgets('Pharmacy owner can advance a demo order through delivery',
      (WidgetTester tester) async {
    final service = _MockDemoService();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: PharmacyOwnerOrdersScreen(service: service),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('গ্রহণ'));
    await tester.pumpAndSettle();
    expect(find.textContaining('গৃহীত'), findsOneWidget);
    await tester.tap(find.text('প্রস্তুত'));
    await tester.pumpAndSettle();
    expect(find.textContaining('প্রস্তুত'), findsOneWidget);
    await tester.tap(find.text('ডেলিভার'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ডেলিভার্ড'), findsOneWidget);
    expect(
      find.textContaining('পেমেন্ট নিশ্চিতের পর পূরণ করুন'),
      findsOneWidget,
    );
  });

  testWidgets('Pharmacy owner SOS tab retains the Call 999 action',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: PharmacyOwnerSosScreen(service: _MockDemoService()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('৯৯৯-এ কল করুন'), findsOneWidget);
  });

  testWidgets('Pharmacy owner can edit stock status, quantity, and price',
      (WidgetTester tester) async {
    final inventory = _MockInventoryService();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: PharmacyOwnerStockScreen(
          inventoryService: inventory,
          medicineService: _MockMedicineService(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final item = find.byKey(const ValueKey('owner-stock-item-medicine-1'));
    expect(item, findsOneWidget);
    await tester.tap(item);
    await tester.pumpAndSettle();
    // The status follows from the number, so the owner does not pick one.
    expect(find.byType(DropdownButtonFormField<String>), findsNothing);
    await tester.enterText(find.byType(TextFormField).at(0), '7');
    await tester.enterText(find.byType(TextFormField).at(1), '21.50');
    await tester.tap(find.text('সংরক্ষণ'));
    await tester.pumpAndSettle();

    expect(inventory.ownerInventoryUpdates.single, {
      'medicine_id': 'medicine-1',
      'stock_status': 'low_stock',
      'quantity': 7,
      'price_per_unit': 21.5,
    });
  });

  testWidgets('Health records adds family members and medicine reminders',
      (WidgetTester tester) async {
    final service = _MockDemoService();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: HealthRecordsScreen(service: service),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('পরিবার'), findsOneWidget);
    expect(find.text('রিমাইন্ডার'), findsOneWidget);

    await tester.tap(find.byTooltip('যোগ করুন'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('পরিবারের সদস্য যোগ করুন'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Sample member');
    await tester.enterText(find.byType(TextField).at(1), 'Parent');
    await tester.tap(find.text('সংরক্ষণ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('পরিবার'));
    await tester.pumpAndSettle();
    expect(find.text('Sample member'), findsOneWidget);

    await tester.tap(find.text('রিমাইন্ডার'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('যোগ করুন'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ওষুধের রিমাইন্ডার যোগ করুন'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Sample medicine');
    await tester.tap(find.text('সকাল'));
    await tester.tap(find.text('সংরক্ষণ'));
    await tester.pumpAndSettle();

    expect(service.createdRecord?['record_type'], 'medicine');
    expect(service.createdRecord?['morning'], isTrue);
  });

  testWidgets('Booking disables persisted doctor slots already taken',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: DoctorBookingScreen(
          doctor: _sampleDoctor,
          service: _MockBookedSlotsDemoService(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final bookedSlot = tester.widget<ChoiceChip>(
      find.byKey(const ValueKey('doctor-slot-10:30 AM')),
    );
    expect(bookedSlot.onSelected, isNull);
  });

  testWidgets('Doctor profile loads feedback from the feedback service',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: DoctorProfileScreen(
          doctor: _sampleDoctor,
          service: _MockDemoService(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('4.5 / 5'), findsOneWidget);
    expect(find.text('Sample review'), findsOneWidget);
  });

  testWidgets('Prescription scan requires all confirmations before search',
      (WidgetTester tester) async {
    final inventory = _MockInventoryService();
    final medicine = _MockMedicineService();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: PrescriptionScanDemoScreen(
          medicineService: medicine,
          inventoryService: inventory,
          locationService: _MockLocationService(),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('prescription-gallery')), findsOneWidget);
    expect(find.byKey(const ValueKey('prescription-camera')), findsOneWidget);
    await tester.enterText(
      find.byType(TextField).first,
      'Medicine: Sample medicine',
    );
    await tester.tap(find.text('তালিকা তৈরি করুন'));
    await tester.pumpAndSettle();

    var findButton = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'ফার্মেসিতে খুঁজুন'),
    );
    expect(findButton.onPressed, isNull);
    final confirmCheckbox = find.descendant(
      of: find.byType(CheckboxListTile).first,
      matching: find.byType(Checkbox),
    );
    await tester.ensureVisible(confirmCheckbox);
    await tester.pumpAndSettle();
    await tester.tap(confirmCheckbox);
    await tester.pumpAndSettle();
    findButton = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'ফার্মেসিতে খুঁজুন'),
    );
    expect(findButton.onPressed, isNotNull);
    final findAtPharmacy = find.widgetWithText(
      ElevatedButton,
      'ফার্মেসিতে খুঁজুন',
    );
    await tester.ensureVisible(findAtPharmacy);
    await tester.pumpAndSettle();
    await tester.tap(findAtPharmacy);
    await tester.pumpAndSettle();

    expect(inventory.availabilityLookups, 1);
    expect(find.text('কাছাকাছি কোথায় পাওয়া যায়'), findsOneWidget);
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
    await tester.tap(_navLabel('রেকর্ড'));
    await tester.pumpAndSettle();

    expect(find.text('স্বাস্থ্য রেকর্ড'), findsOneWidget);
    expect(find.text('কোন হেলথ রেকর্ড নেই'), findsOneWidget);
  });

  testWidgets('Settings opens from the shared navigation',
      (WidgetTester tester) async {
    await _pumpMainNavigation(tester);
    await tester.tap(_navLabel('আরও'));
    await tester.pumpAndSettle();

    expect(find.text('প্রোফাইল ও সেটিংস'), findsOneWidget);
  });

  testWidgets('Settings dark mode changes theme and persists locally',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      AppThemeBuilder(
        builder: (context, themeMode) => MaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: themeMode,
          home: SettingsScreen(
            demoService: _MockDemoService(),
            authService: _MockAuthService(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final toggle = find.byKey(const ValueKey('settings.dark_mode'));
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expect(appThemeController.isDarkMode, isTrue);
    expect(Theme.of(tester.element(toggle)).brightness, Brightness.dark);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool('app_dark_mode'), isTrue);
  });

  testWidgets('More menu exposes patient destinations and opens Orders',
      (WidgetTester tester) async {
    await _pumpMainNavigation(tester);
    await tester.tap(_navLabel('আরও'));
    await tester.pumpAndSettle();
    await tester.drag(
      find.descendant(
        of: find.byType(SettingsScreen),
        matching: find.byType(ListView),
      ),
      const Offset(0, -1000),
    );
    await tester.pumpAndSettle();

    final settings = find.byType(SettingsScreen);
    expect(
      find.descendant(of: settings, matching: find.text('ওষুধ অর্ডার')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: settings,
        matching: find.text('আমার অ্যাপয়েন্টমেন্ট'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: settings, matching: find.text('নোটিফিকেশন')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: settings, matching: find.text('রক্তের অনুরোধ')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: settings, matching: find.text('জরুরি SOS')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: settings, matching: find.text('ফার্মেসি স্টক')),
      findsNothing,
    );

    await tester.tap(
      find.descendant(of: settings, matching: find.text('ওষুধ অর্ডার')),
    );
    await tester.pumpAndSettle();
    expect(find.text('ওষুধ অর্ডার'), findsOneWidget);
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

    expect(find.text('পেমেন্ট ইতিহাস'), findsOneWidget);
    expect(find.text('ওষুধ অর্ডার'), findsOneWidget);
    expect(find.text('Sample doctor'), findsOneWidget);
    expect(find.text('2026-11'), findsOneWidget);
    expect(find.textContaining('আসল'), findsWidgets);
  });

  testWidgets('Medicine search opens details and pharmacy availability',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: MedicineFinderScreen(
          medicineService: _MockMedicineService(),
          inventoryService: _MockInventoryService(),
          locationService: _MockLocationService(),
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
    expect(find.text('ওষুধের বিবরণ'), findsOneWidget);
    expect(find.text('৳15.00'), findsOneWidget);

    await tester.tap(find.text('ফার্মেসি'));
    for (var attempt = 0;
        attempt < 10 && find.byType(LiveLocationMap).evaluate().isEmpty;
        attempt++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(LiveLocationMap), findsOneWidget);
    expect(find.textContaining('নমুনা অবস্থান'), findsOneWidget);
  });

  testWidgets('Medicine finder adds to a multi-item pharmacy cart',
      (WidgetTester tester) async {
    final service = _MockDemoService();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: MedicineFinderScreen(
          medicineService: _MockMedicineService(),
          inventoryService: _MockInventoryService(),
          locationService: _MockLocationService(),
          demoService: service,
          paymentService: _MockPaymentService(),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField).first, 'sample');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.tap(find.text('যোগ'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('কার্ট'));
    await tester.pumpAndSettle();
    expect(find.text('Sample medicine'), findsOneWidget);
    await tester.enterText(
      find.byType(TextField).last,
      'Sample delivery address',
    );
    await tester.ensureVisible(find.text('অর্ডার করুন'));
    await tester.tap(find.text('অর্ডার করুন'));
    await tester.pumpAndSettle();

    expect(service.createdOrder?['pharmacy_id'], 'pharmacy-1');
    expect(service.createdOrder?['delivery_method'], 'delivery');
    expect(service.createdOrder?['payment_method'], 'cod');
    expect(
      service.createdOrder?['items'],
      isA<List<Map<String, dynamic>>>(),
    );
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

    expect(find.text('ডাক্তার ও বুকিং'), findsOneWidget);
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
    expect(find.textContaining('কোনো আসল টাকা নেওয়া হয়নি'), findsOneWidget);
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
    expect(find.text('ইমেইল দিয়ে প্রবেশ করুন'), findsOneWidget);
    expect(find.textContaining('Google দিয়ে এগিয়ে যান'), findsNothing);
  });

  testWidgets('Email OTP layout builds with a mocked auth service',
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

    expect(
      find.textContaining('ইমেইলে পাঠানো ৬ সংখ্যার OTP লিখুন'),
      findsOneWidget,
    );
    expect(find.text('যাচাই করুন'), findsOneWidget);
    final otpFields = tester.widgetList<TextField>(find.byType(TextField));
    expect(otpFields.map((field) => field.controller!.text).join(), '');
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

    expect(find.text('প্রোফাইল সম্পাদনা'), findsOneWidget);
  });

  testWidgets('Settings language toggle changes language immediately',
      (WidgetTester tester) async {
    await _pumpMainNavigation(tester);
    await tester.tap(_navLabel('আরও'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ভাষা'));
    await tester.pumpAndSettle();

    expect(find.text('Profile & settings'), findsOneWidget);
    await tester.tap(_navLabel('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome'), findsOneWidget);
    expect(find.text('Orders'), findsOneWidget);
  });

  testWidgets('SOS keeps Call 999 and loads sample alerts',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: SosScreen(
          service: _MockDemoService(),
          locationService: _MockLocationService(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('৯৯৯-এ কল করুন'), findsOneWidget);
    expect(find.text('কোন SOS অ্যালার্ট নেই'), findsOneWidget);
  });

  testWidgets(
      'Blood request form submits requester contact with mocked service',
      (WidgetTester tester) async {
    final service = _MockDemoService();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: BloodRequestScreen(service: service),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('রক্তের অনুরোধ'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('blood-new')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(2), 'নমুনা অবস্থান');
    await tester.enterText(find.byType(TextField).at(3), 'Sample hospital');
    await tester.drag(find.byType(ListView).first, const Offset(0, -240));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(ElevatedButton).first);
    await tester.tap(find.byType(ElevatedButton).first);
    await tester.pumpAndSettle();
    expect(service.createdBlood?['requester_name'], 'Sample user');
    expect(service.createdBlood?['requester_phone'], 'Sample phone');
    expect(service.createdBlood?['hospital'], 'Sample hospital');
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

    expect(find.text('স্টক ড্যাশবোর্ড'), findsOneWidget);
    expect(find.text('কোনো স্টক তথ্য পাওয়া যায়নি'), findsOneWidget);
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
    await tester.tap(find.text('আবার চেষ্টা করুন'));
    expect(retried, isTrue);
  });

  testWidgets('API connectivity banner shows a retry action when unreachable',
      (WidgetTester tester) async {
    final apiService = ApiService();
    apiService.connectionUnavailable.value = true;
    addTearDown(() => apiService.connectionUnavailable.value = false);

    await tester.pumpWidget(
      const MaterialApp(
        home: ApiConnectivityBanner(
          child: Scaffold(body: Text('Sample screen')),
        ),
      ),
    );

    expect(
        find.byKey(const ValueKey('api-connectivity-message')), findsOneWidget);
    expect(
        find.byKey(const ValueKey('api-connectivity-retry')), findsOneWidget);
  });

  testWidgets('RegisterScreen sends selected pharmacy_owner role to OTP flow',
      (WidgetTester tester) async {
    final auth = _MockAuthService();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: RegisterScreen(authService: auth),
      ),
    );
    await tester.pumpAndSettle();

    await tester
        .tap(find.byKey(const ValueKey('register.role.pharmacy_owner')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(0), 'Owner Name');
    await tester.enterText(
        find.byType(TextFormField).at(1), 'owner@example.com');
    await tester.enterText(find.byType(TextFormField).at(2), '01712345678');
    await tester.enterText(find.byType(TextFormField).at(3), 'password123');
    final registerBtn =
        find.widgetWithText(ElevatedButton, 'Register').evaluate().isNotEmpty
            ? find.widgetWithText(ElevatedButton, 'Register')
            : find.widgetWithText(ElevatedButton, 'নিবন্ধন করুন');
    await tester.ensureVisible(registerBtn);
    await tester.tap(registerBtn);
    await tester.pumpAndSettle();

    expect(auth.lastRegisteredRole, 'pharmacy_owner');
    expect(find.byType(OtpDemoScreen), findsOneWidget);
  });

  testWidgets(
      'LoginScreen signs in pharmacy_owner without role mismatch and opens PharmacyOwnerNavigation',
      (WidgetTester tester) async {
    final auth = _MockAuthService(mockedRole: 'pharmacy_owner');
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: LoginScreen(authService: auth),
      ),
    );
    await tester.pumpAndSettle();

    final pharmacyCard = find.text('Pharmacy').evaluate().isNotEmpty
        ? find.text('Pharmacy')
        : find.text('ফার্মেসি');
    await tester.ensureVisible(pharmacyCard);
    await tester.tap(pharmacyCard);
    await tester.pumpAndSettle();

    await tester.enterText(
        find.byType(TextFormField).at(0), 'owner@example.com');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret123');
    final loginBtn =
        find.widgetWithText(ElevatedButton, 'Login').evaluate().isNotEmpty
            ? find.widgetWithText(ElevatedButton, 'Login')
            : find.widgetWithText(ElevatedButton, 'লগইন করুন');
    await tester.ensureVisible(loginBtn);
    await tester.tap(loginBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(auth.lastLoginRole, 'pharmacy_owner');
    expect(find.byKey(const ValueKey('pharmacy-owner-navigation')),
        findsOneWidget);
  });

  testWidgets('LoginScreen toggles password visibility on tap',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: LoginScreen(authService: _MockAuthService()),
      ),
    );
    await tester.pumpAndSettle();

    final toggle = find.byKey(const ValueKey('login.toggle_password'));
    expect(toggle, findsOneWidget);
    final passwordFieldBefore =
        tester.widget<TextField>(find.byType(TextField).at(1));
    expect(passwordFieldBefore.obscureText, isTrue);

    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pump();

    final passwordFieldAfter =
        tester.widget<TextField>(find.byType(TextField).at(1));
    expect(passwordFieldAfter.obscureText, isFalse);
  });

  testWidgets(
      'NearbyPharmaciesScreen exposes Locate Me and Share Location actions',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: NearbyPharmaciesScreen(
          pharmacyService: _NearbyMockPharmacyService(),
          inventoryService: _NearbyMockInventoryService(),
          locationService: _MockLocationService(),
          medicineService: _NearbyMockMedicineService(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('আমার অবস্থান'), findsOneWidget);
    expect(find.text('লোকেশন শেয়ার'), findsOneWidget);
    expect(find.text('এই এলাকায় খুঁজুন'), findsOneWidget);
  });

  testWidgets(
      'NearbyPharmaciesScreen falls back to Dhaka pharmacies with distance when API fails and draws route polyline',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: NearbyPharmaciesScreen(
          pharmacyService: _FailingPharmacyService(),
          inventoryService: _NearbyMockInventoryService(),
          locationService: _MockLocationService(),
          medicineService: _NearbyMockMedicineService(),
          routeFetcher: ({
            required double originLat,
            required double originLng,
            required double destLat,
            required double destLng,
          }) async =>
              RouteResult(
            points: [
              LatLng(originLat, originLng),
              LatLng(destLat, destLng),
            ],
            distanceKm: 1.4,
            durationMinutes: 6,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('কাছের ফার্মেসি লোড করা যায়নি'), findsNothing);
    expect(find.byKey(const ValueKey('nearby-pharmacies-map')), findsOneWidget);
    expect(
        find.textContaining('Mirpur Road, Section 1, Dhaka'), findsOneWidget);

    final showRouteButton = find.text('রাস্তা দেখুন').first;
    await tester.scrollUntilVisible(
      showRouteButton,
      200,
      scrollable: find
          .byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.down,
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(showRouteButton);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('nearby-route-banner')), findsOneWidget);
    expect(find.textContaining('1.4 কিমি · ~6 মিনিট'), findsOneWidget);
    expect(find.byType(PolylineLayer), findsOneWidget);
  });

  testWidgets(
      'Doctor workspace clinical queue updates appointment and pre-fills e-prescription',
      (WidgetTester tester) async {
    final clinicalService = _MockClinicalService();
    final medicineService = _MockMedicineService();
    await tester.pumpWidget(
      AppLocaleBuilder(
        builder: (_) => MaterialApp(
          theme: AppTheme.lightTheme,
          home: DoctorWorkspaceScreen(
            service: _MockDoctorsDemoService(),
            clinicalService: clinicalService,
            medicineService: medicineService,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('BMDC: A-78432'), findsOneWidget);
    expect(find.text('Rahim Mia'), findsOneWidget);
    expect(find.text('High fever & body ache'), findsOneWidget);

    await tester.ensureVisible(find.text('গ্রহণ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('গ্রহণ'));
    await tester.pumpAndSettle();
    expect(clinicalService.updatedStatuses, ['appt-1:confirmed']);

    await tester.tap(find.text('প্রেসক্রিপশন লিখুন'));
    await tester.pumpAndSettle();

    expect(find.byType(IssuePrescriptionScreen), findsOneWidget);
    expect(find.text('Rahim Mia'), findsOneWidget);
    expect(find.text('High fever & body ache'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(
        TextField,
        'ব্র্যান্ড বা জেনেরিক নাম লিখুন (যেমন Napa, Seclo)',
      ),
      'Napa',
    );
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Sample medicine'),
      100,
      scrollable: find
          .descendant(
            of: find.byType(IssuePrescriptionScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sample medicine'));
    await tester.pumpAndSettle();

    final scrollableFinder = find
        .descendant(
          of: find.byType(IssuePrescriptionScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    final dosageChip = find.text('1+0+0');
    await tester.scrollUntilVisible(dosageChip, 200,
        scrollable: scrollableFinder);
    await tester.ensureVisible(dosageChip);
    await tester.pumpAndSettle();
    await tester.tap(dosageChip);
    await tester.pumpAndSettle();

    final durationChip = find.text('7 দিন');
    await tester.scrollUntilVisible(durationChip, 200,
        scrollable: scrollableFinder);
    await tester.ensureVisible(durationChip);
    await tester.pumpAndSettle();
    await tester.tap(durationChip);
    await tester.pumpAndSettle();

    final submitFinder = find.text(
      'ডিজিটাল প্রেসক্রিপশন জারি করুন',
    );
    await tester.scrollUntilVisible(
      submitFinder,
      200,
      scrollable: scrollableFinder,
    );
    await tester.ensureVisible(submitFinder);
    await tester.pumpAndSettle();
    await tester.tap(submitFinder);
    await tester.pumpAndSettle();

    expect(clinicalService.lastIssuedPayload?['appointment_id'], 'appt-1');
    final items = clinicalService.lastIssuedPayload?['items']
        as List<Map<String, dynamic>>?;
    expect(items, isNotNull);
    expect(items!.first['dosage_schedule'], '1+0+0');
    expect(items.first['duration_days'], 7);

    final logoutFinder = find.byKey(const ValueKey('doctor.logout'));
    await tester.scrollUntilVisible(
      logoutFinder,
      200,
      scrollable: find
          .descendant(
            of: find.byType(DoctorWorkspaceScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(logoutFinder, findsOneWidget);
  });
}

Future<void> _pumpMainNavigation(WidgetTester tester) async {
  final demoService = _MockDemoService();
  await tester.pumpWidget(
    AppLocaleBuilder(
      builder: (_) => MaterialApp(
        theme: AppTheme.lightTheme,
        home: MainNavigation(
          screens: [
            HomeScreen(
              pharmacyService: _MockPharmacyService(),
              demoService: demoService,
            ),
            DoctorScreen(
              service: demoService,
              locationService: _MockLocationService(),
            ),
            const MedicineFinderScreen(),
            HealthRecordsScreen(service: demoService),
            SettingsScreen(
              demoService: demoService,
              authService: _MockAuthService(),
            ),
          ],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _navLabel(String text) => find.descendant(
      of: find.byType(BottomNavigationBar),
      matching: find.text(text),
    );

Finder _ownerNavLabel(String text) => find.descendant(
      of: find.byKey(const ValueKey('pharmacy-owner-navigation')),
      matching: find.text(text),
    );

class _MockPharmacyService extends PharmacyService {
  @override
  Future<List<PharmacyModel>> getNearbyPharmacies({
    double lat = 23.7461,
    double lng = 90.3742,
    double radiusKm = 5.0,
  }) async =>
      [];
}

class _FailingPharmacyService extends PharmacyService {
  @override
  Future<List<PharmacyModel>> getNearbyPharmacies({
    double lat = 23.7985,
    double lng = 90.3537,
    double radiusKm = 5.0,
  }) async =>
      throw Exception('Network timeout');
}

class _NearbyMockPharmacyService extends PharmacyService {
  double? requestedLatitude;
  double? requestedLongitude;

  @override
  Future<List<PharmacyModel>> getNearbyPharmacies({
    double lat = 23.7985,
    double lng = 90.3537,
    double radiusKm = 5.0,
  }) async {
    requestedLatitude = lat;
    requestedLongitude = lng;
    return [
      PharmacyModel(
        id: 'pharmacy-in-stock',
        name: 'Sample in-stock pharmacy',
        isActive: true,
        isVerified: false,
        latitude: 23.8012,
        longitude: 90.3537,
        distanceKm: 99,
      ),
      PharmacyModel(
        id: 'pharmacy-low-stock',
        name: 'Sample low-stock pharmacy',
        isActive: true,
        isVerified: false,
        latitude: 23.8057,
        longitude: 90.3537,
        distanceKm: 99,
      ),
    ];
  }
}

class _OsmMockPharmacyService extends PharmacyService {
  @override
  Future<List<PharmacyModel>> getNearbyPharmacies({
    double lat = 23.7985,
    double lng = 90.3537,
    double radiusKm = 5.0,
  }) async =>
      [
        PharmacyModel(
          id: 'osm:node:100',
          name: 'Community Map Pharmacy',
          isActive: true,
          isVerified: false,
          latitude: 23.8,
          longitude: 90.3,
          source: 'unverified_osm',
          statusBadge: 'Community Map · স্টক তথ্য নেই',
        ),
      ];
}

class _NewPharmacyProfileService extends PharmacyService {
  @override
  Future<Map<String, dynamic>?> getMyPharmacy() async => null;
}

class _NearbyMockInventoryService extends InventoryService {
  @override
  Future<PharmacyInventoryData> getPharmacyInventory(
    String pharmacyId, {
    String? stockStatusFilter,
  }) async {
    final inStock = pharmacyId == 'pharmacy-in-stock';
    const stockItemId = 'inventory-sample';
    return PharmacyInventoryData(
      pharmacyId: pharmacyId,
      pharmacyName:
          inStock ? 'Sample in-stock pharmacy' : 'Sample low-stock pharmacy',
      totalItems: 1,
      inStockCount: inStock ? 1 : 0,
      lowStockCount: inStock ? 0 : 1,
      outOfStockCount: 0,
      unknownCount: 0,
      items: [
        InventoryItem(
          id: stockItemId,
          pharmacyId: pharmacyId,
          medicineId: 'medicine-sample',
          medicine: MedicineInInventory(
            id: 'medicine-sample',
            brandName: 'Sample medicine',
            genericName: 'Sample generic',
          ),
          stockStatus: inStock ? StockStatus.inStock : StockStatus.lowStock,
          stockStatusLabel: inStock ? 'In Stock' : 'Low Stock',
          stockStatusIcon: inStock ? '🟢' : '🟡',
          stockStatusColor: inStock ? 'green' : 'orange',
          quantity: inStock ? 5 : 1,
          pricePerUnit: 10,
          freshnessLabel: 'Sample stock',
        ),
      ],
    );
  }
}

class _NearbyMockMedicineService extends MedicineService {
  @override
  Future<List<MedicineAlternativeModel>> getGenericAlternatives(
    String medicineId, {
    double? lat,
    double? lng,
    double radiusKm = 10,
  }) async =>
      [
        MedicineAlternativeModel(
          medicine: MedicineModel(
            id: 'alternative-medicine',
            brandName: 'Sample alternative brand',
            genericName: 'Paracetamol 500mg',
            manufacturer: 'Sample manufacturer',
            dosageForm: 'Tablet',
            mrp: 3,
            requiresPrescription: false,
          ),
          pharmacyAvailability: const [
            AlternativePharmacyModel(
              pharmacyId: 'pharmacy-in-stock',
              pharmacyName: 'Sample in-stock pharmacy',
              stockStatus: StockStatus.inStock,
              stockStatusLabel: 'In Stock',
              quantity: 5,
              distanceKm: 0.3,
            ),
          ],
        ),
      ];
}

class _MockLocationService extends LocationService {
  @override
  Future<UserLocation> getUserLocation() async => UserLocation.sample;
}

class _MockGlobalSearchService extends GlobalSearchService {
  int callCount = 0;

  @override
  Future<GlobalSearchResults> search(String query) async {
    callCount++;
    return const GlobalSearchResults(
      doctors: [
        {
          'name': 'Sample result doctor',
          'specialty': 'General',
          'hospital': 'Sample clinic',
        },
      ],
      medicines: [],
      pharmacies: [],
      counts: {'doctors': 1, 'medicines': 0, 'pharmacies': 0},
    );
  }
}

class _MockDemoService extends DemoService {
  Map<String, dynamic>? createdBlood;
  Map<String, dynamic>? createdOrder;
  final List<Map<String, dynamic>> pharmacyOrders = [
    {
      'id': 'owner-order-1',
      'total': 200,
      'status': 'placed',
      'payment_status': 'paid',
      'items': [
        {'name': 'Sample medicine', 'quantity': 1},
      ],
      'created_at': '2026-11-25T01:00:00+00:00',
    },
  ];
  final List<Map<String, dynamic>> familyMembers = [];
  final List<Map<String, dynamic>> records = [];
  Map<String, dynamic>? createdRecord;

  @override
  Future<List<DemoDoctor>> getDoctors({double? lat, double? lng}) async => [];

  @override
  Future<List<DoctorTimeSlot>> getDoctorSlots(
    String doctorId,
    String day,
  ) async =>
      const [
        DoctorTimeSlot(time: '10:30 AM', available: true),
        DoctorTimeSlot(time: '12:00 PM', available: true),
        DoctorTimeSlot(time: '4:30 PM', available: true),
        DoctorTimeSlot(time: '7:00 PM', available: true),
      ];

  @override
  Future<Map<String, dynamic>> getDoctorFeedback(String doctorId) async => {
        'average_rating': 4.5,
        'count': 1,
        'reviews': [
          {'rating': 5, 'comment': 'Sample review'},
        ],
      };

  @override
  Future<int> getUnreadNotificationCount() async => 0;

  @override
  Future<int> markAllNotificationsRead() async => 0;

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
  Future<List<Map<String, dynamic>>> getRecords({String? type}) async => records
      .where((record) => type == null || record['record_type'] == type)
      .toList();

  @override
  Future<Map<String, dynamic>> createRecord(
    Map<String, dynamic> payload,
  ) async {
    createdRecord = Map<String, dynamic>.from(payload);
    records.add({
      'id': 'sample-record-${records.length}',
      ...payload,
    });
    return {'id': 'sample-record-${records.length}'};
  }

  @override
  Future<void> updateRecord(
    String id,
    Map<String, dynamic> payload,
  ) async {
    final record = records.firstWhere((item) => item['id'] == id);
    record.addAll(payload);
  }

  @override
  Future<void> deleteRecord(String id) async {
    records.removeWhere((item) => item['id'] == id);
  }

  @override
  Future<List<Map<String, dynamic>>> getFamilyMembers() async =>
      List<Map<String, dynamic>>.from(familyMembers);

  @override
  Future<Map<String, dynamic>> createFamilyMember({
    required String name,
    required String relationship,
  }) async {
    final member = {
      'id': 'family-${familyMembers.length}',
      'name': name,
      'relationship': relationship,
    };
    familyMembers.add(member);
    return member;
  }

  @override
  Future<void> deleteFamilyMember(String id) async {
    familyMembers.removeWhere((member) => member['id'] == id);
  }

  @override
  Future<Map<String, dynamic>> getPharmacyOwnerDashboard() async => {
        'pharmacy': {'id': 'pharmacy-1', 'name': 'Sample pharmacy'},
        'today': {'views': 12, 'searches': 5, 'sos': 1},
        'inventory': [
          {
            'medicine_id': 'medicine-1',
            'name': 'Sample medicine',
            'stock_status': 'in_stock',
            'quantity': 5,
            'price_per_unit': 15.0,
          },
        ],
        'incoming_sos': [],
        'incoming_blood': [],
        'last_mock_command': {'command': 'napa in', 'label': 'Mock'},
      };

  @override
  Future<List<Map<String, dynamic>>> getPharmacyOwnerOrders() async =>
      pharmacyOrders.map(Map<String, dynamic>.from).toList();

  @override
  Future<void> updatePharmacyOwnerOrderStatus(
    String orderId,
    String status,
  ) async {
    final order = pharmacyOrders.firstWhere((item) => item['id'] == orderId);
    order['status'] = status;
  }

  @override
  Future<void> acceptOwnerSos(String alertId) async {}

  @override
  Future<void> acceptOwnerBlood(
    String requestId, {
    required String donorName,
    required String donorPhone,
  }) async {}

  @override
  Future<Map<String, dynamic>> getProfile() async => {'name': 'Sample user'};

  @override
  Future<Map<String, dynamic>> getSettings() async => {
        'language': 'bn',
        'notifications_enabled': true,
      };

  @override
  Future<void> setLanguage(String language) async {}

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
  Future<Map<String, dynamic>> createOrder({
    required String pharmacyId,
    required List<Map<String, dynamic>> items,
    required int total,
    String deliveryMethod = 'pickup',
    String paymentMethod = 'sslcommerz',
    String? deliveryAddress,
    String? contactPhone,
    double? latitude,
    double? longitude,
  }) async {
    createdOrder = {
      'pharmacy_id': pharmacyId,
      'items': items,
      'total': total,
      'delivery_method': deliveryMethod,
      'payment_method': paymentMethod,
      'delivery_address': deliveryAddress,
      'contact_phone': contactPhone,
      'latitude': latitude,
      'longitude': longitude,
    };
    return {'id': 'sample-order'};
  }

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
  Future<List<Map<String, dynamic>>> getCommunitySos({
    double? latitude,
    double? longitude,
  }) async =>
      [];

  @override
  Future<List<Map<String, dynamic>>> getBlood() async => [];

  @override
  Future<Map<String, dynamic>> getBloodContact() async =>
      {'name': 'Sample user', 'phone': 'Sample phone'};

  @override
  Future<Map<String, dynamic>> createBlood(
    String bloodGroup,
    String location,
    String urgency, {
    required String requesterName,
    required String requesterPhone,
    required String hospital,
    required int unitsNeeded,
  }) async {
    createdBlood = {
      'blood_group': bloodGroup,
      'location': location,
      'urgency': urgency,
      'requester_name': requesterName,
      'requester_phone': requesterPhone,
      'hospital': hospital,
      'units_needed': unitsNeeded,
    };
    return {'id': 'sample-request', 'status': 'open'};
  }

  @override
  Future<Map<String, dynamic>> acceptBlood(
    String requestId, {
    required String donorName,
    required String donorPhone,
  }) async =>
      {'id': requestId, 'status': 'accepted'};

  @override
  Future<Map<String, dynamic>> fulfillBlood(String requestId) async =>
      {'id': requestId, 'status': 'fulfilled'};

  @override
  Future<void> createFeedback(
      String appointmentId, int rating, String comment) async {}
}

class _MockDoctorsDemoService extends _MockDemoService {
  @override
  Future<List<DemoDoctor>> getDoctors({double? lat, double? lng}) async => [
        DemoDoctor(
          id: 'doctor-general',
          name: 'Sample general doctor',
          specialty: 'সাধারণ',
          hospital: 'Sample hospital',
          experienceYears: 5,
          rating: 4.5,
          fee: 500,
          distanceKm: 1.2,
          available: true,
          latitude: 23.741,
          longitude: 90.380,
        ),
        DemoDoctor(
          id: 'doctor-child',
          name: 'Sample child doctor',
          specialty: 'শিশু',
          hospital: 'Sample clinic',
          experienceYears: 5,
          rating: 4.5,
          fee: 600,
          distanceKm: 2.2,
          available: true,
          latitude: 23.750,
          longitude: 90.365,
        ),
      ];
}

class _MockBookedSlotsDemoService extends _MockDemoService {
  @override
  Future<List<DoctorTimeSlot>> getDoctorSlots(
    String doctorId,
    String day,
  ) async =>
      const [
        DoctorTimeSlot(time: '10:30 AM', available: false),
        DoctorTimeSlot(time: '12:00 PM', available: true),
      ];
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
  _MockAuthService({this.mockedRole = 'patient'});

  final String mockedRole;
  String? lastRegisteredRole;
  String? lastLoginRole;

  @override
  Future<Map<String, dynamic>> register({
    required String email,
    required String password,
    String? fullName,
    String? phoneNumber,
    String role = 'patient',
  }) async {
    lastRegisteredRole = role;
    return {
      'email': email,
      'role': {'name': role},
      'resend_after_seconds': 0,
    };
  }

  @override
  Future<String> login({
    required String email,
    required String password,
    String? role,
  }) async {
    lastLoginRole = role;
    return 'mock-token';
  }

  @override
  Future<Map<String, dynamic>> getMe() async => {
        'id': 'user-1',
        'email': 'sample@example.com',
        'full_name': 'Sample User',
        'role': {'name': mockedRole},
      };

  @override
  Future<Map<String, dynamic>> sendOtp(String email) async =>
      {'resend_after_seconds': 0};

  @override
  Future<void> verifyOtp(String email, String code) async {}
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

  @override
  Future<List<MedicineAlternativeModel>> getGenericAlternatives(
    String medicineId, {
    double? lat,
    double? lng,
    double radiusKm = 10,
  }) async =>
      [];
}

class _MockAdminService extends AdminService {
  String? reviewedReportId;
  bool? lastReviewMarkedSuspicious;
  List<AdminSuspiciousReport> reports = [
    AdminSuspiciousReport(
      id: 'report-1',
      barcode: 'sample-barcode',
      medicineName: 'Sample medicine',
      reason: 'packaging_issue',
      description: 'Sample report description',
      pharmacyName: null,
      locationArea: null,
      isReviewed: false,
      isMarkedSuspicious: false,
      createdAt: DateTime(2026, 12, 1),
    ),
  ];

  @override
  Future<AdminStats> getStats() async => const AdminStats(
        totalSuspiciousReports: 1,
        confirmedReports: 0,
        pendingReview: 1,
        medicineCatalogCount: 12,
        totalPharmacies: 3,
        source: 'Sample data',
      );

  @override
  Future<List<AdminSuspiciousReport>> getSuspiciousReports() async => reports;

  @override
  Future<void> reviewReport(
    String reportId, {
    required bool markSuspicious,
  }) async {
    reviewedReportId = reportId;
    lastReviewMarkedSuspicious = markSuspicious;
    reports = reports
        .map(
          (report) => AdminSuspiciousReport(
            id: report.id,
            barcode: report.barcode,
            medicineName: report.medicineName,
            reason: report.reason,
            description: report.description,
            pharmacyName: report.pharmacyName,
            locationArea: report.locationArea,
            isReviewed: true,
            isMarkedSuspicious: markSuspicious,
            createdAt: report.createdAt,
          ),
        )
        .toList();
  }
}

class _MockInventoryService extends InventoryService {
  int availabilityLookups = 0;
  final List<String> stockStatusUpdates = [];
  final List<Map<String, dynamic>> ownerInventoryUpdates = [];

  @override
  Future<List<Map<String, dynamic>>> getOwnerInventory() async => [
        {
          'medicine_id': 'medicine-1',
          'brand_name': 'Sample medicine',
          'stock_status': StockStatus.inStock,
          'quantity': 5,
          'price_per_unit': 15.0,
        },
      ];

  @override
  Future<void> updateOwnerInventory({
    required String medicineId,
    required String stockStatus,
    required int quantity,
    required double pricePerUnit,
  }) async {
    ownerInventoryUpdates.add({
      'medicine_id': medicineId,
      'stock_status': stockStatus,
      'quantity': quantity,
      'price_per_unit': pricePerUnit,
    });
  }

  @override
  Future<List<MedicineAvailability>> getMedicineAvailability(
    String medicineId, {
    double lat = 23.7461,
    double lng = 90.3742,
    double radiusKm = 10.0,
  }) async {
    availabilityLookups++;
    return [
      MedicineAvailability(
        pharmacyId: 'pharmacy-1',
        pharmacyName: 'Sample pharmacy',
        stockStatus: StockStatus.inStock,
        stockStatusLabel: 'In stock',
        distanceKm: 1.2,
      ),
    ];
  }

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

  @override
  Future<void> updatePharmacyInventory({
    required String pharmacyId,
    required String medicineId,
    required String stockStatus,
    required int quantity,
    double? pricePerUnit,
  }) async {
    stockStatusUpdates.add(stockStatus);
  }
}

class _MockPaymentService extends PaymentService {
  @override
  Future<Map<String, dynamic>> initialize({
    required String targetType,
    required String targetId,
  }) async =>
      {
        'payment_id': 'payment-1',
        'amount': 15,
        'status': 'pending',
        'mode': 'sandbox_simulation',
        'checkout_url': null,
        'notice': 'Sandbox - demo, no real money.',
      };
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

class _MockClinicalService extends ClinicalService {
  final List<String> updatedStatuses = [];
  Map<String, dynamic>? lastIssuedPayload;

  @override
  Future<Map<String, dynamic>> getMyAppointments() async => {
        'doctor_profile': {
          'id': 'doc-profile-1',
          'doctor_name': 'Dr. Sample Karim',
          'specialty': 'Medicine & Internal Care Specialist',
          'bmdc_number': 'A-78432',
          'hospital_name': 'HealthBridge Digital Clinic, Mirpur-10, Dhaka',
          'consultation_fee': 500,
          'is_verified': true,
          'available_time_slots': ['Sat-Thu 10:00-13:00', '17:00-21:00'],
        },
        'summary': {
          'todays_queue': 1,
          'completed_count': 0,
          'prescriptions_issued': 0,
        },
        'appointments': [
          {
            'id': 'appt-1',
            'patient_id': 'patient-1',
            'patient_name': 'Rahim Mia',
            'patient_email': 'rahim@example.com',
            'patient_age_gender': '34 yrs · Male',
            'chief_complaint': 'High fever & body ache',
            'time_slot': '10:30 AM',
            'status': 'pending',
          },
        ],
      };

  @override
  Future<Map<String, dynamic>> updateAppointmentStatus(
    String appointmentId,
    String status,
  ) async {
    updatedStatuses.add('$appointmentId:$status');
    return {'id': appointmentId, 'status': status};
  }

  @override
  Future<List<Map<String, dynamic>>> getDoctorPrescriptions() async => [];

  @override
  Future<Map<String, dynamic>> issueClinicalPrescription({
    String? patientId,
    String? patientEmail,
    String? patientName,
    String? appointmentId,
    String? diagnosis,
    String? advice,
    required List<Map<String, dynamic>> items,
  }) async {
    lastIssuedPayload = {
      'patient_id': patientId,
      'patient_email': patientEmail,
      'patient_name': patientName,
      'appointment_id': appointmentId,
      'diagnosis': diagnosis,
      'advice': advice,
      'items': items,
    };
    return {
      'id': 'rx-1',
      'prescription_number': 'HB-RX-0001',
      'items': items,
    };
  }
}
