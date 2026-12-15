import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../core/services/scanner_service.dart';
import '../../shared/theme/app_colors.dart';

class MedicineScannerScreen extends StatefulWidget {
  const MedicineScannerScreen({super.key});

  @override
  State<MedicineScannerScreen> createState() => _MedicineScannerScreenState();
}

class _MedicineScannerScreenState extends State<MedicineScannerScreen> {
  final _barcodeController = TextEditingController();
  final _priceController = TextEditingController();
  final _scannerService = ScannerService();
  ScanResult? _result;
  bool _isLoading = false;
  bool _showPriceField = false;
  bool _showCamera = false;
  bool _cameraScanSubmitted = false;
  String? _error;

  @override
  void dispose() {
    _barcodeController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  Future<void> _scanBarcode() async {
    final barcode = _barcodeController.text.trim();
    if (barcode.isEmpty) {
      setState(() => _error = 'Please enter a barcode number.');
      return;
    }

    double? price;
    final priceText = _priceController.text.trim();
    if (priceText.isNotEmpty) {
      price = double.tryParse(priceText);
      if (price == null) {
        setState(() => _error = 'Invalid price format. Enter numbers only.');
        return;
      }
    }

    setState(() {
      _isLoading = true;
      _error = null;
      _result = null;
    });

    try {
      final result = await _scannerService.scanBarcode(
        barcode,
        scannedPrice: price,
      );
      if (!mounted) return;
      setState(() {
        _result = result;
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

  void _clearResult() {
    setState(() {
      _result = null;
      _error = null;
      _cameraScanSubmitted = false;
      _barcodeController.clear();
      _priceController.clear();
    });
  }

  void _handleCameraDetection(BarcodeCapture capture) {
    if (_cameraScanSubmitted || _isLoading) return;
    final value = capture.barcodes
        .map((barcode) => barcode.rawValue ?? barcode.displayValue)
        .whereType<String>()
        .map((value) => value.trim())
        .firstWhere((value) => value.isNotEmpty, orElse: () => '');
    if (value.isEmpty) return;
    _cameraScanSubmitted = true;
    _barcodeController.text = value;
    setState(() => _showCamera = false);
    _scanBarcode();
  }

  Future<void> _showReportDialog() async {
    final result = _result;
    if (result == null) return;

    var selectedReason = 'suspected_fake';
    final descriptionController = TextEditingController();
    final locationController = TextEditingController();
    const reasons = [
      ('suspected_fake', 'Suspected fake medicine'),
      ('price_mismatch', 'Price mismatch'),
      ('packaging_issue', 'Packaging looks wrong'),
      ('wrong_smell_color', 'Wrong smell or color'),
      ('batch_mismatch', 'Batch number mismatch'),
      ('other', 'Other reason'),
    ];

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text(
            'Report Suspicious Medicine',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Barcode: ${result.barcodeScanned}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Reason for report:',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                DropdownButtonFormField<String>(
                  initialValue: selectedReason,
                  decoration: const InputDecoration(
                    labelText: 'Reason for report',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: reasons
                      .map(
                        (reason) => DropdownMenuItem<String>(
                          value: reason.$1,
                          child: Text(reason.$2),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setDialogState(() => selectedReason = value);
                    }
                  },
                ),
                TextField(
                  controller: descriptionController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Description (optional)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: locationController,
                  decoration: const InputDecoration(
                    labelText: 'Location / Pharmacy (optional)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.danger,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.pop(dialogContext);
                _submitReport(
                  reason: selectedReason,
                  description: descriptionController.text.trim(),
                  location: locationController.text.trim(),
                );
              },
              child: const Text('Submit Report'),
            ),
          ],
        ),
      ),
    );
    descriptionController.dispose();
    locationController.dispose();
  }

  Future<void> _submitReport({
    required String reason,
    required String description,
    required String location,
  }) async {
    final result = _result;
    if (result == null) return;

    try {
      await _scannerService.reportSuspicious(
        barcode: result.barcodeScanned,
        medicineName: result.medicine?.brandName,
        reportReason: reason,
        description: description.isEmpty ? null : description,
        locationArea: location.isEmpty ? null : location,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('Report submitted. Thank you for helping the community.'),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Report failed: ${error.toString()}'),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: const Text(
          'Medicine Scanner',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          if (_result != null)
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Scan again',
              onPressed: _clearResult,
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildScannerInput(),
            const SizedBox(height: 16),
            if (_isLoading) _buildLoadingCard(),
            if (_error != null) _buildErrorCard(),
            if (_result != null) _buildResultCard(_result!),
            if (_result == null && !_isLoading && _error == null)
              _buildInstructionCard(),
          ],
        ),
      ),
    );
  }

