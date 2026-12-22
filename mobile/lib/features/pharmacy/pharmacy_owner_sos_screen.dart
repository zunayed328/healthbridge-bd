import 'dart:async';

import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/services/demo_service.dart';
import '../../core/utils/api_error_message.dart';
import '../../shared/widgets/list_state.dart';
import '../../shared/localization/tr.dart';
import '../sos/blood_request_screen.dart';
import '../sos/community_sos_section.dart';
import '../sos/emergency_helpers.dart';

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
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    // A new SOS appears by itself while this tab is on the screen.
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted && !_loading && Visibility.of(context)) _load(quiet: true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool quiet = false}) async {
    if (!quiet) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final result = await _service.getPharmacyOwnerDashboard();
      if (!mounted) return;
      setState(() {
        _dashboard = result;
        _error = null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || quiet) return;
      final isNotFound = ApiErrorMessage.isMissingPharmacy(error);
      setState(() {
        if (isNotFound) {
          _dashboard = {'incoming_sos': [], 'incoming_blood': []};
          _error = null;
        } else {
          _error = ApiErrorMessage.clean(
            error,
            fallback: tr('SOS তথ্য লোড করা যায়নি', 'Could not load SOS requests'),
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
        SnackBar(
          content: Text(tr('আগে ফার্মেসির ফোন দিন', 'Set a pharmacy phone first')),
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

  Widget _sosCard(Map<String, dynamic> request, {required bool accepted}) {
    final name = request['requester_name']?.toString() ?? '';
    final time = timeAgo(request['created_at']);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    writtenText(
                      name.isEmpty ? request['message'] ?? 'SOS' : name,
                    ),
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                sosStatusPill(request['status']),
              ],
            ),
            if (name.isNotEmpty) Text(writtenText(request['message'] ?? 'SOS')),
            Text(distanceText(request['distance_km'])),
            if (time.isNotEmpty) Text(time),
            if (!accepted && request['responder_name'] != null)
              Text(
                tr(
                  '${writtenText(request['responder_name'])} ইতিমধ্যে সাহায্য করছেন',
                  '${writtenText(request['responder_name'])} is already helping',
                ),
              ),
            if (accepted) Text(tr('আপনি গ্রহণ করেছেন', 'You accepted')),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (!accepted)
                  FilledButton.icon(
                    onPressed: () => _acceptSos(request['id'].toString()),
                    icon: const Icon(Icons.volunteer_activism, size: 18),
                    label: Text(tr('সাড়া দিন', 'Respond')),
                  ),
                ...contactButtons(request),
              ],
            ),
          ],
        ),
      ),
    );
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
    final acceptedSos = (_dashboard?['accepted_sos'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final blood = (_dashboard?['incoming_blood'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Text(tr('SOS ও রক্ত', 'SOS and blood')),
        actions: [
          IconButton(
            tooltip: tr('রিফ্রেশ', 'Refresh'),
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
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
            OutlinedButton.icon(
              onPressed: () async {
                await launchUrl(Uri(scheme: 'tel', path: '999'));
              },
              icon: const Icon(Icons.phone),
              label: Text(tr('৯৯৯-এ কল করুন', 'Call 999')),
            ),
            const SizedBox(height: 12),
            Text(tr('জরুরি SOS', 'Incoming SOS'),
                style: Theme.of(context).textTheme.titleMedium),
            if (sos.isEmpty)
              Card(
                child: ListTile(title: Text(tr('কোনো SOS নেই', 'No SOS requests'))),
              ),
            for (final request in sos) _sosCard(request, accepted: false),
            for (final request in acceptedSos)
              _sosCard(request, accepted: true),
            const SizedBox(height: 12),
            CommunitySosSection(service: _service),
            const SizedBox(height: 12),
            Text(tr('রক্তের অনুরোধ', 'Blood requests'),
                style: Theme.of(context).textTheme.titleMedium),
            if (blood.isEmpty)
              Card(
                child: ListTile(
                  title: Text(tr('কোনো অনুরোধ নেই', 'No blood requests')),
                ),
              ),
            for (final request in blood)
              Card(
                child: ListTile(
                  title: Text(
                    '${request['blood_group']} · ${writtenText(request['location'])}',
                  ),
                  subtitle: Text(
                    '${statusText(request['urgency'])} · ${tr('${request['units_needed']} ব্যাগ', '${request['units_needed']} bag(s)')}',
                  ),
                  trailing: TextButton(
                    onPressed: () => _acceptBlood(request),
                    child: Text(tr('সাড়া দিন', 'Respond')),
                  ),
                ),
              ),
            OutlinedButton.icon(
              onPressed: () async {
                await Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => BloodRequestScreen(service: _service),
                  ),
                );
                if (mounted) await _load(quiet: true);
              },
              icon: const Icon(Icons.bloodtype_outlined),
              label: Text(tr('সব রক্তের অনুরোধ', 'All blood requests')),
            ),
          ],
        ),
      ),
    );
  }
}
