import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/services/clinical_service.dart';
import '../../core/services/medicine_service.dart';
import '../../core/utils/api_error_message.dart';
import '../../shared/localization/app_locale_controller.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/app_locale_toggle.dart';
import '../../shared/widgets/glass_components.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/localization/tr.dart';

class IssuePrescriptionScreen extends StatefulWidget {
  final ClinicalService? clinicalService;
  final MedicineService? medicineService;
  final String? patientId;
  final String? patientName;
  final String? patientEmail;
  final String? appointmentId;
  final String? chiefComplaint;

  const IssuePrescriptionScreen({
    super.key,
    this.clinicalService,
    this.medicineService,
    this.patientId,
    this.patientName,
    this.patientEmail,
    this.appointmentId,
    this.chiefComplaint,
  });

  @override
  State<IssuePrescriptionScreen> createState() =>
      _IssuePrescriptionScreenState();
}

class _IssuePrescriptionScreenState extends State<IssuePrescriptionScreen> {
  late final _clinical = widget.clinicalService ?? ClinicalService();
  late final _medicines = widget.medicineService ?? MedicineService();
  late final _patientController = TextEditingController(
    text: widget.patientEmail ?? widget.patientId ?? '',
  );
  late final _patientNameController = TextEditingController(
    text: serverText(widget.patientName),
  );
  // The patient's own words are shown to the doctor, never saved as a diagnosis.
  final _diagnosisController = TextEditingController();
  final _searchController = TextEditingController();
  final _adviceController = TextEditingController();
  final List<_PrescriptionSelection> _selected = [];
  List<MedicineModel> _results = [];
  Timer? _debounce;
  bool _searching = false;
  bool _saving = false;
  String? _error;

  bool get _isBn => appLocaleController.languageCode == 'bn';
  String _text(String bn, String en) => _isBn ? bn : en;

  String get _complaint {
    final text = widget.chiefComplaint?.trim() ?? '';
    return text == 'Booked in the app' ? '' : text;
  }

  @override
  void initState() {
    super.initState();
    appLocaleController.addListener(_onLocaleChanged);
  }

