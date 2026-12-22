import 'package:dio/dio.dart';
import '../constants/api_constants.dart';
import '../utils/api_error_message.dart';
import 'api_service.dart';
import '../../shared/localization/tr.dart';

class MedicineModel {
  final String id;
  final String brandName;
  final String genericName;
  final String? manufacturer;
  final String? strength;
  final String? dosageForm;
  final String? barcode;
  final double? mrp;
  final String? indications;
  final String dataLabel;
  final bool requiresPrescription;

  MedicineModel({
    required this.id,
    required this.brandName,
    required this.genericName,
    this.manufacturer,
    this.strength,
    this.dosageForm,
    this.barcode,
    this.mrp,
    this.indications,
    this.dataLabel = 'Sample data',
    required this.requiresPrescription,
  });

  factory MedicineModel.fromJson(Map<String, dynamic> json) {
    final mrpValue = json['mrp'];
    return MedicineModel(
      id: json['id']?.toString() ?? '',
      brandName: json['brand_name']?.toString() ?? '',
      genericName: json['generic_name']?.toString() ?? '',
      manufacturer: json['manufacturer']?.toString(),
      strength: json['strength']?.toString(),
      dosageForm: json['dosage_form']?.toString(),
      barcode: json['barcode']?.toString(),
      mrp: mrpValue is num ? mrpValue.toDouble() : null,
      indications: json['indications']?.toString(),
      dataLabel: json['data_label']?.toString() ?? 'Sample data',
      requiresPrescription: json['requires_prescription'] as bool? ?? false,
    );
  }
}

class AlternativePharmacyModel {
  final String pharmacyId;
  final String pharmacyName;
  final String? pharmacyAddress;
  final String? phone;
  final String? openingHours;
  final String stockStatus;
  final String stockStatusLabel;
  final int quantity;
  final double? pricePerUnit;
  final double? distanceKm;

  const AlternativePharmacyModel({
    required this.pharmacyId,
    required this.pharmacyName,
    this.pharmacyAddress,
    this.phone,
    this.openingHours,
    required this.stockStatus,
    required this.stockStatusLabel,
    required this.quantity,
    this.pricePerUnit,
    this.distanceKm,
  });

  factory AlternativePharmacyModel.fromJson(Map<String, dynamic> json) {
    final price = json['price_per_unit'];
    final distance = json['distance_km'];
    return AlternativePharmacyModel(
      pharmacyId: json['pharmacy_id']?.toString() ?? '',
      pharmacyName: json['pharmacy_name']?.toString() ?? 'Sample pharmacy',
      pharmacyAddress: json['pharmacy_address']?.toString(),
      phone: json['phone']?.toString(),
      openingHours: json['opening_hours']?.toString(),
      stockStatus: json['stock_status']?.toString() ?? 'unknown',
      stockStatusLabel: json['stock_status_label']?.toString() ?? tr('অজানা', 'Unknown'),
      quantity: (json['quantity'] as num?)?.toInt() ?? 0,
      pricePerUnit: price is num ? price.toDouble() : null,
      distanceKm: distance is num ? distance.toDouble() : null,
    );
  }
}

class MedicineAlternativeModel {
  final MedicineModel medicine;
  final List<AlternativePharmacyModel> pharmacyAvailability;

  const MedicineAlternativeModel({
    required this.medicine,
    required this.pharmacyAvailability,
  });

  factory MedicineAlternativeModel.fromJson(Map<String, dynamic> json) {
    final pharmacies = json['pharmacy_availability'] as List<dynamic>? ?? [];
    return MedicineAlternativeModel(
      medicine: MedicineModel.fromJson(json),
      pharmacyAvailability: pharmacies
          .whereType<Map<String, dynamic>>()
          .map(AlternativePharmacyModel.fromJson)
          .toList(),
    );
  }
}

class MedicineService {
  final _api = ApiService();

  Future<List<MedicineAlternativeModel>> getGenericAlternatives(
    String medicineId, {
    double? lat,
    double? lng,
    double radiusKm = 10,
  }) async {
    if ((lat == null) != (lng == null)) {
      throw ArgumentError('Both lat and lng must be provided together');
    }

    try {
      final response = await _api.dio.get(
        '/medicines/$medicineId/alternatives',
        queryParameters: {
          if (lat != null) 'lat': lat,
          if (lng != null) 'lng': lng,
          'radius_km': radiusKm,
        },
      );
      final data = response.data as Map<String, dynamic>;
      final alternatives = data['alternatives'] as List<dynamic>? ?? [];
      return alternatives
          .whereType<Map<String, dynamic>>()
          .map(MedicineAlternativeModel.fromJson)
          .toList();
    } on DioException catch (error) {
      throw Exception(
        ApiErrorMessage.fromDio(
          error,
          fallback:
              tr('বিকল্প ওষুধ লোড করা যায়নি', 'Could not load alternatives'),
        ),
      );
    }
  }

  Future<List<MedicineModel>> searchMedicines(String query) async {
    try {
      final response = await _api.dio.get(
        ApiConstants.medicineSearch,
        queryParameters: {'q': query, 'limit': 20},
      );
      final data = response.data as Map<String, dynamic>;
      final medicines = data['medicines'] as List<dynamic>? ?? [];
      return medicines
          .map(
            (medicine) =>
                MedicineModel.fromJson(medicine as Map<String, dynamic>),
          )
          .toList();
    } on DioException {
      throw Exception(tr('ওষুধ খোঁজা যায়নি। আবার চেষ্টা করুন।', 'Could not search medicines. Please try again.'));
    }
  }

  Future<List<MedicineModel>> searchOwnerCatalog(String query) async {
    try {
      final response = await _api.dio.get(
        '/pharmacy-owner/catalog',
        queryParameters: {'q': query, 'limit': 20},
      );
      final data = response.data as Map<String, dynamic>;
      final medicines = data['medicines'] as List<dynamic>? ?? [];
      return medicines
          .map(
            (medicine) =>
                MedicineModel.fromJson(medicine as Map<String, dynamic>),
          )
          .toList();
    } on DioException catch (error) {
      throw Exception(
        ApiErrorMessage.fromDio(error, fallback: tr('ওষুধ খোঁজা যায়নি। আবার চেষ্টা করুন।', 'Could not search medicines. Please try again.')),
      );
    }
  }

  Future<MedicineModel?> getMedicineByBarcode(String barcode) async {
    try {
      final response = await _api.dio.get(
        '${ApiConstants.medicineBarcode}/$barcode',
      );
      return MedicineModel.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      throw Exception(tr('ওষুধের তথ্য আনা যায়নি। আবার চেষ্টা করুন।', 'Could not load the medicine. Please try again.'));
    }
  }
}
