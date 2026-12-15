import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/api_constants.dart';
import '../utils/api_error_message.dart';
import 'api_service.dart';
import 'location_service.dart';

class PharmacyModel {
  final String id;
  final String name;
  final String? area;
  final String? city;
  final String? address;
  final String? phone;
  final String? openingHours;
  final bool isActive;
  final bool isVerified;
  final String source;
  final String statusBadge;
  final double? latitude;
  final double? longitude;
  final double? distanceKm;

  PharmacyModel({
    required this.id,
    required this.name,
    this.area,
    this.city,
    this.address,
    this.phone,
    this.openingHours,
    required this.isActive,
    required this.isVerified,
    this.source = 'sample',
    this.statusBadge = 'Sample data',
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
      city: json['city']?.toString(),
      address: json['address']?.toString(),
      phone: json['phone']?.toString(),
      openingHours: json['opening_hours']?.toString(),
      isActive: json['is_active'] as bool? ?? false,
      isVerified: json['is_verified'] as bool? ?? false,
      source: json['source']?.toString() ?? 'sample',
      statusBadge: json['status_badge']?.toString() ?? 'Sample data',
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      distanceKm: distanceValue is num ? distanceValue.toDouble() : null,
    );
  }
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'area': area,
        'city': city,
        'address': address,
        'phone': phone,
        'opening_hours': openingHours,
        'is_active': isActive,
        'is_verified': isVerified,
        'source': source,
        'status_badge': statusBadge,
        'latitude': latitude,
        'longitude': longitude,
        'distance_km': distanceKm,
      };
}

class PharmacyService {
  static const String _cacheKey = 'cached_nearby_pharmacies';
  static List<PharmacyModel> _memoryCache = const [];

  static List<PharmacyModel> seededDhakaPharmacies({
    double lat = UserLocation.mirpur1Latitude,
    double lng = UserLocation.mirpur1Longitude,
  }) {
    const seeds = [
      ('Mirpur', 23.8067, 90.3686, 'Mirpur, Dhaka'),
      ('Dhanmondi', 23.7465, 90.3760, 'Dhanmondi, Dhaka'),
      ('Uttara', 23.8759, 90.3795, 'Uttara, Dhaka'),
      ('Gulshan', 23.7925, 90.4078, 'Gulshan, Dhaka'),
    ];
    return seeds
        .map(
          (seed) => PharmacyModel(
            id: 'sample:${seed.$1.toLowerCase()}',
            name: 'Sample pharmacy - ${seed.$1}',
            area: seed.$1,
            city: 'Dhaka',
            address: seed.$4,
            isActive: true,
            isVerified: false,
            source: 'sample',
            statusBadge: 'Sample data',
            latitude: seed.$2,
            longitude: seed.$3,
            distanceKm: haversineDistanceKm(
              fromLatitude: lat,
              fromLongitude: lng,
              toLatitude: seed.$2,
              toLongitude: seed.$3,
            ),
          ),
        )
        .toList()
      ..sort(
        (a, b) => (a.distanceKm ?? double.infinity)
            .compareTo(b.distanceKm ?? double.infinity),
      );
  }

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

  Future<Map<String, dynamic>?> getMyPharmacy() async {
    try {
      final response = await _api.dio.get('/pharmacies/my-pharmacy');
      if (response.data == null) return null;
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

  Future<Map<String, dynamic>> registerMyPharmacy({
    required String name,
    required String address,
    required String area,
    required String city,
    required String dgdaLicenseNumber,
    required String phone,
    required String openingHours,
    required double latitude,
    required double longitude,
  }) async {
    return _saveMyPharmacy(
      method: 'post',
      name: name,
      address: address,
      area: area,
      city: city,
      dgdaLicenseNumber: dgdaLicenseNumber,
      phone: phone,
      openingHours: openingHours,
      latitude: latitude,
      longitude: longitude,
    );
  }

  Future<Map<String, dynamic>> updateMyPharmacy({
    required String name,
    required String address,
    required String area,
    required String city,
    required String dgdaLicenseNumber,
    required String phone,
    required String openingHours,
    required double latitude,
    required double longitude,
  }) async {
    return _saveMyPharmacy(
      method: 'put',
      name: name,
      address: address,
      area: area,
      city: city,
      dgdaLicenseNumber: dgdaLicenseNumber,
      phone: phone,
      openingHours: openingHours,
      latitude: latitude,
      longitude: longitude,
    );
  }

  Future<Map<String, dynamic>> _saveMyPharmacy({
    required String method,
    required String name,
    required String address,
    required String area,
    required String city,
    required String dgdaLicenseNumber,
    required String phone,
    required String openingHours,
    required double latitude,
    required double longitude,
  }) async {
    try {
      final data = {
        'name': name,
        'address': address,
        'area': area,
        'city': city,
        'dgda_license_number': dgdaLicenseNumber,
        'phone': phone,
        'opening_hours': openingHours,
        'latitude': latitude,
        'longitude': longitude,
      };
      final response = method == 'post'
          ? await _api.dio.post('/pharmacies/my-pharmacy', data: data)
          : await _api.dio.put('/pharmacies/my-pharmacy', data: data);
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
      final parsed = pharmacies
          .map(
            (pharmacy) =>
                PharmacyModel.fromJson(pharmacy as Map<String, dynamic>),
          )
          .toList()
        ..sort(
          (a, b) => (a.distanceKm ?? double.infinity)
              .compareTo(b.distanceKm ?? double.infinity),
        );
      if (parsed.isNotEmpty) {
        _memoryCache = parsed;
        try {
          final preferences = await SharedPreferences.getInstance();
          await preferences.setString(
            _cacheKey,
            jsonEncode(parsed.map((item) => item.toJson()).toList()),
          );
        } catch (_) {}
      }
      return parsed;
    } on DioException catch (error) {
      throw Exception(
        ApiErrorMessage.fromDio(
          error,
          fallback:
              'কাছের ফার্মেসি লোড করা যায়নি · Could not load nearby pharmacies',
        ),
      );
    }
  }

  Future<List<PharmacyModel>> getCachedOrSeededPharmacies({
    double lat = UserLocation.mirpur1Latitude,
    double lng = UserLocation.mirpur1Longitude,
  }) async {
    if (_memoryCache.isNotEmpty) return _memoryCache;
    try {
      final preferences = await SharedPreferences.getInstance();
      final raw = preferences.getString(_cacheKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          final cached = decoded
              .whereType<Map>()
              .map((item) =>
                  PharmacyModel.fromJson(Map<String, dynamic>.from(item)))
              .toList();
          if (cached.isNotEmpty) {
            _memoryCache = cached;
            return cached;
          }
        }
      }
    } catch (_) {}
    return seededDhakaPharmacies(lat: lat, lng: lng);
  }
}
