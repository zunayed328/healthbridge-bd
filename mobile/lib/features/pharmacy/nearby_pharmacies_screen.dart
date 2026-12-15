import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/services/inventory_service.dart';
import '../../core/services/location_service.dart';
import '../../core/services/medicine_service.dart';
import '../../core/services/pharmacy_service.dart';
import '../../core/utils/api_error_message.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/glass_components.dart';
import '../../shared/widgets/list_state.dart';
import '../../shared/widgets/live_location_map.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../medicine_finder/generic_alternatives_section.dart';
import 'pharmacy_inventory_screen.dart';

class NearbyPharmaciesScreen extends StatefulWidget {
  final PharmacyService? pharmacyService;
  final InventoryService? inventoryService;
  final LocationService? locationService;
  final MedicineService? medicineService;
  final MedicineModel? medicine;

  const NearbyPharmaciesScreen({
    super.key,
    this.pharmacyService,
    this.inventoryService,
    this.locationService,
    this.medicineService,
    this.medicine,
  });

  @override
  State<NearbyPharmaciesScreen> createState() => _NearbyPharmaciesScreenState();
}

class _NearbyPharmaciesScreenState extends State<NearbyPharmaciesScreen> {
  late final _pharmacyService = widget.pharmacyService ?? PharmacyService();
  late final _inventoryService = widget.inventoryService ?? InventoryService();
  late final _locationService = widget.locationService ?? LocationService();
  late final _medicineService = widget.medicineService ?? MedicineService();
  List<PharmacyModel> _pharmacies = [];
  List<MedicineAlternativeModel> _alternatives = [];
  final Map<String, PharmacyInventoryData> _inventoryByPharmacy = {};
  final Map<String, String> _inventoryErrors = {};
  final MapController _mapController = MapController();
  UserLocation? _location;
  bool _isLoading = true;
  bool _alternativesLoading = false;
  String? _error;
  String? _alternativesError;
  String? _stockFilter;
  static const _radiusKm = 10.0;

