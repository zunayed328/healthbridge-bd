import 'package:flutter/material.dart';

import '../../core/services/admin_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/glass_components.dart';
import '../../shared/widgets/list_state.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/localization/tr.dart';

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
    final theme = Theme.of(context);
    final stats = _stats;
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Text(tr('অ্যাডমিন ওভারভিউ', 'Admin overview')),
        actions: [
          IconButton(
            tooltip: tr('রিফ্রেশ', 'Refresh'),
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: ResponsivePageContainer(
        child: ListStateView(
          loading: _loading,
          error: _error,
          isEmpty: stats == null,
          onRetry: _load,
          emptyMessage: tr('কোনো সারাংশ পাওয়া যায়নি', 'No summary available'),
          child: stats == null
              ? const SizedBox.shrink()
              : ListView(
                  key: const ValueKey('admin-overview-screen'),
                  padding: const EdgeInsets.all(16),
                  children: [
                    LiquidWaveHeader(
                      borderRadius: 22,
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.20),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.admin_panel_settings_outlined,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tr('হেলথব্রিজ বিডি অ্যাডমিন', 'HealthBridge BD Admin'),
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  tr('${stats.totalPharmacies} ফার্মেসি · ${stats.medicineCatalogCount} ওষুধ', '${stats.totalPharmacies} pharmacies · ${stats.medicineCatalogCount} medicines'),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: Colors.white.withValues(alpha: 0.88),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          StatusPillBadge.pending(
                            label: tr('${stats.pendingReview}টি বাকি', '${stats.pendingReview} pending'),
                            compact: true,
                            foregroundColor: Colors.white,
                            backgroundColor:
                                Colors.white.withValues(alpha: 0.18),
                            borderColor: Colors.white.withValues(alpha: 0.35),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    const _SampleDataNotice(),
                    const SizedBox(height: 14),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final width = (constraints.maxWidth - 10) / 2;
                        return Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            _MetricCard(
                              width: width,
                              label: tr('মোট প্রতিবেদন', 'Reports'),
                              value: stats.totalSuspiciousReports,
                              icon: Icons.flag_outlined,
                              badge: StatusPillBadge.pending(
                                label: tr('প্রতিবেদন', 'Reports'),
                                compact: true,
                              ),
                            ),
                            _MetricCard(
                              width: width,
                              label: tr('পর্যালোচনা বাকি', 'Pending review'),
                              value: stats.pendingReview,
                              icon: Icons.pending_actions_rounded,
                              badge: StatusPillBadge.pending(
                                label: tr('অপেক্ষমাণ', 'Pending'),
                                compact: true,
                              ),
                            ),
                            _MetricCard(
                              width: width,
                              label:
                                  tr('সন্দেহজনক হিসেবে চিহ্নিত', 'Admin-marked'),
                              value: stats.confirmedReports,
                              icon: Icons.report_gmailerrorred_outlined,
                              badge: StatusPillBadge.emergency(
                                label: tr('চিহ্নিত', 'Flagged'),
                                compact: true,
                              ),
                            ),
                            _MetricCard(
                              width: width,
                              label: tr('ওষুধ ক্যাটালগ', 'Catalog entries'),
                              value: stats.medicineCatalogCount,
                              icon: Icons.medication_outlined,
                              badge: StatusPillBadge.verified(
                                label: tr('তালিকা', 'Listed'),
                                compact: true,
                              ),
                            ),
                            _MetricCard(
                              width: width,
                              label: tr('ফার্মেসি', 'Pharmacies'),
                              value: stats.totalPharmacies,
                              icon: Icons.local_pharmacy_outlined,
                              badge: StatusPillBadge.inStock(
                                label: tr('সক্রিয়', 'Active'),
                                compact: true,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    GlassCard(
                      padding: const EdgeInsets.all(16),
                      borderRadius: 18,
                      child: Text(
                        serverText(stats.source),
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _SampleDataNotice extends StatelessWidget {
  const _SampleDataNotice();

  @override
  Widget build(BuildContext context) => GlassNotificationBanner.warning(
        message: tr('প্রশাসনিক পর্যালোচনা কোনো বাহ্যিক নিয়ন্ত্রক সংস্থার যাচাই নয়।', 'An admin review is not a check by an outside regulator.'),
      );
}

class _MetricCard extends StatelessWidget {
  final double width;
  final String label;
  final int value;
  final IconData icon;
  final StatusPillBadge badge;

  const _MetricCard({
    required this.width,
    required this.label,
    required this.value,
    required this.icon,
    required this.badge,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: width,
      child: GlassCard(
        padding: const EdgeInsets.all(14),
        borderRadius: 18,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: AppColors.tealTintOn(context),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: AppColors.accentOn(context), size: 19),
                ),
                const Spacer(),
                badge,
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '$value',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(label, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
