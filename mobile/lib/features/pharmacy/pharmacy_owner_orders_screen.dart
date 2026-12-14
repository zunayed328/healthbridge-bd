import 'package:flutter/material.dart';

import '../../core/services/demo_service.dart';
import '../../shared/widgets/list_state.dart';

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
      setState(() {
        _error = error.toString().replaceFirst('Exception: ', '');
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('অর্ডার / Pharmacy orders'),
        actions: [
          IconButton(
            tooltip: 'রিফ্রেশ / Refresh',
            onPressed: _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Chip(
                label: Text(
                  'পেমেন্ট নিশ্চিত না হওয়া পর্যন্ত পূরণ নয় · '
                  'Fulfil only after payment is confirmed',
                ),
              ),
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
                  final items = order['items'] as List<dynamic>? ?? [];
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '৳${order['total'] ?? 0} · ${_statusLabel(status)}',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text('Payment: $paymentStatus'),
                          const SizedBox(height: 4),
                          Text(
                            items
                                .map((item) =>
                                    '${item['name'] ?? 'Medicine'} × ${item['quantity'] ?? 1}')
                                .join(', '),
                          ),
                          if (order['created_at'] != null)
                            Text(order['created_at'].toString()),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            children: [
                              if (status == 'placed' || status == 'accepted')
                                OutlinedButton(
                                  onPressed: () => _setStatus(id, 'rejected'),
                                  child: const Text('প্রত্যাখ্যান / Reject'),
                                ),
                              if (status == 'placed' && paymentStatus == 'paid')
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
                                  onPressed: () => _setStatus(id, 'delivered'),
                                  child: const Text('ডেলিভার / Mark delivered'),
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
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text('BUBT capstone prototype'),
          ),
        ],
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
