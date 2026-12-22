import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthbridge_bd/core/services/admin_service.dart';
import 'package:healthbridge_bd/core/services/demo_service.dart';
import 'package:healthbridge_bd/core/services/location_service.dart';
import 'package:healthbridge_bd/features/admin/admin_doctors_screen.dart';
import 'package:healthbridge_bd/features/admin/admin_emergency_screen.dart';
import 'package:healthbridge_bd/features/admin/admin_navigation.dart';
import 'package:healthbridge_bd/features/admin/admin_users_screen.dart';
import 'package:healthbridge_bd/features/pharmacy/pharmacy_owner_sos_screen.dart';
import 'package:healthbridge_bd/features/sos/blood_request_screen.dart';
import 'package:healthbridge_bd/features/sos/sos_screen.dart';
import 'package:healthbridge_bd/shared/localization/app_locale_controller.dart';
import 'package:healthbridge_bd/shared/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Location extends LocationService {
  @override
  Future<UserLocation> getUserLocation() async => UserLocation.sample;

  @override
  Stream<UserLocation> watchUserLocation() => const Stream.empty();
}

class _Service extends DemoService {
  bool helping = false;
  bool donated = false;
  String myStatus = 'responding';

  @override
  Future<Map<String, dynamic>> getSos() async => {
        'alerts': [
          {
            'id': 'mine',
            'message': 'help',
            'status': myStatus,
            'responder': {
              'name': 'Helper',
              'role': 'doctor',
              'phone': '01722222222',
            },
            'responses': <dynamic>[],
          },
        ],
      };

  @override
  Future<void> resolveSos(String alertId) async => myStatus = 'resolved';

  @override
  Future<List<Map<String, dynamic>>> getCommunitySos({
    double? latitude,
    double? longitude,
  }) async =>
      [
        {
          'id': 'other',
          'message': 'জরুরি সহায়তা প্রয়োজন',
          'status': helping ? 'responding' : 'open',
          'requester_name': 'User A',
          'distance_km': 1.2,
          'can_respond': !helping,
          'is_responder': helping,
          'requester_phone': helping ? '01711111111' : null,
          'latitude': helping ? 23.8 : null,
          'longitude': helping ? 90.3 : null,
        },
      ];

  @override
  Future<void> respondToSos(String alertId) async => helping = true;

  @override
  Future<Map<String, dynamic>> getPharmacyOwnerDashboard() async => {
        'incoming_sos': [
          {
            'id': 'told',
            'message': 'help',
            'status': 'open',
            'requester_name': 'User C',
            'requester_phone': '01733333333',
            'distance_km': 0.6,
          },
        ],
      };

  @override
  Future<Map<String, dynamic>> getBloodContact() async =>
      {'name': 'Donor', 'phone': '01744444444'};

  @override
  Future<List<Map<String, dynamic>>> getBlood() async {
    myBloodGroup = 'O+';
    return [
      {
        'id': 'other-group',
        'blood_group': 'A+',
        'status': 'open',
        'can_accept': true,
      },
      {
        'id': 'match',
        'blood_group': 'O+',
        'status': donated ? 'accepted' : 'open',
        'requester_name': 'User A',
        'can_accept': !donated,
        'is_donor': donated,
        'matches_my_group': true,
        if (donated) 'requester_phone': '01711111111',
      },
      {
        'id': 'mine',
        'blood_group': 'B+',
        'status': 'accepted',
        'is_requester': true,
        'donor_name': 'Donor B',
        'donor_phone': '01755555555',
      },
    ];
  }

  @override
  Future<Map<String, dynamic>> acceptBlood(
    String requestId, {
    required String donorName,
    required String donorPhone,
  }) async {
    donated = requestId == 'match' && donorPhone == '01744444444';
    return {};
  }
}

class _Admin extends AdminService {
  final List<String> asked = [];
  bool active = true;
  bool resolved = false;

