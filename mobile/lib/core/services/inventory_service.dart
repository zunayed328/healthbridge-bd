import 'package:dio/dio.dart';
import 'api_service.dart';
import '../../shared/localization/tr.dart';
import '../utils/api_error_message.dart';

class StockStatus {
  static const String inStock = 'in_stock';
  static const String lowStock = 'low_stock';
  static const String outOfStock = 'out_of_stock';
  static const String unknown = 'unknown';

  /// Below this many pieces an item counts as low stock for its owner.
  static const int lowLimit = 20;

  /// The status that a number of pieces means.
  static String forQuantity(int quantity) => quantity <= 0
      ? outOfStock
      : quantity < lowLimit
          ? lowStock
          : inStock;

  /// Everyday words for the pharmacy owner's own pages.
  static String ownerLabel(String group) => switch (group) {
        inStock => tr('মজুত আছে', 'In Stock'),
        lowStock => tr('কমে গেছে', 'Running Low'),
        outOfStock => tr('শেষ হয়ে গেছে', 'Out of Stock'),
        _ => tr('মোট ওষুধ', 'Total Medicines'),
      };

  /// The one group an owner's stock row belongs to.
  static String groupOf(Map<String, dynamic> row) {
    final status = row['stock_status']?.toString();
    final quantity = (row['quantity'] as num?)?.toInt() ?? 0;
    if (status == outOfStock || quantity <= 0) return outOfStock;
    if (status == lowStock || quantity < lowLimit) return lowStock;
    return inStock;
  }

  static String getIcon(String status) {
    switch (status) {
      case inStock:
        return '🟢';
      case lowStock:
        return '🟡';
      case outOfStock:
        return '🔴';
      default:
        return '⚫';
    }
  }

  static String getLabel(String status) {
    switch (status) {
      case inStock:
        return tr('মজুত আছে', 'In Stock');
      case lowStock:
        return tr('কম মজুত', 'Low Stock');
      case outOfStock:
        return tr('মজুত নেই', 'Out of Stock');
      default:
        return tr('অজানা', 'Unknown');
    }
  }
}

class MedicineInInventory {
  final String id;
  final String brandName;
  final String genericName;
  final String? strength;
  final String? dosageForm;

  MedicineInInventory({
    required this.id,
    required this.brandName,
    required this.genericName,
    this.strength,
    this.dosageForm,
  });

  factory MedicineInInventory.fromJson(Map<String, dynamic> json) {
    return MedicineInInventory(
      id: json['id']?.toString() ?? '',
      brandName: json['brand_name']?.toString() ?? '',
      genericName: json['generic_name']?.toString() ?? '',
      strength: json['strength']?.toString(),
      dosageForm: json['dosage_form']?.toString(),
    );
  }
}

class InventoryItem {
  final String id;
  final String pharmacyId;
  final String medicineId;
  final MedicineInInventory? medicine;
  final String stockStatus;
  final String stockStatusLabel;
  final String stockStatusIcon;
  final String stockStatusColor;
  final int? quantity;
  final double? pricePerUnit;
  final String? notes;
  final String freshnessLabel;

  InventoryItem({
    required this.id,
    required this.pharmacyId,
    required this.medicineId,
    this.medicine,
    required this.stockStatus,
    required this.stockStatusLabel,
    required this.stockStatusIcon,
    required this.stockStatusColor,
    this.quantity,
    this.pricePerUnit,
    this.notes,
    required this.freshnessLabel,
  });

  factory InventoryItem.fromJson(Map<String, dynamic> json) {
    final medicine = json['medicine'];
    return InventoryItem(
      id: json['id']?.toString() ?? '',
      pharmacyId: json['pharmacy_id']?.toString() ?? '',
      medicineId: json['medicine_id']?.toString() ?? '',
      medicine: medicine is Map<String, dynamic>
          ? MedicineInInventory.fromJson(medicine)
          : null,
      stockStatus: json['stock_status']?.toString() ?? StockStatus.unknown,
      stockStatusLabel: json['stock_status_label']?.toString() ??
          StockStatus.getLabel(
            StockStatus.unknown,
          ),
      stockStatusIcon: json['stock_status_icon']?.toString() ??
          StockStatus.getIcon(StockStatus.unknown),
      stockStatusColor: json['stock_status_color']?.toString() ?? 'grey',
      quantity:
          json['quantity'] is num ? (json['quantity'] as num).toInt() : null,
      pricePerUnit: json['price_per_unit'] is num
          ? (json['price_per_unit'] as num).toDouble()
          : double.tryParse(json['price_per_unit']?.toString() ?? ''),
      notes: json['notes']?.toString(),
      freshnessLabel:
          json['freshness_label']?.toString() ?? tr('অজানা', 'Unknown'),
    );
  }
}

class PharmacyInventoryData {
  final String pharmacyId;
  final String pharmacyName;
  final int totalItems;
  final int inStockCount;
  final int lowStockCount;
  final int outOfStockCount;
  final int unknownCount;
  final List<InventoryItem> items;

  PharmacyInventoryData({
    required this.pharmacyId,
    required this.pharmacyName,
    required this.totalItems,
    required this.inStockCount,
    required this.lowStockCount,
    required this.outOfStockCount,
    required this.unknownCount,
    required this.items,
  });

  factory PharmacyInventoryData.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List<dynamic>? ?? [];
    return PharmacyInventoryData(
      pharmacyId: json['pharmacy_id']?.toString() ?? '',
      pharmacyName: json['pharmacy_name']?.toString() ?? '',
      totalItems: (json['total_items'] as num?)?.toInt() ?? 0,
      inStockCount: (json['in_stock_count'] as num?)?.toInt() ?? 0,
      lowStockCount: (json['low_stock_count'] as num?)?.toInt() ?? 0,
      outOfStockCount: (json['out_of_stock_count'] as num?)?.toInt() ?? 0,
      unknownCount: (json['unknown_count'] as num?)?.toInt() ?? 0,
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(InventoryItem.fromJson)
          .toList(),
    );
  }
}

