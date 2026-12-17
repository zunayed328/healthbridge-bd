import 'package:flutter/material.dart';

import '../../core/services/auth_service.dart';
import '../../core/services/clinical_service.dart';
import '../../core/services/demo_service.dart';
import '../../core/services/medicine_service.dart';
import '../../core/utils/api_error_message.dart';
import '../../shared/localization/app_locale_controller.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/app_locale_toggle.dart';
import '../../shared/widgets/glass_components.dart';
import '../../shared/widgets/list_state.dart';
import '../../shared/widgets/responsive_layout.dart';
import 'doctor_onboarding_screen.dart';
import 'issue_prescription_screen.dart';

class DoctorWorkspaceScreen extends StatefulWidget {
  final DemoService? service;
  final ClinicalService? clinicalService;
  final AuthService? authService;
  final MedicineService? medicineService;

  const DoctorWorkspaceScreen({
    super.key,
    this.service,
    this.clinicalService,
    this.authService,
    this.medicineService,
  });

  @override
  State<DoctorWorkspaceScreen> createState() => _DoctorWorkspaceScreenState();
}

class _DoctorWorkspaceScreenState extends State<DoctorWorkspaceScreen> {
  late final DemoService _service = widget.service ?? DemoService();
  late final ClinicalService _clinical =
      widget.clinicalService ?? ClinicalService();
  late final AuthService _auth = widget.authService ?? AuthService();

  List<DemoDoctor> _doctors = [];
  DemoDoctor? _selectedDoctor;
  List<DoctorTimeSlot> _slots = [];
  Map<String, dynamic>? _feedback;
  Map<String, dynamic>? _doctorProfile;
  Map<String, dynamic> _summary = const {};
  List<Map<String, dynamic>> _appointments = [];
  List<Map<String, dynamic>> _issuedPrescriptions = [];
  DateTime _selectedDay = DateTime.now();
  bool _loading = true;
  bool _detailsLoading = false;
  String? _error;
  String? _detailsError;

  bool get _isBn => appLocaleController.languageCode == 'bn';
  String _text(String bn, String en) => _isBn ? bn : en;
  String get _dayKey => _selectedDay.toIso8601String().split('T').first;

  @override
  void initState() {
    super.initState();
    appLocaleController.addListener(_onLocaleChanged);
    _loadWorkspace();
  }