  @override
  Future<Map<String, dynamic>> getUsers({
    String? role,
    String query = '',
    int offset = 0,
  }) async {
    asked.add('$role|$query');
    return {
      'total': 2,
      'users': [
        {
          'id': 'u1',
          'name': 'User A',
          'email': 'a@example.com',
          'role': 'patient',
          'is_active': active,
          'joined_at': '2026-12-01T10:00:00Z',
          'can_change_status': true,
        },
        {
          'id': 'u2',
          'name': 'Boss',
          'email': 'boss@example.com',
          'role': 'admin',
          'is_active': true,
          'can_change_status': false,
        },
      ],
    };
  }

  @override
  Future<void> setUserActive(String userId, {required bool active}) async =>
      this.active = active;

  @override
  Future<List<Map<String, dynamic>>> getSosAlerts() async => [
        {
          'id': 's1',
          'message': 'help',
          'status': resolved ? 'resolved' : 'open',
          'requester_name': 'User A',
          'requester_phone': '01711111111',
          'latitude': 23.8,
          'longitude': 90.3,
        },
      ];

  @override
  Future<void> resolveSos(String alertId) async => resolved = true;

  @override
  Future<List<Map<String, dynamic>>> getBloodRequests() async => [
        {
          'id': 'b1',
          'blood_group': 'O+',
          'urgency': 'Urgent',
          'status': 'fulfilled',
          'requester_name': 'User A',
          'donor_name': 'Donor B',
          'donor_phone': '01755555555',
        },
      ];

  @override
  Future<List<Map<String, dynamic>>> getDoctorsAwaitingReview() async => [
        {
          'id': 'd1',
          'name': 'Dr A',
          'bmdc_registration_number': 'Not provided',
        },
      ];
}

