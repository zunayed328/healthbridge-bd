import 'package:flutter/material.dart';

import '../../core/services/demo_service.dart';
import '../../core/services/inventory_service.dart';
import '../../core/services/medicine_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/widgets/list_state.dart';

class PharmacyOwnerHomeScreen extends StatefulWidget {
  final DemoService? service;
  final InventoryService? inventoryService;
  final MedicineService? medicineService;

  const PharmacyOwnerHomeScreen({
    super.key,
    this.service,
    this.inventoryService,
    this.medicineService,
  });

  @override
  State<PharmacyOwnerHomeScreen> createState() =>
      _PharmacyOwnerHomeScreenState();
}

class _PharmacyOwnerHomeScreenState extends State<PharmacyOwnerHomeScreen> {
  late final DemoService _service = widget.service ?? DemoService();
  late final InventoryService _inventory =
      widget.inventoryService ?? InventoryService();
  late final MedicineService _medicines =
      widget.medicineService ?? MedicineService();
  Map<String, dynamic>? _dashboard;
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
      final result = await _service.getPharmacyOwnerDashboard();
      if (!mounted) return;
      setState(() {
        _dashboard = result;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  Future<void> _setStockStatus(Map<String, dynamic> item, String status) async {
    final pharmacy = _dashboard?['pharmacy'];
    if (pharmacy is! Map) return;
    final previousQuantity = (item['quantity'] as num?)?.toInt() ?? 0;
    try {
      await _inventory.updatePharmacyInventory(
        pharmacyId: pharmacy['id'].toString(),
        medicineId: item['medicine_id'].toString(),
        stockStatus: status,
        quantity: status == 'out_of_stock'
            ? 0
            : (previousQuantity > 0 ? previousQuantity : 1),
        pricePerUnit: (item['price_per_unit'] as num?)?.toDouble(),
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
    final pharmacy = _dashboard?['pharmacy'];
    if (pharmacy is! Map) return;
    final searchController = TextEditingController();
    var results = <MedicineModel>[];
    var searching = false;
    String? searchError;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('ওষুধ যোগ করুন / Add medicine'),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: searchController,
                  decoration: const InputDecoration(
                    labelText: 'ওষুধ খুঁজুন / Search medicine',
                    suffixIcon: Icon(Icons.search),
                  ),
                  onChanged: (query) async {
                    if (query.trim().length < 2) {
                      setDialogState(() {
                        results = [];
                        searchError = null;
                      });
                      return;
                    }
                    setDialogState(() {
                      searching = true;
                      searchError = null;
                    });
                    try {
                      final matches = await _medicines.searchMedicines(query);
                      if (!dialogContext.mounted) return;
                      setDialogState(() {
                        results = matches;
                        searching = false;
                      });
                    } catch (error) {
                      if (!dialogContext.mounted) return;
                      setDialogState(() {
                        searching = false;
                        searchError =
                            error.toString().replaceFirst('Exception: ', '');
                      });
                    }
                  },
                ),
                if (searching) const LinearProgressIndicator(),
                if (searchError != null)
                  Text(searchError!, style: const TextStyle(color: Colors.red)),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final medicine in results)
                        ListTile(
                          title: Text(medicine.brandName),
                          subtitle: Text(medicine.genericName),
                          onTap: () async {
                            final messenger = ScaffoldMessenger.of(context);
                            Navigator.of(dialogContext).pop();
                            try {
                              await _inventory.updatePharmacyInventory(
                                pharmacyId: pharmacy['id'].toString(),
                                medicineId: medicine.id,
                                stockStatus: 'out_of_stock',
                                quantity: 0,
                                pricePerUnit: medicine.mrp,
                              );
                              await _load();
                            } catch (error) {
                              if (!mounted) return;
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text(
                                    error.toString().replaceFirst(
                                          'Exception: ',
                                          '',
                                        ),
                                  ),
                                ),
                              );
                            }
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('বন্ধ / Close'),
            ),
          ],
        ),
      ),
    );
    searchController.dispose();
  }

  Future<void> _acceptSos(String id) async {
    try {
      await _service.acceptOwnerSos(id);
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _acceptBlood(Map<String, dynamic> request) async {
    final ownerContact = _dashboard?['owner_contact'];
    if (ownerContact is! Map ||
        ownerContact['name'] == null ||
        ownerContact['phone'] == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Add your name and phone in your profile first.')),
      );
      return;
    }
    try {
      await _service.acceptOwnerBlood(
        request['id'].toString(),
        donorName: ownerContact['name'].toString(),
        donorPhone: ownerContact['phone'].toString(),
      );
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('ফার্মেসি হোম / Pharmacy home'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ListStateView(
        loading: _loading,
        error: _error,
        isEmpty: false,
        onRetry: _load,
        emptyMessage: '',
        child: _dashboard == null
            ? const SizedBox.shrink()
            : _buildDashboard(_dashboard!),
      ),
    );
  }

  Widget _buildDashboard(Map<String, dynamic> data) {
    final pharmacy = data['pharmacy'] as Map;
    final today = data['today'] as Map;
    final inventory = (data['inventory'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final sosRequests = (data['incoming_sos'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final bloodRequests = (data['incoming_blood'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final lastCommand = data['last_mock_command'] as Map? ?? const {};

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.local_pharmacy_outlined,
                    color: AppColors.primary, size: 36),
                const SizedBox(height: 8),
                Text(
                  pharmacy['name']?.toString() ?? 'Pharmacy',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const Text('Sample data · DEMO'),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _counter('Views', today['views']),
                    _counter('Searches', today['searches']),
                    _counter('SOS', today['sos']),
                  ],
                ),
                const Divider(),
                Text('Mock WhatsApp · Mock: '
                    '${lastCommand['command'] ?? 'No commands recorded'}'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                'স্টক / Stock',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            FilledButton.icon(
              key: const ValueKey('owner-add-medicine'),
              onPressed: _addMedicine,
              icon: const Icon(Icons.add),
              label: const Text('Add medicine'),
            ),
          ],
        ),
        if (inventory.isEmpty)
          const Card(
            child: ListTile(
              title: Text('No medicines in your inventory yet.'),
            ),
          ),
        for (final item in inventory) _stockCard(item),
        const SizedBox(height: 12),
        Text('Incoming SOS', style: Theme.of(context).textTheme.titleMedium),
        if (sosRequests.isEmpty)
          const Card(child: ListTile(title: Text('No incoming SOS requests.'))),
        for (final request in sosRequests)
          Card(
            child: ListTile(
              title: Text(request['message']?.toString() ?? 'SOS request'),
              subtitle: const Text('Sample data · DEMO'),
              trailing: TextButton(
                onPressed: () => _acceptSos(request['id'].toString()),
                child: const Text('Accept'),
              ),
            ),
          ),
        const SizedBox(height: 12),
        Text('Incoming blood requests',
            style: Theme.of(context).textTheme.titleMedium),
        if (bloodRequests.isEmpty)
          const Card(
            child: ListTile(title: Text('No incoming blood requests.')),
          ),
        for (final request in bloodRequests)
          Card(
            child: ListTile(
              title: Text(
                '${request['blood_group']} · ${request['location']}',
              ),
              subtitle: Text(
                '${request['urgency']} · ${request['units_needed']} unit(s) · '
                'Sample data · DEMO',
              ),
              trailing: TextButton(
                onPressed: () => _acceptBlood(request),
                child: const Text('Accept'),
              ),
            ),
          ),
        const SizedBox(height: 24),
        const Center(
          child: Text(
            'BUBT capstone prototype',
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
      ],
    );
  }

  Widget _counter(String label, dynamic value) => Expanded(
        child: Column(
          children: [
            Text('${value ?? 0}',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            Text(label),
          ],
        ),
      );

  Widget _stockCard(Map<String, dynamic> item) {
    const statuses = {
      'in_stock': 'Available',
      'low_stock': 'Low',
      'out_of_stock': 'Out',
    };
    final current = statuses.containsKey(item['stock_status'])
        ? item['stock_status'].toString()
        : 'out_of_stock';
    return Card(
      child: ListTile(
        title: Text(item['name']?.toString() ?? 'Medicine'),
        subtitle: Text('Quantity: ${item['quantity'] ?? 0}'),
        trailing: DropdownButton<String>(
          key: ValueKey('stock-${item['medicine_id']}'),
          value: current,
          items: statuses.entries
              .map(
                (entry) => DropdownMenuItem(
                  value: entry.key,
                  child: Text(entry.value),
                ),
              )
              .toList(),
          onChanged: (value) {
            if (value != null && value != current) {
              _setStockStatus(item, value);
            }
          },
        ),
      ),
    );
  }
}
