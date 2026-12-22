import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';

import '../../core/services/demo_service.dart';
import '../../core/services/inventory_service.dart';
import '../../core/utils/api_error_message.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/list_state.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/widgets/service_tile.dart';
import '../../shared/localization/tr.dart';

class PharmacyOwnerHomeScreen extends StatefulWidget {
  final DemoService? service;

  /// Opens another tab of the pharmacy workspace.
  final ValueChanged<int>? onOpenTab;

  /// Opens the stock tab with one group selected.
  final ValueChanged<String>? onOpenStock;
  final VoidCallback? onAddMedicine;

  const PharmacyOwnerHomeScreen({
    super.key,
    this.service,
    this.onOpenTab,
    this.onOpenStock,
    this.onAddMedicine,
  });

  @override
  State<PharmacyOwnerHomeScreen> createState() =>
      _PharmacyOwnerHomeScreenState();
}

class _PharmacyOwnerHomeScreenState extends State<PharmacyOwnerHomeScreen> {
  late final DemoService _service = widget.service ?? DemoService();
  Map<String, dynamic>? _dashboard;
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
      final result = await _service.getPharmacyOwnerDashboard();
      if (!mounted) return;
      setState(() {
        _dashboard = result;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      final isNotFound = ApiErrorMessage.isMissingPharmacy(error);
      setState(() {
        if (isNotFound) {
          _dashboard = null;
          _error = null;
        } else {
          _error = ApiErrorMessage.clean(
            error,
            fallback: tr('ড্যাশবোর্ড লোড করা যায়নি', 'Could not load dashboard'),
          );
        }
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final pharmacy = _dashboard?['pharmacy'];
    final today = _dashboard?['today'];
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Text(tr('ফার্মেসি হোম', 'Pharmacy home')),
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
        isEmpty: !_loading &&
            _error == null &&
            !(pharmacy is Map && today is Map),
        onRetry: _load,
        emptyMessage:
            tr('কোনো ফার্মেসি প্রোফাইল নেই', 'No pharmacy profile yet'),
        child: pharmacy is Map && today is Map
            ? _content(pharmacy, today)
            : const SizedBox.shrink(),
      ),
    );
  }

  Widget _content(Map pharmacy, Map today) {
    final theme = Theme.of(context);
    final rows = (_dashboard?['inventory'] as List? ?? [])
        .whereType<Map>()
        .map((row) => StockStatus.groupOf(Map<String, dynamic>.from(row)))
        .toList();
    int count(String group) => rows.where((row) => row == group).length;
    return ResponsivePageContainer(
      child: ListView(
        key: const ValueKey('pharmacy-owner-home'),
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: AppColors.primaryTeal.withValues(alpha: 0.16),
                child: Icon(
                  Icons.local_pharmacy_rounded,
                  color: AppColors.accentOn(context),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  serverText(pharmacy['name'] ?? tr('ফার্মেসি', 'Pharmacy')),
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _heading(tr('আমার ওষুধ', 'My medicines')),
          _grid(
            minTileWidth: 210,
            height: 128,
            children: [
              _kpi(
                'all',
                StockStatus.ownerLabel('all'),
                rows.length,
                Icons.inventory_2_rounded,
                const Color(0xFF2563EB),
              ),
              _kpi(
                StockStatus.inStock,
                StockStatus.ownerLabel(StockStatus.inStock),
                count(StockStatus.inStock),
                Icons.check_circle_rounded,
                const Color(0xFF16A34A),
              ),
              _kpi(
                StockStatus.lowStock,
                StockStatus.ownerLabel(StockStatus.lowStock),
                count(StockStatus.lowStock),
                Icons.warning_amber_rounded,
                const Color(0xFFD97706),
              ),
              _kpi(
                StockStatus.outOfStock,
                StockStatus.ownerLabel(StockStatus.outOfStock),
                count(StockStatus.outOfStock),
                Icons.cancel_rounded,
                const Color(0xFFDC2626),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _heading(tr('দ্রুত কাজ', 'Quick actions')),
          _grid(
            minTileWidth: 130,
            height: 118,
            children: [
              ServiceTile(
                key: const ValueKey('owner-action-add'),
                label: tr('ওষুধ যোগ করুন', 'Add medicine'),
                icon: Icons.add_box_rounded,
                color: const Color(0xFF0D9488),
                onTap: () => widget.onAddMedicine?.call(),
              ),
              ServiceTile(
                key: const ValueKey('owner-action-orders'),
                label: tr('অর্ডার দেখুন', 'View orders'),
                icon: Icons.receipt_long_rounded,
                color: const Color(0xFF4F46E5),
                onTap: () => widget.onOpenTab?.call(2),
              ),
              ServiceTile(
                key: const ValueKey('owner-action-sos'),
                label: tr('SOS অনুরোধ', 'SOS requests'),
                icon: Icons.emergency_rounded,
                color: const Color(0xFFDC2626),
                onTap: () => widget.onOpenTab?.call(3),
              ),
              ServiceTile(
                key: const ValueKey('owner-action-settings'),
                label: tr('প্রোফাইল ও সেটিংস', 'Profile and settings'),
                icon: Icons.settings_rounded,
                color: const Color(0xFF475569),
                onTap: () => widget.onOpenTab?.call(4),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _heading(tr('আজকের কার্যক্রম', 'Today')),
          GlassCard(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
            borderRadius: 18,
            child: Row(
              children: [
                _counter(tr('ভিউ', 'Views'), today['views']),
                _counter(tr('অনুসন্ধান', 'Searches'), today['searches']),
                _counter(tr('অর্ডার', 'Orders'), today['orders']),
                _counter('SOS', today['sos']),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _heading(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(
          text,
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
      );

  /// Two columns on a phone, up to one row on a wide screen.
  Widget _grid({
    required double minTileWidth,
    required double height,
    required List<Widget> children,
  }) =>
      LayoutBuilder(
        builder: (context, constraints) => GridView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: (constraints.maxWidth / minTileWidth)
                .floor()
                .clamp(2, children.length),
            mainAxisExtent: height,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
          ),
          children: children,
        ),
      );

  Widget _kpi(
    String group,
    String label,
    int value,
    IconData icon,
    Color color,
  ) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Material(
      color: Color.alphaBlend(
        color.withValues(alpha: isDark ? 0.26 : 0.14),
        isDark ? AppColors.darkSurface : Colors.white,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: color.withValues(alpha: isDark ? 0.55 : 0.32)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('owner-kpi-$group'),
        onTap: () => widget.onOpenStock?.call(group),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '$value',
                    style: theme.textTheme.headlineLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.inkOn(context),
                    ),
                  ),
                  Icon(
                    icon,
                    size: 32,
                    color: isDark ? Color.lerp(color, Colors.white, 0.3) : color,
                  ),
                ],
              ),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.inkOn(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _counter(String label, dynamic value) => Expanded(
        child: Column(
          children: [
            Text(
              '${value ?? 0}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(label, textAlign: TextAlign.center),
          ],
        ),
      );
}