Future<void> _show(WidgetTester tester, Widget home) async {
  tester.view.physicalSize = const Size(420, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(theme: AppTheme.lightTheme, home: home),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _in(String key, Finder finder) =>
    find.descendant(of: find.byKey(ValueKey(key)), matching: finder);

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await appLocaleController.applyServerLanguage('en');
  });
  tearDown(() => appLocaleController.applyServerLanguage('bn'));

  testWidgets('another user can answer an SOS and then sees the contact',
      (tester) async {
    await _show(
      tester,
      SosScreen(service: _Service(), locationService: _Location()),
    );
    expect(
      _in('community-sos-other', find.text('User A')),
      findsOneWidget,
    );
    expect(find.text('Call · 01711111111'), findsNothing);
    expect(find.text('Emergency help needed'), findsWidgets);

    await _tap(tester, _in('community-sos-other', find.text('Respond')));
    await _tap(tester, find.byKey(const ValueKey('confirm-action')));

    expect(find.text('You are helping'), findsOneWidget);
    expect(find.text('Call · 01711111111'), findsOneWidget);
    expect(find.text('Map'), findsOneWidget);
  });

  testWidgets('the requester sees who answered and can close the SOS',
      (tester) async {
    await _show(
      tester,
      SosScreen(service: _Service(), locationService: _Location()),
    );
    expect(find.text('Responded by Helper (Doctor)'), findsOneWidget);
    expect(find.text('Call · 01722222222'), findsOneWidget);
    expect(find.text('Call 999'), findsOneWidget);

    await _tap(tester, find.byKey(const ValueKey('sos-safe-mine')));
    await _tap(tester, find.byKey(const ValueKey('confirm-action')));
    expect(find.text('Resolved'), findsOneWidget);
    expect(find.text('I am safe'), findsNothing);
  });

  testWidgets('a pharmacy can respond, call, and see the community',
      (tester) async {
    await _show(tester, PharmacyOwnerSosScreen(service: _Service()));
    expect(find.text('User C'), findsOneWidget);
    expect(find.text('Call · 01733333333'), findsOneWidget);
    expect(find.text('Respond'), findsNWidgets(2));
    expect(find.text('User A'), findsOneWidget);
  });

  testWidgets('blood requests are shared, matched and answered',
      (tester) async {
    await _show(tester, BloodRequestScreen(service: _Service()));
    expect(find.text('Community Requests (2)'), findsOneWidget);
    final match = tester.getTopLeft(find.byKey(const ValueKey('blood-match')));
    final other =
        tester.getTopLeft(find.byKey(const ValueKey('blood-other-group')));
    expect(match.dy, lessThan(other.dy));
    expect(find.text('Matches your blood group'), findsOneWidget);
    expect(find.byKey(const ValueKey('blood-mine')), findsOneWidget);

    await _tap(tester, _in('blood-match', find.text('I can donate')));
    await _tap(tester, find.byKey(const ValueKey('donor-confirm')));
    expect(_in('blood-match', find.text('Donor Found')), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('blood-match'))).dy,
      lessThan(
        tester.getTopLeft(find.byKey(const ValueKey('blood-other-group'))).dy,
      ),
    );
    expect(find.text('Call · 01711111111'), findsOneWidget);

    await _tap(tester, find.text('My Requests (1)'));
    expect(find.text('Donor: Donor B'), findsOneWidget);
    expect(find.text('Call · 01755555555'), findsOneWidget);
  });

  testWidgets('admin finds, filters and suspends accounts', (tester) async {
    final service = _Admin();
    await _show(tester, AdminUsersScreen(service: service));
    expect(find.text('a@example.com'), findsOneWidget);
    expect(find.byKey(const ValueKey('user-toggle-u2')), findsNothing);

    await _tap(tester, find.byKey(const ValueKey('user-filter-doctor')));
    await tester.enterText(find.byKey(const ValueKey('user-search')), 'rah');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(service.asked, ['null|', 'doctor|', 'doctor|rah']);

    await _tap(tester, find.byKey(const ValueKey('user-toggle-u1')));
    await _tap(tester, find.byKey(const ValueKey('confirm-action')));
    expect(service.active, isFalse);
    expect(_in('user-u1', find.text('Suspended')), findsOneWidget);
  });

  testWidgets('admin monitors SOS and blood requests', (tester) async {
    final service = _Admin();
    await _show(tester, AdminEmergencyScreen(service: service));
    expect(find.text('Call · 01711111111'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('resolve-s1')));
    await _tap(tester, find.byKey(const ValueKey('confirm-action')));
    expect(find.text('Resolved'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('monitor-blood')));
    expect(find.text('Fulfilled'), findsOneWidget);
    expect(find.text('Donor: Donor B · 01755555555'), findsOneWidget);
  });

  testWidgets('a doctor without a BMDC number cannot be approved',
      (tester) async {
    await _show(tester, AdminDoctorsScreen(service: _Admin()));
    expect(find.text('Doctor review'), findsOneWidget);
    final approve = find.byKey(const ValueKey('doctor-approve-d1'));
    expect(tester.widget<FilledButton>(approve).onPressed, isNull);
    final note = find.textContaining('Waiting for doctor to submit BMDC');
    expect(
      tester.getTopLeft(note).dy,
      greaterThan(tester.getBottomLeft(approve).dy),
    );

    await appLocaleController.applyServerLanguage('bn');
    await _show(
      tester,
      AdminDoctorsScreen(key: UniqueKey(), service: _Admin()),
    );
    expect(find.text('ডাক্তার পর্যালোচনা'), findsOneWidget);
    expect(find.text('Doctor review'), findsNothing);
  });

  testWidgets('the admin tabs are in order', (tester) async {
    await _show(tester, AdminNavigation(service: _Admin()));
    final bar =
        tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar));
    expect(bar.items.map((item) => item.label), [
      'Overview',
      'Users',
      'Doctors',
      'Emergency',
      'Reports',
      'Settings',
    ]);
  });
}
