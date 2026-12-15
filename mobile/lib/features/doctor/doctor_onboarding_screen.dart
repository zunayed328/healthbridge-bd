import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';

import '../../core/services/clinical_service.dart';
import '../../shared/theme/app_colors.dart';

class DoctorOnboardingScreen extends StatefulWidget {
  final ClinicalService? service;

  const DoctorOnboardingScreen({super.key, this.service});

  @override
  State<DoctorOnboardingScreen> createState() => _DoctorOnboardingScreenState();
}

class _DoctorOnboardingScreenState extends State<DoctorOnboardingScreen> {
  late final _service = widget.service ?? ClinicalService();
  final _formKey = GlobalKey<FormState>();
  final _registration = TextEditingController();
  final _specialty = TextEditingController();
  final _qualifications = TextEditingController();
  final _chamber = TextEditingController();
  final _fee = TextEditingController();
  final _slots = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  bool _exists = false;
  String? _status;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _registration.dispose();
    _specialty.dispose();
    _qualifications.dispose();
    _chamber.dispose();
    _fee.dispose();
    _slots.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final profile = await _service.getMyDoctorProfile();
      if (!mounted) return;
      if (profile != null) {
        _exists = true;
        _registration.text =
            profile['bmdc_registration_number']?.toString() ?? '';
        _specialty.text = profile['specialty']?.toString() ?? '';
        _qualifications.text = profile['qualifications']?.toString() ?? '';
        _chamber.text = profile['chamber_address']?.toString() ?? '';
        _fee.text = profile['consultation_fee']?.toString() ?? '';
        _slots.text = (profile['available_time_slots'] as List<dynamic>? ?? [])
            .join('\n');
        _status = profile['verification_status']?.toString();
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = _errorMessage(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final result = await _service.saveDoctorProfile(
        {
          'bmdc_registration_number': _registration.text.trim(),
          'specialty': _specialty.text.trim(),
          'qualifications': _qualifications.text.trim(),
          'chamber_address': _chamber.text.trim(),
          'consultation_fee': int.parse(_fee.text.trim()),
          'available_time_slots': _slots.text
              .split('\n')
              .map((slot) => slot.trim())
              .where((slot) => slot.isNotEmpty)
              .toList(),
        },
        exists: _exists,
      );
      if (!mounted) return;
      setState(() {
        _exists = true;
        _status = result['verification_status']?.toString();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile saved · Admin review pending')),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = _errorMessage(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _errorMessage(Object error) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map && data['detail'] != null) {
        return data['detail'].toString();
      }
    }
    return error.toString();
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    int maxLines = 1,
    TextInputType? keyboardType,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: controller,
          maxLines: maxLines,
          keyboardType: keyboardType,
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
          ),
          validator: (value) {
            if (value == null || value.trim().isEmpty) return 'Required';
            return null;
          },
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          leading: const HealthBridgeBackButton(),
          title: const Text('ডাক্তার প্রোফাইল / Doctor profile'),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const Card(
                      color: AppColors.warningLight,
                      child: Padding(
                        padding: EdgeInsets.all(12),
                        child: Text(
                          'Registration information is self-reported and '
                          'pending admin review. This app does not certify '
                          'BMDC authenticity.',
                        ),
                      ),
                    ),
                    if (_status != null)
                      ListTile(
                        leading: const Icon(Icons.pending_outlined),
                        title: Text('Review status: $_status'),
                      ),
                    _field('BMDC registration number', _registration),
                    _field('Specialty', _specialty),
                    _field('Qualifications', _qualifications, maxLines: 3),
                    _field('Chamber address', _chamber, maxLines: 3),
                    _field(
                      'Consultation fee (BDT)',
                      _fee,
                      keyboardType: TextInputType.number,
                    ),
                    _field(
                      'Available time slots (one per line)',
                      _slots,
                      maxLines: 4,
                    ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          _error!,
                          style: const TextStyle(color: AppColors.danger),
                        ),
                      ),
                    FilledButton(
                      onPressed: _saving ? null : _save,
                      child: _saving
                          ? const CircularProgressIndicator()
                          : const Text('Save profile'),
                    ),
                  ],
                ),
              ),
      );
}
