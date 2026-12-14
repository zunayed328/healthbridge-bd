import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
    _checkDueReminders();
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
  }

  Future<void> removeReminder(String id) async {
    _reminders.removeWhere((reminder) => reminder.id == id);
    _takenToday.removeWhere((key) => key.startsWith('$id|'));
    await _saveReminders();
    await _saveDailyProgress();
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
        title: const Text('ওষুধ খাওয়ার সময় · Medicine reminder'),
        content: Text('${reminder.name} · $dose'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('পরে · Later'),
          ),
          FilledButton(
            onPressed: () async {
              await markTaken(reminder.id, dose, taken: true);
              if (dialogContext.mounted) Navigator.pop(dialogContext);
            },
            child: const Text('খেয়েছি · Taken'),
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
