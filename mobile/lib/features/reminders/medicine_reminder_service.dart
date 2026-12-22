import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'medicine_reminder_screen.dart';
import 'reminder_alarms.dart';
import '../../shared/localization/tr.dart';

class MedicineReminder {
  final String id;
  final String name;
  final Map<String, String> doses;

  const MedicineReminder({
    required this.id,
    required this.name,
    required this.doses,
  });

  Map<String, Object> toJson() => {
        'id': id,
        'name': name,
        'doses': doses,
      };

  factory MedicineReminder.fromJson(Map<String, dynamic> json) {
    final rawDoses = json['doses'];
    if (rawDoses is! Map) {
      throw const FormatException('Reminder doses are invalid');
    }
    return MedicineReminder(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      doses: rawDoses.map(
        (key, value) => MapEntry(key.toString(), value.toString()),
      ),
    );
  }
}

class MedicineReminderService extends ChangeNotifier {
  static const _remindersKey = 'medicine_reminders';
  static final MedicineReminderService instance = MedicineReminderService._();

  MedicineReminderService._();

  @visibleForTesting
  ReminderAlarms alarms = ReminderAlarms();
  Future<void> _alarmWork = Future.value();
  ReminderAlarmStatus _alarmStatus = ReminderAlarmStatus.unsupported;

  /// Whether reminders also arrive while the app is closed.
  ReminderAlarmStatus get alarmStatus => _alarmStatus;

  final List<MedicineReminder> _reminders = [];
  final Set<String> _takenToday = {};
  final Set<String> _alarmsShownToday = {};
  Timer? _timer;
  GlobalKey<NavigatorState>? _navigatorKey;
  String _activeDay = _today;

  static String get _today => DateTime.now().toIso8601String().substring(0, 10);
  List<MedicineReminder> get reminders => List.unmodifiable(_reminders);

  bool isTaken(String reminderId, String dose) =>
      _takenToday.contains(_doseKey(reminderId, dose));

