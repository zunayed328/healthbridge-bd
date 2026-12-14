import 'package:flutter/material.dart';

import '../../core/services/demo_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/list_state.dart';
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
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: ListStateView(
          loading: _loading,
          error: _error,
          isEmpty: _doctors.isEmpty,
          onRetry: _loadDoctors,
          emptyMessage: 'কোনো নমুনা ডাক্তার নেই / No sample doctors',
          child: _selectedDoctor == null
              ? const SizedBox.shrink()
              : _buildWorkspace(_selectedDoctor!),
        ),
      );

  Widget _buildWorkspace(DemoDoctor doctor) => ListView(
        key: const ValueKey('doctor-workspace-screen'),
        padding: const EdgeInsets.all(16),
        children: [
          const Card(
            color: AppColors.warningLight,
            child: Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'নমুনা ডেটা · Sample data. এই API-তে ডাক্তার অ্যাকাউন্টের '
                'সাথে ব্যক্তিগত ডাক্তার প্রোফাইল বা রোগীর অ্যাপয়েন্টমেন্ট '
                'যুক্ত নেই। নিচের সময়সূচি ও মতামত শুধু দেখার জন্য.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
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
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const CircleAvatar(
                child: Icon(Icons.medical_services_outlined),
              ),
              title: Text(doctor.name),
              subtitle: Text(
                '${doctor.specialty} · ${doctor.hospital}\nSample data',
              ),
              isThreeLine: true,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              IconButton(
                tooltip: 'আগের দিন / Previous day',
                onPressed: () => _changeDay(-1),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(
                  'সময়সূচি / Availability · $_dayKey',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: 'পরের দিন / Next day',
                onPressed: () => _changeDay(1),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          if (_detailsLoading)
            const Center(child: CircularProgressIndicator())
          else if (_detailsError != null)
            Card(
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
              Card(
                child: ListTile(
                  leading: Icon(
                    slot.available ? Icons.event_available : Icons.event_busy,
                    color:
                        slot.available ? AppColors.success : AppColors.warning,
                  ),
                  title: Text(slot.time),
                  trailing: Text(
                    slot.available ? 'খালি / Available' : 'বুকড / Booked',
                  ),
                ),
              ),
            const SizedBox(height: 8),
            Text('মতামত / Feedback',
                style: Theme.of(context).textTheme.titleLarge),
            Card(
              child: ListTile(
                leading: const Icon(Icons.rate_review_outlined),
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
          const SizedBox(height: 12),
          const Center(
            child: Text(
              'BUBT capstone prototype',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
        ],
      );
}
