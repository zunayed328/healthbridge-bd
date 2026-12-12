import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/services/inventory_service.dart';
import '../../core/services/location_service.dart';
import '../../core/services/pharmacy_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/list_state.dart';
import '../../shared/widgets/live_location_map.dart';
import 'pharmacy_inventory_screen.dart';

class NearbyPharmaciesScreen extends StatefulWidget {
  final PharmacyService? pharmacyService;
  final InventoryService? inventoryService;
  final LocationService? locationService;

  const NearbyPharmaciesScreen({
    super.key,
    this.pharmacyService,
    this.inventoryService,
    this.locationService,
  });

  @override
  State<NearbyPharmaciesScreen> createState() => _NearbyPharmaciesScreenState();
}

class _NearbyPharmaciesScreenState extends State<NearbyPharmaciesScreen> {
  late final _pharmacyService =
      widget.pharmacyService ?? PharmacyService();
  late final _inventoryService =
      widget.inventoryService ?? InventoryService();
  late final _locationService =
      widget.locationService ?? LocationService();
  List<PharmacyModel> _pharmacies = [];
  final Map<String, PharmacyInventoryData> _inventoryByPharmacy = {};
  final Map<String, String> _inventoryErrors = {};
  UserLocation? _location;
  bool _isLoading = true;
  String? _error;
  String? _stockFilter;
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
        (a, b) => _distanceFor(a, location).compareTo(_distanceFor(b, location)),
      );

      final inventoryResults = await Future.wait(
        pharmacies.map((pharmacy) async {
          try {
            final inventory =
                await _inventoryService.getPharmacyInventory(pharmacy.id);
            return (pharmacy.id, inventory, null);
          } catch (error) {
            return (
              pharmacy.id,
              null,
              error.toString().replaceFirst('Exception: ', ''),
            );
          }
        }),
      );
      if (!mounted) return;
      setState(() {
        _pharmacies = pharmacies;
        _inventoryByPharmacy
          ..clear()
          ..addEntries(
            inventoryResults.where((result) => result.$2 != null).map(
                  (result) => MapEntry(result.$1, result.$2!),
                ),
          );
        _inventoryErrors
          ..clear()
          ..addEntries(
            inventoryResults.where((result) => result.$3 != null).map(
                  (result) => MapEntry(result.$1, result.$3!),
                ),
          );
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

  double _distanceFor(PharmacyModel pharmacy, UserLocation location) {
    if (pharmacy.latitude != null && pharmacy.longitude != null) {
      return haversineDistanceKm(
        fromLatitude: location.latitude,
        fromLongitude: location.longitude,
        toLatitude: pharmacy.latitude!,
        toLongitude: pharmacy.longitude!,
      );
    }
    return pharmacy.distanceKm ?? double.infinity;
  }

  List<PharmacyModel> get _filteredPharmacies {
    final location = _location;
    final filtered = _stockFilter == null
        ? List<PharmacyModel>.of(_pharmacies)
        : _pharmacies.where((pharmacy) {
            final inventory = _inventoryByPharmacy[pharmacy.id];
            return inventory?.items.any(
                  (item) => item.stockStatus == _stockFilter,
                ) ??
                false;
          }).toList();
    if (location != null) {
      filtered.sort(
        (a, b) => _distanceFor(a, location).compareTo(_distanceFor(b, location)),
      );
    }
    return filtered;
  }

  Future<void> _openDirections(PharmacyModel pharmacy) async {
    final latitude = pharmacy.latitude;
    final longitude = pharmacy.longitude;
    if (latitude == null || longitude == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('দিকনির্দেশনা পাওয়া যায়নি · Location unavailable'),
        ),
      );
      return;
    }
    final uri = Uri.https(
      'www.google.com',
      '/maps/dir/',
      {'api': '1', 'destination': '$latitude,$longitude'},
    );
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('মানচিত্র খোলা যায়নি · Could not open maps'),
          ),
        );
      }
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('মানচিত্র খোলা যায়নি · $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pharmacies = _filteredPharmacies;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'কাছের ফার্মেসি / Nearby pharmacies',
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
                    '${_location?.label ?? 'অবস্থান খোঁজা হচ্ছে / Locating'}'
                    ' · $_radiusKm km · stock snapshot',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 48,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              scrollDirection: Axis.horizontal,
              children: [
                _stockFilterChip('সব / All', null),
                _stockFilterChip('মজুত আছে / In Stock', StockStatus.inStock),
                _stockFilterChip('কম মজুত / Low Stock', StockStatus.lowStock),
                _stockFilterChip(
                  'মজুত নেই / Out of Stock',
                  StockStatus.outOfStock,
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
              isEmpty: !_isLoading && _error == null && pharmacies.isEmpty,
              onRetry: _loadPharmacies,
              emptyMessage: _stockFilter == null
                  ? 'কাছাকাছি ফার্মেসি নেই · No nearby pharmacies'
                  : 'এই স্টক অবস্থায় ফার্মেসি নেই · No matching pharmacies',
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  _buildMap(pharmacies),
                  const SizedBox(height: 12),
                  ...pharmacies.map(_buildPharmacyCard),
                  const SizedBox(height: 8),
                  const Center(
                    child: Text(
                      'BUBT capstone prototype',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stockFilterChip(String label, String? status) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: FilterChip(
          label: Text(label),
          selected: _stockFilter == status,
          onSelected: (_) => setState(() => _stockFilter = status),
        ),
      );

  Widget _buildMap(List<PharmacyModel> pharmacies) {
    final location = _location;
    if (location == null) {
      return const SizedBox(
        height: 100,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final mappedPharmacies = pharmacies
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
                message: '${pharmacy.name} · ${_stockLabel(pharmacy)}',
                child: Icon(
                  Icons.location_on,
                  color: _stockColor(pharmacy),
                  size: 36,
                ),
              ),
            ),
          )
          .toList(),
      height: 240,
    );
  }

  String _stockLabel(PharmacyModel pharmacy) {
    final items = _inventoryByPharmacy[pharmacy.id]?.items ?? const [];
    if (items.any((item) => item.stockStatus == StockStatus.inStock)) {
      return 'In Stock';
    }
    if (items.any((item) => item.stockStatus == StockStatus.lowStock)) {
      return 'Low Stock';
    }
    if (items.any((item) => item.stockStatus == StockStatus.outOfStock)) {
      return 'Out of Stock';
    }
    return 'Stock unknown';
  }

  Color _stockColor(PharmacyModel pharmacy) {
    final label = _stockLabel(pharmacy);
    if (label == 'In Stock') return AppColors.success;
    if (label == 'Low Stock') return AppColors.warning;
    if (label == 'Out of Stock') return AppColors.danger;
    return AppColors.textSecondary;
  }

  Widget _buildPharmacyCard(PharmacyModel pharmacy) {
    final location = _location;
    final km = location == null ? pharmacy.distanceKm : _distanceFor(pharmacy, location);
    final distance = km == null || !km.isFinite
        ? 'Nearby'
        : '${km.toStringAsFixed(1)} km দূরে / away';
    final inventory = _inventoryByPharmacy[pharmacy.id];
    final matchingItems = (inventory?.items ?? const <InventoryItem>[])
        .where(
          (item) => _stockFilter == null || item.stockStatus == _stockFilter,
        )
        .take(3)
        .toList();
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
                    if (inventory != null)
                      for (final item in matchingItems)
                        Text(
                          '${item.medicine?.brandName ?? 'ওষুধ / Medicine'}: '
                          '${item.stockStatusLabel}',
                          style: const TextStyle(fontSize: 12),
                        )
                    else
                      Text(
                        _inventoryErrors[pharmacy.id] == null
                            ? 'স্টক তথ্য নেই · No stock data'
                            : 'স্টক লোড হয়নি · '
                                '${_inventoryErrors[pharmacy.id]}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              Column(
                children: [
                  IconButton(
                    tooltip: 'দিকনির্দেশনা / Directions',
                    onPressed: () => _openDirections(pharmacy),
                    icon: const Icon(
                      Icons.directions_outlined,
                      color: AppColors.primary,
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: AppColors.textHint),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
