import 'package:flutter/material.dart';
import '../../core/services/demo_service.dart';
import '../../shared/widgets/list_state.dart';
import '../../shared/widgets/glass_components.dart';
import '../../shared/localization/app_strings.dart';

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
      setState(() => _error = 'অর্ডার লোড করা যায়নি');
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
      ),
      body: ListStateView(
        loading: _loading,
        error: _error,
        isEmpty: !_loading && _error == null && _orders.isEmpty,
        onRetry: _load,
        emptyMessage: 'কোন অর্ডার নেই',
        child: ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: _orders.length,
          itemBuilder: (_, index) {
            final order = _orders[index];
            final items = order['items'] as List<dynamic>? ?? [];
            return Card(
              child: ListTile(
                title: Text('Demo Order · ৳${order['total']}'),
                subtitle: Text(
                  'Status: ${order['status']} · '
                  'Payment: ${order['payment_status'] ?? 'unpaid'}\n'
                  '${order['notice']}\n'
                  '${items.length} item(s)',
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
