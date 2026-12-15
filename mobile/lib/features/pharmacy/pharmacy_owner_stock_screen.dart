import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';

import '../../core/services/inventory_service.dart';
import '../../core/services/medicine_service.dart';
import '../../core/utils/api_error_message.dart';
import '../../shared/widgets/list_state.dart';

class PharmacyOwnerStockScreen extends StatefulWidget {
  final InventoryService? inventoryService;
  final MedicineService? medicineService;

  const PharmacyOwnerStockScreen({
    super.key,
    this.inventoryService,
    this.medicineService,
  });

  @override
  State<PharmacyOwnerStockScreen> createState() =>
      _PharmacyOwnerStockScreenState();
}

class _PharmacyOwnerStockScreenState extends State<PharmacyOwnerStockScreen> {
  late final InventoryService _inventory =
      widget.inventoryService ?? InventoryService();
  late final MedicineService _medicines =
      widget.medicineService ?? MedicineService();
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await _inventory.getOwnerInventory();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      final isNotFound = (error is DioException &&
              error.response?.statusCode == 404) ||
          error.toString().toLowerCase().contains('no pharmacy is assigned');
      setState(() {
        if (isNotFound) {
          _items = [];
          _error = null;
        } else {
          _error = ApiErrorMessage.clean(
            error,
            fallback: 'স্টক লোড করা যায়নি · Could not load inventory',
          );
        }
        _loading = false;
      });
    }
  }

  Future<void> _editStock({
    required String medicineId,
    required String name,
    int quantity = 1,
    double price = 0,
    String status = 'in_stock',
  }) async {
    final values = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _StockEditorDialog(
        name: name,
        quantity: quantity,
        price: price,
        status: status,
      ),
    );
    if (values == null || !mounted) return;

    try {
      await _inventory.updateOwnerInventory(
        medicineId: medicineId,
        stockStatus: values['stock_status'] as String,
        quantity: values['quantity'] as int,
        pricePerUnit: values['price_per_unit'] as double,
      );
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  Future<void> _addMedicine() async {
    final medicine = await showDialog<MedicineModel>(
      context: context,
      builder: (_) => _CatalogSearchDialog(service: _medicines),
    );
    if (medicine == null || !mounted) return;
    await _editStock(
      medicineId: medicine.id,
      name: medicine.brandName,
      price: medicine.mrp ?? 0,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: const Text('স্টক / Pharmacy stock'),
        actions: [
          IconButton(
            tooltip: 'ওষুধ যোগ করুন / Add medicine',
            key: const ValueKey('owner-add-medicine'),
            onPressed: _addMedicine,
            icon: const Icon(Icons.add),
          ),
          IconButton(
            tooltip: 'রিফ্রেশ / Refresh',
            onPressed: _load,
            icon: const Icon(Icons.refresh),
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
          Expanded(
            child: ListStateView(
              loading: _loading,
              error: _error,
              isEmpty: !_loading && _error == null && _items.isEmpty,
              onRetry: _load,
              emptyMessage: 'স্টকে ওষুধ নেই · No medicines in stock',
              child: ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: _items.length,
                itemBuilder: (context, index) {
                  final item = _items[index];
                  final id = item['medicine_id']?.toString() ?? '';
                  final name = item['brand_name']?.toString() ?? 'Medicine';
                  final quantity = (item['quantity'] as num?)?.toInt() ?? 0;
                  final price =
                      (item['price_per_unit'] as num?)?.toDouble() ?? 0;
                  final status =
                      item['stock_status']?.toString() ?? 'out_of_stock';
                  return Card(
                    child: ListTile(
                      key: ValueKey('owner-stock-item-$id'),
                      title: Text(name),
                      subtitle: Text(
                        '${_statusLabel(status)} · '
                        'পরিমাণ / Qty: $quantity · ৳${price.toStringAsFixed(2)}',
                      ),
                      trailing: const Icon(Icons.edit_outlined),
                      onTap: () => _editStock(
                        medicineId: id,
                        name: name,
                        quantity: quantity,
                        price: price,
                        status: status,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text('BUBT capstone prototype'),
          ),
        ],
      ),
    );
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'in_stock':
        return 'উপলভ্য / Available';
      case 'low_stock':
        return 'কম / Low';
      case 'out_of_stock':
        return 'শেষ / Out';
      default:
        return status;
    }
  }
}

class _StockEditorDialog extends StatefulWidget {
  final String name;
  final int quantity;
  final double price;
  final String status;

  const _StockEditorDialog({
    required this.name,
    required this.quantity,
    required this.price,
    required this.status,
  });

  @override
  State<_StockEditorDialog> createState() => _StockEditorDialogState();
}

class _StockEditorDialogState extends State<_StockEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _quantityController =
      TextEditingController(text: '${widget.quantity}');
  late final _priceController = TextEditingController(text: '${widget.price}');
  late String _status = const {
    'in_stock',
    'low_stock',
    'out_of_stock',
  }.contains(widget.status)
      ? widget.status
      : 'out_of_stock';

  @override
  void dispose() {
    _quantityController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final quantity = int.parse(_quantityController.text);
    Navigator.pop(context, {
      'stock_status': _status,
      'quantity': _status == 'out_of_stock' ? 0 : quantity,
      'price_per_unit': double.parse(_priceController.text),
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('স্টক সম্পাদনা / Edit stock: ${widget.name}'),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: _status,
                  decoration:
                      const InputDecoration(labelText: 'অবস্থা / Status'),
                  items: const [
                    DropdownMenuItem(
                      value: 'in_stock',
                      child: Text('উপলভ্য / Available'),
                    ),
                    DropdownMenuItem(
                      value: 'low_stock',
                      child: Text('কম / Low'),
                    ),
                    DropdownMenuItem(
                      value: 'out_of_stock',
                      child: Text('শেষ / Out'),
                    ),
                  ],
                  onChanged: (value) => setState(
                    () => _status = value ?? 'out_of_stock',
                  ),
                ),
                TextFormField(
                  controller: _quantityController,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: 'পরিমাণ / Quantity'),
                  validator: (value) {
                    final parsed = int.tryParse(value ?? '');
                    if (parsed == null || parsed < 0) {
                      return 'শূন্য বা তার বেশি দিন · Enter 0 or more';
                    }
                    if (_status != 'out_of_stock' && parsed == 0) {
                      return 'পরিমাণ দিন · Quantity is required';
                    }
                    return null;
                  },
                ),
                TextFormField(
                  controller: _priceController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration:
                      const InputDecoration(labelText: 'দাম / Price (BDT)'),
                  validator: (value) {
                    final parsed = double.tryParse(value ?? '');
                    if (parsed == null || parsed < 0) {
                      return 'সঠিক দাম দিন · Enter a valid price';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('বাতিল / Cancel'),
        ),
        FilledButton(
          onPressed: _save,
          child: const Text('সংরক্ষণ / Save'),
        ),
      ],
    );
  }
}

class _CatalogSearchDialog extends StatefulWidget {
  final MedicineService service;

  const _CatalogSearchDialog({required this.service});

  @override
  State<_CatalogSearchDialog> createState() => _CatalogSearchDialogState();
}

class _CatalogSearchDialogState extends State<_CatalogSearchDialog> {
  final _controller = TextEditingController();
  List<MedicineModel> _results = [];
  bool _searching = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    if (_controller.text.trim().length < 2) return;
    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      final results =
          await widget.service.searchOwnerCatalog(_controller.text.trim());
      if (!mounted) return;
      setState(() {
        _results = results;
        _searching = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _searching = false;
        _error = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('ওষুধ যোগ করুন / Add medicine'),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _controller,
              decoration: InputDecoration(
                labelText: 'ওষুধ খুঁজুন / Search catalog',
                suffixIcon: IconButton(
                  onPressed: _searching ? null : _search,
                  icon: const Icon(Icons.search),
                ),
              ),
              onSubmitted: (_) => _search(),
            ),
            if (_searching) const LinearProgressIndicator(),
            if (_error != null)
              Text(_error!, style: const TextStyle(color: Colors.red)),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final medicine in _results)
                    ListTile(
                      title: Text(medicine.brandName),
                      subtitle: Text(medicine.genericName),
                      onTap: () => Navigator.pop(context, medicine),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('বন্ধ / Close'),
        ),
      ],
    );
  }
}
