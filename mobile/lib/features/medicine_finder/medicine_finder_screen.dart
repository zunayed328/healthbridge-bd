import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/services/inventory_service.dart';
import '../../core/services/location_service.dart';
import '../../core/services/medicine_service.dart';
import '../../core/services/payment_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/list_state.dart';
import '../orders/orders_screen.dart';
import '../../core/services/demo_service.dart';
import '../payments/payment_checkout_screen.dart';
import 'medicine_details_screen.dart';

class MedicineFinderScreen extends StatefulWidget {
  final MedicineService? medicineService;
  final InventoryService? inventoryService;
  final LocationService? locationService;
  final DemoService? demoService;
  final PaymentService? paymentService;

  const MedicineFinderScreen({
    super.key,
    this.medicineService,
    this.inventoryService,
    this.locationService,
    this.demoService,
    this.paymentService,
  });

  @override
  State<MedicineFinderScreen> createState() => _MedicineFinderScreenState();
}

class _MedicineFinderScreenState extends State<MedicineFinderScreen> {
  final _searchController = TextEditingController();
  late final _medicineService = widget.medicineService ?? MedicineService();
  late final _inventoryService = widget.inventoryService ?? InventoryService();
  late final _locationService = widget.locationService ?? LocationService();
  late final _demoService = widget.demoService ?? DemoService();
  List<MedicineModel> _medicines = [];
  bool _isLoading = false;
  String? _error;
  bool _hasSearched = false;

  String get _catalogDataLabel {
    if (_medicines.isEmpty) return 'নমুনা ডেটা · Sample data';
    final labels = _medicines.map((medicine) => medicine.dataLabel).toSet();
    return labels.length == 1 ? labels.single : 'Catalog data; source varies';
  }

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

  Future<void> _placeOrder(MedicineModel medicine) async {
    try {
      final location = await _locationService.getUserLocation();
      final availability = await _inventoryService.getMedicineAvailability(
        medicine.id,
        lat: location.latitude,
        lng: location.longitude,
      );
      final pharmacies = availability
          .where((item) =>
              item.pharmacyId.isNotEmpty &&
              item.stockStatus != StockStatus.outOfStock)
          .toList();
      if (!mounted) return;
      if (pharmacies.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content:
                Text('এই ওষুধের জন্য কোনো ফার্মেসি নেই · No pharmacy found'),
          ),
        );
        return;
      }

      final pharmacy = await showModalBottomSheet<MedicineAvailability>(
        context: context,
        showDragHandle: true,
        builder: (context) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const ListTile(
                title: Text('ফার্মেসি বাছাই করুন / Choose a pharmacy'),
                subtitle: Text('নমুনা ডেটা · Sample data'),
              ),
              for (final item in pharmacies)
                ListTile(
                  leading: const Icon(Icons.local_pharmacy_outlined),
                  title: Text(item.pharmacyName),
                  subtitle: Text(
                    '${item.stockStatusLabel}'
                    '${item.pharmacyAddress == null ? '' : ' · ${item.pharmacyAddress}'}',
                  ),
                  onTap: () => Navigator.pop(context, item),
                ),
            ],
          ),
        ),
      );
      if (pharmacy == null || !mounted) return;

      final order = await _demoService.createOrder(
        pharmacyId: pharmacy.pharmacyId,
        items: [
          {'name': medicine.brandName, 'quantity': 1},
        ],
        total: medicine.mrp?.toInt() ?? 0,
      );
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PaymentCheckoutScreen(
            targetType: 'order',
            targetId: order['id'].toString(),
            amount: (order['total'] as num?)?.toDouble() ?? medicine.mrp ?? 0,
            title: medicine.brandName,
            service: widget.paymentService,
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'অর্ডার তৈরি করা যায়নি · Could not create order: $error',
          ),
        ),
      );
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
          'ওষুধ খুঁজুন / Medicine finder',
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
              child: Tooltip(
                message: _catalogDataLabel,
                child: Chip(
                  label: Text(
                    _catalogDataLabel == 'Sample data' ||
                            _catalogDataLabel == 'নমুনা ডেটা · Sample data'
                        ? 'নমুনা ডেটা · Sample data'
                        : 'ডেটার উৎস যাচাই হয়নি / Source not verified',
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

    return ListStateView(
      loading: _isLoading,
      error: _error,
      isEmpty: !_isLoading && _error == null && _medicines.isEmpty,
      onRetry: () => _search(_searchController.text),
      emptyMessage: 'No medicines found',
      child: ListView.separated(
        itemCount: _medicines.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, index) => _buildMedicineCard(_medicines[index]),
      ),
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
                  ),
                SizedBox(
                  width: 84,
                  child: ElevatedButton(
                    onPressed: () => _placeOrder(medicine),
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
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MedicineDetailsScreen(
          medicine: medicine,
          inventoryService: _inventoryService,
          locationService: widget.locationService,
          medicineService: _medicineService,
        ),
      ),
    );
  }
}
