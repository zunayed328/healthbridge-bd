import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';

import '../../core/services/clinical_service.dart';
import '../../core/services/medicine_service.dart';
import '../../shared/theme/app_colors.dart';

class IssuePrescriptionScreen extends StatefulWidget {
  final ClinicalService? clinicalService;
  final MedicineService? medicineService;

  const IssuePrescriptionScreen({
    super.key,
    this.clinicalService,
    this.medicineService,
  });

  @override
  State<IssuePrescriptionScreen> createState() =>
      _IssuePrescriptionScreenState();
}

class _IssuePrescriptionScreenState extends State<IssuePrescriptionScreen> {
  late final _clinical = widget.clinicalService ?? ClinicalService();
  late final _medicines = widget.medicineService ?? MedicineService();
  final _patientId = TextEditingController();
  final _search = TextEditingController();
  final _advice = TextEditingController();
  final List<_PrescriptionSelection> _selected = [];
  List<MedicineModel> _results = [];
  bool _searching = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _patientId.dispose();
    _search.dispose();
    _advice.dispose();
    for (final item in _selected) {
      item.dispose();
    }
    super.dispose();
  }

  Future<void> _searchMedicines(String query) async {
    if (query.trim().isEmpty) return;
    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      final results = await _medicines.searchMedicines(query);
      if (!mounted) return;
      setState(() => _results = results);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = 'Medicine search failed: $error');
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  void _addMedicine(MedicineModel medicine) {
    if (_selected.any((item) => item.medicine.id == medicine.id)) return;
    setState(() {
      _selected.add(_PrescriptionSelection(medicine));
      _results = [];
      _search.clear();
    });
  }

  Future<void> _submit() async {
    if (_patientId.text.trim().isEmpty || _selected.isEmpty) {
      setState(() => _error = 'Enter a patient account ID and add a medicine.');
      return;
    }
    final items = <Map<String, dynamic>>[];
    for (final selection in _selected) {
      final duration = int.tryParse(selection.duration.text.trim());
      if (duration == null || duration < 1 || duration > 365) {
        setState(() => _error = 'Duration must be between 1 and 365 days.');
        return;
      }
      items.add({
        'medicine_id': selection.medicine.id,
        'dosage_schedule': selection.schedule.text.trim(),
        'duration_days': duration,
      });
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final prescription = await _clinical.createPrescription(
        patientId: _patientId.text.trim(),
        items: items,
        advice: _advice.text.trim().isEmpty ? null : _advice.text.trim(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Prescription created · ${prescription['prescription_number']}',
          ),
        ),
      );
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      var message = error.toString();
      if (error is DioException && error.response?.data is Map) {
        message = error.response?.data['detail']?.toString() ?? message;
      }
      setState(() => _error = message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          leading: const HealthBridgeBackButton(),
          title: const Text('E-Prescription'),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Card(
              color: AppColors.warningLight,
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'Only profiles approved through internal admin review can '
                  'issue prescriptions. This status is not an official BMDC claim.',
                ),
              ),
            ),
            TextField(
              controller: _patientId,
              decoration: const InputDecoration(
                labelText: 'Patient account ID',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _search,
              onSubmitted: _searchMedicines,
              decoration: InputDecoration(
                labelText: 'Search medicine catalog',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  onPressed: () => _searchMedicines(_search.text),
                  icon: const Icon(Icons.search),
                ),
              ),
            ),
            if (_searching) const LinearProgressIndicator(),
            for (final medicine in _results)
              ListTile(
                title: Text(medicine.brandName),
                subtitle: Text(
                  '${medicine.genericName} · ${medicine.dosageForm ?? ''}',
                ),
                trailing: IconButton(
                  tooltip: 'Add medicine',
                  onPressed: () => _addMedicine(medicine),
                  icon: const Icon(Icons.add_circle_outline),
                ),
              ),
            if (_selected.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Prescribed medicines',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              for (final selection in _selected)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                selection.medicine.brandName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: () => setState(() {
                                _selected.remove(selection);
                                selection.dispose();
                              }),
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ],
                        ),
                        Text(
                          '${selection.medicine.genericName} · '
                          '${selection.medicine.dosageForm ?? ''}',
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: selection.schedule,
                                decoration: const InputDecoration(
                                  labelText: 'Schedule (e.g. 1+0+1)',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 120,
                              child: TextField(
                                controller: selection.duration,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Days',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _advice,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Advice (optional)',
                border: OutlineInputBorder(),
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  _error!,
                  style: const TextStyle(color: AppColors.danger),
                ),
              ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _saving ? null : _submit,
              child: _saving
                  ? const CircularProgressIndicator()
                  : const Text('Issue digital prescription'),
            ),
          ],
        ),
      );
}

class _PrescriptionSelection {
  final MedicineModel medicine;
  final TextEditingController schedule = TextEditingController(text: '1+0+1');
  final TextEditingController duration = TextEditingController(text: '5');

  _PrescriptionSelection(this.medicine);

  void dispose() {
    schedule.dispose();
    duration.dispose();
  }
}
