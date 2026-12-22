import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthbridge_bd/core/services/demo_service.dart';
import 'package:healthbridge_bd/core/services/health_chat_service.dart';
import 'package:healthbridge_bd/core/services/location_service.dart';
import 'package:healthbridge_bd/features/ai_assistant/health_assistant_screen.dart';
import 'package:healthbridge_bd/features/pharmacy/pharmacy_owner_sos_screen.dart';
import 'package:healthbridge_bd/features/reminders/medicine_reminder_screen.dart';
import 'package:healthbridge_bd/features/reminders/medicine_reminder_service.dart';
import 'package:healthbridge_bd/features/reminders/reminder_alarms.dart';
import 'package:healthbridge_bd/features/sos/sos_screen.dart';
import 'package:healthbridge_bd/shared/widgets/live_location_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_10y.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

const _real = UserLocation(
  latitude: 23.7985,
  longitude: 90.3537,
  isSample: false,
);

class _FixedLocation extends LocationService {
  final UserLocation location;

  _FixedLocation(this.location);

  @override
  Future<UserLocation> getUserLocation() async => location;
}

class _ChatService extends HealthChatService {
  final List<Map<String, Object?>> sent = [];
  final List<String?> deleted = [];
  bool fail = false;
  bool emergency = false;
  Completer<void>? hold;

  @override
  bool get canSaveChats => true;

  @override
  Future<Map<String, dynamic>> sendChatMessage({
    required String message,
    required String clientMessageId,
    required bool aiConsent,
    String? sessionId,
  }) async {
    sent.add({
      'message': message,
      'id': clientMessageId,
      'consent': aiConsent,
      'session': sessionId,
    });
    await hold?.future;
    if (fail) throw Exception('DioException offline');
    return {
      'session': {'id': 'chat-1'},
      'reply': {
        'role': 'assistant',
        'text': 'উত্তর ${sent.length}',
        'emergency': emergency,
        'source': 'rules',
        'quick_replies': emergency ? <String>[] : ['৩ দিনের বেশি হয়েছে'],
        'first_aid_cards': [
          {
            'id': 'fever',
            'title_bn': 'জ্বর',
            'title_en': 'Fever',
            'steps_bn': ['বিশ্রাম নিন'],
            'steps_en': ['Rest well'],
            'warning_bn': 'লাল সতর্কতা',
            'warning_en': 'Red flag',
            'emergency': emergency,
          },
        ],
      },
    };
  }

  @override
  Future<List<Map<String, dynamic>>> getChats() async => [
        {
          'id': 'chat-9',
          'title': 'Earlier question',
          'highest_triage': 'routine_review',
          'last_message_at': '2026-12-20T10:00:00+00:00',
        },
      ];

  @override
  Future<Map<String, dynamic>> getChat(String sessionId) async => {
        'messages': [
          {'role': 'user', 'text': 'Old question'},
          {'role': 'assistant', 'text': 'Old answer', 'source': 'ai'},
        ],
      };

  @override
  Future<void> deleteChat(String sessionId) async => deleted.add(sessionId);
}

class _FakeAlarms extends ReminderAlarms {
  List<DoseAlarm> current = [];
  ReminderAlarmStatus state = ReminderAlarmStatus.blocked;
  int asked = 0;

  @override
  Future<void> initialize(onOpened) async {}

  @override
  Future<ReminderAlarmStatus> status() async => state;

  @override
  Future<void> requestNotifications({bool openSettings = false}) async {
    asked++;
    state = ReminderAlarmStatus.approximate;
  }

  @override
  Future<void> requestExactTime() async => state = ReminderAlarmStatus.exact;

  @override
  Future<void> replaceAll(List<DoseAlarm> alarms) async => current = alarms;

  @override
  Future<void> cancelShown(int id) async {}
}

class _SosService extends DemoService {
  final List<List<double?>> sent = [];
  bool fail = false;
  bool accepted = false;

  @override
  Future<Map<String, dynamic>> createSos(
    String message, {
    double? latitude,
    double? longitude,
  }) async {
    if (fail) throw Exception('offline');
    sent.add([latitude, longitude]);
    return {};
  }

