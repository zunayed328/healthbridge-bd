import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../core/services/demo_service.dart';
import '../../core/services/location_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/list_state.dart';
import '../../shared/widgets/live_location_map.dart';
import '../../shared/localization/app_strings.dart';
import 'doctor_profile_screen.dart';
import '../../shared/localization/tr.dart';

class DoctorScreen extends StatefulWidget {
  final DemoService? service;
  final LocationService? locationService;

  const DoctorScreen({super.key, this.service, this.locationService});

  @override
  State<DoctorScreen> createState() => _DoctorScreenState();
}

class _DoctorScreenState extends State<DoctorScreen> {
  late final DemoService _service = widget.service ?? DemoService();
  late final LocationService _locationService =
      widget.locationService ?? LocationService();
  final TextEditingController _searchController = TextEditingController();
  List<DemoDoctor> _doctors = [];
  UserLocation? _location;
  bool _loading = true;
  bool _showMap = false;
  String? _error;
  String _specialty = 'all';
  String _sort = 'distance';

  static const _specialties = [
    ('all', 'doctors.all'),
    ('general', 'doctors.general'),
    ('womens_health', 'doctors.womens_health'),
    ('pediatrics', 'doctors.pediatrics'),
  ];

  static const _womensWords = ['স্ত্রী', 'প্রসূতি', 'women', 'gyn', 'obst'];
  static const _childWords = ['শিশু', 'child', 'pediat', 'paediat'];
  static const _generalWords = ['সাধারণ', 'মেডিসিন', 'general', 'medicine'];

