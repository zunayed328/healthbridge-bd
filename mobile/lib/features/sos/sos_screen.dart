import 'dart:async';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/services/demo_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/list_state.dart';
import 'blood_request_screen.dart';

class SosScreen extends StatefulWidget {
  final DemoService? service;

  const SosScreen({super.key, this.service});

  @override
  State<SosScreen> createState() => _SosScreenState();
}

class _SosScreenState extends State<SosScreen> {
  late final DemoService _service = widget.service ?? DemoService();
  Timer? _timer;
  List<dynamic> _alerts = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _load());
  }

  Future<void> _load() async {
    try {
      final response = await _service.getSos();
      if (!mounted) return;
      setState(() {
        _alerts = response['alerts'] as List<dynamic>? ?? [];
        _error = null;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'SOS প্রতিক্রিয়া লোড করা যায়নি';
        _loading = false;
      });
    }
  }

  Future<void> _createAlert() async {
    try {
      await _service.createSos('জরুরি সহায়তা প্রয়োজন');
      await _load();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('SOS অ্যালার্ট তৈরি হয়নি')),
      );
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('জরুরি SOS')),
      body: Column(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Chip(label: Text('নমুনা ডেটা · Sample data')),
            ),
          ),
          Card(
            margin: const EdgeInsets.all(16),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'জরুরি সহায়তা / Emergency help',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: _createAlert,
                    style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.danger,
                        foregroundColor: Colors.white),
                    icon: const Icon(Icons.emergency),
                    label: const Text('SOS অ্যালার্ট পাঠান'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await launchUrl(Uri(scheme: 'tel', path: '999'));
                    },
                    icon: const Icon(Icons.phone),
                    label: const Text('Call 999'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const BloodRequestScreen()),
                    ),
                    child: const Text('রক্তের অনুরোধ / Blood request'),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListStateView(
              loading: _loading,
              error: _error,
              isEmpty: !_loading && _error == null && _alerts.isEmpty,
              onRetry: _load,
              emptyMessage: 'কোন SOS অ্যালার্ট নেই',
              child: ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: _alerts.length,
                itemBuilder: (_, index) {
                  final alert =
                      Map<String, dynamic>.from(_alerts[index] as Map);
                  final responses = alert['responses'] as List<dynamic>? ?? [];
                  return Card(
                    child: ListTile(
                      title: Text(alert['message']?.toString() ?? 'SOS'),
                      subtitle: Text(
                          'Status: ${alert['status']}\n${responses.length} নমুনা ফার্মেসি প্রতিক্রিয়া'),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
