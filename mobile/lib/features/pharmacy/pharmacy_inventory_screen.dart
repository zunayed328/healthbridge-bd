import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';
import '../../core/services/inventory_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/list_state.dart';

class PharmacyInventoryScreen extends StatefulWidget {
  final String pharmacyId;
  final String pharmacyName;
  final InventoryService? inventoryService;

  const PharmacyInventoryScreen({
    super.key,
    required this.pharmacyId,
    required this.pharmacyName,
    this.inventoryService,
  });

  @override
  State<PharmacyInventoryScreen> createState() =>
      _PharmacyInventoryScreenState();
}

class _PharmacyInventoryScreenState extends State<PharmacyInventoryScreen> {
  late final _inventoryService = widget.inventoryService ?? InventoryService();
  PharmacyInventoryData? _data;
  bool _isLoading = true;
  String? _error;
  String? _activeFilter;

  @override
  void initState() {
    super.initState();
    _loadInventory();
  }

  Future<void> _loadInventory({String? filter}) async {
    setState(() {
      _isLoading = true;
      _error = null;
      _activeFilter = filter;
    });
    try {
      final data = await _inventoryService.getPharmacyInventory(
        widget.pharmacyId,
        stockStatusFilter: filter,
      );
      if (!mounted) return;
      setState(() {
        _data = data;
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

  Color _statusColor(String status) {
    switch (status) {
      case StockStatus.inStock:
        return AppColors.success;
      case StockStatus.lowStock:
        return AppColors.warning;
      case StockStatus.outOfStock:
        return AppColors.danger;
      default:
        return AppColors.textSecondary;
    }
  }

  Color _statusBackground(String status) {
    switch (status) {
      case StockStatus.inStock:
        return AppColors.successLight;
      case StockStatus.lowStock:
        return AppColors.warningLight;
      case StockStatus.outOfStock:
        return AppColors.dangerLight;
      default:
        return AppColors.background;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'স্টক ড্যাশবোর্ড / Pharmacy stock',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            Text(
              widget.pharmacyName,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => _loadInventory(filter: _activeFilter),
          ),
        ],
      ),
      body: Column(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Chip(label: Text('নমুনা ডেটা · Sample data')),
            ),
          ),
          if (_data != null) _buildSummaryBar(),
          _buildFilterChips(),
          Expanded(
            child: ListStateView(
              loading: _isLoading,
              error: _error,
              isEmpty: !_isLoading &&
                  _error == null &&
                  (_data == null || _data!.items.isEmpty),
              onRetry: () => _loadInventory(filter: _activeFilter),
              emptyMessage: 'No inventory data found',
              child: _data == null
                  ? const SizedBox.shrink()
                  : _buildInventoryList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryBar() {
    final data = _data!;
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _summaryItem('🟢', data.inStockCount, 'In Stock', AppColors.success),
          _summaryItem(
              '🟡', data.lowStockCount, 'Low Stock', AppColors.warning),
          _summaryItem(
            '🔴',
            data.outOfStockCount,
            'Out of Stock',
            AppColors.danger,
          ),
          _summaryItem(
              '⚫', data.unknownCount, 'Unknown', AppColors.textSecondary),
        ],
      ),
    );
  }

  Widget _summaryItem(String icon, int count, String label, Color color) {
    return Column(
      children: [
        Text(icon, style: const TextStyle(fontSize: 20)),
        Text(
          '$count',
          style: TextStyle(
            color: color,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
        ),
      ],
    );
  }

  Widget _buildFilterChips() {
    const filters = [
      ('All', null),
      ('🟢 In Stock', StockStatus.inStock),
      ('🟡 Low Stock', StockStatus.lowStock),
      ('🔴 Out of Stock', StockStatus.outOfStock),
    ];
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: filters.map((filter) {
            final selected = _activeFilter == filter.$2;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                label: Text(
                  filter.$1,
                  style: TextStyle(
                    color: selected ? Colors.white : AppColors.textPrimary,
                    fontSize: 12,
                  ),
                ),
                selected: selected,
                showCheckmark: false,
                selectedColor: AppColors.primary,
                backgroundColor: AppColors.background,
                onSelected: (_) => _loadInventory(filter: filter.$2),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildInventoryList() {
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _data!.items.length,
      itemBuilder: (_, index) => _buildInventoryCard(_data!.items[index]),
    );
  }

  Widget _buildInventoryCard(InventoryItem item) {
    final color = _statusColor(item.stockStatus);
    final background = _statusBackground(item.stockStatus);
    final medicine = item.medicine;
    final details = [
      medicine?.genericName,
      medicine?.strength,
    ].whereType<String>().where((value) => value.isNotEmpty).join(' • ');

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Center(
                child: Text(item.stockStatusIcon),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    medicine?.brandName ?? 'Unknown Medicine',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (details.isNotEmpty)
                    Text(
                      details,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text(
                        item.stockStatusLabel,
                        style: TextStyle(
                          color: color,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (item.quantity != null)
                        Text(
                          ' • Qty: ${item.quantity}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (item.pricePerUnit != null)
                  Text(
                    '৳${item.pricePerUnit!.toStringAsFixed(2)}',
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                Text(
                  item.freshnessLabel,
                  style: const TextStyle(
                    fontSize: 10,
                    color: AppColors.textHint,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
