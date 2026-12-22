import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../shared/widgets/glass_components.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/services/demo_service.dart';
import '../../core/services/location_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/live_location_map.dart';
import '../../shared/localization/app_strings.dart';
import 'blood_request_screen.dart';
import 'community_sos_section.dart';
import 'emergency_helpers.dart';
import '../../shared/localization/tr.dart';

class SosScreen extends StatefulWidget {
  final DemoService? service;
  final LocationService? locationService;
  final Future<RouteResult> Function({
    required double originLat,
    required double originLng,
    required double destLat,
    required double destLng,
  })? routeFetcher;

  const SosScreen({
    super.key,
    this.service,
    this.locationService,
    this.routeFetcher,
  });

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
  bool _sendingAlert = false;
  String? _sendError;
  RouteResult? _route;
  String? _routeKey;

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
      unawaited(_updateRoute());
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = tr('SOS প্রতিক্রিয়া লোড করা যায়নি', 'Could not load SOS responses');
        _loading = false;
      });
    }
  }

  Future<void> _createAlert() async {
    if (_sendingAlert) return;
    setState(() {
      _sendingAlert = true;
      _sendError = null;
    });
    try {
      // A slow GPS must not hold back a call for help.
      var location = _location;
      if (location == null || location.isSample) {
        location = await _locationService
            .getUserLocation()
            .timeout(const Duration(seconds: 6), onTimeout: () => UserLocation.sample);
        if (mounted) setState(() => _location = location);
      }
      // The sample position would send help to the wrong place.
      final isReal = !location.isSample;
      await _service.createSos(
        'জরুরি সহায়তা প্রয়োজন',
        latitude: isReal ? location.latitude : null,
        longitude: isReal ? location.longitude : null,
      );
      await _load();
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _sendError = tr('SOS পাঠানো যায়নি, এখনই ৯৯৯-এ কল করুন', 'SOS was not sent. Call 999 now.'),
      );
    } finally {
      if (mounted) setState(() => _sendingAlert = false);
    }
  }

  Future<void> _markSafe(String id) async {
    final agreed = await confirmAction(
      context,
      title: tr('আপনি কি নিরাপদ?', 'Are you safe?'),
      message: tr(
        'SOS বন্ধ হবে এবং অন্যরা আর দেখবেন না।',
        'This closes the SOS and others will no longer see it.',
      ),
      confirm: tr('হ্যাঁ, আমি নিরাপদ', 'Yes, I am safe'),
    );
    if (!agreed || !mounted) return;
    try {
      await _service.resolveSos(id);
      await _load();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('সংরক্ষণ হয়নি', 'Not saved'))),
      );
    }
  }

  Future<void> _turnOnLocation() async {
    final location = await _locationService.resolveLocationInteractive(context);
    if (mounted) setState(() => _location = location);
  }

  String? _responderPhone(Map<dynamic, dynamic> alert) {
    final responder = alert['responder'];
    final phone =
        responder is Map ? responder['phone']?.toString().trim() ?? '' : '';
    return phone.isEmpty ? null : phone;
  }

  List<Map<String, dynamic>> _responsesOf(Object? alert) =>
      ((alert as Map?)?['responses'] as List<dynamic>? ?? [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

  /// Pharmacies of the newest alert that can be shown on the map.
  List<Map<String, dynamic>> get _mapped => _alerts.isEmpty ||
          (_alerts.first as Map)['status'] == 'resolved'
      ? const []
      : _responsesOf(_alerts.first)
          .where((item) => item['latitude'] is num && item['longitude'] is num)
          .toList();

  /// Shows the way to the pharmacy that accepted, or else the nearest one.
  Future<void> _updateRoute() async {
    final location = _location;
    final places = _mapped;
    if (location == null || location.isSample || places.isEmpty) return;
    final target = places.firstWhere(
      (item) => item['status'] == 'accepted',
      orElse: () => places.first,
    );
    final key = '${target['id']}';
    if (_routeKey == key) return;
    _routeKey = key;
    final route = await (widget.routeFetcher ??
        LocationService.fetchDrivingRoute)(
      originLat: location.latitude,
      originLng: location.longitude,
      destLat: (target['latitude'] as num).toDouble(),
      destLng: (target['longitude'] as num).toDouble(),
    );
    if (mounted && _routeKey == key) setState(() => _route = route);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Widget _buildLocation(UserLocation location) {
    final route = _route;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (location.isSample) ...[
          GlassNotificationBanner.warning(
            icon: Icons.location_off_outlined,
            message: tr('আপনার আসল অবস্থান পাওয়া যায়নি। SOS যাবে, তবে কাছের ফার্মেসি বাছাই করা যাবে না।', 'Your real location is unknown. The SOS will still be sent, but the nearest pharmacies cannot be chosen.'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          ),
          TextButton.icon(
            onPressed: _turnOnLocation,
            icon: const Icon(Icons.my_location_rounded, size: 18),
            label: Text(tr('লোকেশন চালু করুন', 'Turn on location')),
          ),
        ],
        Text(location.label),
        const SizedBox(height: 6),
        LiveLocationMap(
          location: location,
          height: 200,
          routePoints: route?.points,
          routeIsEstimate: route?.isDirectFallback ?? false,
          watchLocation: _locationService.watchUserLocation,
          onLocationChanged: (live) => _location = live,
          markers: [
            for (final item in _mapped)
              Marker(
                point: LatLng(
                  (item['latitude'] as num).toDouble(),
                  (item['longitude'] as num).toDouble(),
                ),
                width: 40,
                height: 40,
                child: Tooltip(
                  message: serverText(item['pharmacy_name']?.toString() ?? ''),
                  child: Icon(
                    Icons.local_pharmacy_rounded,
                    size: 32,
                    color: item['status'] == 'accepted'
                        ? AppColors.success
                        : AppColors.danger,
                  ),
                ),
              ),
          ],
        ),
        if (route != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              route.isDirectFallback
                  ? tr('সরলরেখায় ${route.distanceKm.toStringAsFixed(1)} কিমি · রাস্তার পথ পাওয়া যায়নি', '${route.distanceKm.toStringAsFixed(1)} km in a straight line · road route unavailable')
                  : tr('রাস্তায় ${route.distanceKm.toStringAsFixed(1)} কিমি · গাড়িতে ~${route.durationMinutes} মিনিট · হেঁটে ~${route.walkingMinutes} মিনিট', '${route.distanceKm.toStringAsFixed(1)} km by road · ~${route.durationMinutes} min drive · ~${route.walkingMinutes} min walk'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
      ],
    );
  }

  Widget _buildResponse(Map<String, dynamic> item) {
    final distance = item['distance_km'];
    final phone = item['pharmacy_phone']?.toString() ?? '';
    final String status;
    if (item['status'] == 'accepted') {
      status = tr('সাড়া দিয়েছে', 'Accepted');
    } else if (item['can_respond_in_app'] == false) {
      status = tr('অ্যাপে সাড়া দিতে পারে না', 'Cannot answer in the app');
    } else {
      status = tr('জানানো হয়েছে, সাড়া আসেনি', 'Told, no answer yet');
    }
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        item['status'] == 'accepted'
            ? Icons.check_circle_rounded
            : Icons.local_pharmacy_outlined,
        color: item['status'] == 'accepted'
            ? AppColors.success
            : AppColors.mutedOn(context),
      ),
      title: Text(
        [
          serverText(item['pharmacy_name']?.toString() ?? tr('ফার্মেসি', 'Pharmacy')),
          if (distance is num) tr(
              '${distance.toStringAsFixed(1)} কিমি',
              '${distance.toStringAsFixed(1)} km',
            ),
        ].join(' · '),
      ),
      subtitle: Text(status),
      trailing: phone.isEmpty
          ? null
          : IconButton(
              tooltip: tr('ফোন করুন', 'Call pharmacy'),
              onPressed: () => launchUrl(Uri(scheme: 'tel', path: phone)),
              icon: const Icon(Icons.phone_outlined),
            ),
    );
  }

  Widget _buildAlerts() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return Card(
        child: ListTile(
          leading: const Icon(Icons.cloud_off_outlined, color: AppColors.danger),
          title: Text(_error!),
          trailing: TextButton(
            onPressed: _load,
            child: Text(tr('আবার চেষ্টা', 'Retry')),
          ),
        ),
      );
    }
    if (_alerts.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Center(child: Text(AppStrings.text(context, 'sos.none'))),
      );
    }
    return Column(
      children: [
        for (final alert in _alerts)
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          writtenText(
                              (alert as Map)['message']?.toString() ?? 'SOS'),
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      sosStatusPill(alert['status']),
                    ],
                  ),
                  Text(
                    respondedByText(alert) ??
                        switch (alert['status']) {
                          'resolved' => tr('SOS বন্ধ হয়েছে', 'This SOS is closed'),
                          'responding' =>
                            tr('একটি ফার্মেসি সাড়া দিয়েছে', 'A pharmacy accepted'),
                          _ => tr('সাড়ার অপেক্ষায়', 'Waiting for an answer'),
                        },
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (alert['status'] != 'resolved') ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (_responderPhone(alert) case final phone?)
                          CallButton(phone: phone),
                        OutlinedButton.icon(
                          key: ValueKey('sos-safe-${alert['id']}'),
                          onPressed: () => _markSafe(alert['id'].toString()),
                          icon: const Icon(Icons.check_rounded, size: 18),
                          label: Text(tr('আমি নিরাপদ', 'I am safe')),
                        ),
                      ],
                    ),
                  ],
                  if (alert['status'] != 'resolved' &&
                      _responsesOf(alert).isEmpty)
                    Text(
                      tr('কাছে কোনো ফার্মেসি পাওয়া যায়নি, ৯৯৯-এ কল করুন', 'No pharmacy nearby. Call 999.'),
                    ),
                  if (alert['status'] != 'resolved')
                    for (final item in _responsesOf(alert))
                      _buildResponse(item),
                ],
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Text(AppStrings.text(context, 'sos.title')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    tr('জরুরি সহায়তা', 'Emergency help'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: _sendingAlert ? null : _createAlert,
                    style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.danger,
                        foregroundColor: Colors.white),
                    icon: const Icon(Icons.emergency),
                    label: Text(
                      _sendingAlert
                          ? tr('পাঠানো হচ্ছে…', 'Sending…')
                          : AppStrings.text(context, 'sos.send'),
                    ),
                  ),
                  if (_sendError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        _sendError!,
                        style: const TextStyle(
                          color: AppColors.dangerDark,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  const SizedBox(height: 6),
                  Text(
                    tr(
                      'কাছের ফার্মেসি আপনার ফোন নম্বর পাবে। কাছের ব্যবহারকারীরা নাম ও দূরত্ব দেখবেন; যিনি সাড়া দেবেন তিনি আপনার ফোন ও অবস্থান পাবেন।',
                      'Nearby pharmacies get your phone number. Nearby users see your name and distance; whoever answers gets your phone and location.',
                    ),
                    style: Theme.of(context).textTheme.bodySmall,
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
          const SizedBox(height: 12),
          Text(
            tr('আমার SOS', 'My SOS'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          _buildAlerts(),
          const SizedBox(height: 12),
          CommunitySosSection(service: _service, location: _location),
          const SizedBox(height: 12),
          if (_location != null)
            _buildLocation(_location!)
          else if (_locationError != null)
            Text(
              tr('অবস্থান লোড করা যায়নি', 'Location unavailable'),
            ),
        ],
      ),
    );
  }
}
