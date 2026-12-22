import 'dart:async';

import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';

import '../../core/services/inventory_service.dart';
import '../../core/services/medicine_service.dart';
import '../../core/utils/api_error_message.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/list_state.dart';
import '../../shared/widgets/responsive_layout.dart';
import '../../shared/localization/tr.dart';

/// Lets the pharmacy home page steer the stock page.
class OwnerStockController extends ChangeNotifier {
  String group = 'all';
  bool addRequested = false;

  void show(String value) {
    group = value;
    notifyListeners();
  }

  void requestAdd() {
    addRequested = true;
    notifyListeners();
  }
}

class PharmacyOwnerStockScreen extends StatefulWidget {
  final OwnerStockController? controller;
  final VoidCallback? onChanged;
  final InventoryService? inventoryService;
  final MedicineService? medicineService;

  const PharmacyOwnerStockScreen({
    super.key,
    this.controller,
    this.onChanged,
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
  String _group = 'all';
  final _filter = TextEditingController();

  /// Taps on + and - are saved together a moment after the last one.
  static const _saveDelay = Duration(milliseconds: 700);
  final Map<String, Timer> _timers = {};
  final Set<String> _saving = {};

  /// The last count the server confirmed, for rows with unsaved taps.
  final Map<String, int> _confirmed = {};

  /// Rows changed here stay in the list until the filter changes, so that the
  /// next tap cannot land on a different medicine.
  final Set<String> _kept = {};

  @override
  void initState() {
    super.initState();
    widget.controller?.addListener(_onController);
    _load();
  }

  @override
  void dispose() {
    widget.controller?.removeListener(_onController);
    for (final id in _timers.keys.toList()) {
      _saveCount(id);
    }
    _filter.dispose();
    super.dispose();
  }

  void _onController() {
    final controller = widget.controller!;
    if (controller.addRequested) {
      controller.addRequested = false;
      _addMedicine();
      return;
    }
    setState(() {
      _group = controller.group;
      _filter.clear();
      _kept.clear();
    });
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await _inventory.getOwnerInventory();
      if (!mounted) return;
      for (final item in items) {
        // Taps that are not saved yet stay on the screen.
        final id = item['medicine_id']?.toString() ?? '';
        final current = _find(id);
        if (_confirmed.containsKey(id) && current != null) {
          _setCount(item, _count(current));
        }
      }
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      final isNotFound = ApiErrorMessage.isMissingPharmacy(error);
      setState(() {
        if (isNotFound) {
          _items = [];
          _error = null;
        } else {
          _error = ApiErrorMessage.clean(
            error,
            fallback: tr('স্টক লোড করা যায়নি', 'Could not load inventory'),
          );
        }
        _loading = false;
      });
    }
  }

  Future<void> _editStock({
    required String medicineId,
    required String name,
    int quantity = 0,
    double? price,
  }) async {
    final values = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _StockEditorDialog(
        name: name,
        quantity: quantity,
        price: price,
      ),
    );
    if (values == null || !mounted) return;
    // The number typed here replaces any taps that are still waiting.
    _timers.remove(medicineId)?.cancel();
    _confirmed.remove(medicineId);
    _kept.add(medicineId);
    await _saveStock(medicineId, values);
  }

  Map<String, dynamic>? _find(String id) {
    for (final item in _items) {
      if (item['medicine_id']?.toString() == id) return item;
    }
    return null;
  }

  static int _count(Map<String, dynamic> item) =>
      (item['quantity'] as num?)?.toInt() ?? 0;

  static double? _price(Map<String, dynamic> item) =>
      (item['price_per_unit'] as num?)?.toDouble();

  static void _setCount(Map<String, dynamic> item, int quantity) {
    item['quantity'] = quantity;
    item['stock_status'] = StockStatus.forQuantity(quantity);
  }

  void _changeCount(Map<String, dynamic> item, int change) {
    final id = item['medicine_id']?.toString() ?? '';
    final quantity = _count(item);
    if (quantity + change < 0) return;
    setState(() {
      _confirmed.putIfAbsent(id, () => quantity);
      _kept.add(id);
      _setCount(item, quantity + change);
    });
    _timers[id]?.cancel();
    _timers[id] = Timer(_saveDelay, () => _saveCount(id));
  }

