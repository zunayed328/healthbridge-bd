import 'package:flutter/material.dart';

import '../../core/services/admin_service.dart';
import '../../core/utils/api_error_message.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/glass_components.dart';
import '../../shared/widgets/list_state.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/localization/tr.dart';
import '../sos/emergency_helpers.dart';

/// Lets an admin review the details a doctor entered before the doctor can
/// issue prescriptions.
class AdminDoctorsScreen extends StatefulWidget {
  final AdminService? service;

  const AdminDoctorsScreen({super.key, this.service});

  @override
  State<AdminDoctorsScreen> createState() => _AdminDoctorsScreenState();
}

class _AdminDoctorsScreenState extends State<AdminDoctorsScreen> {
  late final AdminService _service = widget.service ?? AdminService();
  List<Map<String, dynamic>> _doctors = [];
  bool _loading = true;
  String? _error;
  String? _reviewingId;
  String _status = 'pending_admin_review';

  /// Decisions made on this page; the card stays so the result is visible.
  final Map<String, String> _decided = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final status = _status;
      final doctors = status == 'pending_admin_review'
          ? await _service.getDoctorsAwaitingReview()
          : await _service.getDoctorsByStatus(status);
      if (!mounted || status != _status) return;
      setState(() {
        _doctors = doctors;
        _decided.clear();
      });
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _error = ApiErrorMessage.clean(
          error,
          fallback: tr('তালিকা লোড করা যায়নি', 'Could not load doctors'),
        ),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _reject(String id, String name) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _RejectDialog(name: name),
    );
    if (reason == null || !mounted) return;
    await _review(id, approve: false, reason: reason);
  }

  Future<void> _review(
    String id, {
    required bool approve,
    String? reason,
  }) async {
    setState(() => _reviewingId = id);
    try {
      await _service.reviewDoctor(id, approve: approve, reason: reason);
      if (!mounted) return;
      setState(
        () => _decided[id] = approve ? 'admin_approved' : 'rejected',
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            approve
                ? tr(
                    'অনুমোদিত। রোগীরা এখন এই ডাক্তারকে দেখতে পাবেন।',
                    'Approved. Patients can now see this doctor.',
                  )
                : tr(
                    'প্রত্যাখ্যাত। ডাক্তারকে কারণ জানানো হয়েছে।',
                    'Rejected. The doctor was told the reason.',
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
              fallback: tr('সিদ্ধান্ত সংরক্ষণ হয়নি', 'Decision was not saved'),
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _reviewingId = null);
    }
  }

  void _show(String status) {
    if (status == _status) return;
    setState(() {
      _status = status;
      _doctors = [];
    });
    _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          leading: const HealthBridgeBackButton(),
          title: Text(tr('ডাক্তার পর্যালোচনা', 'Doctor review')),
          actions: [
            IconButton(
              tooltip: tr('রিফ্রেশ', 'Refresh'),
              onPressed: _load,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: ResponsivePageContainer(
          maxWidth: 980,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final (value, label) in [
                      ('pending_admin_review', tr('অপেক্ষমাণ', 'Pending')),
                      ('admin_approved', tr('অনুমোদিত', 'Approved')),
                      ('rejected', tr('প্রত্যাখ্যাত', 'Rejected')),
                    ])
                      ChoiceChip(
                        key: ValueKey('doctor-filter-$value'),
                        label: Text(label),
                        selected: _status == value,
                        onSelected: (_) => _show(value),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                child: Text(
                  tr(
                    'তথ্যগুলো ডাক্তারের নিজের দেওয়া। এই অনুমোদন BMDC যাচাই নয়।',
                    'Details are self-reported. This approval is not a BMDC verification.',
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              Expanded(
                child: ListStateView(
                  loading: _loading,
                  error: _error,
                  isEmpty: _doctors.isEmpty,
                  onRetry: _load,
                  emptyMessage: _status == 'pending_admin_review'
                      ? tr(
                          'কোনো পর্যালোচনা বাকি নেই',
                          'No doctors awaiting review',
                        )
                      : tr('কোনো ডাক্তার নেই', 'No doctors'),
                  child: ListView(
                    key: const ValueKey('admin-doctors-screen'),
                    padding: const EdgeInsets.all(12),
                    children: [
                      for (final doctor in _doctors) _doctorCard(doctor),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );

  /// Empty when the doctor has not filled the field in.
  static String _given(Object? value) {
    final text = value?.toString().trim() ?? '';
    return text == 'Not provided' ? '' : serverText(text);
  }

  Widget _doctorCard(Map<String, dynamic> doctor) {
    final theme = Theme.of(context);
    final id = doctor['id']?.toString() ?? '';
    final number = _given(doctor['bmdc_registration_number']);
    final name = doctor['name']?.toString() ?? tr('নাম নেই', 'No name');
    final status = _decided[id] ?? _status;
    final busy = _reviewingId != null;
    final registered = doctor['registered_at']?.toString() ?? '';
    final fee = doctor['consultation_fee'];
    final years = doctor['experience_years'];
    final details = [
      (Icons.badge_outlined, tr('BMDC নম্বর', 'BMDC number'), number),
      (
        Icons.medical_services_outlined,
        tr('বিশেষত্ব', 'Specialty'),
        _given(doctor['specialty'])
      ),
      (
        Icons.local_hospital_outlined,
        tr('চেম্বার', 'Chamber'),
        _given(doctor['chamber_address'])
      ),
      (
        Icons.payments_outlined,
        tr('ফি', 'Fee'),
        fee == null || number.isEmpty ? '' : '৳$fee'
      ),
      (
        Icons.school_outlined,
        tr('যোগ্যতা', 'Qualifications'),
        _given(doctor['qualifications'])
      ),
      (
        Icons.workspace_premium_outlined,
        tr('অভিজ্ঞতা', 'Experience'),
        years == null || number.isEmpty ? '' : tr('$years বছর', '$years years')
      ),
      if (registered.length >= 10)
        (
          Icons.event_outlined,
          tr('নিবন্ধনের তারিখ', 'Registered'),
          dayText(registered)
        ),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassCard(
        key: ValueKey('admin-doctor-$id'),
        padding: const EdgeInsets.all(16),
        borderRadius: 18,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor:
                      AppColors.primaryTeal.withValues(alpha: 0.16),
                  child: Icon(
                    Icons.person_rounded,
                    color: AppColors.accentOn(context),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        doctor['email']?.toString() ?? '',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                StatusPillBadge(
                  key: ValueKey('doctor-status-$id'),
                  label: status == 'admin_approved'
                      ? tr('যাচাইকৃত', 'Verified')
                      : statusText(status),
                  type: switch (status) {
                    'admin_approved' => StatusPillType.inStock,
                    'rejected' => StatusPillType.emergency,
                    _ => StatusPillType.pending,
                  },
                  icon: status == 'admin_approved'
                      ? Icons.verified_rounded
                      : null,
                ),
              ],
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns =
                    (constraints.maxWidth / 230).floor().clamp(1, 4);
                final width =
                    (constraints.maxWidth - 10 * (columns - 1)) / columns;
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final (icon, label, value) in details)
                      SizedBox(
                        width: width,
                        child: _detail(icon, label, value),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 10,
              children: [
                if (status != 'admin_approved')
                  _decision(
                    key: ValueKey('doctor-approve-$id'),
                    icon: Icons.check_rounded,
                    label: tr('অনুমোদন', 'Approve'),
                    color: const Color(0xFF15803D),
                    onPressed: busy || number.isEmpty
                        ? null
                        : () => _review(id, approve: true),
                  ),
                if (status != 'rejected')
                  _decision(
                    key: ValueKey('doctor-reject-$id'),
                    icon: Icons.close_rounded,
                    label: tr('প্রত্যাখ্যান', 'Reject'),
                    color: const Color(0xFFC81E1E),
                    onPressed: busy ? null : () => _reject(id, name),
                  ),
              ],
            ),
            if (number.isEmpty && status != 'admin_approved') ...[
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, size: 18, color: _noteColor(theme)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      tr(
                        'ডাক্তারের BMDC নম্বরের অপেক্ষায়। নম্বর দিলে অনুমোদন করা যাবে।',
                        'Waiting for doctor to submit BMDC number. Approve unlocks after that.',
                      ),
                      key: ValueKey('doctor-waiting-$id'),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: _noteColor(theme),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  static Color _noteColor(ThemeData theme) =>
      theme.brightness == Brightness.dark
          ? const Color(0xFFFCD34D)
          : AppColors.amberWarmDark;

  Widget _detail(IconData icon, String label, String value) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.tealTintOn(context).withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: AppColors.mutedOn(context)),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.mutedOn(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            value.isEmpty ? tr('দেওয়া হয়নি', 'Not provided') : value,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: value.isEmpty
                  ? AppColors.mutedOn(context)
                  : AppColors.inkOn(context),
              fontWeight: value.isEmpty ? FontWeight.w400 : FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _decision({
    required Key key,
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback? onPressed,
  }) =>
      FilledButton(
        key: key,
        style: FilledButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          minimumSize: const Size(140, 48),
        ),
        onPressed: onPressed,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20),
            const SizedBox(width: 8),
            Text(label),
          ],
        ),
      );
}

/// Asks why, so that the doctor knows what to correct.
class _RejectDialog extends StatefulWidget {
  final String name;

  const _RejectDialog({required this.name});

  @override
  State<_RejectDialog> createState() => _RejectDialogState();
}

class _RejectDialogState extends State<_RejectDialog> {
  static const _reasons = [
    ('BMDC নম্বর ভুল বা পাওয়া যায়নি', 'BMDC number is wrong or not found'),
    ('তথ্য অসম্পূর্ণ', 'Details are incomplete'),
    ('চেম্বারের ঠিকানা স্পষ্ট নয়', 'Chamber address is not clear'),
  ];
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _reason.text.trim();
    // A ready-made reason goes out in both languages.
    for (final (bn, en) in _reasons) {
      if (text == tr(bn, en)) return Navigator.pop(context, '$bn / $en');
    }
    Navigator.pop(context, text);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(
          tr('প্রত্যাখ্যান: ${widget.name}', 'Reject: ${widget.name}'),
        ),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(
                    'কারণ বেছে নিন বা লিখুন। ডাক্তার এটি দেখতে পাবেন।',
                    'Choose or type a reason. The doctor will see it.',
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (bn, en) in _reasons)
                      ActionChip(
                        label: Text(tr(bn, en)),
                        onPressed: () =>
                            setState(() => _reason.text = tr(bn, en)),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const ValueKey('doctor-reject-reason'),
                  controller: _reason,
                  maxLength: 200,
                  maxLines: 3,
                  minLines: 1,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(labelText: tr('কারণ', 'Reason')),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(tr('বাতিল', 'Cancel')),
          ),
          FilledButton(
            key: const ValueKey('doctor-reject-confirm'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFC81E1E),
              foregroundColor: Colors.white,
            ),
            onPressed: _reason.text.trim().isEmpty ? null : _submit,
            child: Text(tr('প্রত্যাখ্যান', 'Reject')),
          ),
        ],
      );
}
