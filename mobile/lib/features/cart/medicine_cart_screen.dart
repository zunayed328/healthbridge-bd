import 'package:flutter/material.dart';

import '../../core/services/demo_service.dart';
import '../../core/services/inventory_service.dart';
import '../../core/services/medicine_cart_service.dart';
import '../../core/services/payment_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/glass_components.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../payments/payment_checkout_screen.dart';

class MedicineCartScreen extends StatefulWidget {
  final DemoService? service;
  final InventoryService? inventoryService;
  final PaymentService? paymentService;

  const MedicineCartScreen({
    super.key,
    this.service,
    this.inventoryService,
    this.paymentService,
  });

  @override
  State<MedicineCartScreen> createState() => _MedicineCartScreenState();
}

class _MedicineCartScreenState extends State<MedicineCartScreen> {
  final _addressController = TextEditingController();
  late final _service = widget.service ?? DemoService();
  late final _inventory = widget.inventoryService ?? InventoryService();
  String _deliveryMethod = 'delivery';
  String _paymentMethod = 'cod';
  bool _checkingOut = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    medicineCartService.addListener(_onCartChanged);
  }

  void _onCartChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    medicineCartService.removeListener(_onCartChanged);
    _addressController.dispose();
    super.dispose();
  }

  Future<MedicineAvailability?> _selectPharmacy() async {
    final items = medicineCartService.items;
    if (items.isEmpty) return null;
    final availability = await Future.wait(
      items.map((item) => _inventory.getMedicineAvailability(item.id)),
    );
    final availableByMedicine = availability
        .map((rows) => rows
                .where((row) =>
                    row.pharmacyId.isNotEmpty &&
                    (row.stockStatus == StockStatus.inStock ||
                        row.stockStatus == StockStatus.lowStock))
                .fold<Map<String, MedicineAvailability>>(
              {},
              (map, row) => map..[row.pharmacyId] = row,
            ))
        .toList();
    final firstPharmacies = availableByMedicine.first;
    final sharedIds = firstPharmacies.keys
        .where(
            (id) => availableByMedicine.every((rows) => rows.containsKey(id)))
        .toList();
    if (sharedIds.isEmpty) return null;
    final choices = sharedIds.map((id) => firstPharmacies[id]!).toList();
    if (choices.length == 1) return choices.single;
    if (!mounted) return null;
    return showModalBottomSheet<MedicineAvailability>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(
              title: Text('ফার্মেসি বাছাই করুন / Choose a pharmacy'),
              subtitle:
                  Text('সব কার্ট আইটেমের তালিকা মিলেছে / Cart items matched'),
            ),
            for (final pharmacy in choices)
              ListTile(
                leading: const Icon(Icons.local_pharmacy_outlined),
                title: Text(pharmacy.pharmacyName),
                subtitle: Text(pharmacy.pharmacyAddress ?? ''),
                onTap: () => Navigator.pop(context, pharmacy),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _checkout() async {
    final items = medicineCartService.items;
    if (items.isEmpty) return;
    if (_deliveryMethod == 'delivery' &&
        _addressController.text.trim().isEmpty) {
      setState(
          () => _error = 'ডেলিভারির ঠিকানা লিখুন · Enter a delivery address');
      return;
    }

    setState(() {
      _checkingOut = true;
      _error = null;
    });
    try {
      final pharmacy = await _selectPharmacy();
      if (!mounted) return;
      if (pharmacy == null) {
        setState(() {
          _error =
              'সব আইটেমের জন্য একই ফার্মেসিতে স্টক নেই · No single pharmacy has all items';
        });
        return;
      }
      final total = medicineCartService.total;
      final order = await _service.createOrder(
        pharmacyId: pharmacy.pharmacyId,
        items: items
            .map((item) => {
                  'medicine_id': item.id,
                  'name': item.name,
                  'quantity': item.quantity,
                  'unit_price': item.unitPrice,
                  'line_total': item.total,
                })
            .toList(),
        total: total.round(),
        deliveryMethod: _deliveryMethod,
        paymentMethod: _paymentMethod,
        deliveryAddress: _deliveryMethod == 'delivery'
            ? _addressController.text.trim()
            : null,
      );
      await medicineCartService.clear();
      if (!mounted) return;
      if (_paymentMethod == 'sslcommerz') {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => PaymentCheckoutScreen(
              targetType: 'order',
              targetId: order['id'].toString(),
              amount: total,
              title: 'Pharmacy order (${items.length} items)',
              service: widget.paymentService,
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'অর্ডার তৈরি হয়েছে · Order placed · Cash on delivery',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) setState(() => _error = 'অর্ডার তৈরি করা যায়নি · $error');
    } finally {
      if (mounted) setState(() => _checkingOut = false);
    }
  }

  Future<void> _changeQuantity(String id, int quantity) async {
    try {
      await medicineCartService.setQuantity(id, quantity);
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'কার্ট সংরক্ষণ করা যায়নি · $error');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = medicineCartService.items;

    return Scaffold(
      appBar: AppBar(title: const Text('কার্ট / Medicine cart')),
      bottomNavigationBar: items.isEmpty
          ? null
          : SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                child: Center(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1020),
                    child: GlassCard(
                      padding: const EdgeInsets.all(14),
                      borderRadius: 20,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'মোট · Total: ৳${medicineCartService.total.toStringAsFixed(2)}',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              StatusPillBadge.inStock(
                                label: '${medicineCartService.itemCount} items',
                                compact: true,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          FilledButton.icon(
                            onPressed: _checkingOut ? null : _checkout,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(double.infinity, 48),
                            ),
                            icon: _checkingOut
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.shopping_bag_outlined),
                            label: const Text('অর্ডার করুন · Place order'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
      body: ResponsivePageContainer(
        child: items.isEmpty
            ? Center(
                child: GlassCard(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
                  borderRadius: 22,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.shopping_cart_outlined,
                        size: 42,
                        color: AppColors.primaryTeal,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'কার্ট খালি · Your cart is empty',
                        style: theme.textTheme.titleSmall,
                      ),
                    ],
                  ),
                ),
              )
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  LiquidWaveHeader(
                    borderRadius: 20,
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.20),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.local_pharmacy_outlined,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'কার্ট সারাংশ · Cart Summary',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '${items.length} medicine(s) ready for checkout',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: Colors.white.withValues(alpha: 0.88),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (final item in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: GlassCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        borderRadius: 18,
                        child: ListTile(
                          title: Text(
                            item.name,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(
                            '৳${item.unitPrice.toStringAsFixed(2)} × ${item.quantity}'
                            ' = ৳${item.total.toStringAsFixed(2)}',
                          ),
                          leading: IconButton(
                            tooltip: 'Remove one',
                            onPressed: () =>
                                _changeQuantity(item.id, item.quantity - 1),
                            icon: const Icon(
                              Icons.remove_circle_outline_rounded,
                              color: AppColors.primaryTeal,
                            ),
                          ),
                          trailing: IconButton(
                            tooltip: 'Add one',
                            onPressed: () =>
                                _changeQuantity(item.id, item.quantity + 1),
                            icon: const Icon(
                              Icons.add_circle_outline_rounded,
                              color: AppColors.primaryTeal,
                            ),
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 6),
                  GlassCard(
                    padding: const EdgeInsets.all(16),
                    borderRadius: 20,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ডেলিভারি · Fulfillment',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          initialValue: _deliveryMethod,
                          decoration: const InputDecoration(
                            labelText: 'Fulfillment method',
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'delivery',
                              child: Text('হোম ডেলিভারি · Home Delivery'),
                            ),
                            DropdownMenuItem(
                              value: 'pickup',
                              child:
                                  Text('ফার্মেসি থেকে সংগ্রহ · Store Pickup'),
                            ),
                          ],
                          onChanged: (value) {
                            if (value != null) {
                              setState(() => _deliveryMethod = value);
                            }
                          },
                        ),
                        if (_deliveryMethod == 'delivery') ...[
                          const SizedBox(height: 12),
                          TextField(
                            controller: _addressController,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'ডেলিভারির ঠিকানা · Delivery address',
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        Text(
                          'পেমেন্ট · Payment',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          initialValue: _paymentMethod,
                          decoration: const InputDecoration(
                            labelText: 'Payment method',
                          ),
                          items: [
                            DropdownMenuItem(
                              value: 'cod',
                              child: Text(
                                _deliveryMethod == 'delivery'
                                    ? 'ক্যাশ অন ডেলিভারি · Cash on Delivery'
                                    : 'সংগ্রহের সময় নগদ · Cash at pickup',
                              ),
                            ),
                            const DropdownMenuItem(
                              value: 'sslcommerz',
                              child: Text('SSLCommerz'),
                            ),
                          ],
                          onChanged: (value) {
                            if (value != null) {
                              setState(() => _paymentMethod = value);
                            }
                          },
                        ),
                        if (_paymentMethod == 'sslcommerz') ...[
                          const SizedBox(height: 10),
                          const GlassNotificationBanner.info(
                            message: 'Sandbox - demo, no real money.',
                            padding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    GlassNotificationBanner.emergency(
                      message: _error!,
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}
