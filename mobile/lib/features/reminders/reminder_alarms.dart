import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_10y.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import '../../shared/localization/tr.dart';

enum ReminderAlarmStatus {
  /// This device cannot schedule alarms; only the in-app alarm works.
  unsupported,

  /// Notifications are switched off for the app.
  blocked,

  /// Works with the app closed, but the phone may delay it a little.
  approximate,

  /// Works with the app closed, at the chosen minute.
  exact,
}

/// One dose that repeats every day at the same time.
class DoseAlarm {
  final int id;
  final String payload;
  final String title;
  final String body;
  final int hour;
  final int minute;

  /// Already taken today, so the next alarm is tomorrow.
  final bool skipToday;

  const DoseAlarm({
    required this.id,
    required this.payload,
    required this.title,
    required this.body,
    required this.hour,
    required this.minute,
    required this.skipToday,
  });

  /// The same number for the same dose after every restart.
  static int idFor(String doseKey) {
    var hash = 0x811c9dc5;
    for (final unit in doseKey.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
    }
    return hash & 0x7fffffff;
  }

  /// First day and time this alarm should ring.
  tz.TZDateTime firstTime(tz.TZDateTime now) {
    final today =
        tz.TZDateTime(now.location, now.year, now.month, now.day, hour, minute);
    if (!skipToday && today.isAfter(now)) return today;
    return tz.TZDateTime(
      now.location,
      now.year,
      now.month,
      now.day + 1,
      hour,
      minute,
    );
  }
}

/// Gives medicine alarms to Android, which shows them even when the app is
/// closed or the phone was restarted.
class ReminderAlarms {
  static const takenAction = 'taken';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _ready = false;

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  /// [onOpened] gets the dose of a tapped notification.
  Future<void> initialize(
    void Function(String payload, {required bool taken, required bool launched})
        onOpened,
  ) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      tz_data.initializeTimeZones();
      tz.setLocalLocation(await _phoneTimeZone());
      _ready = await _plugin.initialize(
            settings: const InitializationSettings(
              android: AndroidInitializationSettings('ic_notification'),
            ),
            onDidReceiveNotificationResponse: (response) =>
                _handle(response, onOpened, launched: false),
          ) ??
          false;
      final launch = await _plugin.getNotificationAppLaunchDetails();
      final response = launch?.notificationResponse;
      if (launch?.didNotificationLaunchApp == true && response != null) {
        _handle(response, onOpened, launched: true);
      }
    } catch (error) {
      debugPrint('Medicine alarms are unavailable: $error');
    }
  }

  void _handle(
    NotificationResponse response,
    void Function(String payload, {required bool taken, required bool launched})
        onOpened, {
    required bool launched,
  }) {
    final payload = response.payload;
    if (payload == null) return;
    onOpened(
      payload,
      taken: response.actionId == takenAction,
      launched: launched,
    );
  }

  Future<tz.Location> _phoneTimeZone() async {
    try {
      return tz.getLocation(
        (await FlutterTimezone.getLocalTimezone()).identifier,
      );
    } catch (_) {
      return tz.getLocation('Asia/Dhaka');
    }
  }

  Future<ReminderAlarmStatus> status() async {
    if (!_ready) return ReminderAlarmStatus.unsupported;
    try {
      if (await _android?.areNotificationsEnabled() != true) {
        return ReminderAlarmStatus.blocked;
      }
      return await _android?.canScheduleExactNotifications() == true
          ? ReminderAlarmStatus.exact
          : ReminderAlarmStatus.approximate;
    } catch (error) {
      debugPrint('Alarm status could not be read: $error');
      return ReminderAlarmStatus.unsupported;
    }
  }

  /// Asks for permission, or opens settings once Android stops asking.
  Future<void> requestNotifications({bool openSettings = false}) async {
    if (!_ready) return;
    final granted = await _android?.requestNotificationsPermission();
    if (granted != true && openSettings) {
      await _android?.openAppNotificationSettings();
    }
  }

  Future<void> requestExactTime() async {
    if (_ready) await _android?.requestExactAlarmsPermission();
  }

  /// Makes the phone's alarms match [alarms] exactly.
  Future<void> replaceAll(List<DoseAlarm> alarms) async {
    if (!_ready) return;
    final exact = await _android?.canScheduleExactNotifications() == true;
    final now = tz.TZDateTime.now(tz.local);
    await _plugin.cancelAllPendingNotifications();
    for (final alarm in alarms) {
      // Also clears today's notification once the dose is marked as taken.
      if (alarm.skipToday) await _plugin.cancel(id: alarm.id);
      await _plugin.zonedSchedule(
        id: alarm.id,
        title: alarm.title,
        body: alarm.body,
        payload: alarm.payload,
        scheduledDate: alarm.firstTime(now),
        matchDateTimeComponents: DateTimeComponents.time,
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'medicine_reminders',
            tr('ওষুধের রিমাইন্ডার', 'Medicine reminders'),
            channelDescription: tr('আপনার নিজের সেট করা রিমাইন্ডার',
                'Daily reminders that you set yourself'),
            importance: Importance.max,
            priority: Priority.high,
            category: AndroidNotificationCategory.reminder,
            // A locked screen does not show the medicine name.
            visibility: NotificationVisibility.private,
            actions: [
              AndroidNotificationAction(
                takenAction,
                tr('খেয়েছি', 'Taken'),
                showsUserInterface: true,
              ),
            ],
          ),
        ),
      );
    }
  }

  Future<void> cancelShown(int id) async {
    if (_ready) await _plugin.cancel(id: id);
  }
}
