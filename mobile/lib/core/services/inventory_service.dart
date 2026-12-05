import 'package:dio/dio.dart';
import 'api_service.dart';

class StockStatus {
  static const String inStock = 'in_stock';
  static const String lowStock = 'low_stock';
  static const String outOfStock = 'out_of_stock';
  static const String unknown = 'unknown';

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
        return 'In Stock';
      case lowStock:
        return 'Low Stock';
      case outOfStock:
        return 'Out of Stock';
      default:
        return 'Unknown';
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
      freshnessLabel: json['freshness_label']?.toString() ?? 'Unknown',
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
      pharmacyName: json['pharmacy_name']?.toString() ?? 'Unknown pharmacy',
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
      final detail =
          error.response?.data is Map ? error.response?.data['detail'] : null;
      throw Exception(
        'Failed to load your inventory: '
        '${detail ?? error.message ?? 'Request failed'}',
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
      final detail =
          error.response?.data is Map ? error.response?.data['detail'] : null;
      throw Exception(
        'Failed to update your inventory: '
        '${detail ?? error.message ?? 'Request failed'}',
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
      final detail =
          error.response?.data is Map ? error.response?.data['detail'] : null;
      throw Exception(
        'Failed to load medicine availability: '
        '${detail ?? error.message ?? 'Request failed'}',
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
      final detail =
          error.response?.data is Map ? error.response?.data['detail'] : null;
      throw Exception(
        'Failed to request a stock notification: '
        '${detail ?? error.message ?? 'Request failed'}',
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
      final detail =
          error.response?.data is Map ? error.response?.data['detail'] : null;
      throw Exception(
        'Failed to load inventory: ${detail ?? error.message ?? 'Request failed'}',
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
      final detail =
          error.response?.data is Map ? error.response?.data['detail'] : null;
      throw Exception(
        'Failed to update pharmacy stock: '
        '${detail ?? error.message ?? 'Request failed'}',
      );
    }
  }
}