  @override
  void initState() {
    super.initState();
    _loadPharmacies();
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _loadPharmacies({
    UserLocation? overrideLocation,
    bool promptIfDenied = false,
  }) async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final location = overrideLocation ??
          (promptIfDenied && mounted
              ? await _locationService.resolveLocationInteractive(context)
              : await _locationService.getUserLocation());
      if (!mounted) return;
      setState(() => _location = location);
      if (widget.medicine != null) {
        setState(() {
          _alternativesLoading = true;
          _alternativesError = null;
        });
        try {
          final alternatives = await _medicineService.getGenericAlternatives(
            widget.medicine!.id,
            lat: location.latitude,
            lng: location.longitude,
            radiusKm: _radiusKm,
          );
          if (!mounted) return;
          setState(() {
            _alternatives = alternatives;
            _alternativesLoading = false;
          });
        } catch (error) {
          if (!mounted) return;
          setState(() {
            _alternativesError = ApiErrorMessage.clean(
              error,
              fallback:
                  'বিকল্প ওষুধ লোড করা যায়নি · Could not load alternatives',
            );
            _alternativesLoading = false;
          });
        }
      }
      final pharmacies = await _pharmacyService.getNearbyPharmacies(
        lat: location.latitude,
        lng: location.longitude,
        radiusKm: _radiusKm,
      );
      if (!mounted) return;
      pharmacies.sort(
        (a, b) =>
            _distanceFor(a, location).compareTo(_distanceFor(b, location)),
      );

      final inventoryResults = await Future.wait(
        pharmacies.map((pharmacy) async {
          if (pharmacy.source == 'unverified_osm' ||
              pharmacy.id.startsWith('sample:')) {
            return (pharmacy.id, null, null);
          }
          try {
            final inventory =
                await _inventoryService.getPharmacyInventory(pharmacy.id);
            return (pharmacy.id, inventory, null);
          } catch (error) {
            return (
              pharmacy.id,
              null,
              ApiErrorMessage.clean(
                error,
                fallback:
                    'স্টক তথ্য লোড করা যায়নি · Could not load stock details',
              ),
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
        _error = ApiErrorMessage.clean(
          error,
          fallback:
              'কাছের ফার্মেসি লোড করা যায়নি · Could not load nearby pharmacies',
        );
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
            if (pharmacy.source == 'unverified_osm') return false;
            final inventory = _inventoryByPharmacy[pharmacy.id];
            return inventory?.items.any(
                  (item) => item.stockStatus == _stockFilter,
                ) ??
                false;
          }).toList();
    if (location != null) {
      filtered.sort(
        (a, b) =>
            _distanceFor(a, location).compareTo(_distanceFor(b, location)),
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
    } on Exception {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('মানচিত্র খোলা যায়নি · Could not open maps'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pharmacies = _filteredPharmacies;
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: const Text(
          'কাছের ফার্মেসি / Nearby pharmacies',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadPharmacies,
          ),
        ],
      ),
      body: ResponsivePageContainer(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
              child: GlassCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                borderRadius: 18,
                tintColor: AppColors.primaryTealLight.withValues(alpha: 0.72),
                child: Row(
                  children: [
                    const Icon(
                      Icons.location_on_rounded,
                      size: 18,
                      color: AppColors.primaryTeal,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${_location?.label ?? 'অবস্থান খোঁজা হচ্ছে / Locating'}'
                            ' · $_radiusKm km · stock snapshot',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: AppColors.primaryTealDark,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'অংশীদার ৫টির কম হলে অবস্থানের স্থানাঙ্ক '
                            'OpenStreetMap-এ পাঠানো হবে / Coordinates are sent '
                            'to OpenStreetMap if fewer than five partners are found',
                            style: theme.textTheme.labelSmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(
              height: 48,
              child: ListView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                scrollDirection: Axis.horizontal,
                children: [
                  _stockFilterChip('সব / All', null),
                  _stockFilterChip('মজুত আছে / In Stock', StockStatus.inStock),
                  _stockFilterChip(
                    'কম মজুত / Low Stock',
                    StockStatus.lowStock,
                  ),
                  _stockFilterChip(
                    'মজুত নেই / Out of Stock',
                    StockStatus.outOfStock,
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(12, 6, 12, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: StatusPillBadge.verified(
                  label: 'নিবন্ধিত, নমুনা ও কমিউনিটি মানচিত্র · '
                      'Partner, sample & community map',
                  compact: true,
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
                    SizedBox(
                      height: 40,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 8),
                              ),
                              onPressed: () =>
                                  _loadPharmacies(promptIfDenied: true),
                              icon: const Icon(Icons.my_location_rounded,
                                  size: 16),
                              label: const Text('Locate Me / আমার অবস্থান'),
                            ),
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 8),
                              ),
                              onPressed: _location == null
                                  ? null
                                  : () => LocationService.shareLocation(
                                        context,
                                        _location!,
                                      ),
                              icon: const Icon(Icons.share_location_rounded,
                                  size: 16),
                              label: const Text(
                                  'Share Location / লোকেশন শেয়ার'),
                            ),
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 8),
                              ),
                              onPressed: _searchCurrentMapArea,
                              icon:
                                  const Icon(Icons.refresh_rounded, size: 16),
                              label:
                                  const Text('Search this area / রিফ্রেশ'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (widget.medicine != null) ...[
                      const SizedBox(height: 10),
                      _buildGenericAlternatives(),
                    ],
                    const SizedBox(height: 12),
                    ...pharmacies.map(_buildPharmacyCard),
                    const SizedBox(height: 8),
                    Center(
                      child: Text(
                        'BUBT capstone prototype',
                        style: theme.textTheme.labelSmall,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stockFilterChip(String label, String? status) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: FilterChip(
          label: Text(label),
          selected: _stockFilter == status,
          selectedColor: AppColors.primaryTealLight,
          checkmarkColor: AppColors.primaryTeal,
          onSelected: (_) => setState(() => _stockFilter = status),
        ),
      );

  void _searchCurrentMapArea() {
    LatLng? center;
    try {
      center = _mapController.camera.center;
    } catch (_) {}
    if (center != null) {
      _loadPharmacies(
        overrideLocation: UserLocation(
          latitude: center.latitude,
          longitude: center.longitude,
          isSample: _location?.isSample ?? true,
        ),
      );
    } else {
      _loadPharmacies();
    }
  }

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
    return GlassCard(
      padding: EdgeInsets.zero,
      borderRadius: 20,
      child: LiveLocationMap(
        key: const ValueKey('nearby-pharmacies-map'),
        mapController: _mapController,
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
                    color: pharmacy.source == 'unverified_osm'
                        ? AppColors.textHint
                        : _stockColor(pharmacy),
                    size: 36,
                  ),
                ),
              ),
            )
            .toList(),
        height: 240,
      ),
    );
  }

  Widget _buildGenericAlternatives() {
    final medicine = widget.medicine!;
    if (_alternativesLoading) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_alternativesError != null) {
      return GlassCard(
        padding: const EdgeInsets.all(4),
        child: ListTile(
          title: const Text(
            'বিকল্পের তথ্য লোড হয়নি / Could not load alternatives',
          ),
          subtitle: Text(_alternativesError!),
          trailing: IconButton(
            onPressed: _loadPharmacies,
            icon: const Icon(Icons.refresh),
          ),
        ),
      );
    }

    final currentItems = _inventoryByPharmacy.values
        .expand((inventory) => inventory.items)
        .where((item) => item.medicineId == medicine.id);
    final outOfStock = !currentItems.any(
      (item) => item.stockStatus == StockStatus.inStock,
    );
    final cheaper = _alternatives.any(
      (item) =>
          medicine.mrp != null &&
          item.medicine.mrp != null &&
          item.medicine.mrp! < medicine.mrp!,
    );
    return GenericAlternativesSection(
      selectedMedicine: medicine,
      alternatives: _alternatives,
      emphasize: outOfStock || cheaper,
      onViewPharmacy: _viewAlternativePharmacy,
    );
  }

  Future<void> _viewAlternativePharmacy(
    AlternativePharmacyModel pharmacy,
  ) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PharmacyInventoryScreen(
          pharmacyId: pharmacy.pharmacyId,
          pharmacyName: pharmacy.pharmacyName,
          inventoryService: _inventoryService,
        ),
      ),
    );
  }

