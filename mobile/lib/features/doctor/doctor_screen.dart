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
    ('all', 'doctors.all', ''),
    ('general', 'doctors.general', 'সাধারণ'),
    ('womens_health', 'doctors.womens_health', 'সাধারণ স্ত্রীরোগ'),
    ('pediatrics', 'doctors.pediatrics', 'শিশু'),
  ];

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
      setState(() => _error = 'ডাক্তারের তথ্য লোড করা যায়নি');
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
    final query = _searchController.text.toLowerCase();
    var result = _doctors.where((doctor) {
      final selectedSpecialty =
          _specialties.firstWhere((item) => item.$1 == _specialty);
      final doctorSpecialty = _specialties.firstWhere(
        (item) => item.$3 == doctor.specialty,
        orElse: () => ('', '', ''),
      );
      final specialtyMatch =
          _specialty == 'all' || doctor.specialty == selectedSpecialty.$3;
      final queryMatch = query.isEmpty ||
          doctor.name.toLowerCase().contains(query) ||
          doctor.specialty.toLowerCase().contains(query) ||
          AppStrings.text(context, doctorSpecialty.$2)
              .toLowerCase()
              .contains(query) ||
          doctor.hospital.toLowerCase().contains(query);
      return specialtyMatch && queryMatch;
    }).toList();
    if (_sort == 'fee') {
      result.sort((a, b) => a.fee.compareTo(b.fee));
    } else {
      result.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Text(AppStrings.text(context, 'doctors.title')),
        actions: [
          IconButton(
            key: const ValueKey('doctor-map-toggle'),
            tooltip: _showMap ? 'List view' : 'Map view',
            onPressed: () => setState(() => _showMap = !_showMap),
            icon: Icon(_showMap ? Icons.list_alt : Icons.map_outlined),
          ),
          PopupMenuButton<String>(
            tooltip: 'Sort',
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
          Container(
            width: double.infinity,
            color: AppColors.warningLight,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: const Text(
              'নমুনা ডেটা · Sample data',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ),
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
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: _specialties.map((item) {
                final selected = item.$1 == _specialty;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(AppStrings.text(context, item.$2)),
                    selected: selected,
                    onSelected: (_) => setState(() => _specialty = item.$1),
                  ),
                );
              }).toList(),
            ),
          ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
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
        error: _error ?? 'অবস্থান লোড করা যায়নি / Location unavailable',
        isEmpty: false,
        onRetry: _load,
        emptyMessage: 'মানচিত্রের তথ্য নেই',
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
              message: '${doctor.name} · Sample data',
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
              height: null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard(DemoDoctor doctor) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            const CircleAvatar(
              radius: 28,
              backgroundColor: AppColors.primaryLight,
              child: Icon(Icons.person, color: AppColors.primary, size: 30),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(doctor.name,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  Text(doctor.specialty,
                      style: const TextStyle(color: AppColors.primary)),
                  Text(doctor.hospital,
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.textSecondary)),
                  Text(
                      '${doctor.experienceYears} · ${doctor.distanceKm} km · ৳${doctor.fee}',
                      style: const TextStyle(fontSize: 12)),
                ],
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                    builder: (_) => DoctorProfileScreen(
                          doctor: doctor,
                          service: _service,
                        )),
              ),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(0, 52),
              ),
              child: const Text('Profile'),
            ),
          ],
        ),
      ),
    );
  }
}
