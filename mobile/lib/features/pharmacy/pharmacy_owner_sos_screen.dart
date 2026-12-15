import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/services/demo_service.dart';
import '../../core/utils/api_error_message.dart';
import '../../shared/widgets/list_state.dart';

class PharmacyOwnerSosScreen extends StatefulWidget {
  final DemoService? service;

  const PharmacyOwnerSosScreen({super.key, this.service});

  @override
  State<PharmacyOwnerSosScreen> createState() => _PharmacyOwnerSosScreenState();
}

class _PharmacyOwnerSosScreenState extends State<PharmacyOwnerSosScreen> {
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
          _dashboard = {'incoming_sos': [], 'incoming_blood': []};
          _error = null;
        } else {
          _error = ApiErrorMessage.clean(
            error,
            fallback: 'SOS তথ্য লোড করা যায়নি · Could not load SOS requests',
          );
        }
        _loading = false;
      });
    }
  }

  Future<void> _acceptSos(String id) async {
    try {
      await _service.acceptOwnerSos(id);
      await _load();
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _acceptBlood(Map<String, dynamic> request) async {
    final contact = _dashboard?['owner_contact'];
    if (contact is! Map ||
        contact['name'] == null ||
        contact['phone'] == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('আগে ফার্মেসির ফোন দিন · Set a pharmacy phone first'),
        ),
      );
      return;
    }
    try {
      await _service.acceptOwnerBlood(
        request['id'].toString(),
        donorName: contact['name'].toString(),
        donorPhone: contact['phone'].toString(),
      );
      await _load();
    } catch (error) {
      _showError(error);
    }
  }

  void _showError(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sos = (_dashboard?['incoming_sos'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final blood = (_dashboard?['incoming_blood'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: const Text('SOS ও রক্ত / SOS and blood'),
      ),
      body: ListStateView(
        loading: _loading,
        error: _error,
        isEmpty: false,
        onRetry: _load,
        emptyMessage: '',
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            const Chip(label: Text('নমুনা ডেটা · Sample data')),
            OutlinedButton.icon(
              onPressed: () async {
                await launchUrl(Uri(scheme: 'tel', path: '999'));
              },
              icon: const Icon(Icons.phone),
              label: const Text('জরুরি কল / Call 999'),
            ),
            Text('জরুরি SOS / Incoming SOS',
                style: Theme.of(context).textTheme.titleMedium),
            if (sos.isEmpty)
              const Card(
                child: ListTile(title: Text('কোনো SOS নেই · No SOS requests')),
              ),
            for (final request in sos)
              Card(
                child: ListTile(
                  title: Text(request['message']?.toString() ?? 'SOS'),
                  trailing: TextButton(
                    onPressed: () => _acceptSos(request['id'].toString()),
                    child: const Text('গ্রহণ / Accept'),
                  ),
                ),
              ),
            const SizedBox(height: 12),
            Text('রক্তের অনুরোধ / Blood requests',
                style: Theme.of(context).textTheme.titleMedium),
            if (blood.isEmpty)
              const Card(
                child: ListTile(
                  title: Text('কোনো অনুরোধ নেই · No blood requests'),
                ),
              ),
            for (final request in blood)
              Card(
                child: ListTile(
                  title: Text(
                    '${request['blood_group']} · ${request['location']}',
                  ),
                  subtitle: Text(
                    '${request['urgency']} · ${request['units_needed']} unit(s)',
                  ),
                  trailing: TextButton(
                    onPressed: () => _acceptBlood(request),
                    child: const Text('গ্রহণ / Accept'),
                  ),
                ),
              ),
            const SizedBox(height: 16),
            const Center(child: Text('BUBT capstone prototype')),
          ],
        ),
      ),
    );
  }
}