  String _stockLabel(PharmacyModel pharmacy) {
    if (pharmacy.source == 'unverified_osm') {
      return 'Community Map · স্টক তথ্য নেই';
    }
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
    final theme = Theme.of(context);
    final location = _location;
    final km = location == null
        ? pharmacy.distanceKm
        : _distanceFor(pharmacy, location);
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
    final isCommunity = pharmacy.source == 'unverified_osm';
    final isPartner = pharmacy.source == 'partner';
    final stockSummary = _stockLabel(pharmacy);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        padding: const EdgeInsets.all(16),
        borderRadius: 20,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: isCommunity
                  ? null
                  : () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => PharmacyInventoryScreen(
                            pharmacyId: pharmacy.id,
                            pharmacyName: pharmacy.name,
                          ),
                        ),
                      ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.primaryTealLight,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.local_pharmacy_rounded,
                      color: AppColors.primaryTeal,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                pharmacy.name,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (!isCommunity)
                              StatusPillBadge.fromStatus(
                                stockSummary,
                                compact: true,
                              ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          pharmacy.statusBadge,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: isCommunity
                                ? AppColors.textSecondary
                                : AppColors.primaryTeal,
                          ),
                        ),
                        if (pharmacy.address != null)
                          Text(
                            pharmacy.address!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                        const SizedBox(height: 4),
                        Text(
                          distance,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: AppColors.primaryTeal,
                          ),
                        ),
                        if (inventory != null)
                          for (final item in matchingItems)
                            Text(
                              '${item.medicine?.brandName ?? 'ওষুধ / Medicine'}: '
                              '${item.stockStatusLabel}',
                              style: theme.textTheme.bodySmall,
                            )
                        else
                          Text(
                            isCommunity
                                ? pharmacy.statusBadge
                                : _inventoryErrors[pharmacy.id] == null
                                    ? 'স্টক তথ্য নেই · No stock data'
                                    : 'স্টক লোড হয়নি · '
                                        '${_inventoryErrors[pharmacy.id]}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 4,
              children: [
                TextButton.icon(
                  onPressed: () => _openDirections(pharmacy),
                  icon: const Icon(Icons.directions_outlined),
                  label: const Text('দিকনির্দেশনা / Directions'),
                ),
                if (isCommunity)
                  TextButton.icon(
                    onPressed: pharmacy.phone == null
                        ? null
                        : () => _callPharmacy(pharmacy),
                    icon: const Icon(Icons.call_outlined),
                    label: const Text('কল / Call'),
                  ),
                if (isPartner && pharmacy.phone?.isNotEmpty == true) ...[
                  TextButton.icon(
                    onPressed: () => _callPharmacy(pharmacy),
                    icon: const Icon(Icons.call_outlined),
                    label: const Text('কল / Call'),
                  ),
                  TextButton.icon(
                    onPressed: () => _openWhatsApp(pharmacy),
                    icon: const Icon(Icons.chat_outlined),
                    label: const Text('WhatsApp'),
                  ),
                ],
                if (!isCommunity)
                  TextButton.icon(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PharmacyInventoryScreen(
                          pharmacyId: pharmacy.id,
                          pharmacyName: pharmacy.name,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.shopping_bag_outlined),
                    label: const Text('অর্ডার / মজুত দেখুন'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _callPharmacy(PharmacyModel pharmacy) async {
    final phone = pharmacy.phone;
    if (phone == null || phone.trim().isEmpty) return;
    await _launchContact(
      Uri(scheme: 'tel', path: phone),
      'ফোন অ্যাপ খোলা যায়নি · Could not open phone app',
    );
  }

  Future<void> _openWhatsApp(PharmacyModel pharmacy) async {
    final phone = pharmacy.phone;
    if (phone == null || phone.trim().isEmpty) return;
    var number = phone.replaceAll(RegExp(r'\D'), '');
    if (number.startsWith('0')) {
      number = '88${number.substring(1)}';
    }
    if (number.length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('ফোন নম্বরটি সঠিক নয় · Invalid phone number'),
        ),
      );
      return;
    }
    await _launchContact(
      Uri.https('wa.me', '/$number'),
      'WhatsApp খোলা যায়নি · Could not open WhatsApp',
    );
  }

  Future<void> _launchContact(Uri uri, String errorLabel) async {
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(errorLabel)),
        );
      }
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$errorLabel · $error')),
      );
    }
  }
}
