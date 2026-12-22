import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import '../../shared/localization/tr.dart';

class NearbyPharmaciesScreen extends StatefulWidget {
  final PharmacyService? pharmacyService;
  final InventoryService? inventoryService;
  final LocationService? locationService;
  final MedicineService? medicineService;
  final MedicineModel? medicine;
  final Future<RouteResult> Function({
    required double originLat,
    required double originLng,
    required double destLat,
    required double destLng,
  })? routeFetcher;

  const NearbyPharmaciesScreen({
    super.key,
    this.pharmacyService,
    this.inventoryService,
    this.locationService,
    this.medicineService,
    this.medicine,
    this.routeFetcher,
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
  final ScrollController _listController = ScrollController();
  UserLocation? _location;
  LatLng? _searchCenter;
  DateTime? _routedAt;
  PharmacyModel? _selectedPharmacy;
  RouteResult? _activeRoute;
  bool _routeLoading = false;
  bool _usingCachedFallback = false;
  bool _isLoading = true;
  bool _alternativesLoading = false;
  String? _error;
  String? _alternativesError;
  String? _stockFilter;
  static const _radiusKm = 10.0;
  static const _inventoryConcurrency = 4;
  final Set<String> _inventoryPending = {};
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    _loadNearbyPharmacies();
  }

  @override
  void dispose() {
    _mapController.dispose();
    _listController.dispose();
    super.dispose();
  }

  Future<void> _loadPharmacies({LatLng? searchCenter}) =>
      _loadNearbyPharmacies(searchCenter: searchCenter);

  Future<void> _loadNearbyPharmacies({LatLng? searchCenter}) async {
    // Only the newest load may update the screen; older replies are ignored.
    final generation = ++_loadGeneration;
    bool isStale() => !mounted || generation != _loadGeneration;

    setState(() {
      _isLoading = true;
      _error = null;
      _searchCenter = searchCenter;
      _selectedPharmacy = null;
      _activeRoute = null;
      _routeLoading = false;
    });
    // Searching another area must not move the user's own position.
    final location = searchCenter != null && _location != null
        ? _location!
        : await _locationService.resolveLocationInteractive(context);
    if (isStale()) return;
    setState(() => _location = location);
    final center = searchCenter ??
        LatLng(location.latitude, location.longitude);

    if (widget.medicine != null) {
      unawaited(_loadAlternatives(center, isStale));
    }

    var usedFallback = false;
    List<PharmacyModel> rawPharmacies = const [];
    try {
      rawPharmacies = await _pharmacyService.getNearbyPharmacies(
        lat: center.latitude,
        lng: center.longitude,
        radiusKm: _radiusKm,
      );
    } catch (_) {
      usedFallback = true;
    }
    if (isStale()) return;

    if (rawPharmacies.isEmpty) {
      usedFallback = true;
      rawPharmacies = await _pharmacyService.getCachedOrSeededPharmacies(
        lat: center.latitude,
        lng: center.longitude,
      );
      if (isStale()) return;
    }

    final pharmacies = rawPharmacies
        .map(
          (item) => item.withDistanceFrom(location.latitude, location.longitude),
        )
        .toList()
      ..sort(
        (a, b) => _distanceFor(a, location).compareTo(_distanceFor(b, location)),
      );
    final withStock = pharmacies
        .where((pharmacy) =>
            pharmacy.source != 'unverified_osm' &&
            !pharmacy.id.startsWith('sample:'))
        .toList();

    // Show the map and list now; stock details fill in afterwards.
    setState(() {
      _pharmacies = pharmacies;
      _usingCachedFallback = usedFallback;
      _inventoryByPharmacy.clear();
      _inventoryErrors.clear();
      _inventoryPending
        ..clear()
        ..addAll(withStock.map((pharmacy) => pharmacy.id));
      _isLoading = false;
      _error = null;
    });
    await _loadInventories(withStock, isStale);
  }

  Future<void> _loadAlternatives(
    LatLng center,
    bool Function() isStale,
  ) async {
    setState(() {
      _alternativesLoading = true;
      _alternativesError = null;
    });
    try {
      final alternatives = await _medicineService.getGenericAlternatives(
        widget.medicine!.id,
        lat: center.latitude,
        lng: center.longitude,
        radiusKm: _radiusKm,
      );
      if (isStale()) return;
      setState(() {
        _alternatives = alternatives;
        _alternativesLoading = false;
      });
    } catch (error) {
      if (isStale()) return;
      setState(() {
        _alternativesError = ApiErrorMessage.clean(
          error,
          fallback: tr('বিকল্প ওষুধ লোড করা যায়নি', 'Could not load alternatives'),
        );
        _alternativesLoading = false;
      });
    }
  }

  /// Loads stock nearest-first, a few pharmacies at a time.
  Future<void> _loadInventories(
    List<PharmacyModel> pharmacies,
    bool Function() isStale,
  ) async {
    var next = 0;
    Future<void> worker() async {
      while (next < pharmacies.length && !isStale()) {
        final pharmacy = pharmacies[next++];
        PharmacyInventoryData? inventory;
        String? message;
        try {
          inventory = await _inventoryService.getPharmacyInventory(pharmacy.id);
        } catch (error) {
          message = ApiErrorMessage.clean(
            error,
            fallback: tr('স্টক তথ্য লোড করা যায়নি', 'Could not load stock details'),
          );
        }
        if (isStale()) return;
        setState(() {
          _inventoryPending.remove(pharmacy.id);
          if (inventory != null) {
            _inventoryByPharmacy[pharmacy.id] = inventory;
          } else {
            _inventoryErrors[pharmacy.id] = message!;
          }
        });
      }
    }

    await Future.wait([
      for (var i = 0; i < _inventoryConcurrency; i++) worker(),
    ]);
  }

  /// Keeps distances and the route right while the user is moving.
  void _onLiveLocation(UserLocation location) {
    final previous = _location;
    if (!mounted || previous == null) return;
    final movedMeters = haversineDistanceKm(
          fromLatitude: previous.latitude,
          fromLongitude: previous.longitude,
          toLatitude: location.latitude,
          toLongitude: location.longitude,
        ) *
        1000;
    // Small steps are drawn by the map itself; no need to rebuild the list.
    if (movedMeters < 40) return;
    setState(() => _location = location);

    final route = _activeRoute;
    final pharmacy = _selectedPharmacy;
    final routedAt = _routedAt;
    if (route == null || pharmacy == null || _routeLoading) return;
    final offRoute = route.isDirectFallback ||
        distanceToRouteMeters(
              LatLng(location.latitude, location.longitude),
              route.points,
            ) >
            80;
    final recentlyRouted = routedAt != null &&
        DateTime.now().difference(routedAt) < const Duration(seconds: 20);
    if (offRoute && !recentlyRouted) {
      _showRouteToPharmacy(pharmacy, isUpdate: true);
    }
  }

  Future<void> _showRouteToPharmacy(
    PharmacyModel pharmacy, {
    bool isUpdate = false,
  }) async {
    final location = _location;
    final destLat = pharmacy.latitude;
    final destLng = pharmacy.longitude;
    if (location == null || destLat == null || destLng == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr('রুট দেখানোর অবস্থান পাওয়া যায়নি', 'Coordinates unavailable')),
        ),
      );
      return;
    }

    final initialFallback = LocationService.directRouteFallback(
      originLat: location.latitude,
      originLng: location.longitude,
      destLat: destLat,
      destLng: destLng,
    );
    _routedAt = DateTime.now();
    setState(() {
      _selectedPharmacy = pharmacy;
      // The old route stays up while a new one is worked out on the move.
      if (!isUpdate) _activeRoute = initialFallback;
      _routeLoading = true;
    });
    if (!isUpdate && _listController.hasClients) {
      _listController.animateTo(
        0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }

    final fetcher = widget.routeFetcher ??
        ({
          required double originLat,
          required double originLng,
          required double destLat,
          required double destLng,
        }) =>
            LocationService.fetchDrivingRoute(
              originLat: originLat,
              originLng: originLng,
              destLat: destLat,
              destLng: destLng,
            );
    final resolved = await fetcher(
      originLat: location.latitude,
      originLng: location.longitude,
      destLat: destLat,
      destLng: destLng,
    );
    if (!mounted || _selectedPharmacy?.id != pharmacy.id) return;
    setState(() {
      // Losing the connection on the way must not remove a real route.
      if (!isUpdate || !resolved.isDirectFallback || _activeRoute == null) {
        _activeRoute = resolved;
      }
      _routeLoading = false;
    });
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
        SnackBar(
          content: Text(tr('দিকনির্দেশনা পাওয়া যায়নি', 'Location unavailable')),
        ),
      );
      return;
    }
    final userLocation = _location;
    final params = <String, String>{
      'api': '1',
      'destination': '$latitude,$longitude',
      'travelmode': 'driving',
      if (userLocation != null)
        'origin': '${userLocation.latitude},${userLocation.longitude}',
    };
    final uri = Uri.https('www.google.com', '/maps/dir/', params);
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && mounted) {
        await Clipboard.setData(ClipboardData(text: uri.toString()));
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr('ম্যাপ অ্যাপ খোলা যায়নি; গুগল ম্যাপ লিংক কপি হয়েছে', 'Google Maps link copied'),
            ),
          ),
        );
      }
    } on Exception {
      await Clipboard.setData(ClipboardData(text: uri.toString()));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr('গুগল ম্যাপ লিংক কপি হয়েছে', 'Google Maps link copied'),
          ),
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
        title: Text(
          tr('কাছের ফার্মেসি', 'Nearby pharmacies'),
          style: const TextStyle(fontWeight: FontWeight.bold),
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
                tintColor: AppColors.tealTintOn(context).withValues(alpha: 0.72),
                child: Row(
                  children: [
                    Icon(
                      Icons.location_on_rounded,
                      size: 18,
                      color: AppColors.accentOn(context),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr('${_location?.label ?? 'অবস্থান খোঁজা হচ্ছে'} · $_radiusKm কিমি', '${_location?.label ?? 'Locating'} · $_radiusKm km'),
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: AppColors.accentOn(context),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            tr('অংশীদার ৫টির কম হলে অবস্থানের স্থানাঙ্ক OpenStreetMap-এ পাঠানো হবে', 'Coordinates are sent to OpenStreetMap if fewer than five partners are found'),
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
                  _stockFilterChip(tr('সব', 'All'), null),
                  _stockFilterChip(tr('মজুত আছে', 'In Stock'), StockStatus.inStock),
                  _stockFilterChip(
                    tr('কম মজুত', 'Low Stock'),
                    StockStatus.lowStock,
                  ),
                  _stockFilterChip(
                    tr('মজুত নেই', 'Out of Stock'),
                    StockStatus.outOfStock,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    StatusPillBadge.verified(
                      label: tr('নিবন্ধিত, নমুনা ও কমিউনিটি মানচিত্র', 'Partner, sample & community map'),
                      compact: true,
                    ),
                    if (_usingCachedFallback)
                      StatusPillBadge.pending(
                        label: tr('সংরক্ষিত ঢাকার তালিকা', 'Saved Dhaka list'),
                        compact: true,
                      ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: ListStateView(
                // The map stays in place while a new area loads.
                loading: _isLoading && _pharmacies.isEmpty,
                error: _error,
                isEmpty: !_isLoading && _error == null && pharmacies.isEmpty,
                onRetry: _loadPharmacies,
                emptyMessage: _inventoryPending.isNotEmpty
                    ? tr('স্টক লোড হচ্ছে', 'Loading stock')
                    : _stockFilter == null
                    ? tr('কাছাকাছি ফার্মেসি নেই', 'No nearby pharmacies')
                    : tr('এই স্টক অবস্থায় ফার্মেসি নেই', 'No matching pharmacies'),
                child: ListView(
                  controller: _listController,
                  padding: const EdgeInsets.all(12),
                  children: [
                    if (_isLoading) const LinearProgressIndicator(minHeight: 3),
                    _buildMap(pharmacies),
                    if (_selectedPharmacy != null && _activeRoute != null)
                      _buildRouteBanner(_selectedPharmacy!, _activeRoute!),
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
                              onPressed: _loadPharmacies,
                              icon: const Icon(Icons.my_location_rounded,
                                  size: 16),
                              label: Text(tr('আমার অবস্থান', 'Locate me')),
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
                              label: Text(
                                  tr('লোকেশন শেয়ার', 'Share location')),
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
                                  Text(tr('এই এলাকায় খুঁজুন', 'Search this area')),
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
          selectedColor: AppColors.tealTintOn(context),
          checkmarkColor: AppColors.accentOn(context),
          onSelected: (_) => setState(() => _stockFilter = status),
        ),
      );

  void _searchCurrentMapArea() {
    LatLng? center;
    try {
      center = _mapController.camera.center;
    } catch (_) {}
    _loadPharmacies(searchCenter: center);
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
        routePoints: _activeRoute?.points,
        routeIsEstimate: _activeRoute?.isDirectFallback ?? false,
        focus: _searchCenter,
        frameRequest: _loadGeneration,
        watchLocation: _locationService.watchUserLocation,
        onLocationChanged: _onLiveLocation,
        fullScreenFooter: _selectedPharmacy != null && _activeRoute != null
            ? _buildRouteBanner(_selectedPharmacy!, _activeRoute!)
            : null,
        markers: mappedPharmacies
            .map(
              (pharmacy) {
                final selected = _selectedPharmacy?.id == pharmacy.id;
                return Marker(
                  point: LatLng(
                    pharmacy.latitude!,
                    pharmacy.longitude!,
                  ),
                  width: selected ? 48 : 42,
                  height: selected ? 48 : 42,
                  child: GestureDetector(
                    onTap: () => _showRouteToPharmacy(pharmacy),
                    child: Tooltip(
                      message: '${serverText(pharmacy.name)} · ${_stockLabel(pharmacy)}',
                      child: Icon(
                        Icons.location_on,
                        color: selected
                            ? AppColors.primaryTealDark
                            : (pharmacy.source == 'unverified_osm'
                                ? AppColors.textHint
                                : _stockColor(pharmacy)),
                        size: selected ? 42 : 36,
                      ),
                    ),
                  ),
                );
              },
            )
            .toList(),
        height: 240,
      ),
    );
  }

  Widget _buildRouteBanner(PharmacyModel pharmacy, RouteResult route) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: GlassCard(
        key: const ValueKey('nearby-route-banner'),
        padding: const EdgeInsets.all(14),
        borderRadius: 18,
        tintColor: AppColors.tealTintOn(context).withValues(alpha: 0.90),
        borderColor: AppColors.primaryTeal,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.directions_rounded,
                  color: AppColors.accentOn(context),
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    serverText(pharmacy.name),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.accentOn(context),
                    ),
                  ),
                ),
                if (_routeLoading)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  IconButton(
                    tooltip: tr('রুট বন্ধ করুন', 'Close route'),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => setState(() {
                      _selectedPharmacy = null;
                      _activeRoute = null;
                    }),
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              writtenText(pharmacy.displayAddress),
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            if (route.isDirectFallback && !_routeLoading) ...[
              const SizedBox(height: 6),
              Text(
                tr('রাস্তার পথ পাওয়া যায়নি; এটি সরলরেখার আনুমানিক দূরত্ব · Road route unavailable; straight-line estimate only', 'রাস্তার পথ পাওয়া যায়নি; এটি সরলরেখার আনুমানিক দূরত্ব · Road route unavailable; straight-line estimate only'),
                key: const ValueKey('nearby-route-estimate'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.warning,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (route.isDirectFallback && !_routeLoading)
                  TextButton.icon(
                    onPressed: () => _showRouteToPharmacy(pharmacy),
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: Text(tr('আবার চেষ্টা', 'Retry route')),
                  ),
                StatusPillBadge.verified(
                  label: tr(
                    '${route.distanceKm.toStringAsFixed(1)} কিমি · '
                        '~${route.durationMinutes} মিনিট',
                    '${route.distanceKm.toStringAsFixed(1)} km · '
                        '~${route.durationMinutes} mins',
                  ),
                  compact: true,
                ),
                if (route.distanceKm <= 4)
                  StatusPillBadge.verified(
                    label: tr('হেঁটে ~${route.walkingMinutes} মিনিট', '~${route.walkingMinutes} min walk'),
                    compact: true,
                  ),
                FilledButton.icon(
                  onPressed: () => _openDirections(pharmacy),
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                  icon: const Icon(Icons.navigation_rounded, size: 16),
                  label: Text(tr('Google Maps-এ যান', 'Navigate in Google Maps')),
                ),
              ],
            ),
          ],
        ),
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
          title: Text(
            tr('বিকল্পের তথ্য লোড হয়নি', 'Could not load alternatives'),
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
      return tr('কমিউনিটি ম্যাপ · স্টক তথ্য নেই', 'Community map · No stock data');
    }
    final items = _inventoryByPharmacy[pharmacy.id]?.items ?? const [];
    if (items.any((item) => item.stockStatus == StockStatus.inStock)) {
      return tr('মজুত আছে', 'In Stock');
    }
    if (items.any((item) => item.stockStatus == StockStatus.lowStock)) {
      return tr('কম মজুত', 'Low Stock');
    }
    if (items.any((item) => item.stockStatus == StockStatus.outOfStock)) {
      return tr('মজুত নেই', 'Out of Stock');
    }
    return tr('স্টক তথ্য নেই', 'Stock unknown');
  }

  Color _stockColor(PharmacyModel pharmacy) {
    final label = _stockLabel(pharmacy);
    if (label == tr('মজুত আছে', 'In Stock')) return AppColors.success;
    if (label == tr('কম মজুত', 'Low Stock')) return AppColors.warning;
    if (label == tr('মজুত নেই', 'Out of Stock')) return AppColors.danger;
    return AppColors.mutedOn(context);
  }

  Widget _buildPharmacyCard(PharmacyModel pharmacy) {
    final theme = Theme.of(context);
    final location = _location;
    final km = location == null
        ? pharmacy.distanceKm
        : _distanceFor(pharmacy, location);
    final distance = km == null || !km.isFinite
        ? tr('কাছাকাছি', 'Nearby')
        : tr('${km.toStringAsFixed(1)} কিমি দূরে', '${km.toStringAsFixed(1)} km away');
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
              onTap: () => _showRouteToPharmacy(pharmacy),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.tealTintOn(context),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.local_pharmacy_rounded,
                      color: AppColors.accentOn(context),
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
                                serverText(pharmacy.name),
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
                        if (pharmacy.statusBadge != 'Sample data')
                          Text(
                          serverText(pharmacy.statusBadge),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: isCommunity
                                ? AppColors.mutedOn(context)
                                : AppColors.primaryTeal,
                          ),
                        ),
                        Text(
                          writtenText(pharmacy.displayAddress),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          distance,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: AppColors.accentOn(context),
                          ),
                        ),
                        if (inventory != null)
                          for (final item in matchingItems)
                            Text(
                              '${item.medicine?.brandName ?? tr('ওষুধ', 'Medicine')}: '
                              '${StockStatus.getLabel(item.stockStatus)}',
                              style: theme.textTheme.bodySmall,
                            )
                        else
                          Text(
                            isCommunity
                                ? serverText(pharmacy.statusBadge)
                                : _inventoryPending.contains(pharmacy.id)
                                    ? tr('স্টক লোড হচ্ছে', 'Loading stock')
                                : _inventoryErrors[pharmacy.id] == null
                                    ? tr('স্টক তথ্য নেই', 'No stock data')
                                    : tr('স্টক লোড হয়নি', 'Could not load stock'),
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
                  onPressed: () => _showRouteToPharmacy(pharmacy),
                  icon: const Icon(Icons.route_rounded),
                  label: Text(tr('রাস্তা দেখুন', 'Show Route')),
                ),
                TextButton.icon(
                  onPressed: () => _openDirections(pharmacy),
                  icon: const Icon(Icons.navigation_outlined),
                  label: Text(tr('Google Maps-এ যান', 'Navigate in Google Maps')),
                ),
                if (isCommunity)
                  TextButton.icon(
                    onPressed: pharmacy.phone == null
                        ? null
                        : () => _callPharmacy(pharmacy),
                    icon: const Icon(Icons.call_outlined),
                    label: Text(tr('কল', 'Call')),
                  ),
                if (isPartner && pharmacy.phone?.isNotEmpty == true) ...[
                  TextButton.icon(
                    onPressed: () => _callPharmacy(pharmacy),
                    icon: const Icon(Icons.call_outlined),
                    label: Text(tr('কল', 'Call')),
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
                    label: Text(tr('অর্ডার ও মজুত দেখুন', 'Order and see stock')),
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
      tr('ফোন অ্যাপ খোলা যায়নি', 'Could not open phone app'),
    );
  }

  Future<void> _openWhatsApp(PharmacyModel pharmacy) async {
    final phone = pharmacy.phone;
    if (phone == null || phone.trim().isEmpty) return;
    var number = phone.replaceAll(RegExp(r'\D'), '');
    if (number.startsWith('0')) {
      number = '88$number';
    }
    if (number.length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr('ফোন নম্বরটি সঠিক নয়', 'Invalid phone number')),
        ),
      );
      return;
    }
    await _launchContact(
      Uri.https('wa.me', '/$number'),
      tr('WhatsApp খোলা যায়নি', 'Could not open WhatsApp'),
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
