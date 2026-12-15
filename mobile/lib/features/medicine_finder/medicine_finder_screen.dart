import 'package:flutter/material.dart';
import '../../core/services/inventory_service.dart';
import '../../core/services/location_service.dart';
import '../../core/services/medicine_service.dart';
import '../../core/services/medicine_cart_service.dart';
import '../../core/services/payment_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/glass_components.dart';
import '../../shared/widgets/list_state.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../core/services/demo_service.dart';
import '../cart/medicine_cart_screen.dart';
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

  Future<void> _addToCart(MedicineModel medicine) async {
    try {
      final price = medicine.mrp;
      if (price == null || price <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('দাম পাওয়া যায়নি · Price unavailable'),
          ),
        );
        return;
      }
      await medicineCartService.add(
        id: medicine.id,
        name: medicine.brandName,
        unitPrice: price,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('কার্টে যোগ হয়েছে · Added to cart')),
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
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Text(
          'ওষুধ খুঁজুন / Medicine finder',
          style: theme.textTheme.titleLarge,
        ),
        actions: [
          AnimatedBuilder(
            animation: medicineCartService,
            builder: (context, _) => IconButton(
              tooltip: 'কার্ট / Cart',
              icon: Badge(
                label: Text('${medicineCartService.itemCount}'),
                isLabelVisible: medicineCartService.itemCount > 0,
                child: const Icon(Icons.shopping_cart_outlined),
              ),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => MedicineCartScreen(
                    service: _demoService,
                    inventoryService: _inventoryService,
                    paymentService: widget.paymentService,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: ResponsivePageContainer(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            children: [
              _buildSearchHeader(),
              const SizedBox(height: 10),
              _buildSavingsBanner(),
              const SizedBox(height: 12),
              Expanded(child: _buildBody()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchHeader() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isSampleLabel = _catalogDataLabel == 'Sample data' ||
        _catalogDataLabel == 'নমুনা ডেটা · Sample data';

    return GlassCard(
      padding: const EdgeInsets.all(12),
      borderRadius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.darkSurfaceElevated
                  : Colors.white.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isDark ? Colors.white12 : AppColors.border,
              ),
            ),
            child: TextField(
              controller: _searchController,
              onSubmitted: _search,
              decoration: InputDecoration(
                filled: false,
                hintText: 'Search medicine (e.g. Napa, Paracetamol)...',
                hintStyle: theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.textHint,
                ),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: AppColors.primaryTeal,
                ),
                suffixIcon: IconButton(
                  icon: const Icon(
                    Icons.arrow_forward_rounded,
                    color: AppColors.primaryTeal,
                  ),
                  onPressed: () => _search(_searchController.text),
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 13,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Tooltip(
                message: _catalogDataLabel,
                child: StatusPillBadge(
                  label: isSampleLabel
                      ? 'নমুনা ডেটা · Sample data'
                      : 'ডেটার উৎস যাচাই হয়নি / Source not verified',
                  type: StatusPillType.pending,
                  compact: true,
                ),
              ),
              const Spacer(),
              if (_hasSearched && !_isLoading && _error == null)
                StatusPillBadge.inStock(
                  label: '${_medicines.length} টি ফলাফল',
                  compact: true,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSavingsBanner() {
    return const GlassNotificationBanner.info(
      icon: Icons.savings_outlined,
      title: 'সাশ্রয়ী জেনেরিক তুলনা · Generic Savings',
      message:
          'যেকোনো ওষুধে ট্যাপ করে কাছাকাছি ফার্মেসির স্টক (In Stock / Low Stock) ও একই জেনেরিকের সাশ্রয়ী বিকল্প দেখুন।',
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    );
  }

  Widget _buildBody() {
    final theme = Theme.of(context);
    if (!_hasSearched) {
      return Center(
        child: GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
          borderRadius: 24,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: AppColors.primaryTealLight,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(
                  Icons.medication_outlined,
                  size: 34,
                  color: AppColors.primaryTeal,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Search for medicines',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Try searching "Napa" or "Paracetamol"',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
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
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, index) => _buildMedicineCard(_medicines[index]),
      ),
    );
  }

  Widget _buildMedicineCard(MedicineModel medicine) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final hasPrice = medicine.mrp != null && medicine.mrp! > 0;

    return Material(
      color: isDark
          ? AppColors.darkSurface.withValues(alpha: 0.92)
          : Colors.white.withValues(alpha: 0.88),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _showAvailability(medicine),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isDark ? AppColors.glassBorderDark : AppColors.border,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.slateInk.withValues(alpha: isDark ? 0.2 : 0.04),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: medicine.requiresPrescription
                      ? AppColors.warningLight
                      : AppColors.primaryTealLight,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.medication_rounded,
                  color: medicine.requiresPrescription
                      ? AppColors.amberWarmDark
                      : AppColors.primaryTeal,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      medicine.brandName,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${medicine.genericName} • ${medicine.strength ?? ""}',
                      style: theme.textTheme.bodySmall,
                    ),
                    if (medicine.manufacturer != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        medicine.manufacturer!,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: AppColors.textHint,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (hasPrice)
                          const StatusPillBadge.inStock(
                            label: 'In Stock',
                            compact: true,
                          )
                        else
                          const StatusPillBadge.outOfStock(
                            label: 'Out of Stock',
                            compact: true,
                          ),
                        if (medicine.genericName.trim().isNotEmpty)
                          const StatusPillBadge.verified(
                            label: 'Generic Savings',
                            icon: Icons.auto_awesome_rounded,
                            compact: true,
                          ),
                        if (medicine.requiresPrescription)
                          const StatusPillBadge.lowStock(
                            label: 'Rx · Low Stock Check',
                            compact: true,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (medicine.mrp != null)
                    Text(
                      '৳${medicine.mrp!.toStringAsFixed(2)}',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? const Color(0xFF2DD4BF)
                            : AppColors.primaryTeal,
                      ),
                    ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: 84,
                    height: 40,
                    child: ElevatedButton(
                      onPressed: () => _addToCart(medicine),
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(84, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      child: const Text('যোগ'),
                    ),
                  ),
                ],
              ),
            ],
          ),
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
