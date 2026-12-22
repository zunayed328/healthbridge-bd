import 'dart:typed_data';

import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/services/inventory_service.dart';
import '../../core/services/location_service.dart';
import '../../core/services/medicine_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/localization/tr.dart';

class PrescriptionScanDemoScreen extends StatefulWidget {
  final MedicineService? medicineService;
  final InventoryService? inventoryService;
  final LocationService? locationService;

  const PrescriptionScanDemoScreen({
    super.key,
    this.medicineService,
    this.inventoryService,
    this.locationService,
  });

  @override
  State<PrescriptionScanDemoScreen> createState() =>
      _PrescriptionScanDemoScreenState();
}

class _PrescriptionAvailabilityResult {
  final String medicineName;
  final List<MedicineAvailability> pharmacies;

  const _PrescriptionAvailabilityResult(this.medicineName, this.pharmacies);
}

class _PrescriptionScanDemoScreenState
    extends State<PrescriptionScanDemoScreen> {
  late final MedicineService _medicineService =
      widget.medicineService ?? MedicineService();
  late final InventoryService _inventoryService =
      widget.inventoryService ?? InventoryService();
  late final LocationService _locationService =
      widget.locationService ?? LocationService();
  final ImagePicker _imagePicker = ImagePicker();
  final _textController = TextEditingController();
  final List<TextEditingController> _medicineControllers = [];
  final List<bool> _confirmed = [];
  Uint8List? _imageBytes;
  bool _hasParsed = false;
  bool _searching = false;
  String? _searchError;
  List<_PrescriptionAvailabilityResult> _availabilityResults = [];

  @override
  void dispose() {
    _textController.dispose();
    for (final controller in _medicineControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _parseDemoText() {
    for (final controller in _medicineControllers) {
      controller.dispose();
    }
    _medicineControllers.clear();
    _confirmed.clear();
    final medicines = _textController.text
        .split(RegExp(r'[,;\n]'))
        .map((item) => item.trim())
        .map(
          (item) => item.replaceFirst(
            RegExp(r'^(medicine|medicines|ওষুধ)\s*:\s*', caseSensitive: false),
            '',
          ),
        )
        .where((item) => item.length >= 2)
        .toList();

    setState(() {
      for (final medicine in medicines) {
        _medicineControllers.add(TextEditingController(text: medicine));
        _confirmed.add(false);
      }
      _hasParsed = true;
      _availabilityResults = [];
      _searchError = null;
    });
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final selected = await _imagePicker.pickImage(source: source);
      if (selected == null) return;
      final bytes = await selected.readAsBytes();
      if (!mounted) return;
      setState(() {
        _imageBytes = bytes;
        _availabilityResults = [];
        _searchError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _searchError =
            tr('ছবি বাছাই করা যায়নি', 'Could not choose the image'),
      );
    }
  }

  bool get _allConfirmed =>
      _medicineControllers.isNotEmpty && _confirmed.every((value) => value);

  Future<void> _findAtPharmacy() async {
    if (!_allConfirmed) return;
    setState(() {
      _searching = true;
      _searchError = null;
      _availabilityResults = [];
    });
    try {
      final location = await _locationService.getUserLocation();
      final results = <_PrescriptionAvailabilityResult>[];
      final misses = <String>[];
      for (var index = 0; index < _medicineControllers.length; index++) {
        if (!_confirmed[index]) continue;
        final name = _medicineControllers[index].text.trim();
        if (name.isEmpty) continue;
        final matches = await _medicineService.searchMedicines(name);
        final normalizedName = name.toLowerCase();
        final medicine = matches.cast<MedicineModel?>().firstWhere(
              (item) =>
                  item != null &&
                  (item.brandName.toLowerCase() == normalizedName ||
                      item.genericName.toLowerCase() == normalizedName),
              orElse: () => null,
            );
        if (medicine == null) {
          misses.add(name);
          continue;
        }
        final pharmacies = await _inventoryService.getMedicineAvailability(
          medicine.id,
          lat: location.latitude,
          lng: location.longitude,
          radiusKm: 10,
        );
        results.add(_PrescriptionAvailabilityResult(name, pharmacies));
      }
      if (!mounted) return;
      setState(() {
        _availabilityResults = results;
        _searchError = misses.isEmpty
            ? null
            : tr('তালিকায় পাওয়া যায়নি: ${misses.join(', ')}',
                'No catalog match for: ${misses.join(', ')}');
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _searchError = error.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Text(
          tr('প্রেসক্রিপশন স্ক্যান', 'Prescription scan'),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildBanner(),
            const SizedBox(height: 16),
            Text(
              tr('প্রেসক্রিপশনের ওষুধগুলো লিখুন',
                  'Enter the medicines on the prescription'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _textController,
              maxLines: 5,
              decoration: const InputDecoration(
                hintText: 'Medicine: Napa 500 mg, Seclo 20 mg',
                border: OutlineInputBorder(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                tr('ছবি থেকে লেখা নিজে পড়া হয় না; তালিকাটি যাচাই করে ঠিক করুন।',
                    'Text is not read from the image automatically; check and edit the list.'),
                style: TextStyle(color: AppColors.mutedOn(context)),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton.icon(
                  key: const ValueKey('prescription-gallery'),
                  onPressed: () => _pickImage(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: Text(tr('গ্যালারি', 'Gallery')),
                ),
                OutlinedButton.icon(
                  key: const ValueKey('prescription-camera'),
                  onPressed: () => _pickImage(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt_outlined),
                  label: Text(tr('ক্যামেরা', 'Camera')),
                ),
              ],
            ),
            if (_imageBytes != null) ...[
              const SizedBox(height: 8),
              _buildImagePreview(),
            ],
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _parseDemoText,
              child: Text(tr('তালিকা তৈরি করুন', 'Make the list')),
            ),
            if (_hasParsed) ...[
              const SizedBox(height: 20),
              _buildDetectedList(),
            ],
            if (_searchError != null) ...[
              const SizedBox(height: 12),
              Text(
                _searchError!,
                style: const TextStyle(color: AppColors.danger),
              ),
            ],
            if (_availabilityResults.isNotEmpty) ...[
              const SizedBox(height: 16),
              _buildAvailabilityResults(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBanner() {
    return Card(
      color: AppColors.warningOn(context),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Text(
          tr('সবসময় ডাক্তার বা ফার্মাসিস্টের পরামর্শ নিন।',
              'Always check with a doctor or pharmacist.'),
          style: const TextStyle(color: AppColors.warning),
        ),
      ),
    );
  }

  Widget _buildDetectedList() {
    if (_medicineControllers.isEmpty) {
      return Text(
        tr('কোনো ওষুধের লেখা পাওয়া যায়নি', 'No medicine-like text found.'),
        textAlign: TextAlign.center,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr('ওষুধের তালিকা', 'Medicine list'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        ...List.generate(
          _medicineControllers.length,
          (index) => Card(
            child: CheckboxListTile(
              value: _confirmed[index],
              onChanged: (value) => setState(() {
                _confirmed[index] = value ?? false;
                _availabilityResults = [];
              }),
              title: TextField(
                controller: _medicineControllers[index],
                decoration: InputDecoration(
                  labelText: tr('ওষুধ', 'Medicine'),
                  border: InputBorder.none,
                ),
                onChanged: (_) => setState(() {
                  _confirmed[index] = false;
                  _availabilityResults = [];
                }),
              ),
              subtitle:
                  Text(tr('আগে যাচাই করে টিক দিন', 'Check before confirming')),
              controlAffinity: ListTileControlAffinity.leading,
            ),
          ),
        ),
        const SizedBox(height: 8),
        ElevatedButton(
          onPressed: _allConfirmed && !_searching ? _findAtPharmacy : null,
          child: Text(
            _searching
                ? tr('খোঁজা হচ্ছে...', 'Searching...')
                : tr('ফার্মেসিতে খুঁজুন', 'Find at pharmacy'),
          ),
        ),
      ],
    );
  }

  Widget _buildImagePreview() => Card(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('প্রেসক্রিপশনের ছবি', 'Prescription image')),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 220),
                child: Image.memory(
                  _imageBytes!,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => Text(tr(
                      'বাছাই করা ছবিটি দেখানো যায়নি।',
                      'Could not preview selected image.')),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _buildAvailabilityResults() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            tr('কাছাকাছি কোথায় পাওয়া যায়', 'Nearby availability'),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          for (final result in _availabilityResults)
            Card(
              child: ExpansionTile(
                title: Text(result.medicineName),
                subtitle: Text(tr(
                    '${result.pharmacies.length}টি ফার্মেসি পাওয়া গেছে',
                    '${result.pharmacies.length} pharmacies found')),
                children: result.pharmacies.isEmpty
                    ? [
                        ListTile(
                            title: Text(tr('কাছাকাছি কোথাও পাওয়া যায়নি।',
                                'No nearby availability found.'))),
                      ]
                    : [
                        for (final pharmacy in result.pharmacies)
                          ListTile(
                            title: Text(serverText(pharmacy.pharmacyName)),
                            subtitle: Text(
                              '${StockStatus.getLabel(pharmacy.stockStatus)}'
                              '${pharmacy.distanceKm == null ? '' : ' · ${pharmacy.distanceKm!.toStringAsFixed(1)} ${tr('কিমি', 'km')}'}',
                            ),
                          ),
                      ],
              ),
            ),
        ],
      );
}
