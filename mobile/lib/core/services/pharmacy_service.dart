import 'package:dio/dio.dart';
import '../constants/api_constants.dart';
import 'api_service.dart';

class PharmacyModel {
  final String id;
  final String name;
  final String? area;
  final String? address;
  final String? phone;
  final bool isActive;
  final bool isVerified;
  final double? latitude;
  final double? longitude;
  final double? distanceKm;

  PharmacyModel({
    required this.id,
    required this.name,
    this.area,
    this.address,
    this.phone,
    required this.isActive,
    required this.isVerified,
    this.latitude,
    this.longitude,
    this.distanceKm,
  });

  factory PharmacyModel.fromJson(Map<String, dynamic> json) {
    final distanceValue = json['distance_km'];
    return PharmacyModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      area: json['area']?.toString(),
      address: json['address']?.toString(),
      phone: json['phone']?.toString(),
      isActive: json['is_active'] as bool? ?? false,
      isVerified: json['is_verified'] as bool? ?? false,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      distanceKm: distanceValue is num ? distanceValue.toDouble() : null,
    );
  }
}

class PharmacyService {
  final ApiService _api = ApiService();

  Future<List<PharmacyModel>> getNearbyPharmacies({
    double lat = 23.7461,
    double lng = 90.3742,
    double radiusKm = 5.0,
  }) async {
    try {
      final response = await _api.dio.get(
        ApiConstants.pharmaciesNearby,
        queryParameters: {
          'lat': lat,
          'lng': lng,
          'radius_km': radiusKm,
        },
      );
      final data = response.data as Map<String, dynamic>;
      final pharmacies = data['pharmacies'] as List<dynamic>? ?? [];
      return pharmacies
          .map(
            (pharmacy) =>
                PharmacyModel.fromJson(pharmacy as Map<String, dynamic>),
          )
          .toList()
        ..sort(
          (a, b) => (a.distanceKm ?? double.infinity)
              .compareTo(b.distanceKm ?? double.infinity),
        );
    } on DioException catch (error) {
      throw Exception('Failed to load pharmacies: ${error.message}');
    }
  }
}
