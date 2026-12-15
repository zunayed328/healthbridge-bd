import 'package:flutter/material.dart';

import '../../shared/localization/app_locale_controller.dart';
import '../../shared/localization/app_strings.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/glass_components.dart';
import '../../shared/widgets/responsive_layout.dart';
import 'medicine_reminder_service.dart';

class MedicineReminderScreen extends StatefulWidget {
  final MedicineReminderService? service;

  const MedicineReminderScreen({super.key, this.service});

  @override
  State<MedicineReminderScreen> createState() => _MedicineReminderScreenState();
}

class _MedicineReminderScreenState extends State<MedicineReminderScreen> {
  late final MedicineReminderService _service =
      widget.service ?? MedicineReminderService.instance;
  final _nameController = TextEditingController();
  final Map<String, String> _selectedDoses = {};
  bool _saving = false;
  String? _error;

  bool get _isBengali => appLocaleController.languageCode == 'bn';

  @override
  void initState() {
    super.initState();
    _service.addListener(_onChanged);
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _service.removeListener(_onChanged);
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _selectTime(String dose) async {
    final parts = _selectedDoses[dose]!.split(':');
    final initial = TimeOfDay(
      hour: int.parse(parts[0]),
      minute: int.parse(parts[1]),
    );
    final selected = await showTimePicker(
      context: context,
      initialTime: initial,
    );
    if (selected == null || !mounted) return;
    setState(() {
      _selectedDoses[dose] = '${selected.hour.toString().padLeft(2, '0')}:'
          '${selected.minute.toString().padLeft(2, '0')}';
    });
  }

  Future<void> _addReminder() async {
    if (_nameController.text.trim().isEmpty || _selectedDoses.isEmpty) {
      setState(() => _error = _isBengali
          ? 'ওষুধের নাম ও অন্তত একটি সময় নির্বাচন করুন'
          : 'Enter a medicine name and select at least one dose');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await _service.addReminder(
        name: _nameController.text,
        doses: Map.of(_selectedDoses),
      );
      if (!mounted) return;
      _nameController.clear();
      _selectedDoses.clear();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _markTaken(String id, String dose, bool taken) async {
    try {
      await _service.markTaken(id, dose, taken: taken);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isBengali
                ? 'ডোজের তথ্য সংরক্ষণ করা যায়নি · $error'
                : 'Could not save dose status · $error',
          ),
        ),
      );
    }
  }

