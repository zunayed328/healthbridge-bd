import 'package:dio/dio.dart';

import 'api_service.dart';

class AdminStats {
  final int totalSuspiciousReports;
  final int confirmedReports;
  final int pendingReview;
  final int medicineCatalogCount;
  final int totalPharmacies;
  final String source;

  const AdminStats({
    required this.totalSuspiciousReports,
    required this.confirmedReports,
    required this.pendingReview,
    required this.medicineCatalogCount,
    required this.totalPharmacies,
    required this.source,
  });

  factory AdminStats.fromJson(Map<String, dynamic> json) => AdminStats(
        totalSuspiciousReports:
            (json['total_suspicious_reports'] as num?)?.toInt() ?? 0,
        confirmedReports:
            (json['confirmed_counterfeits'] as num?)?.toInt() ?? 0,
        pendingReview: (json['pending_review'] as num?)?.toInt() ?? 0,
        medicineCatalogCount:
            (json['medicine_catalog_count'] as num?)?.toInt() ?? 0,
        totalPharmacies: (json['total_pharmacies'] as num?)?.toInt() ?? 0,
        source: json['source']?.toString() ?? 'Sample data',
      );
}

class AdminSuspiciousReport {
  final String id;
  final String barcode;
  final String? medicineName;
  final String reason;
  final String? description;
  final String? pharmacyName;
  final String? locationArea;
  final bool isReviewed;
  final bool isMarkedSuspicious;
  final DateTime createdAt;

  const AdminSuspiciousReport({
    required this.id,
    required this.barcode,
    required this.medicineName,
    required this.reason,
    required this.description,
    required this.pharmacyName,
    required this.locationArea,
    required this.isReviewed,
    required this.isMarkedSuspicious,
    required this.createdAt,
  });

  factory AdminSuspiciousReport.fromJson(Map<String, dynamic> json) =>
      AdminSuspiciousReport(
        id: json['id']?.toString() ?? '',
        barcode: json['barcode']?.toString() ?? '',
        medicineName: json['medicine_name']?.toString(),
        reason: json['report_reason']?.toString() ?? '',
        description: json['description']?.toString(),
        pharmacyName: json['pharmacy_name']?.toString(),
        locationArea: json['location_area']?.toString(),
        isReviewed: json['is_reviewed'] as bool? ?? false,
        isMarkedSuspicious: json['is_confirmed_suspicious'] as bool? ?? false,
        createdAt: DateTime.parse(json['created_at'].toString()),
      );
}

class AdminService {
  final Dio _dio = ApiService().dio;

  Future<AdminStats> getStats() async {
    final response = await _dio.get('/admin/stats');
    return AdminStats.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }

  Future<List<AdminSuspiciousReport>> getSuspiciousReports() async {
    final response = await _dio.get('/admin/suspicious-reports');
    final items = response.data as List<dynamic>;
    return items
        .map(
          (item) => AdminSuspiciousReport.fromJson(
            Map<String, dynamic>.from(item as Map),
          ),
        )
        .toList();
  }

  Future<List<Map<String, dynamic>>> getDoctorsAwaitingReview() =>
      getDoctorsByStatus('pending_admin_review');

  Future<List<Map<String, dynamic>>> getDoctorsByStatus(String status) async {
    final response = await _dio.get(
      '/admin/doctors',
      queryParameters: {'verification_status': status, 'limit': 100},
    );
    final rows = response.data['profiles'] as List<dynamic>? ?? [];
    return rows.map((row) => Map<String, dynamic>.from(row as Map)).toList();
  }

  Future<void> reviewDoctor(
    String profileId, {
    required bool approve,
    String? reason,
  }) async {
    await _dio.patch(
      '/admin/doctors/$profileId/review',
      data: {
        'verification_status': approve ? 'admin_approved' : 'rejected',
        if (reason != null) 'reason': reason,
      },
    );
  }

  /// One page of accounts: `{total, users}`. [role] null means everyone.
  Future<Map<String, dynamic>> getUsers({
    String? role,
    String query = '',
    int offset = 0,
  }) async {
    final response = await _dio.get(
      '/admin/users',
      queryParameters: {
        if (role != null) 'role': role,
        if (query.isNotEmpty) 'q': query,
        'offset': offset,
        'limit': 50,
      },
    );
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<void> setUserActive(String userId, {required bool active}) async {
    await _dio
        .patch('/admin/users/$userId/status', data: {'is_active': active});
  }

  Future<List<Map<String, dynamic>>> getSosAlerts() =>
      _list('/admin/sos', 'alerts');

  Future<void> resolveSos(String alertId) async {
    await _dio.post('/admin/sos/$alertId/resolve');
  }

  Future<List<Map<String, dynamic>>> getBloodRequests() =>
      _list('/admin/blood', 'requests');

  Future<List<Map<String, dynamic>>> _list(String path, String key) async {
    final response = await _dio.get(path);
    final rows = response.data[key] as List<dynamic>? ?? [];
    return rows.map((row) => Map<String, dynamic>.from(row as Map)).toList();
  }

  Future<void> reviewReport(
    String reportId, {
    required bool markSuspicious,
  }) async {
    final action = markSuspicious ? 'confirm' : 'dismiss';
    await _dio.post('/admin/reports/$reportId/$action');
  }
}
