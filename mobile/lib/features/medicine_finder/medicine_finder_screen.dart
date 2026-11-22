import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/services/inventory_service.dart';
import '../../core/services/medicine_service.dart';
import '../../shared/theme/app_colors.dart';
import '../orders/orders_screen.dart';
import '../../core/services/demo_service.dart';

class MedicineFinderScreen extends StatefulWidget {
  const MedicineFinderScreen({super.key});

  @override
  State<MedicineFinderScreen> createState() => _MedicineFinderScreenState();
}

class _MedicineFinderScreenState extends State<MedicineFinderScreen> {
  final _searchController = TextEditingController();
  final _medicineService = MedicineService();
  final _inventoryService = InventoryService();
  List<MedicineModel> _medicines = [];
  bool _isLoading = false;
  String? _error;
  bool _hasSearched = false;

  Future<void> _search(String query) async {
    if (query.trim().isEmpty) return;
    setState(() {
      _isLoading = true;
      _error = null;
      _hasSearched = true;
    });
    try {
      final results = await _medicineService.searchMedicines(query);
      if (!mounted) return;
      setState(() {
        _medicines = results;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not connect to server. Make sure backend is running.';
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          'Medicine Finder',
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.receipt_long),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const OrdersScreen()),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _buildSearchBar(),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Chip(
                label: Text(
                  'নমুনা ডেটা · Sample data',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
                backgroundColor: AppColors.warningLight,
                side: BorderSide.none,
                visualDensity: VisualDensity.compact,
              ),
            ),
            const SizedBox(height: 16),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: TextField(
        controller: _searchController,
        onSubmitted: _search,
        decoration: InputDecoration(
          hintText: 'Search medicine (e.g. Napa, Paracetamol)...',
          hintStyle: GoogleFonts.poppins(
            color: AppColors.textHint,
            fontSize: 14,
          ),
          prefixIcon: const Icon(
            Icons.search,
            color: AppColors.textSecondary,
          ),
          suffixIcon: IconButton(
            icon: const Icon(Icons.search, color: AppColors.primary),
            onPressed: () => _search(_searchController.text),
          ),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.error_outline,
              size: 48,
              color: AppColors.danger,
            ),
            const SizedBox(height: 16),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      );
    }

    if (!_hasSearched) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.medication_outlined,
              size: 64,
              color: AppColors.primary.withValues(alpha: 0.3),
            ),
            const SizedBox(height: 16),
            Text(
              'Search for medicines',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: AppColors.textSecondary,
              ),
            ),
            Text(
              'Try searching "Napa" or "Paracetamol"',
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: AppColors.textHint,
              ),
            ),
          ],
        ),
      );
    }

    if (_medicines.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.search_off,
              size: 64,
              color: AppColors.textHint.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text(
              'No medicines found',
              style: GoogleFonts.poppins(
                fontSize: 16,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      itemCount: _medicines.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) => _buildMedicineCard(_medicines[index]),
    );
  }

  Widget _buildMedicineCard(MedicineModel medicine) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => _showAvailability(medicine),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: medicine.requiresPrescription
                    ? AppColors.warningLight
                    : AppColors.primaryLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.medication,
                color: medicine.requiresPrescription
                    ? AppColors.warning
                    : AppColors.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    medicine.brandName,
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    '${medicine.genericName} • ${medicine.strength ?? ""}',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  if (medicine.manufacturer != null)
                    Text(
                      medicine.manufacturer!,
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: AppColors.textHint,
                      ),
                    ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (medicine.mrp != null)
                  Text(
                    '৳${medicine.mrp!.toStringAsFixed(2)}',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                if (medicine.requiresPrescription)
                  Container(
                    margin: const EdgeInsets.only(top: 4),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.warningLight,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Rx',
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        color: AppColors.warning,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    TextButton(
                      onPressed: () async {
                        final total = medicine.mrp?.toInt() ?? 0;
                        await DemoService().createOrder(
                          items: [
                            {
                              'name': medicine.brandName,
                              'quantity': 1,
                            }
                          ],
                          total: total,
                        );
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                                'ডেমো অর্ডার তৈরি হয়েছে · Demo payment. No real money is charged.'),
                          ),
                        );
                      },
                      child: const Text('অর্ডার'),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showAvailability(MedicineModel medicine) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _AvailabilitySheet(
        medicine: medicine,
        inventoryService: _inventoryService,
      ),
    );
  }
}

class _AvailabilitySheet extends StatefulWidget {
  final MedicineModel medicine;
  final InventoryService inventoryService;

  const _AvailabilitySheet({
    required this.medicine,
    required this.inventoryService,
  });

  @override
  State<_AvailabilitySheet> createState() => _AvailabilitySheetState();
}

class _AvailabilitySheetState extends State<_AvailabilitySheet> {
  late Future<List<MedicineAvailability>> _availability;

  @override
  void initState() {
    super.initState();
    _availability =
        widget.inventoryService.getMedicineAvailability(widget.medicine.id);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: FutureBuilder<List<MedicineAvailability>>(
          future: _availability,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const SizedBox(
                height: 220,
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (snapshot.hasError) {
              return _message(
                'লোড করা যায়নি / Could not load availability',
                snapshot.error.toString(),
              );
            }
            final pharmacies = snapshot.data ?? const [];
            if (pharmacies.isEmpty) {
              return _message(
                'কোনো ফার্মেসি পাওয়া যায়নি / No pharmacies found',
                'No stock records were returned for this medicine.',
              );
            }
            return _buildList(pharmacies);
          },
        ),
      ),
    );
  }

  Widget _buildList(List<MedicineAvailability> pharmacies) {
    return ListView(
      shrinkWrap: true,
      children: [
        Text(
          'স্টক পাওয়া যায় এমন ফার্মেসি / Pharmacy availability',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        const Chip(
          label: Text('নমুনা ডেটা · Sample data'),
          visualDensity: VisualDensity.compact,
        ),
        ...pharmacies.map(
          (pharmacy) => ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              pharmacy.stockStatus == StockStatus.inStock
                  ? Icons.check_circle
                  : Icons.remove_circle_outline,
              color: pharmacy.stockStatus == StockStatus.inStock
                  ? AppColors.success
                  : AppColors.textSecondary,
            ),
            title: Text(pharmacy.pharmacyName),
            subtitle: Text(
              '${pharmacy.stockStatusLabel} / ${pharmacy.stockStatus}'
              '${pharmacy.distanceKm == null ? '' : ' • ${pharmacy.distanceKm!.toStringAsFixed(1)} km'}',
            ),
          ),
        ),
      ],
    );
  }

  Widget _message(String title, String detail) {
    return SizedBox(
      height: 220,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(title, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(
            detail,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