class MedicineAvailability {
  final String pharmacyId;
  final String pharmacyName;
  final String? pharmacyAddress;
  final String stockStatus;
  final String stockStatusLabel;
  final double? distanceKm;
  final double? latitude;
  final double? longitude;

  MedicineAvailability({
    this.pharmacyId = '',
    required this.pharmacyName,
    this.pharmacyAddress,
    required this.stockStatus,
    required this.stockStatusLabel,
    this.distanceKm,
    this.latitude,
    this.longitude,
  });

  factory MedicineAvailability.fromJson(Map<String, dynamic> json) {
    return MedicineAvailability(
      pharmacyId: json['pharmacy_id']?.toString() ?? '',
      pharmacyName: json['pharmacy_name']?.toString() ??
          tr('অজানা ফার্মেসি', 'Unknown pharmacy'),
      pharmacyAddress: json['pharmacy_address']?.toString(),
      stockStatus: json['stock_status']?.toString() ?? StockStatus.unknown,
      stockStatusLabel: json['stock_status_label']?.toString() ??
          StockStatus.getLabel(StockStatus.unknown),
      distanceKm: (json['distance_km'] as num?)?.toDouble(),
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
    );
  }
}

class InventoryService {
  final Dio _dio = ApiService().dio;

  Future<List<Map<String, dynamic>>> getOwnerInventory() async {
    try {
      final response = await _dio.get('/pharmacy-owner/inventory');
      final data = response.data as Map<String, dynamic>;
      final items = data['inventory'] as List<dynamic>? ?? [];
      return items
          .whereType<Map<String, dynamic>>()
          .map(Map<String, dynamic>.from)
          .toList();
    } on DioException catch (error) {
      throw Exception(
        ApiErrorMessage.fromDio(error,
            fallback: tr('স্টক লোড করা যায়নি', 'Could not load your stock')),
      );
    }
  }

  Future<void> updateOwnerInventory({
    required String medicineId,
    required String stockStatus,
    required int quantity,
    required double pricePerUnit,
  }) async {
    try {
      await _dio.put(
        '/pharmacy-owner/inventory/$medicineId',
        data: {
          'stock_status': stockStatus,
          'quantity': quantity,
          'price_per_unit': pricePerUnit,
        },
      );
    } on DioException catch (error) {
      throw Exception(
        ApiErrorMessage.fromDio(error,
            fallback:
                tr('স্টক সংরক্ষণ করা যায়নি', 'Could not save the stock')),
      );
    }
  }

  Future<List<MedicineAvailability>> getMedicineAvailability(
    String medicineId, {
    double lat = 23.7461,
    double lng = 90.3742,
    double radiusKm = 10.0,
  }) async {
    try {
      final response = await _dio.get(
        '/inventory/medicine/$medicineId/availability',
        queryParameters: {
          'lat': lat,
          'lng': lng,
          'radius_km': radiusKm,
        },
      );
      final data = response.data as Map<String, dynamic>;
      final pharmacies = data['pharmacies'] as List<dynamic>? ?? [];
      final result = pharmacies
          .whereType<Map<String, dynamic>>()
          .map(MedicineAvailability.fromJson)
          .toList();
      result.sort(
        (a, b) => (a.distanceKm ?? double.infinity)
            .compareTo(b.distanceKm ?? double.infinity),
      );
      return result;
    } on DioException catch (error) {
      throw Exception(
        ApiErrorMessage.fromDio(error,
            fallback: tr('কোথায় পাওয়া যায় তা লোড করা যায়নি',
                'Could not load availability')),
      );
    }
  }

  Future<bool> requestNotifyMe(String medicineId) async {
    try {
      final response = await _dio.post(
        '/inventory/medicine/$medicineId/notify-me',
      );
      return response.data['already_subscribed'] as bool? ?? false;
    } on DioException catch (error) {
      throw Exception(
        ApiErrorMessage.fromDio(error,
            fallback: tr('অনুরোধ পাঠানো যায়নি', 'Could not send the request')),
      );
    }
  }

  Future<PharmacyInventoryData> getPharmacyInventory(
    String pharmacyId, {
    String? stockStatusFilter,
  }) async {
    try {
      final response = await _dio.get(
        '/inventory/pharmacy/$pharmacyId',
        queryParameters: stockStatusFilter == null
            ? null
            : {'stock_status': stockStatusFilter},
      );
      return PharmacyInventoryData.fromJson(
        response.data as Map<String, dynamic>,
      );
    } on DioException catch (error) {
      throw Exception(
        ApiErrorMessage.fromDio(error,
            fallback: tr('স্টক লোড করা যায়নি', 'Could not load the stock')),
      );
    }
  }

  Future<void> updatePharmacyInventory({
    required String pharmacyId,
    required String medicineId,
    required String stockStatus,
    required int quantity,
    double? pricePerUnit,
  }) async {
    try {
      await _dio.post(
        '/inventory/pharmacy/$pharmacyId/update',
        data: {
          'medicine_id': medicineId,
          'stock_status': stockStatus,
          'quantity': quantity,
          'price_per_unit': pricePerUnit,
          'update_source': 'manual',
        },
      );
    } on DioException catch (error) {
      throw Exception(
        ApiErrorMessage.fromDio(error,
            fallback:
                tr('স্টক সংরক্ষণ করা যায়নি', 'Could not save the stock')),
      );
    }
  }
}