  Widget _buildScannerInput() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Scan Medicine Barcode',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            const Text(
              'Enter the barcode number from the medicine package.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _isLoading
                  ? null
                  : () => setState(() {
                        _showCamera = !_showCamera;
                        _cameraScanSubmitted = false;
                        _error = null;
                      }),
              icon: const Icon(Icons.camera_alt_outlined),
              label: Text(
                _showCamera
                    ? 'ক্যামেরা বন্ধ করুন / Hide camera'
                    : 'ক্যামেরা দিয়ে স্ক্যান / Scan with camera',
              ),
            ),
            if (_showCamera) ...[
              const SizedBox(height: 12),
              SizedBox(
                height: 240,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: MobileScanner(
                    onDetect: _handleCameraDetection,
                    onDetectError: (error, stackTrace) {
                      if (!mounted) return;
                      setState(() {
                        _showCamera = false;
                        _error =
                            'ক্যামেরা পাওয়া যায়নি / Camera unavailable. '
                            'Enter the barcode manually below.';
                      });
                    },
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'ক্যামেরা অনুমতি না দিলে নিচে বারকোড লিখুন। / '
                'If camera permission is denied, enter the barcode below.',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
            const SizedBox(height: 16),
            TextField(
              controller: _barcodeController,
              keyboardType: TextInputType.number,
              onSubmitted: (_) => _scanBarcode(),
              decoration: const InputDecoration(
                labelText: 'Barcode Number',
                hintText: 'e.g. 8901030874628',
                prefixIcon: Icon(Icons.qr_code),
              ),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () =>
                  setState(() => _showPriceField = !_showPriceField),
              icon: Icon(
                _showPriceField ? Icons.expand_less : Icons.expand_more,
              ),
              label: const Text(
                'Add scanned price (optional — for price mismatch check)',
              ),
            ),
            if (_showPriceField)
              TextField(
                controller: _priceController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Price on package (৳)',
                  prefixIcon: Icon(Icons.currency_exchange),
                ),
              ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: _isLoading ? null : _scanBarcode,
                icon: _isLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.search),
                label: Text(_isLoading ? 'Scanning...' : 'Scan Medicine'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingCard() {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Center(
          child: Column(
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text(
                'Checking medicine database...',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorCard() {
    return Card(
      color: AppColors.dangerLight,
      child: ListTile(
        leading: const Icon(Icons.error_outline, color: AppColors.danger),
        title: Text(
          _error ?? 'Unknown error',
          style: const TextStyle(color: AppColors.dangerDark),
        ),
        trailing: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => setState(() => _error = null),
        ),
      ),
    );
  }

  Widget _buildInstructionCard() {
    return const Card(
      color: AppColors.primaryLight,
      child: Padding(
        padding: EdgeInsets.all(20),
        child: Column(
          children: [
            Icon(
              Icons.qr_code_scanner,
              size: 48,
              color: AppColors.primary,
            ),
            SizedBox(height: 12),
            Text(
              'How to use',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: AppColors.primaryDark,
              ),
            ),
            SizedBox(height: 8),
            Text(
              '1. Find the barcode on the medicine package\n'
              '2. Enter the barcode number above\n'
              '3. Optionally enter the package price\n'
              '4. Tap Scan Medicine to check',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: AppColors.primaryDark,
                height: 1.6,
              ),
            ),
            SizedBox(height: 8),
            Text(
              'Results show risk signals only — not lab confirmation.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                color: AppColors.textSecondary,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultCard(ScanResult result) {
    final color = _statusColor(result.status);
    return Column(
      children: [
        Card(
          color: _statusBackground(result.status),
          shape: RoundedRectangleBorder(
            side: BorderSide(color: color, width: 1.5),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(result.statusIcon,
                        style: const TextStyle(fontSize: 28)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        result.statusLabel,
                        style: TextStyle(
                          color: color,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                if (result.medicine != null) ...[
                  const SizedBox(height: 16),
                  _buildMedicineDetails(result.medicine!),
                ],
                if (result.trustIndicators.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _buildSignalList(
                    'Trust Indicators',
                    result.trustIndicators,
                    AppColors.success,
                    AppColors.successLight,
                  ),
                ],
                if (result.riskSignals.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _buildSignalList(
                    'Risk Signals',
                    result.riskSignals,
                    AppColors.dangerDark,
                    AppColors.dangerLight,
                  ),
                ],
                if (result.suspiciousReportCount > 0) ...[
                  const SizedBox(height: 8),
                  Text(
                    '${result.suspiciousReportCount} community report(s) filed for this barcode.',
                    style: const TextStyle(color: Colors.deepOrange),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  result.disclaimer,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _clearResult,
                icon: const Icon(Icons.refresh),
                label: const Text('Scan Again'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: _showReportDialog,
                icon: const Icon(Icons.flag_outlined),
                label: const Text('Report'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.danger,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMedicineDetails(MedicineBasicInfo medicine) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          medicine.brandName,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          '${medicine.genericName}${medicine.strength == null ? '' : ' ${medicine.strength}'}',
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 4),
        Text(
          medicine.manufacturer,
          style: const TextStyle(color: AppColors.primary),
        ),
        if (medicine.priceMrp != null)
          Text(
            'Catalog MRP: ৳${medicine.priceMrp!.toStringAsFixed(2)}',
            style: const TextStyle(
              color: AppColors.success,
              fontWeight: FontWeight.w600,
            ),
          ),
      ],
    );
  }

  Widget _buildSignalList(
    String title,
    List<String> items,
    Color color,
    Color backgroundColor,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(color: color, fontWeight: FontWeight.bold),
          ),
          ...items.map(
            (item) => Text('• $item', style: TextStyle(color: color)),
          ),
        ],
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case ScanStatus.catalogMatch:
        return AppColors.success;
      case ScanStatus.suspicious:
      case ScanStatus.previouslyReported:
        return AppColors.dangerDark;
      case ScanStatus.priceMismatch:
      case ScanStatus.catalogMatchUnverified:
      case ScanStatus.expired:
        return Colors.deepOrange;
      default:
        return AppColors.textSecondary;
    }
  }

  Color _statusBackground(String status) {
    switch (status) {
      case ScanStatus.catalogMatch:
        return AppColors.successLight;
      case ScanStatus.suspicious:
      case ScanStatus.previouslyReported:
        return AppColors.dangerLight;
      case ScanStatus.priceMismatch:
      case ScanStatus.catalogMatchUnverified:
      case ScanStatus.expired:
        return AppColors.warningLight;
      default:
        return Colors.grey.shade100;
    }
  }
}