  /// Doctors type their own specialty, so groups match on words.
  static bool _inGroup(String group, String specialty) {
    final text = specialty.toLowerCase();
    bool hasAny(List<String> words) => words.any(text.contains);
    return switch (group) {
      'womens_health' => hasAny(_womensWords),
      'pediatrics' => hasAny(_childWords),
      'general' =>
        hasAny(_generalWords) && !hasAny(_womensWords) && !hasAny(_childWords),
      _ => true,
    };
  }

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
      final location = await _locationService.getUserLocation();
      if (!mounted) return;
      setState(() => _location = location);
      final doctors = await _service.getDoctors(
        lat: location.latitude,
        lng: location.longitude,
      );
      if (!mounted) return;
      setState(() => _doctors = doctors);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error =
          tr('ডাক্তারের তথ্য লোড করা যায়নি', 'Could not load doctors'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<DemoDoctor> get _filtered {
    final query = _searchController.text.trim().toLowerCase();
    final result = _doctors.where((doctor) {
      if (!_inGroup(_specialty, doctor.specialty)) return false;
      if (query.isEmpty) return true;
      return [
        doctor.name,
        doctor.specialty,
        doctor.hospital,
        serverText(doctor.name),
        serverText(doctor.specialty),
        serverText(doctor.hospital),
      ].any((text) => text.toLowerCase().contains(query));
    }).toList();
    if (_sort == 'fee') {
      result.sort((a, b) {
        if (a.isVerified != b.isVerified) return a.isVerified ? -1 : 1;
        return a.fee.compareTo(b.fee);
      });
    } else {
      result.sort(compareDoctorsByDistance);
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Text(AppStrings.text(context, 'doctors.title')),
        actions: [
          IconButton(
            key: const ValueKey('doctor-map-toggle'),
            tooltip: _showMap
                ? tr('তালিকা দেখুন', 'List view')
                : tr('মানচিত্র দেখুন', 'Map view'),
            onPressed: () => setState(() => _showMap = !_showMap),
            icon: Icon(_showMap ? Icons.list_alt : Icons.map_outlined),
          ),
          PopupMenuButton<String>(
            tooltip: tr('সাজান', 'Sort'),
            initialValue: _sort,
            onSelected: (value) => setState(() => _sort = value),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'distance',
                child: Text(AppStrings.text(context, 'doctors.distance')),
              ),
              PopupMenuItem(
                value: 'fee',
                child: Text(AppStrings.text(context, 'doctors.fee')),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: AppStrings.text(context, 'doctors.search'),
                prefixIcon: const Icon(Icons.search),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final (group, label) in _specialties)
                    ChoiceChip(
                      label: Text(AppStrings.text(context, label)),
                      selected: group == _specialty,
                      onSelected: (_) => setState(() => _specialty = group),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 860),
                child: _showMap ? _buildMap() : _buildList(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildList() {
    final doctors = _filtered;
    return ListStateView(
      loading: _loading,
      error: _error,
      isEmpty: !_loading && _error == null && doctors.isEmpty,
      onRetry: _load,
      emptyMessage: AppStrings.text(context, 'doctors.no_results'),
      child: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: doctors.length,
        itemBuilder: (_, index) => _buildCard(doctors[index]),
      ),
    );
  }

  Widget _buildMap() {
    final location = _location;
    if (location == null) {
      return ListStateView(
        loading: _loading,
        error: _error ?? tr('অবস্থান লোড করা যায়নি', 'Location unavailable'),
        isEmpty: false,
        onRetry: _load,
        emptyMessage: tr('মানচিত্রের তথ্য নেই', 'No map data'),
      );
    }
    final markers = _filtered
        .where(
          (doctor) => doctor.latitude != null && doctor.longitude != null,
        )
        .map(
          (doctor) => Marker(
            point: LatLng(doctor.latitude!, doctor.longitude!),
            width: 46,
            height: 46,
            child: Tooltip(
              message: serverText(doctor.name),
              child: const Icon(
                Icons.medical_services,
                color: AppColors.danger,
                size: 32,
              ),
            ),
          ),
        )
        .toList();
    return ListStateView(
      loading: _loading,
      error: _error,
      isEmpty: !_loading && _error == null && _filtered.isEmpty,
      onRetry: _load,
      emptyMessage: AppStrings.text(context, 'doctors.no_results'),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(location.label),
          ),
          Expanded(
            child: LiveLocationMap(
              location: location,
              markers: markers,
              watchLocation: _locationService.watchUserLocation,
              height: null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard(DemoDoctor doctor) {
    final theme = Theme.of(context);
    final distance = doctor.distanceKm;
    final hospital = serverText(doctor.hospital);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        key: ValueKey('doctor-card-${doctor.id}'),
        padding: const EdgeInsets.all(14),
        borderRadius: 18,
        borderColor: doctor.isVerified
            ? AppColors.accentOn(context).withValues(alpha: 0.45)
            : null,
        child: Row(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: AppColors.primaryTeal.withValues(alpha: 0.16),
              child: Icon(
                doctor.isVerified
                    ? Icons.verified_user_rounded
                    : Icons.person_rounded,
                color: AppColors.accentOn(context),
                size: 28,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    serverText(doctor.name),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (doctor.isVerified)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: StatusPillBadge.verified(
                        label: tr('যাচাইকৃত', 'Verified'),
                        compact: true,
                      ),
                    ),
                  Text(
                    serverText(doctor.specialty),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppColors.accentOn(context),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (hospital.isNotEmpty)
                    Text(
                      hospital,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      tr(
                        '${doctor.experienceYears} বছরের অভিজ্ঞতা',
                        '${doctor.experienceYears} yrs experience',
                      ),
                      if (distance != null)
                        tr(
                          '${distance.toStringAsFixed(1)} কিমি',
                          '${distance.toStringAsFixed(1)} km',
                        ),
                      '৳${doctor.fee}',
                    ].join(' · '),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.inkOn(context),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => DoctorProfileScreen(
                    doctor: doctor,
                    service: _service,
                  ),
                ),
              ),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(0, 48),
              ),
              child: Text(tr('প্রোফাইল', 'Profile')),
            ),
          ],
        ),
      ),
    );
  }
}
