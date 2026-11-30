import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../core/services/location_service.dart';
import '../../core/services/pharmacy_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/list_state.dart';
import '../../shared/widgets/live_location_map.dart';
import 'pharmacy_inventory_screen.dart';

class NearbyPharmaciesScreen extends StatefulWidget {
  final PharmacyService? pharmacyService;
  final LocationService? locationService;

  const NearbyPharmaciesScreen({
    super.key,
    this.pharmacyService,
    this.locationService,
  });

  @override
  State<NearbyPharmaciesScreen> createState() => _NearbyPharmaciesScreenState();
}

class _NearbyPharmaciesScreenState extends State<NearbyPharmaciesScreen> {
  late final _pharmacyService =
      widget.pharmacyService ?? PharmacyService();
  late final _locationService =
      widget.locationService ?? LocationService();
  List<PharmacyModel> _pharmacies = [];
  UserLocation? _location;
  bool _isLoading = true;
  String? _error;
  static const _radiusKm = 10.0;

  @override
  void initState() {
    super.initState();
    _loadPharmacies();
  }

  Future<void> _loadPharmacies() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final location = await _locationService.getUserLocation();
      if (!mounted) return;
      setState(() => _location = location);
      final pharmacies = await _pharmacyService.getNearbyPharmacies(
        lat: location.latitude,
        lng: location.longitude,
        radiusKm: _radiusKm,
      );
      if (!mounted) return;
      pharmacies.sort(
        (a, b) => (a.distanceKm ?? double.infinity)
            .compareTo(b.distanceKm ?? double.infinity),
      );
      setState(() {
        _pharmacies = pharmacies;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'Nearby Pharmacies',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadPharmacies,
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: AppColors.primaryLight,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            child: Row(
              children: [
                const Icon(Icons.location_on,
                    size: 16, color: AppColors.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${_location?.label ?? 'অবস্থান খোঁজা হচ্ছে / Locating'} · 10 km radius',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(12, 10, 12, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Chip(
                label: Text(
                  'নমুনা ডেটা · Sample data',
                  style: TextStyle(fontSize: 11),
                ),
                visualDensity: VisualDensity.compact,
              ),
            ),
          ),
          Expanded(
            child: ListStateView(
              loading: _isLoading,
              error: _error,
              isEmpty: !_isLoading && _error == null && _pharmacies.isEmpty,
              onRetry: _loadPharmacies,
              emptyMessage: 'No pharmacies found nearby',
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  _buildMap(),
                  const SizedBox(height: 12),
                  ..._pharmacies.map(_buildPharmacyCard),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMap() {
    final location = _location;
    if (location == null) {
      return const SizedBox(
        height: 100,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final mappedPharmacies = _pharmacies
        .where((pharmacy) =>
            pharmacy.latitude != null && pharmacy.longitude != null)
        .toList();
    return LiveLocationMap(
      location: location,
      markers: mappedPharmacies
          .map(
            (pharmacy) => Marker(
              point: LatLng(
                pharmacy.latitude!,
                pharmacy.longitude!,
              ),
              width: 42,
              height: 42,
              child: Tooltip(
                message: pharmacy.name,
                child: const Icon(
                  Icons.location_on,
                  color: AppColors.danger,
                  size: 36,
                ),
              ),
            ),
          )
          .toList(),
      height: 240,
    );
  }

  Widget _buildPharmacyCard(PharmacyModel pharmacy) {
    final distance = pharmacy.distanceKm == null
        ? 'Nearby'
        : '${pharmacy.distanceKm!.toStringAsFixed(1)} km away';
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PharmacyInventoryScreen(
              pharmacyId: pharmacy.id,
              pharmacyName: pharmacy.name,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              const CircleAvatar(
                radius: 26,
                backgroundColor: AppColors.primaryLight,
                child: Icon(Icons.local_pharmacy, color: AppColors.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pharmacy.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (pharmacy.address != null)
                      Text(
                        pharmacy.address!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    const SizedBox(height: 4),
                    Text(
                      distance,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.textHint),
            ],
          ),
        ),
      ),
    );
  }
}
