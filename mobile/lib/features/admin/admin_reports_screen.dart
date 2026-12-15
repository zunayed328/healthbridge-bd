import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';

import '../../core/services/admin_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/list_state.dart';

class AdminReportsScreen extends StatefulWidget {
  final AdminService? service;

  const AdminReportsScreen({super.key, this.service});

  @override
  State<AdminReportsScreen> createState() => _AdminReportsScreenState();
}

class _AdminReportsScreenState extends State<AdminReportsScreen> {
  late final AdminService _service = widget.service ?? AdminService();
  List<AdminSuspiciousReport> _reports = [];
  bool _loading = true;
  String? _error;
  String? _reviewingId;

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
      final reports = await _service.getSuspiciousReports();
      if (!mounted) return;
      setState(() => _reports = reports);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _review(
    AdminSuspiciousReport report, {
    required bool markSuspicious,
  }) async {
    final decision = markSuspicious
        ? 'সন্দেহজনক হিসেবে চিহ্নিত করুন / Mark as suspicious'
        : 'প্রতিবেদন বাতিল করুন / Dismiss report';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(decision),
        content: Text(
          'বারকোড ${report.barcode} প্রতিবেদনে এই সিদ্ধান্ত প্রয়োগ করবেন?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('ফিরে যান / Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('নিশ্চিত / Confirm'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _reviewingId = report.id);
    try {
      await _service.reviewReport(
        report.id,
        markSuspicious: markSuspicious,
      );
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('পর্যালোচনার সিদ্ধান্ত সংরক্ষিত হয়েছে')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('সিদ্ধান্ত সংরক্ষণ হয়নি: $error')),
      );
    } finally {
      if (mounted) setState(() => _reviewingId = null);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          leading: const HealthBridgeBackButton(),
          title: const Text('প্রতিবেদন পর্যালোচনা / Report review'),
          actions: [
            IconButton(
              tooltip: 'রিফ্রেশ / Refresh',
              onPressed: _load,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: ListStateView(
          loading: _loading,
          error: _error,
          isEmpty: _reports.isEmpty,
          onRetry: _load,
          emptyMessage: 'কোনো প্রতিবেদন নেই / No reports',
          child: ListView(
            key: const ValueKey('admin-reports-screen'),
            padding: const EdgeInsets.all(12),
            children: [
              const _SampleDataNotice(),
              for (final report in _reports) _reportCard(report),
              const SizedBox(height: 8),
              const Center(
                child: Text(
                  'BUBT capstone prototype',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _reportCard(AdminSuspiciousReport report) {
    final isReviewing = _reviewingId == report.id;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.flag_outlined, color: AppColors.warning),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    report.medicineName ?? 'নাম উল্লেখ নেই / Name not provided',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                if (report.isReviewed)
                  Chip(
                    label: Text(
                      report.isMarkedSuspicious
                          ? 'সন্দেহজনক / Marked'
                          : 'বাতিল / Dismissed',
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text('বারকোড / Barcode: ${report.barcode}'),
            Text('কারণ / Reason: ${report.reason}'),
            if (report.description?.isNotEmpty == true)
              Text('বিবরণ / Description: ${report.description}'),
            if (report.pharmacyName?.isNotEmpty == true)
              Text('প্রতিবেদনে উল্লিখিত ফার্মেসি: ${report.pharmacyName}'),
            if (report.locationArea?.isNotEmpty == true)
              Text('প্রতিবেদনে উল্লিখিত এলাকা: ${report.locationArea}'),
            const SizedBox(height: 8),
            Text(
              'রিপোর্টের সময় / Reported: '
              '${report.createdAt.toLocal().toString().split('.').first}',
              style: const TextStyle(color: AppColors.textSecondary),
            ),
            if (!report.isReviewed) ...[
              const Divider(),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  OutlinedButton.icon(
                    onPressed: isReviewing
                        ? null
                        : () => _review(report, markSuspicious: true),
                    icon: const Icon(Icons.report_outlined),
                    label: const Text('সন্দেহজনক চিহ্নিত / Mark suspicious'),
                  ),
                  TextButton(
                    onPressed: isReviewing
                        ? null
                        : () => _review(report, markSuspicious: false),
                    child: const Text('বাতিল / Dismiss'),
                  ),
                  if (isReviewing)
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SampleDataNotice extends StatelessWidget {
  const _SampleDataNotice();

  @override
  Widget build(BuildContext context) => const Card(
        color: AppColors.warningLight,
        child: Padding(
          padding: EdgeInsets.all(12),
          child: Text(
            'নমুনা ডেটা · Sample data. প্রশাসনিক পর্যালোচনা প্রতিবেদন '
            'সাজায়; এটি ওষুধের সত্যতা যাচাই করে না.',
            textAlign: TextAlign.center,
          ),
        ),
      );
}
