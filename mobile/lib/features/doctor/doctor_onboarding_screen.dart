import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';

import '../../core/services/clinical_service.dart';
import '../../core/services/location_service.dart';
import '../../core/utils/api_error_message.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/localization/tr.dart';
import '../../shared/widgets/responsive_layout.dart';
import 'doctor_verification_banner.dart';

class DoctorOnboardingScreen extends StatefulWidget {
  final ClinicalService? service;
  final LocationService? locationService;

  const DoctorOnboardingScreen({
    super.key,
    this.service,
    this.locationService,
  });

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
  final _experience = TextEditingController();
  final _slots = TextEditingController();
  Map<String, dynamic>? _profile;
  double? _latitude;
  double? _longitude;
  bool _locating = false;
  bool _loading = true;
  bool _saving = false;
  bool _exists = false;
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
    _experience.dispose();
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
        _profile = profile;
        final isNew = _provided(profile['bmdc_registration_number']).isEmpty;
        _registration.text = _provided(profile['bmdc_registration_number']);
        _specialty.text = serverText(_provided(profile['specialty']));
        _qualifications.text = _provided(profile['qualifications']);
        _chamber.text = _provided(profile['chamber_address']);
        // A new profile holds zeros the doctor never entered.
        _fee.text = isNew ? '' : '${profile['consultation_fee'] ?? ''}';
        _experience.text = isNew ? '' : '${profile['experience_years'] ?? ''}';
        _latitude = (profile['latitude'] as num?)?.toDouble();
        _longitude = (profile['longitude'] as num?)?.toDouble();
        _slots.text = (profile['available_time_slots'] as List<dynamic>? ?? [])
            .join('\n');
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = _errorMessage(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// The server stores 'Not provided' until the doctor fills a field in.
  static String _provided(Object? value) {
    final text = value?.toString() ?? '';
    return text == 'Not provided' ? '' : text;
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
          'experience_years': int.parse(_experience.text.trim()),
          if (_latitude != null && _longitude != null) ...{
            'latitude': _latitude,
            'longitude': _longitude,
          },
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
        _profile = result;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result['is_verified'] == true
                ? tr('প্রোফাইল সংরক্ষিত', 'Profile saved')
                : tr(
                    'প্রোফাইল জমা হয়েছে · অ্যাডমিন পর্যালোচনা করবেন',
                    'Profile submitted · An admin will review it',
                  ),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = _errorMessage(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _errorMessage(Object error) => ApiErrorMessage.clean(
        error,
        fallback: tr(
          'সংরক্ষণ বা লোড করা যায়নি। আবার চেষ্টা করুন।',
          'Could not load or save. Please try again.',
        ),
      );

  Future<void> _useCurrentLocation() async {
    setState(() => _locating = true);
    final service = widget.locationService ?? LocationService();
    final location = await service.getUserLocation();
    if (!mounted) return;
    setState(() {
      _locating = false;
      if (!location.isSample) {
        _latitude = location.latitude;
        _longitude = location.longitude;
      }
    });
    if (location.isSample) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              'আসল অবস্থান পাওয়া যায়নি, কিছু বদলানো হয়নি',
              'Your real location is unavailable; nothing was changed',
            ),
          ),
        ),
      );
    }
  }

  static const _commonSpecialties = [
    'General Medicine',
    'Cardiology',
    'Pediatrics',
    'Gynecology & Obstetrics',
    'Dermatology',
    'Orthopedics',
    'ENT',
    'Neurology',
  ];

  Widget _field(
    String label,
    TextEditingController controller, {
    required IconData icon,
    Key? key,
    int maxLines = 1,
    bool optional = false,
    int? maxNumber,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextFormField(
          key: key,
          controller: controller,
          maxLines: maxLines,
          keyboardType: maxNumber == null ? null : TextInputType.number,
          decoration: InputDecoration(
            labelText: label,
            prefixIcon: Icon(icon),
          ),
          validator: (value) {
            final text = value?.trim() ?? '';
            if (text.isEmpty) {
              return optional ? null : tr('তথ্য দিন', 'Required');
            }
            if (maxNumber != null) {
              final number = int.tryParse(text);
              if (number == null || number < 0 || number > maxNumber) {
                return tr('সঠিক সংখ্যা দিন', 'Enter a valid number');
              }
            }
            return null;
          },
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          leading: const HealthBridgeBackButton(),
          title: Text(tr('ডাক্তার প্রোফাইল', 'Doctor profile')),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : ResponsivePageContainer(
                maxWidth: 760,
                child: Form(
                  key: _formKey,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (_profile != null) ...[
                        DoctorVerificationBanner(profile: _profile!),
                        const SizedBox(height: 16),
                      ],
                      _field(
                        tr('BMDC নিবন্ধন নম্বর', 'BMDC registration number'),
                        _registration,
                        key: const ValueKey('doctor-bmdc'),
                        icon: Icons.badge_outlined,
                      ),
                      _field(
                        tr('বিশেষত্ব', 'Specialty'),
                        _specialty,
                        key: const ValueKey('doctor-specialty'),
                        icon: Icons.medical_services_outlined,
                      ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            for (final specialty in _commonSpecialties)
                              ActionChip(
                                label: Text(serverText(specialty)),
                                onPressed: () =>
                                    _specialty.text = serverText(specialty),
                              ),
                          ],
                        ),
                      ),
                      _field(
                        tr('যোগ্যতা ও ডিগ্রি', 'Qualifications and degrees'),
                        _qualifications,
                        key: const ValueKey('doctor-qualifications'),
                        icon: Icons.school_outlined,
                        maxLines: 2,
                      ),
                      _field(
                        tr('অভিজ্ঞতা (বছর)', 'Experience (years)'),
                        _experience,
                        key: const ValueKey('doctor-experience'),
                        icon: Icons.workspace_premium_outlined,
                        maxNumber: 80,
                      ),
                      _field(
                        tr(
                          'চেম্বার বা হাসপাতাল ও ঠিকানা',
                          'Chamber or hospital and address',
                        ),
                        _chamber,
                        key: const ValueKey('doctor-chamber'),
                        icon: Icons.local_hospital_outlined,
                        maxLines: 2,
                      ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Wrap(
                          spacing: 10,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            OutlinedButton.icon(
                              onPressed: _locating ? null : _useCurrentLocation,
                              icon: const Icon(Icons.my_location, size: 18),
                              label: Text(
                                tr(
                                  'এখনকার অবস্থান চেম্বার হিসেবে দিন',
                                  'Use my current location as the chamber',
                                ),
                              ),
                            ),
                            Text(
                              _latitude == null
                                  ? tr(
                                      'অবস্থান দিলে রোগীরা দূরত্ব দেখতে পাবেন',
                                      'With a location, patients see the distance',
                                    )
                                  : tr('অবস্থান দেওয়া আছে', 'Location is set'),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      _field(
                        tr('পরামর্শ ফি (টাকা)', 'Consultation fee (BDT)'),
                        _fee,
                        key: const ValueKey('doctor-fee'),
                        icon: Icons.payments_outlined,
                        maxNumber: 100000,
                      ),
                      _field(
                        tr(
                          'রোগী দেখার সময় (প্রতি লাইনে একটি, যেমন 5:00 PM)',
                          'Available times (one per line, e.g. 5:00 PM)',
                        ),
                        _slots,
                        key: const ValueKey('doctor-slots'),
                        icon: Icons.schedule_outlined,
                        maxLines: 4,
                        optional: true,
                      ),
                      Text(
                        tr(
                          'তথ্যগুলো একজন হেলথব্রিজ অ্যাডমিন পর্যালোচনা করেন। এই অনুমোদন BMDC-এর সনদ নয়।',
                          'A HealthBridge admin reviews these details. The approval is not a BMDC certificate.',
                        ),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(
                            serverText(_error),
                            style: const TextStyle(color: AppColors.danger),
                          ),
                        ),
                      FilledButton(
                        key: const ValueKey('doctor-profile-save'),
                        onPressed: _saving ? null : _save,
                        child: _saving
                            ? const SizedBox.square(
                                dimension: 20,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Text(
                                tr('সংরক্ষণ করে জমা দিন', 'Save and submit'),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
      );
}
