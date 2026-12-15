import 'package:flutter/material.dart';

import '../../core/services/demo_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/glass_components.dart';
import '../../shared/widgets/list_state.dart';
import '../../shared/widgets/responsive_layout.dart';
import 'doctor_onboarding_screen.dart';
import 'issue_prescription_screen.dart';

class DoctorWorkspaceScreen extends StatefulWidget {
  final DemoService? service;

  const DoctorWorkspaceScreen({super.key, this.service});

  @override
  State<DoctorWorkspaceScreen> createState() => _DoctorWorkspaceScreenState();
}

class _DoctorWorkspaceScreenState extends State<DoctorWorkspaceScreen> {
  late final DemoService _service = widget.service ?? DemoService();
  List<DemoDoctor> _doctors = [];
  DemoDoctor? _selectedDoctor;
  List<DoctorTimeSlot> _slots = [];
  Map<String, dynamic>? _feedback;
  DateTime _selectedDay = DateTime.now();
  bool _loading = true;
  bool _detailsLoading = false;
  String? _error;
  String? _detailsError;

  String get _dayKey => _selectedDay.toIso8601String().split('T').first;

  @override
  void initState() {
    super.initState();
    _loadDoctors();
  }

  Future<void> _loadDoctors() async {
    setState(() {
      _loading = true;
      _error = null;
    });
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
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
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
            IconButton(
              tooltip: 'My doctor profile',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const DoctorOnboardingScreen(),
                ),
              ),
              icon: const Icon(Icons.badge_outlined),
            ),
            IconButton(
              tooltip: 'Issue e-prescription',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const IssuePrescriptionScreen(),
                ),
              ),
              icon: const Icon(Icons.edit_note_outlined),
            ),
            IconButton(
              tooltip: 'রিফ্রেশ / Refresh',
              onPressed: _loadDoctors,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: ResponsivePageContainer(
          child: ListStateView(
            loading: _loading,
            error: _error,
            isEmpty: _doctors.isEmpty,
            onRetry: _loadDoctors,
            emptyMessage: 'কোনো নমুনা ডাক্তার নেই / No sample doctors',
            child: _selectedDoctor == null
                ? const SizedBox.shrink()
                : _buildWorkspace(_selectedDoctor!),
          ),
        ),
      );

  Widget _buildWorkspace(DemoDoctor doctor) {
    final theme = Theme.of(context);
    final availableCount = _slots.where((slot) => slot.available).length;

    return ListView(
      key: const ValueKey('doctor-workspace-screen'),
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
                        doctor.name,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${doctor.specialty} · ${doctor.hospital}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.88),
                        ),
                      ),
                    ],
                  ),
                ),
                StatusPillBadge.inStock(
                  label: '$availableCount slots',
                  compact: true,
                  foregroundColor: Colors.white,
                  backgroundColor: Colors.white.withValues(alpha: 0.18),
                  borderColor: Colors.white.withValues(alpha: 0.35),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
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
                      slot.available ? Icons.event_available : Icons.event_busy,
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
                      label:
                          slot.available ? 'খালি / Available' : 'বুকড / Booked',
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
        const SizedBox(height: 14),
        Center(
          child: Text(
            'BUBT capstone prototype',
            style: theme.textTheme.labelSmall,
          ),
        ),
      ],
    );
  }
}
