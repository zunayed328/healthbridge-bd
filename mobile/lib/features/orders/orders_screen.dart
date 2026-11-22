import 'package:flutter/material.dart';
import '../../core/services/demo_service.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  final _service = DemoService();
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
      appBar: AppBar(title: const Text('ওষুধ অর্ডার')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!),
                      TextButton(
                          onPressed: _load,
                          child: const Text('আবার চেষ্টা করুন')),
                    ],
                  ),
                )
              : _orders.isEmpty
                  ? const Center(child: Text('কোন অর্ডার নেই'))
                  : ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: _orders.length,
                      itemBuilder: (_, index) {
                        final order = _orders[index];
                        final items = order['items'] as List<dynamic>? ?? [];
                        return Card(
                          child: ListTile(
                            title: Text('Demo Order · ৳${order['total']}'),
                            subtitle: Text(
                                'Status: ${order['status']}\n${order['notice']}\n${items.length} item(s)'),
                          ),
                        );
                      },
                    ),
    );
  }
}
