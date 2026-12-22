import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/services/demo_service.dart';
import '../../core/services/location_service.dart';
import '../../core/utils/api_error_message.dart';
import '../../shared/widgets/list_state.dart';
import '../../shared/localization/tr.dart';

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

  String _distance(Map<String, dynamic> request) {
    final distance = request['distance_km'];
    return distance is num
        ? tr('${distance.toStringAsFixed(1)} কিমি দূরে', '${distance.toStringAsFixed(1)} km away')
        : tr('দূরত্ব জানা নেই', 'Distance unknown');
  }

  Future<void> _openMap(Map<String, dynamic> request) async {
    final link = LocationService.googleMapsLink(
      UserLocation(
        latitude: (request['latitude'] as num).toDouble(),
        longitude: (request['longitude'] as num).toDouble(),
        isSample: false,
      ),
    );
    await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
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
            Text(tr('জরুরি SOS', 'Incoming SOS'),
                style: Theme.of(context).textTheme.titleMedium),
            if (sos.isEmpty)
              Card(
                child: ListTile(title: Text(tr('কোনো SOS নেই', 'No SOS requests'))),
              ),
            for (final request in sos)
              Card(
                child: ListTile(
                  title: Text(writtenText(request['message']?.toString() ?? 'SOS')),
                  subtitle: Text(_distance(request)),
                  trailing: TextButton(
                    onPressed: () => _acceptSos(request['id'].toString()),
                    child: Text(tr('গ্রহণ', 'Accept')),
                  ),
                ),
              ),
            for (final request in acceptedSos)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.check_circle_rounded),
                  title: Text(writtenText(request['message']?.toString() ?? 'SOS')),
                  subtitle: Text(tr('গ্রহণ করেছেন\n${_distance(request)}', 'Accepted\n${_distance(request)}')),
                  trailing: request['latitude'] is num &&
                          request['longitude'] is num
                      ? TextButton(
                          onPressed: () => _openMap(request),
                          child: Text(tr('ম্যাপ', 'Map')),
                        )
                      : null,
                ),
              ),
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
                    child: Text(tr('গ্রহণ', 'Accept')),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