  @override
  Future<Map<String, dynamic>> getSos() async => {
        'alerts': [
          if (sent.isNotEmpty)
            {
              'id': 'a',
              'message': 'help',
              'status': 'open',
              'responses': [
                {
                  'id': 'r1',
                  'pharmacy_name': 'Sample near',
                  'status': 'notified',
                  'can_respond_in_app': true,
                  'distance_km': 0.6,
                  'latitude': 23.8,
                  'longitude': 90.355,
                },
                {
                  'id': 'r2',
                  'pharmacy_name': 'Sample phone only',
                  'status': 'listed',
                  'can_respond_in_app': false,
                  'distance_km': 1.2,
                },
              ],
            },
        ],
      };

  @override
  Future<Map<String, dynamic>> getPharmacyOwnerDashboard() async {
    final request = {
      'id': 'a',
      'message': 'help',
      'status': 'open',
      'distance_km': 0.6,
      'latitude': accepted ? 23.8 : null,
      'longitude': accepted ? 90.355 : null,
    };
    return {
      'incoming_sos': accepted ? <Map<String, dynamic>>[] : [request],
      'accepted_sos': accepted ? [request] : <Map<String, dynamic>>[],
      'incoming_blood': <Map<String, dynamic>>[],
    };
  }

  @override
  Future<void> acceptOwnerSos(String alertId) async => accepted = true;

  @override
  Future<List<Map<String, dynamic>>> getCommunitySos({
    double? latitude,
    double? longitude,
  }) async =>
      [];
}

