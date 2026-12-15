import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../core/services/inventory_service.dart';
import '../../core/services/location_service.dart';
import '../../core/services/medicine_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/list_state.dart';
import '../../shared/widgets/live_location_map.dart';
import '../pharmacy/nearby_pharmacies_screen.dart';
import '../pharmacy/pharmacy_inventory_screen.dart';
import 'generic_alternatives_section.dart';

class MedicineDetailsScreen extends StatefulWidget {
  final MedicineModel medicine;
  final InventoryService? inventoryService;
  final LocationService? locationService;
  final MedicineService? medicineService;

  const MedicineDetailsScreen({
    super.key,
    required this.medicine,
    this.inventoryService,
    this.locationService,
    this.medicineService,
  });

  @override
  State<MedicineDetailsScreen> createState() => _MedicineDetailsScreenState();
}

class _MedicineDetailsScreenState extends State<MedicineDetailsScreen>
    with SingleTickerProviderStateMixin {
  late final InventoryService _inventory =
      widget.inventoryService ?? InventoryService();
  late final LocationService _locationService =
      widget.locationService ?? LocationService();
  late final MedicineService _medicineService =
      widget.medicineService ?? MedicineService();
  late final TabController _tabs = TabController(length: 2, vsync: this);
  final MapController _mapController = MapController();
  late Future<List<MedicineAvailability>> _availability;
  late Future<List<MedicineAlternativeModel>> _alternatives;
  Future<UserLocation>? _locationFuture;
  UserLocation? _location;
  bool _notifyRequested = false;

  @override
  void initState() {
    super.initState();
    _loadAvailability();
    _loadAlternatives();
  }

  void _refreshArea() {
    LatLng? center;
    try {
      center = _mapController.camera.center;
    } catch (_) {}
    setState(() {
      if (center != null) {
        final target = UserLocation(
          latitude: center.latitude,
          longitude: center.longitude,
          isSample: _location?.isSample ?? true,
        );
        _location = target;
        _locationFuture = Future.value(target);
      } else {
        _locationFuture = _locationService.getUserLocation();
      }
      _availability = _loadAtCurrentLocation(_locationFuture!);
      _alternatives = _loadAlternativesAtCurrentLocation(_locationFuture!);
    });
  }

  void _loadAvailability() {
    _locationFuture = _locationService.getUserLocation();
    _availability = _loadAtCurrentLocation(_locationFuture!);
  }

  void _loadAlternatives() {
    final locationFuture =
        _locationFuture ??= _locationService.getUserLocation();
    _alternatives = _loadAlternativesAtCurrentLocation(locationFuture);
  }

  Future<List<MedicineAlternativeModel>> _loadAlternativesAtCurrentLocation(
    Future<UserLocation> locationFuture,
  ) async {
    final location = await locationFuture;
    return _medicineService.getGenericAlternatives(
      widget.medicine.id,
      lat: location.latitude,
      lng: location.longitude,
      radiusKm: 10,
    );
  }

  Future<List<MedicineAvailability>> _loadAtCurrentLocation(
    Future<UserLocation> locationFuture,
  ) async {
    final location = await locationFuture;
    if (mounted) setState(() => _location = location);
    return _inventory.getMedicineAvailability(
      widget.medicine.id,
      lat: location.latitude,
      lng: location.longitude,
      radiusKm: 10,
    );
  }

  Future<void> _requestNotifyMe() async {
    try {
      final alreadySubscribed =
          await _inventory.requestNotifyMe(widget.medicine.id);
      if (!mounted) return;
      setState(() => _notifyRequested = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            alreadySubscribed
                ? 'আপনি ইতিমধ্যে অনুরোধ করেছেন · Already requested'
                : 'স্টক এলে জানানো হবে · Notification requested',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  @override
  void dispose() {
    _mapController.dispose();
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final medicine = widget.medicine;
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: const Text('ওষুধের বিবরণ / Medicine details'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const CircleAvatar(
                      radius: 28,
                      backgroundColor: AppColors.primaryLight,
                      child: Icon(Icons.medication,
                          color: AppColors.primary, size: 30),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(medicine.brandName,
                              style: const TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.bold)),
                          Text(medicine.genericName),
                          if (medicine.strength != null)
                            Text(medicine.strength!,
                                style: const TextStyle(
                                    color: AppColors.textSecondary)),
                        ],
                      ),
                    ),
                    if (medicine.mrp != null)
                      Text(
                        '৳${medicine.mrp!.toStringAsFixed(2)}',
                        style: const TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.bold),
                      ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Tooltip(
                message: medicine.dataLabel,
                child: Chip(
                  label: Text(
                    medicine.dataLabel == 'Sample data'
                        ? 'নমুনা ডেটা · Sample data'
                        : 'ডেটার উৎস যাচাই হয়নি / Source not verified',
                  ),
                ),
              ),
            ),
          ),
          TabBar(
            controller: _tabs,
            tabs: const [
              Tab(text: 'তথ্য / Info'),
              Tab(text: 'ফার্মেসি / Pharmacies'),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                _informationTab(medicine),
                _pharmacyTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _informationTab(MedicineModel medicine) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _infoCard('Generic name', medicine.genericName),
          if (medicine.manufacturer != null)
            _infoCard('Manufacturer', medicine.manufacturer!),
          if (medicine.dosageForm != null)
            _infoCard('Dosage form', medicine.dosageForm!),
          if (medicine.strength != null)
            _infoCard('Strength', medicine.strength!),
          if (medicine.indications != null)
            _infoCard('ব্যবহার / Indications', medicine.indications!),
          _infoCard(
            'Prescription',
            medicine.requiresPrescription
                ? 'প্রেসক্রিপশন প্রয়োজন / Prescription required'
                : 'তথ্য যাচাই করুন / Check with a pharmacist',
          ),
          const Card(
            child: ListTile(
              leading: Icon(Icons.info_outline, color: AppColors.warning),
              title: Text('তথ্য যাচাই করুন'),
              subtitle: Text(
                  'ওষুধ ব্যবহারের আগে ডাক্তার বা ফার্মাসিস্টের সাথে কথা বলুন।'),
            ),
          ),
        ],
      );

  Widget _infoCard(String label, String value) => Card(
        child: ListTile(
          title: Text(label,
              style: const TextStyle(color: AppColors.textSecondary)),
          subtitle: Text(value,
              style: const TextStyle(
                  color: AppColors.textPrimary, fontWeight: FontWeight.w600)),
        ),
      );

  Widget _pharmacyTab() => FutureBuilder<List<MedicineAvailability>>(
        future: _availability,
        builder: (context, snapshot) {
          final pharmacies = snapshot.data ?? const <MedicineAvailability>[];
          final loading = snapshot.connectionState == ConnectionState.waiting;
          final error = snapshot.hasError
              ? 'ফার্মেসির তথ্য লোড হয়নি / Could not load pharmacy availability'
              : null;
          final canNotify = !loading &&
              !snapshot.hasError &&
              pharmacies.every(
                (item) => item.stockStatus != StockStatus.inStock,
              );
          final showMapWhileLoading = loading && _location != null;
          final noPharmacies =
              !loading && !snapshot.hasError && pharmacies.isEmpty;
          return Column(
            children: [
              if (_location != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      Text(_location!.label),
                      TextButton.icon(
                        onPressed: () async {
                          final loc = await _locationService
                              .resolveLocationInteractive(context);
                          if (!mounted) return;
                          setState(() {
                            _location = loc;
                            _locationFuture = Future.value(loc);
                            _availability =
                                _loadAtCurrentLocation(_locationFuture!);
                            _alternatives =
                                _loadAlternativesAtCurrentLocation(
                                    _locationFuture!);
                          });
                        },
                        icon: const Icon(Icons.my_location_rounded, size: 18),
                        label: const Text('Locate Me / আমার অবস্থান'),
                      ),
                      TextButton.icon(
                        onPressed: _refreshArea,
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: const Text('Search this area / রিফ্রেশ'),
                      ),
                    ],
                  ),
                ),
              if (canNotify)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: _notifyRequested ? null : _requestNotifyMe,
                    icon: const Icon(Icons.notifications_active_outlined),
                    label: Text(
                      _notifyRequested
                          ? 'অনুরোধ করা হয়েছে / Requested'
                          : 'স্টক এলে জানান / Notify me when available',
                    ),
                  ),
                ),
              Expanded(
                child: ListStateView(
                  loading: loading && !showMapWhileLoading,
                  error: error,
                  isEmpty: false,
                  onRetry: () => setState(_loadAvailability),
                  emptyMessage: 'কাছাকাছি কোনো স্টক তথ্য নেই',
                  child: ListView(
                    padding: const EdgeInsets.all(12),
                    children: [
                      if (showMapWhileLoading) const LinearProgressIndicator(),
                      _availabilityMap(pharmacies),
                      const SizedBox(height: 8),
                      _genericAlternatives(pharmacies),
                      if (noPharmacies)
                        const Card(
                          child: ListTile(
                            title: Text('কাছাকাছি কোনো স্টক তথ্য নেই'),
                            subtitle: Text('No nearby stock information'),
                          ),
                        ),
                      for (final pharmacy in pharmacies)
                        Card(
                          child: ListTile(
                            leading: Icon(
                              pharmacy.stockStatus == StockStatus.inStock
                                  ? Icons.check_circle_outline
                                  : Icons.inventory_2_outlined,
                              color: pharmacy.stockStatus == StockStatus.inStock
                                  ? AppColors.success
                                  : AppColors.textSecondary,
                            ),
                            title: Text(pharmacy.pharmacyName),
                            subtitle: Text([
                              pharmacy.stockStatusLabel,
                              if (pharmacy.pharmacyAddress != null)
                                pharmacy.pharmacyAddress!,
                              if (pharmacy.distanceKm != null)
                                '${pharmacy.distanceKm!.toStringAsFixed(1)} km',
                            ].join(' · ')),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      );

  Widget _genericAlternatives(List<MedicineAvailability> pharmacies) =>
      FutureBuilder<List<MedicineAlternativeModel>>(
        future: _alternatives,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.hasError) {
            return Card(
              child: ListTile(
                title: const Text(
                  'বিকল্পের তথ্য লোড হয়নি / Could not load alternatives',
                ),
                trailing: IconButton(
                  onPressed: () => setState(_loadAlternatives),
                  icon: const Icon(Icons.refresh),
                ),
              ),
            );
          }

          final alternatives =
              snapshot.data ?? const <MedicineAlternativeModel>[];
          final outOfStock = pharmacies.every(
            (item) => item.stockStatus != StockStatus.inStock,
          );
          final cheaper = alternatives.any(
            (item) =>
                widget.medicine.mrp != null &&
                item.medicine.mrp != null &&
                item.medicine.mrp! < widget.medicine.mrp!,
          );
          return Column(
            children: [
              GenericAlternativesSection(
                selectedMedicine: widget.medicine,
                alternatives: alternatives,
                emphasize: outOfStock || cheaper,
                onViewPharmacy: _viewAlternativePharmacy,
              ),
              if (alternatives.isNotEmpty)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => NearbyPharmaciesScreen(
                          medicine: widget.medicine,
                          inventoryService: _inventory,
                          locationService: _locationService,
                          medicineService: _medicineService,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.map_outlined),
                    label: const Text(
                      'কাছের ফার্মেসি দেখুন / View nearby pharmacies',
                    ),
                  ),
                ),
            ],
          );
        },
      );

  Future<void> _viewAlternativePharmacy(
    AlternativePharmacyModel pharmacy,
  ) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PharmacyInventoryScreen(
          pharmacyId: pharmacy.pharmacyId,
          pharmacyName: pharmacy.pharmacyName,
          inventoryService: _inventory,
        ),
      ),
    );
  }

  Widget _availabilityMap(List<MedicineAvailability> pharmacies) {
    final location = _location;
    if (location == null) {
      return const Card(
        child: ListTile(
          leading: Icon(Icons.location_searching),
          title: Text('অবস্থান লোড হচ্ছে / Loading location'),
        ),
      );
    }
    final located = pharmacies
        .where((item) => item.latitude != null && item.longitude != null)
        .toList();
    return LiveLocationMap(
      key: const ValueKey('medicine-availability-map'),
      mapController: _mapController,
      location: location,
      markers: located
          .map(
            (item) => Marker(
              point: LatLng(item.latitude!, item.longitude!),
              width: 40,
              height: 40,
              child: Tooltip(
                message: item.pharmacyName,
                child: const Icon(
                  Icons.location_on,
                  color: AppColors.danger,
                  size: 34,
                ),
              ),
            ),
          )
          .toList(),
      height: 220,
    );
  }
}
