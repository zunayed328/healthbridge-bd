import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';

import '../../core/services/admin_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/list_state.dart';
import '../../shared/localization/tr.dart';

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
        ? tr('সন্দেহজনক হিসেবে চিহ্নিত করুন', 'Mark as suspicious')
        : tr('প্রতিবেদন বাতিল করুন', 'Dismiss report');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(decision),
        content: Text(
          tr('বারকোড ${report.barcode} প্রতিবেদনে এই সিদ্ধান্ত প্রয়োগ করবেন?',
              'Apply this decision to the report for barcode ${report.barcode}?'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('ফিরে যান', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr('নিশ্চিত', 'Confirm')),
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
        SnackBar(
            content: Text(tr('পর্যালোচনার সিদ্ধান্ত সংরক্ষিত হয়েছে',
                'The decision was saved'))),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                tr('সিদ্ধান্ত সংরক্ষণ হয়নি', 'The decision was not saved'))),
      );
    } finally {
      if (mounted) setState(() => _reviewingId = null);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          leading: const HealthBridgeBackButton(),
          title: Text(tr('প্রতিবেদন পর্যালোচনা', 'Report review')),
          actions: [
            IconButton(
              tooltip: tr('রিফ্রেশ', 'Refresh'),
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
          emptyMessage: tr('কোনো প্রতিবেদন নেই', 'No reports'),
          child: ListView(
            key: const ValueKey('admin-reports-screen'),
            padding: const EdgeInsets.all(12),
            children: [
              const _SampleDataNotice(),
              for (final report in _reports) _reportCard(report),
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
                    report.medicineName ??
                        tr('নাম উল্লেখ নেই', 'Name not provided'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                if (report.isReviewed)
                  Chip(
                    label: Text(
                      report.isMarkedSuspicious
                          ? tr('সন্দেহজনক', 'Marked')
                          : tr('বাতিল', 'Dismissed'),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(tr('বারকোড: ${report.barcode}', 'Barcode: ${report.barcode}')),
            Text(tr('কারণ: ${report.reason}', 'Reason: ${report.reason}')),
            if (report.description?.isNotEmpty == true)
              Text(tr('বিবরণ: ${report.description}',
                  'Description: ${report.description}')),
            if (report.pharmacyName?.isNotEmpty == true)
              Text(tr('প্রতিবেদনে উল্লিখিত ফার্মেসি: ${report.pharmacyName}',
                  'Pharmacy named in the report: ${report.pharmacyName}')),
            if (report.locationArea?.isNotEmpty == true)
              Text(tr('প্রতিবেদনে উল্লিখিত এলাকা: ${report.locationArea}',
                  'Area named in the report: ${report.locationArea}')),
            const SizedBox(height: 8),
            Text(
              tr('রিপোর্টের সময়: ${report.createdAt.toLocal().toString().split('.').first}',
                  'Reported: ${report.createdAt.toLocal().toString().split('.').first}'),
              style: TextStyle(color: AppColors.mutedOn(context)),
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
                    label: Text(tr('সন্দেহজনক চিহ্নিত', 'Mark suspicious')),
                  ),
                  TextButton(
                    onPressed: isReviewing
                        ? null
                        : () => _review(report, markSuspicious: false),
                    child: Text(tr('বাতিল', 'Dismiss')),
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
  Widget build(BuildContext context) => Card(
        color: AppColors.warningOn(context),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            tr('প্রশাসনিক পর্যালোচনা প্রতিবেদন সাজায়; এটি ওষুধের সত্যতা যাচাই করে না।',
                'An admin review sorts the reports; it does not prove whether a medicine is genuine.'),
            textAlign: TextAlign.center,
          ),
        ),
      );
}
