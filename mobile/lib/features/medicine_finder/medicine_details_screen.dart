import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../core/services/inventory_service.dart';
import '../../core/services/medicine_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/list_state.dart';

class MedicineDetailsScreen extends StatefulWidget {
  final MedicineModel medicine;
  final InventoryService? inventoryService;

  const MedicineDetailsScreen({
    super.key,
    required this.medicine,
    this.inventoryService,
  });

  @override
  State<MedicineDetailsScreen> createState() => _MedicineDetailsScreenState();
}

class _MedicineDetailsScreenState extends State<MedicineDetailsScreen>
    with SingleTickerProviderStateMixin {
  late final InventoryService _inventory =
      widget.inventoryService ?? InventoryService();
  late final TabController _tabs = TabController(length: 2, vsync: this);
  late Future<List<MedicineAvailability>> _availability;

  @override
  void initState() {
    super.initState();
    _loadAvailability();
  }

  void _loadAvailability() {
    _availability = _inventory.getMedicineAvailability(widget.medicine.id);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final medicine = widget.medicine;
    return Scaffold(
      appBar: AppBar(title: const Text('ওষুধের বিবরণ / Medicine details')),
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
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Chip(label: Text('নমুনা ডেটা · Sample data')),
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
          return Column(
            children: [
              Expanded(
                child: ListStateView(
                  loading: loading,
                  error: error,
                  isEmpty: !loading && error == null && pharmacies.isEmpty,
                  onRetry: () => setState(_loadAvailability),
                  emptyMessage: 'কাছাকাছি কোনো স্টক তথ্য নেই',
                  child: ListView(
                    padding: const EdgeInsets.all(12),
                    children: [
                      _availabilityMap(pharmacies),
                      const SizedBox(height: 8),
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

  Widget _availabilityMap(List<MedicineAvailability> pharmacies) {
    final located = pharmacies
        .where((item) => item.latitude != null && item.longitude != null)
        .toList();
    if (located.isEmpty) {
      return const Card(
        child: ListTile(
          leading: Icon(Icons.map_outlined, color: AppColors.textSecondary),
          title: Text('মানচিত্রের অবস্থান নেই'),
          subtitle: Text('ফার্মেসির অবস্থান পাওয়া গেলে এখানে দেখানো হবে।'),
        ),
      );
    }
    final center = LatLng(located.first.latitude!, located.first.longitude!);
    return SizedBox(
      height: 220,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: FlutterMap(
          options: MapOptions(initialCenter: center, initialZoom: 12),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.healthbridge.bd',
            ),
            const RichAttributionWidget(
              attributions: [
                TextSourceAttribution('© OpenStreetMap contributors'),
              ],
            ),
            MarkerLayer(
              markers: located
                  .map(
                    (item) => Marker(
                      point: LatLng(item.latitude!, item.longitude!),
                      width: 40,
                      height: 40,
                      child: Tooltip(
                        message: item.pharmacyName,
                        child: const Icon(Icons.location_on,
                            color: AppColors.danger, size: 34),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }
}
