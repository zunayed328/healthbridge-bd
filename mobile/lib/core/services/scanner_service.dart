import 'package:dio/dio.dart';
import '../constants/api_constants.dart';
import 'api_service.dart';
import '../../shared/localization/tr.dart';
import '../utils/api_error_message.dart';

class ScanStatus {
  static const String catalogMatch = 'catalog_match';
  static const String catalogMatchUnverified = 'catalog_match_unverified';
  static const String expired = 'expired';
  static const String priceMismatch = 'price_mismatch';
  static const String previouslyReported = 'previously_reported';
  static const String suspicious = 'suspicious';
  static const String unverified = 'unverified';
}

class MedicineBasicInfo {
  final String id;
  final String brandName;
  final String genericName;
  final String manufacturer;
  final String? strength;
  final String? dosageForm;
  final double? priceMrp;
  final String? barcode;

  MedicineBasicInfo({
    required this.id,
    required this.brandName,
    required this.genericName,
    required this.manufacturer,
    this.strength,
    this.dosageForm,
    this.priceMrp,
    this.barcode,
  });

  factory MedicineBasicInfo.fromJson(Map<String, dynamic> json) {
    final price = json['price_mrp'];
    return MedicineBasicInfo(
      id: json['id']?.toString() ?? '',
      brandName: json['brand_name']?.toString() ?? '',
      genericName: json['generic_name']?.toString() ?? '',
      manufacturer: json['manufacturer']?.toString() ?? '',
      strength: json['strength']?.toString(),
      dosageForm: json['dosage_form']?.toString(),
      priceMrp: price is num ? price.toDouble() : double.tryParse('$price'),
      barcode: json['barcode']?.toString(),
    );
  }
}

class ScanResult {
  final String status;
  final String statusLabel;
  final String statusColor;
  final String statusIcon;
  final MedicineBasicInfo? medicine;
  final List<String> riskSignals;
  final List<String> trustIndicators;
  final int suspiciousReportCount;
  final String disclaimer;
  final String scanId;
  final String barcodeScanned;

  ScanResult({
    required this.status,
    required this.statusLabel,
    required this.statusColor,
    required this.statusIcon,
    this.medicine,
    required this.riskSignals,
    required this.trustIndicators,
    required this.suspiciousReportCount,
    required this.disclaimer,
    required this.scanId,
    required this.barcodeScanned,
  });

  factory ScanResult.fromJson(Map<String, dynamic> json) {
    final medicineJson = json['medicine'];
    return ScanResult(
      status: json['status']?.toString() ?? ScanStatus.unverified,
      statusLabel:
          json['status_label']?.toString() ?? tr('যাচাই হয়নি', 'Unverified'),
      statusColor: json['status_color']?.toString() ?? 'grey',
      statusIcon: json['status_icon']?.toString() ?? '❓',
      medicine: medicineJson is Map<String, dynamic>
          ? MedicineBasicInfo.fromJson(medicineJson)
          : null,
      riskSignals: _stringList(json['risk_signals']),
      trustIndicators: _stringList(json['trust_indicators']),
      suspiciousReportCount: json['suspicious_report_count'] is num
          ? (json['suspicious_report_count'] as num).toInt()
          : 0,
      disclaimer: json['disclaimer']?.toString() ?? '',
      scanId: json['scan_id']?.toString() ?? '',
      barcodeScanned: json['barcode_scanned']?.toString() ?? '',
    );
  }

  static List<String> _stringList(dynamic value) {
    if (value is! List) return [];
    return value.map((item) => item.toString()).toList();
  }
}

class ScannerService {
  final Dio _dio = ApiService().dio;

  Future<ScanResult> scanBarcode(
    String barcode, {
    double? scannedPrice,
  }) async {
    try {
      final response = await _dio.get(
        '${ApiConstants.scanBarcode}/$barcode',
        queryParameters:
            scannedPrice == null ? null : {'scanned_price': scannedPrice},
      );
      return ScanResult.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw Exception(
        ApiErrorMessage.fromDio(e,
            fallback: tr('স্ক্যান করা যায়নি। আবার চেষ্টা করুন।',
                'Could not scan. Please try again.')),
      );
    }
  }

  Future<Map<String, dynamic>> reportSuspicious({
    required String barcode,
    String? medicineName,
    required String reportReason,
    String? description,
    String? pharmacyName,
    String? locationArea,
    bool isAnonymous = true,
  }) async {
    try {
      final response = await _dio.post(
        ApiConstants.reportSuspicious,
        data: {
          'barcode': barcode,
          if (medicineName != null) 'medicine_name': medicineName,
          'report_reason': reportReason,
          if (description != null) 'description': description,
          if (pharmacyName != null) 'pharmacy_name': pharmacyName,
          if (locationArea != null) 'location_area': locationArea,
          'is_anonymous': isAnonymous,
        },
      );
      return Map<String, dynamic>.from(response.data as Map);
    } on DioException catch (e) {
      throw Exception(
        ApiErrorMessage.fromDio(e,
            fallback: tr('প্রতিবেদন পাঠানো যায়নি। আবার চেষ্টা করুন।',
                'The report was not sent. Please try again.')),
      );
    }
  }
}
