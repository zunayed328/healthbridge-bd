import 'package:flutter/material.dart';
import '../../core/services/demo_service.dart';
import '../../shared/widgets/list_state.dart';
import '../../shared/widgets/glass_components.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/localization/app_strings.dart';
import '../../shared/localization/tr.dart';

class OrdersScreen extends StatefulWidget {
  final DemoService? service;

  const OrdersScreen({super.key, this.service});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  late final _service = widget.service ?? DemoService();
  List<Map<String, dynamic>> _orders = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    DemoService.orderRevision.addListener(_onOrdersChanged);
    _load();
  }

  void _onOrdersChanged() {
    if (mounted) _load();
  }

  @override
  void dispose() {
    DemoService.orderRevision.removeListener(_onOrdersChanged);
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final orders = await _service.getOrders();
      if (!mounted) return;
      setState(() => _orders = orders);
    } catch (_) {
      if (!mounted) return;
      setState(
          () => _error = tr('অর্ডার লোড করা যায়নি', 'Could not load orders'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Text(AppStrings.text(context, 'orders.title')),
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
          isEmpty: !_loading && _error == null && _orders.isEmpty,
          onRetry: _load,
          emptyMessage: tr('কোন অর্ডার নেই', 'No orders'),
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(14),
              itemCount: _orders.length,
              itemBuilder: (_, index) {
                final order = _orders[index];
                final items = order['items'] as List<dynamic>? ?? [];
                final status = order['status']?.toString() ?? 'placed';
                final paymentStatus =
                    order['payment_status']?.toString() ?? 'unpaid';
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
                                tr('অর্ডার · ৳${order['total']}',
                                    'Order · ৳${order['total']}'),
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                            ),
                            StatusPillBadge.fromStatus(
                              status,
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
                        Text(
                          tr('অবস্থা: ${statusText(status)} · পেমেন্ট: ${statusText(paymentStatus)}\n${items.length}টি আইটেম',
                              'Status: ${statusText(status)} · Payment: ${statusText(paymentStatus)}\n${items.length} item(s)'),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