  Future<void> initialize(GlobalKey<NavigatorState> navigatorKey) async {
    _navigatorKey = navigatorKey;
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString(_remindersKey);
    if (raw != null) {
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        throw const FormatException('Saved medicine reminders are invalid');
      }
      _reminders
        ..clear()
        ..addAll(decoded
            .whereType<Map<String, dynamic>>()
            .map(MedicineReminder.fromJson));
    }
    _loadDailyProgress(preferences);
    _timer ??= Timer.periodic(
      const Duration(seconds: 20),
      (_) => _checkDueReminders(),
    );
    notifyListeners();
    // The phone keeps its alarms, so opening the app never waits for this.
    unawaited(_startAlarms());
    _checkDueReminders();
  }

  Future<void> _startAlarms() async {
    await alarms.initialize(_onNotificationOpened);
    await syncAlarms();
  }

  void _onNotificationOpened(
    String doseKey, {
    required bool taken,
    required bool launched,
  }) {
    final parts = doseKey.split('|');
    if (parts.length != 2) return;
    final known = _reminders.any(
      (item) => item.id == parts[0] && item.doses.containsKey(parts[1]),
    );
    if (!known) return;
    if (taken) unawaited(markTaken(parts[0], parts[1], taken: true));
    // A cold start opens on the normal first screen.
    if (launched) return;
    _navigatorKey?.currentState?.push(
      MaterialPageRoute<void>(builder: (_) => const MedicineReminderScreen()),
    );
  }

  /// Gives the current reminders to the phone. Runs one at a time, so that
  /// quick changes cannot leave an old alarm behind.
  Future<void> syncAlarms() => _alarmWork = _alarmWork.then((_) async {
        try {
          await alarms.replaceAll(_doseAlarms());
        } catch (error) {
          debugPrint('Medicine alarms could not be set: $error');
        }
        final status = await alarms.status();
        if (status != _alarmStatus) {
          _alarmStatus = status;
          notifyListeners();
        }
      });

  List<DoseAlarm> _doseAlarms() {
    _refreshDay();
    final result = <DoseAlarm>[];
    for (final reminder in _reminders) {
      for (final dose in reminder.doses.entries) {
        final parts = dose.value.split(':').map(int.tryParse).toList();
        if (parts.length != 2 || parts.contains(null)) continue;
        final key = _doseKey(reminder.id, dose.key);
        result.add(DoseAlarm(
          id: DoseAlarm.idFor(key),
          payload: key,
          title: tr('ওষুধ খাওয়ার সময়', 'Medicine time'),
          body: '${reminder.name} · ${dose.value}',
          hour: parts[0]!,
          minute: parts[1]!,
          skipToday: isTaken(reminder.id, dose.key),
        ));
      }
    }
    return result;
  }

  /// Asked only after the user has set a reminder.
  Future<void> allowNotifications({bool openSettings = false}) async {
    try {
      await alarms.requestNotifications(openSettings: openSettings);
    } catch (error) {
      debugPrint('Notification permission failed: $error');
    }
    await syncAlarms();
  }

  Future<void> allowExactTime() async {
    try {
      await alarms.requestExactTime();
    } catch (error) {
      debugPrint('Exact alarm permission failed: $error');
    }
    await syncAlarms();
  }

  /// Removes every reminder and its alarms from this phone.
  Future<void> clearAll() async {
    final ids = _doseAlarms().map((alarm) => alarm.id).toList();
    _reminders.clear();
    _takenToday.clear();
    _alarmsShownToday.clear();
    await _saveReminders();
    await _saveDailyProgress();
    await syncAlarms();
    for (final id in ids) {
      await _cancelShown(id);
    }
  }

  Future<void> _cancelShown(int id) async {
    try {
      await alarms.cancelShown(id);
    } catch (error) {
      debugPrint('Notification could not be removed: $error');
    }
  }

  Future<void> addReminder({
    required String name,
    required Map<String, String> doses,
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty || doses.isEmpty) {
      throw ArgumentError('Medicine name and at least one dose are required');
    }
    _reminders.add(MedicineReminder(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: cleanName,
      doses: Map.unmodifiable(doses),
    ));
    await _saveReminders();
    await syncAlarms();
  }

  Future<void> removeReminder(String id) async {
    final ids = _doseAlarms()
        .where((alarm) => alarm.payload.startsWith('$id|'))
        .map((alarm) => alarm.id)
        .toList();
    _reminders.removeWhere((reminder) => reminder.id == id);
    _takenToday.removeWhere((key) => key.startsWith('$id|'));
    await _saveReminders();
    await _saveDailyProgress();
    await syncAlarms();
    for (final alarmId in ids) {
      await _cancelShown(alarmId);
    }
  }

  Future<void> markTaken(
    String reminderId,
    String dose, {
    required bool taken,
  }) async {
    _refreshDay();
    final key = _doseKey(reminderId, dose);
    if (taken) {
      _takenToday.add(key);
    } else {
      _takenToday.remove(key);
    }
    await _saveDailyProgress();
    notifyListeners();
    await syncAlarms();
  }

  void _loadDailyProgress(SharedPreferences preferences) {
    _activeDay = _today;
    _takenToday
      ..clear()
      ..addAll(preferences.getStringList('medicine_taken_$_activeDay') ?? []);
    _alarmsShownToday
      ..clear()
      ..addAll(
        preferences.getStringList('medicine_alarms_$_activeDay') ?? [],
      );
  }

  void _refreshDay() {
    if (_activeDay != _today) {
      _activeDay = _today;
      _takenToday.clear();
      _alarmsShownToday.clear();
    }
  }

  Future<void> _saveReminders() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      _remindersKey,
      jsonEncode(_reminders.map((item) => item.toJson()).toList()),
    );
    notifyListeners();
  }

  Future<void> _saveDailyProgress() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(
      'medicine_taken_$_activeDay',
      _takenToday.toList(),
    );
    await preferences.setStringList(
      'medicine_alarms_$_activeDay',
      _alarmsShownToday.toList(),
    );
  }

  void _checkDueReminders() {
    _refreshDay();
    final now = TimeOfDay.now();
    final minute = now.hour * 60 + now.minute;
    for (final reminder in _reminders) {
      for (final dose in reminder.doses.entries) {
        final parts = dose.value.split(':');
        if (parts.length != 2) continue;
        final hour = int.tryParse(parts[0]);
        final doseMinute = int.tryParse(parts[1]);
        if (hour == null || doseMinute == null) continue;
        final doseKey = _doseKey(reminder.id, dose.key);
        final scheduledMinute = hour * 60 + doseMinute;
        final overdueMinutes = minute - scheduledMinute;
        if (overdueMinutes < 0 ||
            overdueMinutes > 5 ||
            isTaken(reminder.id, dose.key) ||
            _alarmsShownToday.contains(doseKey)) {
          continue;
        }
        final context = _navigatorKey?.currentContext;
        if (context == null) continue;
        _alarmsShownToday.add(doseKey);
        unawaited(_saveDailyProgress());
        unawaited(_showAlarm(context, reminder, dose.key));
      }
    }
  }

  Future<void> _showAlarm(
    BuildContext context,
    MedicineReminder reminder,
    String dose,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('ওষুধ খাওয়ার সময়', 'Medicine reminder')),
        content: Text('${reminder.name} · $dose'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(tr('পরে', 'Later')),
          ),
          FilledButton(
            onPressed: () async {
              await markTaken(reminder.id, dose, taken: true);
              if (dialogContext.mounted) Navigator.pop(dialogContext);
            },
            child: Text(tr('খেয়েছি', 'Taken')),
          ),
        ],
      ),
    );
  }

  String _doseKey(String id, String dose) => '$id|$dose';

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