  Future<void> _removeReminder(String id) async {
    try {
      await _service.removeReminder(id);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isBengali
                ? 'রিমাইন্ডার মুছতে ব্যর্থ · $error'
                : 'Could not delete reminder · $error',
          ),
        ),
      );
    }
  }

  String _doseName(String dose) {
    if (!_isBengali) return dose;
    switch (dose) {
      case 'Morning':
        return 'সকাল';
      case 'Afternoon':
        return 'দুপুর';
      default:
        return 'রাত';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final doses = _service.reminders.fold<int>(
      0,
      (count, reminder) => count + reminder.doses.length,
    );
    final taken = _service.reminders.fold<int>(
      0,
      (count, reminder) =>
          count +
          reminder.doses.keys
              .where((dose) => _service.isTaken(reminder.id, dose))
              .length,
    );
    final progress = doses == 0 ? 0.0 : (taken / doses).clamp(0.0, 1.0);

    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Text(AppStrings.text(context, 'reminders.title')),
      ),
      body: ResponsivePageContainer(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            LiquidWaveHeader(
              borderRadius: 22,
              padding: const EdgeInsets.all(16),
              child: GlassCard(
                padding: const EdgeInsets.all(14),
                borderRadius: 16,
                tintColor: Colors.white.withValues(alpha: 0.16),
                borderColor: Colors.white.withValues(alpha: 0.35),
                shadows: const [],
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.20),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.checklist_rounded,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _isBengali
                                    ? 'আজকের অগ্রগতি'
                                    : "Today's progress",
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                _isBengali
                                    ? '$taken / $doses ডোজ খেয়েছেন'
                                    : '$taken of $doses doses taken',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: Colors.white.withValues(alpha: 0.90),
                                ),
                              ),
                            ],
                          ),
                        ),
                        StatusPillBadge(
                          label: '${(progress * 100).round()}%',
                          type: doses > 0 && taken == doses
                              ? StatusPillType.delivered
                              : StatusPillType.verified,
                          compact: true,
                          foregroundColor: Colors.white,
                          backgroundColor: Colors.white.withValues(alpha: 0.18),
                          borderColor: Colors.white.withValues(alpha: 0.35),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 7,
                        backgroundColor: Colors.white.withValues(alpha: 0.22),
                        valueColor:
                            const AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            GlassCard(
              padding: const EdgeInsets.all(16),
              borderRadius: 20,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _nameController,
                    decoration: InputDecoration(
                      labelText: _isBengali ? 'ওষুধের নাম' : 'Medicine name',
                      prefixIcon: const Icon(
                        Icons.medication_outlined,
                        color: AppColors.primaryTeal,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final dose in const ['Morning', 'Afternoon', 'Night'])
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      activeColor: AppColors.primaryTeal,
                      title: Text(_doseName(dose)),
                      subtitle: _selectedDoses.containsKey(dose)
                          ? Text(_selectedDoses[dose]!)
                          : null,
                      value: _selectedDoses.containsKey(dose),
                      secondary: _selectedDoses.containsKey(dose)
                          ? IconButton(
                              tooltip:
                                  _isBengali ? 'সময় বদলান' : 'Change time',
                              onPressed: () => _selectTime(dose),
                              icon: const Icon(
                                Icons.schedule_rounded,
                                color: AppColors.primaryTeal,
                              ),
                            )
                          : null,
                      onChanged: (selected) {
                        setState(() {
                          if (selected == true) {
                            _selectedDoses[dose] = const {
                              'Morning': '08:00',
                              'Afternoon': '13:00',
                              'Night': '21:00',
                            }[dose]!;
                          } else {
                            _selectedDoses.remove(dose);
                          }
                        });
                      },
                    ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: GlassNotificationBanner.emergency(
                        message: _error!,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _saving ? null : _addReminder,
                      icon: const Icon(Icons.add_alarm_rounded),
                      label: Text(
                        _isBengali ? 'রিমাইন্ডার যোগ করুন' : 'Add reminder',
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const GlassNotificationBanner.info(
              icon: Icons.notifications_outlined,
              message: 'In-app alarm works while HealthBridge is open. '
                  'Dose logs are stored on this device.',
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
            const SizedBox(height: 14),
            if (_service.reminders.isEmpty)
              GlassCard(
                padding: const EdgeInsets.all(24),
                borderRadius: 20,
                child: Center(
                  child: Text(
                    _isBengali
                        ? 'কোনো রিমাইন্ডার যোগ করা হয়নি'
                        : 'No medicine reminders yet',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
            for (final reminder in _service.reminders)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: GlassCard(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  borderRadius: 18,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ListTile(
                        leading: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: AppColors.primaryTealLight,
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: const Icon(
                            Icons.alarm_on_rounded,
                            color: AppColors.primaryTeal,
                            size: 20,
                          ),
                        ),
                        title: Text(
                          reminder.name,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        trailing: IconButton(
                          tooltip: _isBengali ? 'মুছুন' : 'Delete',
                          onPressed: () => _removeReminder(reminder.id),
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            color: AppColors.emergencyCoral,
                          ),
                        ),
                      ),
                      for (final dose in reminder.doses.entries)
                        CheckboxListTile(
                          activeColor: AppColors.emeraldAccent,
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${_doseName(dose.key)} · ${dose.value}',
                                ),
                              ),
                              StatusPillBadge(
                                label: _service.isTaken(reminder.id, dose.key)
                                    ? (_isBengali ? 'সম্পন্ন' : 'Delivered')
                                    : (_isBengali ? 'অপেক্ষমাণ' : 'Pending'),
                                type: _service.isTaken(reminder.id, dose.key)
                                    ? StatusPillType.delivered
                                    : StatusPillType.pending,
                                compact: true,
                              ),
                            ],
                          ),
                          subtitle: Text(
                            _service.isTaken(reminder.id, dose.key)
                                ? (_isBengali ? 'খেয়েছি' : 'Taken')
                                : (_isBengali
                                    ? 'খেয়েছি / Mark as Taken'
                                    : 'Mark as Taken / খেয়েছি'),
                          ),
                          value: _service.isTaken(reminder.id, dose.key),
                          onChanged: (value) => _markTaken(
                            reminder.id,
                            dose.key,
                            value ?? false,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