  Future<void> _saveCount(String id) async {
    _timers.remove(id)?.cancel();
    final item = _find(id);
    if (item == null) return;
    if (_saving.contains(id)) {
      // One save at a time, so an older number cannot arrive last.
      if (mounted) _timers[id] = Timer(_saveDelay, () => _saveCount(id));
      return;
    }
    final quantity = _count(item);
    _saving.add(id);
    try {
      await _inventory.updateOwnerInventory(
        medicineId: id,
        stockStatus: StockStatus.forQuantity(quantity),
        quantity: quantity,
        pricePerUnit: _price(item) ?? 0,
      );
      if (!mounted) return;
      if (_timers.containsKey(id)) {
        _confirmed[id] = quantity;
      } else {
        _confirmed.remove(id);
      }
      widget.onChanged?.call();
    } catch (error) {
      if (!mounted) return;
      _timers.remove(id)?.cancel();
      final before = _confirmed.remove(id);
      setState(() {
        final current = _find(id);
        if (current != null && before != null) _setCount(current, before);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ApiErrorMessage.clean(
              error,
              fallback:
                  tr('স্টক সংরক্ষণ করা যায়নি', 'Could not save the stock'),
            ),
          ),
        ),
      );
    } finally {
      _saving.remove(id);
    }
  }

  Future<void> _saveStock(
    String medicineId,
    Map<String, dynamic> values,
  ) async {
    try {
      await _inventory.updateOwnerInventory(
        medicineId: medicineId,
        stockStatus: values['stock_status'] as String,
        quantity: values['quantity'] as int,
        pricePerUnit: values['price_per_unit'] as double,
      );
      widget.onChanged?.call();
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
      price: medicine.mrp,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Text(tr('স্টক', 'Stock')),
        actions: [
          TextButton.icon(
            key: const ValueKey('owner-add-medicine'),
            onPressed: _addMedicine,
            icon: const Icon(Icons.add),
            label: Text(tr('ওষুধ যোগ করুন', 'Add medicine')),
          ),
          IconButton(
            tooltip: tr('রিফ্রেশ', 'Refresh'),
            onPressed: _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ListStateView(
        loading: _loading && _items.isEmpty,
        error: _error,
        isEmpty: !_loading && _error == null && _items.isEmpty,
        onRetry: _load,
        emptyMessage: tr('স্টকে ওষুধ নেই', 'No medicines in stock'),
        child: ResponsivePageContainer(child: _content()),
      ),
    );
  }

  Widget _content() {
    final query = _filter.text.trim().toLowerCase();
    int count(String group) => group == 'all'
        ? _items.length
        : _items.where((row) => StockStatus.groupOf(row) == group).length;
    final visible = _items.where((row) {
      if (_group != 'all' &&
          StockStatus.groupOf(row) != _group &&
          !_kept.contains(row['medicine_id']?.toString())) {
        return false;
      }
      return query.isEmpty ||
          '${row['brand_name']} ${row['generic_name'] ?? ''}'
              .toLowerCase()
              .contains(query);
    }).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: TextField(
            key: const ValueKey('owner-stock-search'),
            controller: _filter,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: tr('ওষুধের নাম লিখুন', 'Type a medicine name'),
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _filter.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: tr('মুছুন', 'Clear'),
                      onPressed: () => setState(_filter.clear),
                      icon: const Icon(Icons.close),
                    ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              for (final (index, (group, label)) in [
                ('all', tr('সব', 'All')),
                (StockStatus.inStock, tr('আছে', 'In Stock')),
                (StockStatus.lowStock, tr('কম', 'Low')),
                (StockStatus.outOfStock, tr('শেষ', 'Empty')),
              ].indexed) ...[
                if (index > 0) const SizedBox(width: 8),
                Expanded(child: _filterButton(group, label, count(group))),
              ],
            ],
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: visible.isEmpty
              ? Center(
                  child: Text(
                    tr('এই তালিকায় কোনো ওষুধ নেই',
                        'No medicines in this list'),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: visible.length,
                  itemBuilder: (context, index) => _row(visible[index]),
                ),
        ),
      ],
    );
  }

  Widget _filterButton(String group, String label, int count) {
    final color = _groupColor(group);
    final selected = _group == group;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = selected ? Colors.white : AppColors.inkOn(context);
    return Semantics(
      selected: selected,
      child: Material(
        color: selected
            ? Color.lerp(color, Colors.black, 0.18)
            : color.withValues(alpha: isDark ? 0.24 : 0.10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: color.withValues(alpha: 0.6)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('owner-stock-filter-$group'),
          onTap: () => setState(() {
            _group = group;
            _kept.clear();
          }),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            child: Column(
              children: [
                Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: ink,
                  ),
                ),
                FittedBox(
                  child: Text(
                    label,
                    style: TextStyle(fontWeight: FontWeight.w600, color: ink),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(Map<String, dynamic> item) {
    final theme = Theme.of(context);
    final id = item['medicine_id']?.toString() ?? '';
    final name = item['brand_name']?.toString() ?? tr('ওষুধ', 'Medicine');
    final quantity = _count(item);
    final price = _price(item);
    void edit() => _editStock(
          medicineId: id,
          name: name,
          quantity: quantity,
          price: price,
        );
    final generic = item['generic_name']?.toString() ?? '';
    final about = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          name,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: AppColors.inkOn(context),
          ),
        ),
        if (generic.isNotEmpty)
          Text(
            generic,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.mutedOn(context),
            ),
          ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 10,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              price == null
                  ? tr('দাম দেওয়া নেই', 'No price')
                  : '৳${price.toStringAsFixed(2)}',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: AppColors.inkOn(context),
              ),
            ),
            _StockPill(
              key: ValueKey('owner-stock-pill-$id'),
              group: StockStatus.groupOf(item),
            ),
          ],
        ),
      ],
    );
    // Without a price there is nothing correct to save, so ask for it first.
    void change(int by) => price == null ? edit() : _changeCount(item, by);
    final controls = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.filledTonal(
          key: ValueKey('owner-stock-minus-$id'),
          tooltip: tr('একটি কমান', 'One less'),
          onPressed: quantity > 0 ? () => change(-1) : null,
          icon: const Icon(Icons.remove),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 58),
          child: Text(
            '$quantity',
            key: ValueKey('owner-stock-quantity-$id'),
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              color: AppColors.inkOn(context),
            ),
          ),
        ),
        IconButton.filledTonal(
          key: ValueKey('owner-stock-plus-$id'),
          tooltip: tr('একটি বাড়ান', 'One more'),
          onPressed: () => change(1),
          icon: const Icon(Icons.add),
        ),
        const SizedBox(width: 10),
        OutlinedButton(
          key: ValueKey('owner-stock-edit-$id'),
          onPressed: edit,
          child: Text(tr('বদলান', 'Edit')),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        padding: EdgeInsets.zero,
        borderRadius: 16,
        child: InkWell(
          key: ValueKey('owner-stock-item-$id'),
          borderRadius: BorderRadius.circular(16),
          onTap: edit,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: LayoutBuilder(
              builder: (context, constraints) => constraints.maxWidth < 560
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [about, const SizedBox(height: 10), controls],
                    )
                  : Row(
                      children: [
                        Expanded(child: about),
                        const SizedBox(width: 12),
                        controls,
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

Color _groupColor(String group) => switch (group) {
      StockStatus.inStock => const Color(0xFF16A34A),
      StockStatus.lowStock => const Color(0xFFD97706),
      StockStatus.outOfStock => const Color(0xFFDC2626),
      _ => const Color(0xFF2563EB),
    };

class _StockPill extends StatelessWidget {
  final String group;

  const _StockPill({super.key, required this.group});

  @override
  Widget build(BuildContext context) {
    final color = _groupColor(group);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Text(
        StockStatus.ownerLabel(group),
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: Color.lerp(
            color,
            isDark ? Colors.white : Colors.black,
            isDark ? 0.55 : 0.35,
          ),
        ),
      ),
    );
  }
}

/// Asks only for the number of pieces and the price; the status follows.
class _StockEditorDialog extends StatefulWidget {
  final String name;
  final int quantity;
  final double? price;

  const _StockEditorDialog({
    required this.name,
    required this.quantity,
    required this.price,
  });

  @override
  State<_StockEditorDialog> createState() => _StockEditorDialogState();
}

class _StockEditorDialogState extends State<_StockEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _quantity = TextEditingController(text: '${widget.quantity}');
  late final _price =
      TextEditingController(text: widget.price?.toStringAsFixed(2) ?? '');

  @override
  void dispose() {
    _quantity.dispose();
    _price.dispose();
    super.dispose();
  }

  int get _pieces => int.tryParse(_quantity.text.trim()) ?? 0;

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(context, {
      'stock_status': StockStatus.forQuantity(_pieces),
      'quantity': _pieces,
      'price_per_unit': double.parse(_price.text.trim()),
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.name),
      content: SizedBox(
        width: 400,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 6),
                TextFormField(
                  key: const ValueKey('owner-edit-quantity'),
                  controller: _quantity,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: tr('কয়টি আছে', 'How many you have'),
                  ),
                  validator: (value) {
                    final parsed = int.tryParse(value?.trim() ?? '');
                    if (parsed == null || parsed < 0) {
                      return tr('শূন্য বা তার বেশি দিন', 'Enter 0 or more');
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final amount in const [10, 50, 100])
                      ActionChip(
                        label: Text('+$amount'),
                        onPressed: () => setState(
                          () => _quantity.text = '${_pieces + amount}',
                        ),
                      ),
                    _StockPill(group: StockStatus.forQuantity(_pieces)),
                  ],
                ),
                const SizedBox(height: 14),
                TextFormField(
                  key: const ValueKey('owner-edit-price'),
                  controller: _price,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: tr('একটির দাম (৳)', 'Price for one (৳)'),
                  ),
                  validator: (value) {
                    final parsed = double.tryParse(value?.trim() ?? '');
                    if (parsed == null || !parsed.isFinite || parsed < 0) {
                      return tr('সঠিক দাম দিন', 'Enter a valid price');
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
          child: Text(tr('বাতিল', 'Cancel')),
        ),
        FilledButton(
          onPressed: _save,
          child: Text(tr('সংরক্ষণ', 'Save')),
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
      title: Text(tr('ওষুধ যোগ করুন', 'Add medicine')),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _controller,
              decoration: InputDecoration(
                labelText: tr('ওষুধ খুঁজুন', 'Search catalog'),
                suffixIcon: IconButton(
                  onPressed: _searching ? null : _search,
                  icon: const Icon(Icons.search),
                ),
              ),
              onSubmitted: (_) => _search(),
            ),
            if (_searching) const LinearProgressIndicator(),
            if (_error != null)
              Text(
                serverText(_error),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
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
          child: Text(tr('বন্ধ', 'Close')),
        ),
      ],
    );
  }
}