Future<void> _show(WidgetTester tester, Widget home) async {
  tester.view.physicalSize = const Size(900, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: home));
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.tap(find.byTooltip('পাঠান'));
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Health chat', () {
    testWidgets('keeps one conversation and offers follow-up answers',
        (tester) async {
      final service = _ChatService();
      await _show(tester, HealthAssistantScreen(service: service));

      // The first message is sent without AI until the user agrees.
      await _type(tester, 'জ্বর');
      await tester.pumpAndSettle();
      expect(service.sent.single['consent'], isFalse);
      expect(find.text('বিশ্রাম নিন'), findsOneWidget);
      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();
      expect(find.text('Rest well'), findsOneWidget);

      await tester.tap(find.text('রাজি'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('৩ দিনের বেশি হয়েছে'));
      await tester.pumpAndSettle();
      expect(service.sent.last['consent'], isTrue);
      expect(service.sent.last['session'], 'chat-1');
      expect(find.text('উত্তর 1'), findsOneWidget);
      expect(find.text('উত্তর 2'), findsOneWidget);
      expect(find.text('রাজি'), findsNothing);
    });

    testWidgets('Enter sends on a computer and Shift+Enter does not',
        (tester) async {
      final service = _ChatService();
      await _show(tester, HealthAssistantScreen(service: service));
      await tester.enterText(find.byType(TextField), 'fever');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(service.sent, isEmpty);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(service.sent, hasLength(1));
    });

    testWidgets('always shows 999, and a call button in an emergency',
        (tester) async {
      final service = _ChatService()..emergency = true;
      await _show(tester, HealthAssistantScreen(service: service));
      expect(find.text('999'), findsOneWidget);
      await _type(tester, 'বুকে ব্যথা');
      await tester.pumpAndSettle();
      expect(find.text('৯৯৯-এ কল করুন'), findsOneWidget);
    });

    testWidgets('a failed message is sent again with the same id',
        (tester) async {
      final service = _ChatService()..fail = true;
      await _show(tester, HealthAssistantScreen(service: service));
      await _type(tester, 'fever');
      await tester.pumpAndSettle();
      expect(find.textContaining('DioException'), findsNothing);

      service.fail = false;
      await tester.tap(find.textContaining('আবার চেষ্টা করুন'));
      await tester.pumpAndSettle();
      expect(service.sent.first['id'], service.sent.last['id']);
      expect(find.text('fever'), findsOneWidget);
      expect(find.text('উত্তর 2'), findsOneWidget);
    });

    testWidgets('a late reply does not appear in a new chat', (tester) async {
      final service = _ChatService()..hold = Completer<void>();
      await _show(tester, HealthAssistantScreen(service: service));
      await _type(tester, 'fever');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byTooltip('মেনু'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('নতুন চ্যাট'));
      await tester.pumpAndSettle();
      service.hold!.complete();
      await tester.pumpAndSettle();
      expect(find.text('উত্তর 1'), findsNothing);
    });

    testWidgets('an earlier chat can be opened and deleted', (tester) async {
      final service = _ChatService();
      await _show(tester, HealthAssistantScreen(service: service));
      Future<void> openHistory() async {
        await tester.tap(find.byTooltip('মেনু'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('আগের চ্যাট'));
        await tester.pumpAndSettle();
      }

      await openHistory();
      await tester.tap(find.text('Earlier question'));
      await tester.pumpAndSettle();
      expect(find.text('Old answer'), findsOneWidget);
      await _type(tester, 'next');
      await tester.pumpAndSettle();
      expect(service.sent.last['session'], 'chat-9');

      await openHistory();
      await tester.tap(find.byTooltip('মুছুন'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('মুছুন'));
      await tester.pumpAndSettle();
      expect(service.deleted, ['chat-9']);
      expect(find.text('Earlier question'), findsNothing);
    });

    test('message ids are valid UUIDs', () {
      final id = HealthChatService.newMessageId();
      expect(
        id,
        matches(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ),
      );
      expect(id, isNot(HealthChatService.newMessageId()));
    });
  });

  group('Medicine reminders', () {
    DoseAlarm alarm({bool skipToday = false}) => DoseAlarm(
          id: 1,
          payload: 'a|Night',
          title: '',
          body: '',
          hour: 21,
          minute: 0,
          skipToday: skipToday,
        );

    test('ring next today, or tomorrow when late or already taken', () {
      tz_data.initializeTimeZones();
      final dhaka = tz.getLocation('Asia/Dhaka');
      final morning = tz.TZDateTime(dhaka, 2026, 12, 31, 8);
      final late = tz.TZDateTime(dhaka, 2026, 12, 31, 22);
      expect(
          alarm().firstTime(morning), tz.TZDateTime(dhaka, 2026, 12, 31, 21));
      expect(alarm().firstTime(late), tz.TZDateTime(dhaka, 2027, 1, 1, 21));
      expect(
        alarm(skipToday: true).firstTime(morning),
        tz.TZDateTime(dhaka, 2027, 1, 1, 21),
      );
    });

    test('keep the same number for the same dose', () {
      expect(DoseAlarm.idFor('a|Morning'), DoseAlarm.idFor('a|Morning'));
      expect(DoseAlarm.idFor('a|Morning'), isNot(DoseAlarm.idFor('a|Night')));
      expect(DoseAlarm.idFor('a|Night'), lessThan(1 << 31));
    });

    testWidgets('are given to the phone and follow every change',
        (tester) async {
      final service = MedicineReminderService.instance;
      final alarms = _FakeAlarms();
      service.alarms = alarms;
      await service.syncAlarms();
      await _show(tester, MedicineReminderScreen(service: service));
      expect(
        find.text('নোটিফিকেশন চালু করুন').evaluate().isNotEmpty ||
            find.text('Turn on notifications').evaluate().isNotEmpty,
        isTrue,
      );

      await tester.enterText(find.byType(TextField), 'Sample medicine');
      await tester.tap(find.byType(CheckboxListTile).first);
      await tester.tap(find.byIcon(Icons.add_alarm_rounded));
      await tester.pumpAndSettle();
      // Permission is asked once there is something to remind about.
      expect(alarms.asked, 1);
      expect(service.alarmStatus, ReminderAlarmStatus.approximate);
      expect(alarms.current.single.hour, 8);
      expect(alarms.current.single.body, contains('Sample medicine'));

      final id = service.reminders.single.id;
      await service.markTaken(id, 'Morning', taken: true);
      expect(alarms.current.single.skipToday, isTrue);
      await service.markTaken(id, 'Morning', taken: false);
      expect(alarms.current.single.skipToday, isFalse);

      await service.removeReminder(id);
      expect(alarms.current, isEmpty);
      await tester.pumpAndSettle();
    });
  });

  group('SOS', () {
    Widget screen(_SosService service, UserLocation location) => SosScreen(
          service: service,
          locationService: _FixedLocation(location),
          routeFetcher: ({
            required double originLat,
            required double originLng,
            required double destLat,
            required double destLng,
          }) async =>
              RouteResult(
            points: [LatLng(originLat, originLng), LatLng(destLat, destLng)],
            distanceKm: 0.8,
            durationMinutes: 3,
          ),
        );

    testWidgets('shows who was told, how far, and the way there',
        (tester) async {
      final service = _SosService();
      await _show(tester, screen(service, _real));
      await tester.tap(find.byIcon(Icons.emergency));
      await tester.pumpAndSettle();

      expect(service.sent.single, [_real.latitude, _real.longitude]);
      expect(find.text('Sample near · 0.6 কিমি'), findsOneWidget);
      expect(find.textContaining('অ্যাপে সাড়া দিতে পারে না'), findsOneWidget);
      expect(find.textContaining('গাড়িতে ~3 মিনিট'), findsOneWidget);
      expect(find.byType(PolylineLayer), findsOneWidget);
      expect(find.text('৯৯৯-এ কল করুন'), findsOneWidget);
    });

    testWidgets('never sends the sample position as the real one',
        (tester) async {
      final service = _SosService();
      await _show(tester, screen(service, UserLocation.sample));
      expect(find.text('লোকেশন চালু করুন'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.emergency));
      await tester.pumpAndSettle();
      expect(service.sent.single, [null, null]);
    });

    testWidgets('a failed alert tells the user to call 999', (tester) async {
      final service = _SosService()..fail = true;
      await _show(tester, screen(service, _real));
      await tester.tap(find.byIcon(Icons.emergency));
      await tester.pumpAndSettle();
      expect(find.textContaining('SOS পাঠানো যায়নি'), findsOneWidget);
    });

    testWidgets('the owner sees the distance, then the place after accepting',
        (tester) async {
      await _show(tester, PharmacyOwnerSosScreen(service: _SosService()));
      expect(find.text('0.6 কিমি দূরে'), findsOneWidget);
      expect(find.text('ম্যাপ'), findsNothing);
      await tester.tap(find.text('সাড়া দিন'));
      await tester.pumpAndSettle();
      expect(find.text('ম্যাপ'), findsOneWidget);
    });
  });

  group('Live map', () {
    testWidgets('follows the GPS after recentring, until the map is moved',
        (tester) async {
      final positions = StreamController<UserLocation>();
      final controller = MapController();
      final seen = <UserLocation>[];
      addTearDown(positions.close);
      await _show(
        tester,
        Scaffold(
          body: LiveLocationMap(
            location: _real,
            height: 400,
            mapController: controller,
            watchLocation: () => positions.stream,
            onLocationChanged: seen.add,
          ),
        ),
      );
      const next = UserLocation(
        latitude: 23.81,
        longitude: 90.36,
        isSample: false,
        accuracyMeters: 12,
      );

      await tester.tap(find.byTooltip('আমার অবস্থান'));
      await tester.pumpAndSettle();
      expect(controller.camera.zoom, 15.5);
      positions.add(next);
      await tester.pump();
      await tester.pumpAndSettle();
      expect(seen, [next]);
      expect(controller.camera.center.latitude, closeTo(23.81, 0.0001));

      await tester.drag(find.byType(FlutterMap), const Offset(120, 0));
      await tester.pumpAndSettle();
      final moved = controller.camera.center;
      positions.add(_real);
      await tester.pump();
      await tester.pumpAndSettle();
      expect(controller.camera.center, moved);
    });

    testWidgets('zooms smoothly and opens in full screen', (tester) async {
      final controller = MapController();
      await _show(
        tester,
        Scaffold(
          body: LiveLocationMap(location: _real, mapController: controller),
        ),
      );
      final before = controller.camera.zoom;
      await tester.tap(find.byTooltip('বড় করুন'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(controller.camera.zoom, greaterThan(before));
      expect(controller.camera.zoom, lessThan(before + 1));
      await tester.pumpAndSettle();
      expect(controller.camera.zoom, before + 1);

      await tester.tap(find.byTooltip('বড় করে দেখুন'));
      await tester.pumpAndSettle();
      expect(find.text('মানচিত্র'), findsOneWidget);
    });

    test('knows how far the user is from the route', () {
      const route = [LatLng(23.80, 90.35), LatLng(23.80, 90.37)];
      expect(
        distanceToRouteMeters(const LatLng(23.80, 90.36), route),
        closeTo(0, 0.5),
      );
      expect(
        distanceToRouteMeters(const LatLng(23.801, 90.36), route),
        closeTo(111, 1),
      );
    });
  });
}
