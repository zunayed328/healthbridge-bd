import 'dart:async';
import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/services/demo_service.dart';
import '../../core/services/location_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/list_state.dart';
import '../../shared/widgets/live_location_map.dart';
import '../../shared/localization/app_strings.dart';
import 'blood_request_screen.dart';

class SosScreen extends StatefulWidget {
  final DemoService? service;
  final LocationService? locationService;

  const SosScreen({super.key, this.service, this.locationService});

  @override
  State<SosScreen> createState() => _SosScreenState();
}

class _SosScreenState extends State<SosScreen> {
  late final DemoService _service = widget.service ?? DemoService();
  late final LocationService _locationService =
      widget.locationService ?? LocationService();
  Timer? _timer;
  List<dynamic> _alerts = [];
  UserLocation? _location;
  bool _loading = true;
  String? _error;
  String? _locationError;

  @override
  void initState() {
    super.initState();
    _load();
    _loadLocation();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _load());
  }

  Future<void> _loadLocation() async {
    try {
      final location = await _locationService.getUserLocation();
      if (!mounted) return;
      setState(() {
        _location = location;
        _locationError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _locationError = error.toString());
    }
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
      final location = await _locationService.getUserLocation();
      if (mounted) setState(() => _location = location);
      await _service.createSos(
        'জরুরি সহায়তা প্রয়োজন',
        latitude: location.latitude,
        longitude: location.longitude,
      );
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
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Text(AppStrings.text(context, 'sos.title')),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Chip(label: Text(AppStrings.text(context, 'sos.sample'))),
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
                    label: Text(AppStrings.text(context, 'sos.send')),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await launchUrl(Uri(scheme: 'tel', path: '999'));
                    },
                    icon: const Icon(Icons.phone),
                    label: Text(AppStrings.text(context, 'sos.call')),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const BloodRequestScreen()),
                    ),
                    child: Text(AppStrings.text(context, 'sos.blood')),
                  ),
                ],
              ),
            ),
          ),
          if (_location != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_location!.label),
                  const SizedBox(height: 6),
                  LiveLocationMap(location: _location!, height: 100),
                ],
              ),
            )
          else if (_locationError != null)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                'অবস্থান লোড করা যায়নি / Location unavailable: $_locationError',
              ),
            ),
          Expanded(
            child: ListStateView(
              loading: _loading,
              error: _error,
              isEmpty: !_loading && _error == null && _alerts.isEmpty,
              onRetry: _load,
              emptyMessage: AppStrings.text(context, 'sos.none'),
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