  void _onLocaleChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    appLocaleController.removeListener(_onLocaleChanged);
    _debounce?.cancel();
    _patientController.dispose();
    _patientNameController.dispose();
    _diagnosisController.dispose();
    _searchController.dispose();
    _adviceController.dispose();
    for (final item in _selected) {
      item.dispose();
    }
    super.dispose();
  }

  void _onSearchChanged(String query) {
    _debounce?.cancel();
    if (query.trim().length < 2) {
      setState(() => _results = []);
      return;
    }
    _debounce = Timer(
      const Duration(milliseconds: 280),
      () => _searchMedicines(query),
    );
  }

  Future<void> _searchMedicines(String query) async {
    if (query.trim().isEmpty) return;
    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      final results = await _medicines.searchMedicines(query.trim());
      if (!mounted) return;
      setState(() => _results = results.take(8).toList());
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _error = ApiErrorMessage.clean(
          error,
          fallback: _text(
            'ওষুধ খোঁজা যায়নি',
            'Could not search medicine catalog',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  void _addMedicine(MedicineModel medicine) {
    if (_selected.any((item) => item.medicine.id == medicine.id)) return;
    setState(() {
      _selected.add(_PrescriptionSelection(medicine));
      _results = [];
      _searchController.clear();
    });
  }

  Future<void> _submit() async {
    if (_selected.isEmpty) {
      setState(
        () => _error = _text(
          'অন্তত একটি ওষুধ যোগ করুন।',
          'Add at least one medicine.',
        ),
      );
      return;
    }
    final items = <Map<String, dynamic>>[];
    for (final selection in _selected) {
      final duration = int.tryParse(selection.duration.text.trim());
      if (duration == null || duration < 1 || duration > 365) {
        setState(
          () => _error = _text(
            'দিনসংখ্যা ১ থেকে ৩৬৫ এর মধ্যে হতে হবে।',
            'Duration must be between 1 and 365 days.',
          ),
        );
        return;
      }
      final schedule = selection.schedule.text.trim();
      if (!RegExp(r'^\d+\+\d+\+\d+$').hasMatch(schedule)) {
        setState(
          () => _error = _text(
            'সঠিক ডোজ ফরম্যাট দিন (যেমন 1+0+1)।',
            'Use a valid dosage format (e.g. 1+0+1).',
          ),
        );
        return;
      }
      items.add({
        'medicine_id': selection.medicine.id,
        'medicine_name': selection.medicine.brandName,
        'dosage_schedule': schedule,
        'duration_days': duration,
        'meal_timing': selection.mealTiming,
        if (selection.instructions.text.trim().isNotEmpty)
          'instructions': selection.instructions.text.trim(),
      });
    }

    final rawIdentifier = _patientController.text.trim();
    final isEmail = rawIdentifier.contains('@');
    if (rawIdentifier.isEmpty) {
      setState(
        () => _error = _text(
          'রোগীর নিবন্ধিত ইমেইল দিন।',
          'Enter the registered email of the patient.',
        ),
      );
      return;
    }
    // If the doctor typed someone else, the appointment's patient ID must not
    // be sent along with it.
    final unchanged = rawIdentifier == widget.patientEmail?.trim() ||
        rawIdentifier == widget.patientId?.trim();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final prescription = await _clinical.issueClinicalPrescription(
        patientId: unchanged && widget.patientId != null
            ? widget.patientId
            : (isEmail ? null : rawIdentifier),
        patientEmail: isEmail
            ? rawIdentifier
            : (unchanged ? widget.patientEmail : null),
        patientName: _patientNameController.text.trim().isEmpty
            ? widget.patientName
            : _patientNameController.text.trim(),
        appointmentId: widget.appointmentId,
        diagnosis: _diagnosisController.text.trim().isEmpty
            ? null
            : _diagnosisController.text.trim(),
        advice: _adviceController.text.trim().isEmpty
            ? null
            : _adviceController.text.trim(),
        items: items,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr('ই-প্রেসক্রিপশন তৈরি হয়েছে · ${prescription['prescription_number']}', 'E-prescription created · ${prescription['prescription_number']}'),
          ),
        ),
      );
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      final message = ApiErrorMessage.clean(
        error,
        fallback: _text(
          'প্রেসক্রিপশন সংরক্ষণ করা যায়নি। আবার চেষ্টা করুন।',
          'Could not issue prescription. Please try again.',
        ),
      );
      setState(() => _error = message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const dosageOptions = ['1+0+1', '1+0+0', '0+0+1', '1+1+1'];
    const durationOptions = [5, 7, 14];
    const mealOptions = [
      'খাবারের পর · After meal',
      'খাবারের আগে · Before meal',
    ];

    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Text(_text('স্মার্ট ই-প্রেসক্রিপশন', 'Smart E-Prescription')),
        actions: const [AppLocaleToggle()],
      ),
      body: ResponsivePageContainer(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            LiquidWaveHeader(
              borderRadius: 20,
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.medical_information_outlined,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _text(
                            'ডিজিটাল প্রেসক্রিপশন বিল্ডার',
                            'Digital Prescription Builder',
                          ),
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          _text(
                            'রোগীর তথ্য, ওষুধ ও পরামর্শ নির্ধারণ করুন',
                            'Select medicines from catalog, dosage & follow-up advice',
                          ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: Colors.white.withValues(alpha: 0.9),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            GlassCard(
              padding: const EdgeInsets.all(14),
              borderRadius: 18,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _text('রোগীর তথ্য', 'Patient Details'),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _patientNameController,
                    decoration: InputDecoration(
                      labelText: _text('রোগীর নাম', 'Patient name'),
                      prefixIcon: const Icon(Icons.person_outline),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _patientController,
                    decoration: InputDecoration(
                      labelText: _text(
                        'রোগীর ইমেইল বা আইডি',
                        'Patient email or account ID',
                      ),
                      prefixIcon: const Icon(Icons.alternate_email_rounded),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_complaint.isNotEmpty) ...[
                    Text(
                      _text('রোগীর বলা সমস্যা', 'What the patient reported'),
                      style: theme.textTheme.bodySmall,
                    ),
                    Text(writtenText(_complaint)),
                    const SizedBox(height: 10),
                  ],
                  TextField(
                    key: const ValueKey('prescription-diagnosis'),
                    controller: _diagnosisController,
                    maxLength: 1000,
                    maxLines: 3,
                    minLines: 1,
                    decoration: InputDecoration(
                      counterText: '',
                      labelText: _text(
                        'রোগ নির্ণয় (রোগী দেখবেন)',
                        'Diagnosis (the patient sees this)',
                      ),
                      prefixIcon: const Icon(Icons.monitor_heart_outlined),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            GlassCard(
              padding: const EdgeInsets.all(14),
              borderRadius: 18,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _text(
                      'ওষুধ খুঁজুন ও যোগ করুন',
                      'Medicine Catalog Autocomplete',
                    ),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _searchController,
                    onChanged: _onSearchChanged,
                    onSubmitted: _searchMedicines,
                    decoration: InputDecoration(
                      labelText: _text(
                        'ব্র্যান্ড বা জেনেরিক নাম লিখুন (যেমন Napa, Seclo)',
                        'Type brand or generic name (e.g. Napa, Seclo)',
                      ),
                      prefixIcon: const Icon(Icons.medication_outlined),
                      suffixIcon: IconButton(
                        onPressed: () =>
                            _searchMedicines(_searchController.text),
                        icon: const Icon(Icons.search),
                      ),
                    ),
                  ),
                  if (_searching) ...[
                    const SizedBox(height: 8),
                    const LinearProgressIndicator(),
                  ],
                  for (final medicine in _results)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      onTap: () => _addMedicine(medicine),
                      title: Text(
                        medicine.brandName,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        [
                          medicine.genericName,
                          if (medicine.strength != null) medicine.strength!,
                          if (medicine.dosageForm != null) medicine.dosageForm!,
                          if (medicine.mrp != null)
                            '৳${medicine.mrp!.toStringAsFixed(0)}',
                        ].join(' · '),
                      ),
                      trailing: FilledButton.tonalIcon(
                        onPressed: () => _addMedicine(medicine),
                        icon: const Icon(Icons.add, size: 18),
                        label: Text(_text('যোগ করুন', 'Add')),
                      ),
                    ),
                ],
              ),
            ),
            if (_selected.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                _text(
                  'নির্বাচিত ওষুধ (${_selected.length}) · Prescribed Medicines',
                  'Prescribed Medicines (${_selected.length})',
                ),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              for (final selection in _selected)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: GlassCard(
                    padding: const EdgeInsets.all(14),
                    borderRadius: 18,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    selection.medicine.brandName,
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    '${selection.medicine.genericName} · '
                                    '${selection.medicine.dosageForm ?? ''}',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: () => setState(() {
                                _selected.remove(selection);
                                selection.dispose();
                              }),
                              icon: const Icon(
                                Icons.delete_outline,
                                color: AppColors.emergencyCoral,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final dose in dosageOptions)
                              ChoiceChip(
                                label: Text(dose),
                                selected:
                                    selection.schedule.text.trim() == dose,
                                onSelected: (_) => setState(
                                  () => selection.schedule.text = dose,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final meal in mealOptions)
                              ChoiceChip(
                                label: Text(serverText(meal)),
                                selected: selection.mealTiming == meal,
                                onSelected: (_) => setState(
                                  () => selection.mealTiming = meal,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final days in durationOptions)
                              ChoiceChip(
                                label: Text(tr('$days দিন', '$days days')),
                                selected:
                                    selection.duration.text.trim() == '$days',
                                onSelected: (_) => setState(
                                  () => selection.duration.text = '$days',
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: selection.schedule,
                                decoration: InputDecoration(
                                  labelText: _text(
                                    'ডোজ (যেমন 1+0+1)',
                                    'Dosage (1+0+1)',
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 110,
                              child: TextField(
                                controller: selection.duration,
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(
                                  labelText: _text('দিন', 'Days'),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: selection.instructions,
                          maxLength: 500,
                          decoration: InputDecoration(
                            counterText: '',
                            labelText: _text(
                              'অন্য নির্দেশনা (ঐচ্ছিক)',
                              'Other instructions (optional)',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 12),
            GlassCard(
              padding: const EdgeInsets.all(14),
              borderRadius: 18,
              child: TextField(
                controller: _adviceController,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: _text(
                    'পরামর্শ ও ফলো-আপ',
                    'Follow-up advice (optional)',
                  ),
                  hintText: _text(
                    'পর্যাপ্ত পানি পান করুন ও ৭ দিন পর ফলো-আপ করুন',
                    'Drink plenty of fluids and follow up after 7 days',
                  ),
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              GlassNotificationBanner.emergency(message: _error!),
            ],
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: _saving ? null : _submit,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.check_circle_outline),
              label: Text(
                _text(
                  'ডিজিটাল প্রেসক্রিপশন জারি করুন',
                  'Issue digital prescription',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PrescriptionSelection {
  final MedicineModel medicine;
  final TextEditingController schedule = TextEditingController(text: '1+0+1');
  final TextEditingController duration = TextEditingController(text: '5');
  final TextEditingController instructions = TextEditingController();
  String mealTiming = 'খাবারের পর · After meal';

  _PrescriptionSelection(this.medicine);

  void dispose() {
    schedule.dispose();
    duration.dispose();
    instructions.dispose();
  }
}
