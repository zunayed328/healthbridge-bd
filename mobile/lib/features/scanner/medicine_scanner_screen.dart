import 'package:flutter/material.dart';
import '../../shared/widgets/glass_components.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../core/services/scanner_service.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/localization/tr.dart';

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
      setState(() => _error = tr('বারকোড নম্বর লিখুন।', 'Please enter a barcode number.'));
      return;
    }

    double? price;
    final priceText = _priceController.text.trim();
    if (priceText.isNotEmpty) {
      price = double.tryParse(priceText);
      if (price == null) {
        setState(() => _error = tr('দাম সঠিক নয়। শুধু সংখ্যা লিখুন।', 'Invalid price format. Enter numbers only.'));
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
    final reasons = [
      ('suspected_fake', tr('নকল বলে সন্দেহ', 'Suspected fake medicine')),
      ('price_mismatch', tr('দামে অমিল', 'Price mismatch')),
      ('packaging_issue', tr('মোড়ক ঠিক মনে হচ্ছে না', 'Packaging looks wrong')),
      ('wrong_smell_color', tr('গন্ধ বা রঙ ঠিক নয়', 'Wrong smell or color')),
      ('batch_mismatch', tr('ব্যাচ নম্বরে অমিল', 'Batch number mismatch')),
      ('other', tr('অন্য কারণ', 'Other reason')),
    ];

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(
            tr('সন্দেহজনক ওষুধ জানান', 'Report Suspicious Medicine'),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('বারকোড: ${result.barcodeScanned}', 'Barcode: ${result.barcodeScanned}'),
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.mutedOn(context),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  tr('কেন জানাচ্ছেন:', 'Reason for report:'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                DropdownButtonFormField<String>(
                  initialValue: selectedReason,
                  decoration: InputDecoration(
                    labelText: tr('জানানোর কারণ', 'Reason for report'),
                    border: const OutlineInputBorder(),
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
                  decoration: InputDecoration(
                    labelText: tr('বিবরণ (ঐচ্ছিক)', 'Description (optional)'),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: locationController,
                  decoration: InputDecoration(
                    labelText: tr('এলাকা বা ফার্মেসি (ঐচ্ছিক)', 'Location / Pharmacy (optional)'),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(tr('বাতিল', 'Cancel')),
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
              child: Text(tr('প্রতিবেদন পাঠান', 'Submit Report')),
            ),
          ],
        ),
      ),
    );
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
        SnackBar(
          content:
              Text(tr('প্রতিবেদন জমা হয়েছে। সবাইকে সাহায্য করার জন্য ধন্যবাদ।', 'Report submitted. Thank you for helping the community.')),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(tr('প্রতিবেদন পাঠানো যায়নি। আবার চেষ্টা করুন।', 'The report was not sent. Please try again.')),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const HealthBridgeBackButton(),
        title: Text(
          tr('ওষুধ স্ক্যানার', 'Medicine Scanner'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          if (_result != null)
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: tr('আবার স্ক্যান করুন', 'Scan again'),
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
            Text(
              tr('ওষুধের বারকোড স্ক্যান করুন', 'Scan Medicine Barcode'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              tr('ওষুধের মোড়কের বারকোড নম্বর লিখুন।', 'Enter the barcode number from the medicine package.'),
              style: TextStyle(color: AppColors.mutedOn(context), fontSize: 13),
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
                    ? tr('ক্যামেরা বন্ধ করুন', 'Hide camera')
                    : tr('ক্যামেরা দিয়ে স্ক্যান', 'Scan with camera'),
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
                            tr('ক্যামেরা পাওয়া যায়নি। নিচে বারকোড লিখুন।', 'Camera unavailable. Enter the barcode below.');
                      });
                    },
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                tr('ক্যামেরা অনুমতি না দিলে নিচে বারকোড লিখুন।', 'If camera permission is denied, enter the barcode below.'),
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.mutedOn(context),
                ),
              ),
            ],
            const SizedBox(height: 16),
            TextField(
              controller: _barcodeController,
              keyboardType: TextInputType.number,
              onSubmitted: (_) => _scanBarcode(),
              decoration: InputDecoration(
                labelText: tr('বারকোড নম্বর', 'Barcode Number'),
                hintText: 'e.g. 8901030874628',
                prefixIcon: const Icon(Icons.qr_code),
              ),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () =>
                  setState(() => _showPriceField = !_showPriceField),
              icon: Icon(
                _showPriceField ? Icons.expand_less : Icons.expand_more,
              ),
              label: Text(
                tr('মোড়কের দাম দিন (ঐচ্ছিক, দাম মেলানোর জন্য)', 'Add scanned price (optional — for price mismatch check)'),
              ),
            ),
            if (_showPriceField)
              TextField(
                controller: _priceController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: tr('মোড়কের দাম (৳)', 'Price on package (৳)'),
                  prefixIcon: const Icon(Icons.currency_exchange),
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
                label: Text(_isLoading ? tr('স্ক্যান হচ্ছে...', 'Scanning...') : tr('ওষুধ স্ক্যান করুন', 'Scan Medicine')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Center(
          child: Column(
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text(
                tr('ওষুধের তালিকায় খোঁজা হচ্ছে...', 'Checking medicine database...'),
                style: TextStyle(color: AppColors.mutedOn(context)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorCard() {
    return Card(
      color: AppColors.dangerOn(context),
      child: ListTile(
        leading: const Icon(Icons.error_outline, color: AppColors.danger),
        title: Text(
          _error ?? tr('অজানা সমস্যা', 'Unknown error'),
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
    return Card(
      color: AppColors.primaryTeal.withValues(alpha: 0.16),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Icon(
              Icons.qr_code_scanner,
              size: 48,
              color: AppColors.accentOn(context),
            ),
            const SizedBox(height: 12),
            Text(
              tr('যেভাবে ব্যবহার করবেন', 'How to use'),
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: AppColors.primaryDark,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              tr('১. ওষুধের মোড়কে বারকোড খুঁজুন\n২. ওপরে বারকোড নম্বর লিখুন\n৩. চাইলে মোড়কের দাম লিখুন\n৪. যাচাই করতে "ওষুধ স্ক্যান করুন" চাপুন', '1. Find the barcode on the medicine package\n2. Enter the barcode number above\n3. Optionally enter the package price\n4. Tap Scan Medicine to check'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.primaryDark,
                height: 1.6,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              tr('ফলাফল শুধু ঝুঁকির ইঙ্গিত দেয়, এটি ল্যাব পরীক্ষা নয়।', 'Results show risk signals only — not lab confirmation.'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                color: AppColors.mutedOn(context),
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
                        serverText(result.statusLabel),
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
                    tr('ভালো লক্ষণ', 'Trust Indicators'),
                    result.trustIndicators.map(serverText).toList(),
                    AppColors.success,
                    AppColors.successOn(context),
                  ),
                ],
                if (result.riskSignals.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _buildSignalList(
                    tr('ঝুঁকির লক্ষণ', 'Risk Signals'),
                    result.riskSignals.map(serverText).toList(),
                    AppColors.dangerDark,
                    AppColors.dangerOn(context),
                  ),
                ],
                if (result.suspiciousReportCount > 0) ...[
                  const SizedBox(height: 8),
                  Text(
                    tr('এই বারকোড নিয়ে ${result.suspiciousReportCount}টি প্রতিবেদন আছে।', '${result.suspiciousReportCount} community report(s) filed for this barcode.'),
                    style: const TextStyle(color: Colors.deepOrange),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  serverText(result.disclaimer),
                  style: TextStyle(
                    color: AppColors.mutedOn(context),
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
                label: Text(tr('আবার স্ক্যান', 'Scan Again')),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: _showReportDialog,
                icon: const Icon(Icons.flag_outlined),
                label: Text(tr('জানান', 'Report')),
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
          style: TextStyle(
            color: AppColors.inkOn(context),
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          '${medicine.genericName}${medicine.strength == null ? '' : ' ${medicine.strength}'}',
          style: TextStyle(color: AppColors.mutedOn(context)),
        ),
        const SizedBox(height: 4),
        Text(
          medicine.manufacturer,
          style: TextStyle(color: AppColors.accentOn(context)),
        ),
        if (medicine.priceMrp != null)
          Text(
            tr('তালিকার দাম: ৳${medicine.priceMrp!.toStringAsFixed(2)}', 'Catalog MRP: ৳${medicine.priceMrp!.toStringAsFixed(2)}'),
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
        return AppColors.mutedOn(context);
    }
  }

  Color _statusBackground(String status) {
    switch (status) {
      case ScanStatus.catalogMatch:
        return AppColors.successOn(context);
      case ScanStatus.suspicious:
      case ScanStatus.previouslyReported:
        return AppColors.dangerOn(context);
      case ScanStatus.priceMismatch:
      case ScanStatus.catalogMatchUnverified:
      case ScanStatus.expired:
        return AppColors.warningOn(context);
      default:
        return Colors.grey.shade100;
    }
  }
}
