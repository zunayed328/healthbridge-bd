import 'package:dio/dio.dart';
import '../constants/api_constants.dart';
import 'api_service.dart';
import 'location_service.dart';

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

  Future<Map<String, dynamic>> getOwnerProfile() async {
    try {
      final response = await _api.dio.get('/pharmacy-owner/profile');
      return Map<String, dynamic>.from(response.data as Map);
    } on DioException catch (error) {
      final detail =
          error.response?.data is Map ? error.response?.data['detail'] : null;
      throw Exception(
        'Failed to load pharmacy profile: '
        '${detail ?? error.message ?? 'Request failed'}',
      );
    }
  }

  Future<Map<String, dynamic>> updateOwnerProfile({
    required String name,
    required String address,
    required String phone,
    required String openingHours,
    required double latitude,
    required double longitude,
  }) async {
    try {
      final response = await _api.dio.patch(
        '/pharmacy-owner/profile',
        data: {
          'name': name,
          'address': address,
          'phone': phone,
          'opening_hours': openingHours,
          'latitude': latitude,
          'longitude': longitude,
        },
      );
      return Map<String, dynamic>.from(response.data as Map);
    } on DioException catch (error) {
      final detail =
          error.response?.data is Map ? error.response?.data['detail'] : null;
      throw Exception(
        'Failed to save pharmacy profile: '
        '${detail ?? error.message ?? 'Request failed'}',
      );
    }
  }

  Future<List<PharmacyModel>> getNearbyPharmacies({
    double lat = UserLocation.mirpur1Latitude,
    double lng = UserLocation.mirpur1Longitude,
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
