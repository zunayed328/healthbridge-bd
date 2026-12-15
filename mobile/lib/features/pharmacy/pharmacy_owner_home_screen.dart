import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';

import '../../core/services/demo_service.dart';
import '../../core/utils/api_error_message.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/list_state.dart';

class PharmacyOwnerHomeScreen extends StatefulWidget {
  final DemoService? service;

  const PharmacyOwnerHomeScreen({
    super.key,
    this.service,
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
      final isNotFound = (error is DioException &&
              error.response?.statusCode == 404) ||
          error.toString().toLowerCase().contains('no pharmacy is assigned');
      setState(() {
        if (isNotFound) {
          _dashboard = null;
          _error = null;
        } else {
          _error = ApiErrorMessage.clean(
            error,
            fallback: 'ড্যাশবোর্ড লোড করা যায়নি · Could not load dashboard',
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
    final lastCommand = _dashboard?['last_mock_command'] as Map? ?? const {};
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: const Text('ফার্মেসি হোম / Pharmacy home'),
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
        isEmpty: !_loading &&
            _error == null &&
            !(pharmacy is Map && today is Map),
        onRetry: _load,
        emptyMessage:
            'কোনো ফার্মেসি প্রোফাইল নেই · No pharmacy profile yet',
        child: pharmacy is Map && today is Map
            ? ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.local_pharmacy_outlined,
                            color: AppColors.primary,
                            size: 36,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            pharmacy['name']?.toString() ?? 'Pharmacy',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const Text('নমুনা ডেটা · Sample data'),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              _counter('ভিউ / Views', today['views']),
                              _counter(
                                  'অনুসন্ধান / Searches', today['searches']),
                              _counter('অর্ডার / Orders', today['orders']),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [_counter('SOS', today['sos'])],
                          ),
                          const Divider(),
                          Text(
                            'Mock WhatsApp · Mock: '
                            '${lastCommand['command'] ?? 'No commands recorded'}',
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Center(
                    child: Text(
                      'BUBT capstone prototype',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                ],
              )
            : const SizedBox.shrink(),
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
