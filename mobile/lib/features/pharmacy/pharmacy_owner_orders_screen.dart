import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../core/services/demo_service.dart';
import '../../core/utils/api_error_message.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/glass_components.dart';
import '../../shared/widgets/list_state.dart';
import '../../shared/widgets/responsive_layout.dart';

class PharmacyOwnerOrdersScreen extends StatefulWidget {
  final DemoService? service;

  const PharmacyOwnerOrdersScreen({super.key, this.service});

  @override
  State<PharmacyOwnerOrdersScreen> createState() =>
      _PharmacyOwnerOrdersScreenState();
}

class _PharmacyOwnerOrdersScreenState extends State<PharmacyOwnerOrdersScreen> {
  late final DemoService _service = widget.service ?? DemoService();
  List<Map<String, dynamic>> _orders = [];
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
      final orders = await _service.getPharmacyOwnerOrders();
      if (!mounted) return;
      setState(() {
        _orders = orders;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      final isNotFound = (error is DioException &&
              error.response?.statusCode == 404) ||
          error.toString().toLowerCase().contains('no pharmacy is assigned');
      setState(() {
        if (isNotFound) {
          _orders = [];
          _error = null;
        } else {
          _error = ApiErrorMessage.clean(
            error,
            fallback: 'অর্ডার লোড করা যায়নি · Could not load orders',
          );
        }
        _loading = false;
      });
    }
  }

  Future<void> _setStatus(String id, String status) async {
    try {
      await _service.updatePharmacyOwnerOrderStatus(id, status);
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  StatusPillType _pillType(String status) {
    switch (status) {
      case 'accepted':
      case 'ready':
        return StatusPillType.verified;
      case 'delivered':
        return StatusPillType.delivered;
      case 'rejected':
        return StatusPillType.emergency;
      default:
        return StatusPillType.pending;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final activeCount = _orders
        .where((o) =>
            o['status'] == 'placed' ||
            o['status'] == 'accepted' ||
            o['status'] == 'ready')
        .length;

    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: const Text('অর্ডার / Pharmacy orders'),
        actions: [
          IconButton(
            tooltip: 'রিফ্রেশ / Refresh',
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: ResponsivePageContainer(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
              child: LiquidWaveHeader(
                borderRadius: 20,
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.20),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.inventory_2_outlined,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${_orders.length} মোট অর্ডার · Total orders',
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '$activeCount সক্রিয় · Active queue',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: Colors.white.withValues(alpha: 0.88),
                            ),
                          ),
                        ],
                      ),
                    ),
                    StatusPillBadge.verified(
                      label: '$activeCount Active',
                      compact: true,
                      foregroundColor: Colors.white,
                      backgroundColor: Colors.white.withValues(alpha: 0.18),
                      borderColor: Colors.white.withValues(alpha: 0.35),
                    ),
                  ],
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(12, 4, 12, 6),
              child: GlassNotificationBanner.info(
                message: 'SSLCommerz অর্ডার পেমেন্ট নিশ্চিতের পর পূরণ করুন; COD-তে '
                    'পেমেন্ট সংগ্রহ করুন · Fulfil SSLCommerz after confirmation; '
                    'collect COD on handoff',
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
            ),
            Expanded(
              child: ListStateView(
                loading: _loading,
                error: _error,
                isEmpty: !_loading && _error == null && _orders.isEmpty,
                onRetry: _load,
                emptyMessage: 'কোনো অর্ডার নেই · No orders',
                child: ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _orders.length,
                  itemBuilder: (context, index) {
                    final order = _orders[index];
                    final id = order['id']?.toString() ?? '';
                    final status = order['status']?.toString() ?? 'placed';
                    final paymentStatus =
                        order['payment_status']?.toString() ?? 'unpaid';
                    final paymentMethod =
                        order['payment_method']?.toString() ?? 'sslcommerz';
                    final deliveryMethod =
                        order['delivery_method']?.toString() ?? 'delivery';
                    final isCod = paymentMethod == 'cod';
                    final items = order['items'] as List<dynamic>? ?? [];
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
                                    '৳${order['total'] ?? 0}',
                                    style:
                                        theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primaryTeal,
                                    ),
                                  ),
                                ),
                                StatusPillBadge(
                                  label: _statusLabel(status),
                                  type: _pillType(status),
                                  compact: true,
                                ),
                                const SizedBox(width: 6),
                                StatusPillBadge.fromStatus(
                                  paymentStatus,
                                  compact: true,
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text('Payment: $paymentStatus',
                                style: theme.textTheme.bodySmall),
                            Text(
                              '${deliveryMethod == 'pickup' ? 'Store Pickup' : 'Home Delivery'}'
                              ' · ${isCod ? 'Cash on delivery / pickup' : 'SSLCommerz'}',
                              style: theme.textTheme.bodySmall,
                            ),
                            if (order['delivery_address'] != null)
                              Text(
                                'Address: ${order['delivery_address']}',
                                style: theme.textTheme.bodySmall,
                              ),
                            const SizedBox(height: 4),
                            Text(
                              items
                                  .map((item) =>
                                      '${item['name'] ?? 'Medicine'} × ${item['quantity'] ?? 1}')
                                  .join(', '),
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            if (order['created_at'] != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  order['created_at'].toString(),
                                  style: theme.textTheme.labelSmall,
                                ),
                              ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                if (status == 'placed' || status == 'accepted')
                                  OutlinedButton(
                                    onPressed: () => _setStatus(id, 'rejected'),
                                    child: const Text('প্রত্যাখ্যান / Reject'),
                                  ),
                                if (status == 'placed' &&
                                    (paymentStatus == 'paid' || isCod))
                                  FilledButton(
                                    onPressed: () => _setStatus(id, 'accepted'),
                                    child: const Text('গ্রহণ / Accept'),
                                  ),
                                if (status == 'accepted')
                                  FilledButton(
                                    onPressed: () => _setStatus(id, 'ready'),
                                    child: const Text('প্রস্তুত / Mark ready'),
                                  ),
                                if (status == 'ready')
                                  FilledButton(
                                    onPressed: () =>
                                        _setStatus(id, 'delivered'),
                                    child: Text(
                                      deliveryMethod == 'pickup'
                                          ? 'সংগ্রহ হয়েছে / Mark collected'
                                          : 'ডেলিভার / Mark delivered',
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                'BUBT capstone prototype',
                style: theme.textTheme.labelSmall,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'placed':
        return 'নতুন / New';
      case 'accepted':
        return 'গৃহীত / Accepted';
      case 'ready':
        return 'প্রস্তুত / Ready';
      case 'delivered':
        return 'ডেলিভার্ড / Delivered';
      case 'rejected':
        return 'প্রত্যাখ্যাত / Rejected';
      default:
        return status;
    }
  }
}