  void _onLocaleChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    appLocaleController.removeListener(_onLocaleChanged);
    super.dispose();
  }

  Future<void> _loadWorkspace() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    await _loadClinicalData();

    try {
      final doctors = await _service.getDoctors();
      if (!mounted) return;
      setState(() {
        _doctors = doctors;
        _selectedDoctor = doctors.isEmpty ? null : doctors.first;
      });
      if (_selectedDoctor != null) {
        await _loadDetails(_selectedDoctor!);
      }
    } catch (error) {
      if (!mounted) return;
      if (_appointments.isEmpty && _doctorProfile == null) {
        setState(() => _error = error.toString());
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadClinicalData() async {
    if (widget.service != null && widget.clinicalService == null) {
      return;
    }
    try {
      final results = await Future.wait([
        _clinical.getMyAppointments(),
        _clinical.getDoctorPrescriptions(),
      ]);
      if (!mounted) return;
      final apptData = results[0] as Map<String, dynamic>;
      final rxList = results[1] as List<Map<String, dynamic>>;
      setState(() {
        _doctorProfile = apptData['doctor_profile'] is Map
            ? Map<String, dynamic>.from(apptData['doctor_profile'] as Map)
            : null;
        _summary = apptData['summary'] is Map
            ? Map<String, dynamic>.from(apptData['summary'] as Map)
            : const {};
        _appointments = (apptData['appointments'] as List<dynamic>? ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _issuedPrescriptions = rxList;
      });
    } catch (_) {
      // Keep UI resilient if clinical API is unreachable in demo/test mode.
    }
  }

  Future<void> _loadDetails(DemoDoctor doctor) async {
    setState(() {
      _detailsLoading = true;
      _detailsError = null;
    });
    try {
      final slots = await _service.getDoctorSlots(doctor.id, _dayKey);
      final feedback = await _service.getDoctorFeedback(doctor.id);
      if (!mounted) return;
      setState(() {
        _slots = slots;
        _feedback = feedback;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _detailsError = error.toString());
    } finally {
      if (mounted) setState(() => _detailsLoading = false);
    }
  }

  Future<void> _updateAppointmentStatus(
    String appointmentId,
    String nextStatus,
  ) async {
    try {
      await _clinical.updateAppointmentStatus(appointmentId, nextStatus);
      await _loadClinicalData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _text(
              'অ্যাপয়েন্টমেন্ট আপডেট হয়েছে · $nextStatus',
              'Appointment updated to $nextStatus',
            ),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ApiErrorMessage.clean(
              error,
              fallback: 'Could not update appointment status',
            ),
          ),
        ),
      );
    }
  }

  Future<void> _openWritePrescription({
    Map<String, dynamic>? appointment,
  }) async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => IssuePrescriptionScreen(
          clinicalService: _clinical,
          medicineService: widget.medicineService,
          patientId: appointment?['patient_id']?.toString(),
          patientName: appointment?['patient_name']?.toString(),
          patientEmail: appointment?['patient_email']?.toString(),
          appointmentId: appointment?['id']?.toString(),
          chiefComplaint: appointment?['chief_complaint']?.toString(),
        ),
      ),
    );
    if (created == true && mounted) {
      await _loadClinicalData();
    }
  }

  Future<void> _openDoctorOnboarding() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => DoctorOnboardingScreen(service: _clinical),
      ),
    );
    if (mounted) {
      await _loadClinicalData();
    }
  }

  Future<void> _logout() async {
    await _auth.logout();
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
  }

  void _changeDay(int offset) {
    final doctor = _selectedDoctor;
    setState(() {
      _selectedDay = _selectedDay.add(Duration(days: offset));
    });
    if (doctor != null) _loadDetails(doctor);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          leading: const HealthBridgeBackButton(),
          title: const Text('ডাক্তার ডেমো ওয়ার্কস্পেস / Doctor workspace'),
          actions: [
            const AppLocaleToggle(),
            IconButton(
              tooltip: 'My doctor profile',
              onPressed: _openDoctorOnboarding,
              icon: const Icon(Icons.badge_outlined),
            ),
            IconButton(
              tooltip: 'Issue e-prescription',
              onPressed: () => _openWritePrescription(),
              icon: const Icon(Icons.edit_note_outlined),
            ),
            IconButton(
              tooltip: 'রিফ্রেশ / Refresh',
              onPressed: _loadWorkspace,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: ResponsivePageContainer(
          child: ListStateView(
            loading: _loading,
            error: _error,
            isEmpty: _doctors.isEmpty &&
                _appointments.isEmpty &&
                _doctorProfile == null,
            onRetry: _loadWorkspace,
            emptyMessage: 'কোনো নমুনা ডাক্তার নেই / No sample doctors',
            child: _buildWorkspace(),
          ),
        ),
      );

  Widget _buildWorkspace() {
    final theme = Theme.of(context);
    final doctor = _selectedDoctor;
    final availableCount = _slots.where((slot) => slot.available).length;
    final profileName = _doctorProfile?['doctor_name']?.toString() ??
        AuthService.profile.value?['full_name']?.toString() ??
        doctor?.name ??
        'Doctor';
    final profileSpecialty = _doctorProfile?['specialty']?.toString() ??
        doctor?.specialty ??
        'Medicine & Internal Care Specialist';
    final profileHospital = _doctorProfile?['hospital_name']?.toString() ??
        _doctorProfile?['chamber_address']?.toString() ??
        doctor?.hospital ??
        'HealthBridge Digital Clinic';
    final bmdcNumber =
        _doctorProfile?['bmdc_number']?.toString() ?? 'A-78432';
    final fee = _doctorProfile?['consultation_fee']?.toString() ?? '500';
    final isVerified = _doctorProfile?['is_verified'] as bool? ?? true;

    final todaysQueue =
        (_summary['todays_queue'] as num?)?.toInt() ?? _appointments.length;
    final completedCount = (_summary['completed_count'] as num?)?.toInt() ?? 0;
    final rxCount = (_summary['prescriptions_issued'] as num?)?.toInt() ??
        _issuedPrescriptions.length;

    return RefreshIndicator(
      onRefresh: _loadWorkspace,
      child: ListView(
        key: const ValueKey('doctor-workspace-screen'),
        padding: const EdgeInsets.all(16),
        children: [
        LiquidWaveHeader(
          borderRadius: 22,
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              GlassCard(
                padding: const EdgeInsets.all(14),
                borderRadius: 16,
                tintColor: Colors.white.withValues(alpha: 0.16),
                borderColor: Colors.white.withValues(alpha: 0.35),
                shadows: const [],
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: Colors.white.withValues(alpha: 0.22),
                      child: const Icon(
                        Icons.medical_services_outlined,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profileName,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '$profileSpecialty · $profileHospital',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: Colors.white.withValues(alpha: 0.90),
                            ),
                          ),
                          if (_doctorProfile != null ||
                              _appointments.isNotEmpty ||
                              widget.clinicalService != null) ...[
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                StatusPillBadge.verified(
                                  label: 'BMDC: $bmdcNumber',
                                  compact: true,
                                  foregroundColor: Colors.white,
                                  backgroundColor:
                                      Colors.white.withValues(alpha: 0.18),
                                  borderColor:
                                      Colors.white.withValues(alpha: 0.35),
                                ),
                                if (isVerified)
                                  StatusPillBadge.inStock(
                                    label:
                                        _text('যাচাইকৃত · Verified', 'Verified'),
                                    compact: true,
                                    foregroundColor: Colors.white,
                                    backgroundColor:
                                        Colors.white.withValues(alpha: 0.18),
                                    borderColor:
                                        Colors.white.withValues(alpha: 0.35),
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    StatusPillBadge.inStock(
                      label: _appointments.isNotEmpty
                          ? '৳$fee'
                          : '$availableCount slots',
                      compact: true,
                      foregroundColor: Colors.white,
                      backgroundColor: Colors.white.withValues(alpha: 0.18),
                      borderColor: Colors.white.withValues(alpha: 0.35),
                    ),
                  ],
                ),
              ),
              if (_doctorProfile != null ||
                  _appointments.isNotEmpty ||
                  widget.clinicalService != null) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    _statTile(
                      _text('আজকের সিরিয়াল', "Today's Queue"),
                      '$todaysQueue',
                    ),
                    const SizedBox(width: 8),
                    _statTile(
                      _text('সম্পন্ন', 'Completed'),
                      '$completedCount',
                    ),
                    const SizedBox(width: 8),
                    _statTile(
                      _text('ই-প্রেসক্রিপশন', 'E-Prescriptions'),
                      '$rxCount',
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (_appointments.isNotEmpty) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  _text(
                    'রোগীর অ্যাপয়েন্টমেন্ট কিউ · Appointment Queue',
                    'Appointment Queue',
                  ),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => _openWritePrescription(),
                icon: const Icon(Icons.add_circle_outline, size: 18),
                label: Text(_text('নতুন প্রেসক্রিপশন', 'New Rx')),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final appt in _appointments) _buildAppointmentCard(appt),
          const SizedBox(height: 14),
        ],
        if (_issuedPrescriptions.isNotEmpty) ...[
          Text(
            _text(
              'জারিকৃত প্রেসক্রিপশন · Issued Prescriptions',
              'Issued Prescriptions (${_issuedPrescriptions.length})',
            ),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          for (final rx in _issuedPrescriptions.take(5))
            _buildIssuedPrescriptionCard(rx),
          const SizedBox(height: 14),
        ],
        if (_doctorProfile != null ||
            _appointments.isNotEmpty ||
            widget.clinicalService != null) ...[
          GlassCard(
            padding: const EdgeInsets.all(14),
            borderRadius: 18,
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.primaryTealLight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.event_note_outlined,
                    color: AppColors.primaryTeal,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _text(
                          'চেম্বার ফি ও সময়সূচি · Consultation Fee: ৳$fee',
                          'Chamber Availability & Fee (৳$fee)',
                        ),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        ((_doctorProfile?['available_time_slots']
                                    as List<dynamic>?) ??
                                const ['Sat-Thu 10:00-13:00', '17:00-21:00'])
                            .join(' · '),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: _openDoctorOnboarding,
                  child: Text(_text('সম্পাদনা', 'Edit')),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (doctor != null) ...[
          const GlassNotificationBanner.warning(
            message: 'নমুনা ডেটা · Sample data. এই API-তে ডাক্তার অ্যাকাউন্টের '
                'সাথে ব্যক্তিগত ডাক্তার প্রোফাইল বা রোগীর অ্যাপয়েন্টমেন্ট '
                'যুক্ত নেই। নিচের সময়সূচি ও মতামত শুধু দেখার জন্য.',
          ),
          const SizedBox(height: 12),
          GlassCard(
            padding: const EdgeInsets.all(14),
            borderRadius: 18,
            child: DropdownButtonFormField<String>(
              initialValue: doctor.id,
              decoration: const InputDecoration(
                labelText: 'নমুনা ডাক্তার প্রোফাইল / Sample doctor profile',
              ),
              items: _doctors
                  .map(
                    (item) => DropdownMenuItem(
                      value: item.id,
                      child: Text(item.name, overflow: TextOverflow.ellipsis),
                    ),
                  )
                  .toList(),
              onChanged: (id) {
                final selected = _doctors.where((item) => item.id == id);
                if (selected.isEmpty) return;
                final nextDoctor = selected.first;
                setState(() {
                  _selectedDoctor = nextDoctor;
                  _feedback = null;
                  _slots = [];
                });
                _loadDetails(nextDoctor);
              },
            ),
          ),
          const SizedBox(height: 12),
          GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            borderRadius: 18,
            child: Row(
              children: [
                IconButton(
                  tooltip: 'আগের দিন / Previous day',
                  onPressed: () => _changeDay(-1),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Expanded(
                  child: Text(
                    'সময়সূচি / Availability · $_dayKey',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'পরের দিন / Next day',
                  onPressed: () => _changeDay(1),
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (_detailsLoading)
            const Center(child: CircularProgressIndicator())
          else if (_detailsError != null)
            GlassCard(
              child: ListTile(
                title: Text('তথ্য লোড হয়নি / Could not load: $_detailsError'),
                trailing: IconButton(
                  onPressed: () => _loadDetails(doctor),
                  icon: const Icon(Icons.refresh),
                ),
              ),
            )
          else ...[
            for (final slot in _slots)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GlassCard(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  borderRadius: 16,
                  child: Row(
                    children: [
                      Icon(
                        slot.available
                            ? Icons.event_available
                            : Icons.event_busy,
                        color: slot.available
                            ? AppColors.emeraldAccent
                            : AppColors.amberWarm,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          slot.time,
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      StatusPillBadge(
                        label: slot.available
                            ? 'খালি / Available'
                            : 'বুকড / Booked',
                        type: slot.available
                            ? StatusPillType.inStock
                            : StatusPillType.pending,
                        compact: true,
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 10),
            Text(
              'মতামত / Feedback',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            GlassCard(
              padding: const EdgeInsets.all(6),
              borderRadius: 18,
              child: ListTile(
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.primaryTealLight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.rate_review_outlined,
                    color: AppColors.primaryTeal,
                  ),
                ),
                title: Text(
                  '${_feedback?['count'] ?? 0} মতামত / reviews · Sample data',
                ),
                subtitle: Text(
                  _feedback?['average_rating'] == null
                      ? 'কোনো রেটিং নেই / No rating'
                      : 'নমুনা গড় / Sample average: '
                          '${_feedback?['average_rating']} / 5',
                ),
              ),
            ),
          ],
        ],
        const SizedBox(height: 16),
        ElevatedButton.icon(
          key: const ValueKey('doctor.logout'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.emergencyCoral,
            foregroundColor: Colors.white,
          ),
          onPressed: _logout,
          icon: const Icon(Icons.logout_rounded),
          label: const Text('লগআউট · Logout'),
        ),
        const SizedBox(height: 14),
        Center(
          child: Text(
            'BUBT capstone prototype',
            style: theme.textTheme.labelSmall,
          ),
        ),
      ],
    ),
  );
}

  Widget _statTile(String label, String value) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
          ),
          child: Column(
            children: [
              Text(
                value,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.90),
                    ),
              ),
            ],
          ),
        ),
      );

  Widget _buildAppointmentCard(Map<String, dynamic> appt) {
    final theme = Theme.of(context);
    final id = appt['id']?.toString() ?? '';
    final status = appt['status']?.toString() ?? 'pending';
    final pillType = status == 'completed'
        ? StatusPillType.delivered
        : (status == 'confirmed'
            ? StatusPillType.verified
            : StatusPillType.pending);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        key: ValueKey('doctor-appointment-$id'),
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
                        appt['patient_name']?.toString() ?? 'Patient',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (appt['patient_age_gender'] != null)
                        Text(
                          '${appt['patient_age_gender']} · ${appt['time_slot'] ?? ''}',
                          style: theme.textTheme.labelSmall,
                        ),
                    ],
                  ),
                ),
                StatusPillBadge(
                  label: status.toUpperCase(),
                  type: pillType,
                  compact: true,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              appt['chief_complaint']?.toString() ?? '',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (status == 'pending')
                  FilledButton.tonalIcon(
                    onPressed: () => _updateAppointmentStatus(id, 'confirmed'),
                    icon: const Icon(Icons.check_rounded, size: 16),
                    label: Text(_text('গ্রহণ / Accept', 'Accept')),
                  ),
                if (status == 'confirmed')
                  FilledButton.tonalIcon(
                    onPressed: () => _updateAppointmentStatus(id, 'completed'),
                    icon: const Icon(Icons.task_alt_rounded, size: 16),
                    label: Text(_text('সম্পন্ন / Complete', 'Complete')),
                  ),
                FilledButton.icon(
                  onPressed: () => _openWritePrescription(appointment: appt),
                  icon: const Icon(Icons.edit_note_rounded, size: 18),
                  label: const Text(
                    'Write E-Prescription / প্রেসক্রিপশন লিখুন',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIssuedPrescriptionCard(Map<String, dynamic> rx) {
    final theme = Theme.of(context);
    final items = (rx['items'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .toList();
    return Padding(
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
                  child: Text(
                    '${rx['patient_name'] ?? 'Patient'} · ${rx['prescription_number'] ?? ''}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const StatusPillBadge.verified(
                  label: 'Issued',
                  compact: true,
                ),
              ],
            ),
            if (rx['diagnosis'] != null &&
                rx['diagnosis'].toString().isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Diagnosis: ${rx['diagnosis']}',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 6),
            for (final item in items)
              Text(
                '• ${item['brand_name'] ?? 'Medicine'} — '
                '${item['dosage_schedule'] ?? ''} (${item['duration_days'] ?? 5}d)'
                '${item['instructions'] != null ? ' · ${item['instructions']}' : ''}',
                style: theme.textTheme.bodySmall,
              ),
            if (rx['advice'] != null && rx['advice'].toString().isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Advice: ${rx['advice']}',
                style: theme.textTheme.labelSmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
