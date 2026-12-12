import 'package:flutter/material.dart';

import '../../core/services/admin_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/list_state.dart';

class AdminDashboardScreen extends StatefulWidget {
  final AdminService? service;

  const AdminDashboardScreen({super.key, this.service});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  late final AdminService _service = widget.service ?? AdminService();
  AdminStats? _stats;
  bool _loading = true;
  String? _error;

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
      final stats = await _service.getStats();
      if (!mounted) return;
      setState(() => _stats = stats);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final stats = _stats;
    return Scaffold(
      appBar: AppBar(
        title: const Text('অ্যাডমিন ওভারভিউ / Admin overview'),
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
        isEmpty: stats == null,
        onRetry: _load,
        emptyMessage: 'কোনো সারাংশ পাওয়া যায়নি / No summary available',
        child: stats == null
            ? const SizedBox.shrink()
            : ListView(
                key: const ValueKey('admin-overview-screen'),
                padding: const EdgeInsets.all(16),
                children: [
                  const _SampleDataNotice(),
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final width = (constraints.maxWidth - 10) / 2;
                      return Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          _MetricCard(
                            width: width,
                            label: 'মোট প্রতিবেদন / Reports',
                            value: stats.totalSuspiciousReports,
                            icon: Icons.flag_outlined,
                          ),
                          _MetricCard(
                            width: width,
                            label: 'পর্যালোচনা বাকি / Pending review',
                            value: stats.pendingReview,
                            icon: Icons.pending_actions,
                          ),
                          _MetricCard(
                            width: width,
                            label: 'সন্দেহজনক হিসেবে চিহ্নিত / Admin-marked',
                            value: stats.confirmedReports,
                            icon: Icons.report_gmailerrorred_outlined,
                          ),
                          _MetricCard(
                            width: width,
                            label: 'ওষুধ ক্যাটালগ / Catalog entries',
                            value: stats.medicineCatalogCount,
                            icon: Icons.medication_outlined,
                          ),
                          _MetricCard(
                            width: width,
                            label: 'ফার্মেসি / Pharmacies',
                            value: stats.totalPharmacies,
                            icon: Icons.local_pharmacy_outlined,
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        stats.source,
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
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
            'নমুনা ডেটা · Sample data. প্রশাসনিক পর্যালোচনা কোনো বাহ্যিক '
            'নিয়ন্ত্রক সংস্থার যাচাই নয়.',
            textAlign: TextAlign.center,
          ),
        ),
      );
}

class _MetricCard extends StatelessWidget {
  final double width;
  final String label;
  final int value;
  final IconData icon;

  const _MetricCard({
    required this.width,
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: AppColors.primary),
                const SizedBox(height: 12),
                Text(
                  '$value',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 4),
                Text(label, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ),
      );
}
