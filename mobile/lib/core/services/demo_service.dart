import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'api_service.dart';

class DemoDoctor {
  final String id;
  final String name;
  final String specialty;
  final String hospital;
  final int experienceYears;
  final double? rating;
  final int fee;
  final double? distanceKm;
  final bool available;

  /// A registered doctor whose details a HealthBridge admin approved.
  final bool isVerified;
  final double? latitude;
  final double? longitude;

  DemoDoctor({
    required this.id,
    required this.name,
    required this.specialty,
    required this.hospital,
    required this.experienceYears,
    required this.rating,
    required this.fee,
    required this.distanceKm,
    required this.available,
    this.isVerified = false,
    this.latitude,
    this.longitude,
  });

  factory DemoDoctor.fromJson(Map<String, dynamic> json) => DemoDoctor(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        specialty: json['specialty']?.toString() ?? '',
        hospital: json['hospital']?.toString() ?? '',
        experienceYears: (json['experience_years'] as num?)?.toInt() ?? 0,
        rating: (json['rating'] as num?)?.toDouble(),
        fee: (json['fee'] as num?)?.toInt() ?? 0,
        distanceKm: (json['distance_km'] as num?)?.toDouble(),
        available: json['available'] as bool? ?? false,
        isVerified: json['is_verified'] as bool? ?? false,
        latitude: (json['latitude'] as num?)?.toDouble(),
        longitude: (json['longitude'] as num?)?.toDouble(),
      );
}

/// Approved doctors come first, then the nearest. An unknown distance is last.
int compareDoctorsByDistance(DemoDoctor a, DemoDoctor b) {
  if (a.isVerified != b.isVerified) return a.isVerified ? -1 : 1;
  return (a.distanceKm ?? double.infinity)
      .compareTo(b.distanceKm ?? double.infinity);
}

class DemoAppointment {
  final String id;
  final String doctorName;
  final String specialty;
  final String date;
  final String time;
  final String consultationType;
  final int fee;
  final String status;
  final String paymentStatus;

  DemoAppointment({
    required this.id,
    required this.doctorName,
    required this.specialty,
    required this.date,
    required this.time,
    required this.consultationType,
    required this.fee,
    required this.status,
    this.paymentStatus = 'unpaid',
  });

  factory DemoAppointment.fromJson(Map<String, dynamic> json) =>
      DemoAppointment(
        id: json['id']?.toString() ?? '',
        doctorName: json['doctor_name']?.toString() ?? '',
        specialty: json['specialty']?.toString() ?? '',
        date: json['date']?.toString() ?? '',
        time: json['time']?.toString() ?? '',
        consultationType: json['consultation_type']?.toString() ?? '',
        fee: (json['fee'] as num?)?.toInt() ?? 0,
        status: json['status']?.toString() ?? 'upcoming',
        paymentStatus: json['payment_status']?.toString() ?? 'unpaid',
      );
}

class DoctorTimeSlot {
  final String time;
  final bool available;

  const DoctorTimeSlot({required this.time, required this.available});

  factory DoctorTimeSlot.fromJson(Map<String, dynamic> json) => DoctorTimeSlot(
        time: json['time']?.toString() ?? '',
        available: json['available'] as bool? ?? false,
      );
}

class DoctorReview {
  final int rating;
  final String? comment;
  final String? createdAt;

  const DoctorReview({
    required this.rating,
    this.comment,
    this.createdAt,
  });

  factory DoctorReview.fromJson(Map<String, dynamic> json) => DoctorReview(
        rating: (json['rating'] as num?)?.toInt() ?? 0,
        comment: json['comment']?.toString(),
        createdAt: json['created_at']?.toString(),
      );
}

class DemoNotification {
  final String id;
  final String title;
  final String message;
  final String category;
  final String timeLabel;
  final bool isRead;

  DemoNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.category,
    required this.timeLabel,
    required this.isRead,
  });

  factory DemoNotification.fromJson(Map<String, dynamic> json) =>
      DemoNotification(
        id: json['id']?.toString() ?? '',
        title: json['title']?.toString() ?? '',
        message: json['message']?.toString() ?? '',
        category: json['category']?.toString() ?? 'health',
        timeLabel: json['time_label']?.toString() ?? '',
        isRead: json['is_read'] as bool? ?? false,
      );
}

class DemoService {
  static final ValueNotifier<int> orderRevision = ValueNotifier(0);
  static final ValueNotifier<int> recordRevision = ValueNotifier(0);

  final Dio _dio = ApiService().dio;

  Future<List<DemoDoctor>> getDoctors({double? lat, double? lng}) async {
    final response = await _dio.get(
      '/doctors',
      queryParameters:
          lat == null || lng == null ? null : {'lat': lat, 'lng': lng},
    );
    final items = response.data['doctors'] as List<dynamic>? ?? [];
    final doctors = items
        .map((item) => DemoDoctor.fromJson(item as Map<String, dynamic>))
        .toList();
    doctors.sort(compareDoctorsByDistance);
    return doctors;
  }

  Future<DemoAppointment> createAppointment({
    required String doctorId,
    required String date,
    required String time,
    required String consultationType,
  }) async {
    final response = await _dio.post('/demo/appointments', data: {
      'doctor_id': doctorId,
      'date': date,
      'time': time,
      'consultation_type': consultationType,
    });
    orderRevision.value++;
    return DemoAppointment.fromJson(
      response.data as Map<String, dynamic>,
    );
  }

  Future<List<DoctorTimeSlot>> getDoctorSlots(
    String doctorId,
    String day,
  ) async {
    final response = await _dio.get(
      '/demo/doctors/$doctorId/slots',
      queryParameters: {'day': day},
    );
    final items = response.data['slots'] as List<dynamic>? ?? [];
    return items
        .map((item) => DoctorTimeSlot.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<Map<String, dynamic>> getDoctorFeedback(String doctorId) async {
    final response = await _dio.get('/demo/doctors/$doctorId/feedback');
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<List<DemoAppointment>> getAppointments() async {
    final response = await _dio.get('/demo/appointments');
    final items = response.data['appointments'] as List<dynamic>? ?? [];
    return items
        .map((item) => DemoAppointment.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<DemoAppointment> cancelAppointment(String id) async {
    final response = await _dio.post('/demo/appointments/$id/cancel');
    orderRevision.value++;
    return DemoAppointment.fromJson(response.data as Map<String, dynamic>);
  }

  Future<List<DemoNotification>> getNotifications() async {
    final response = await _dio.get('/demo/notifications');
    final items = response.data['notifications'] as List<dynamic>? ?? [];
    return items
        .map((item) => DemoNotification.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<void> markNotificationRead(String id) async {
    await _dio.post('/demo/notifications/$id/read');
  }

  Future<int> getUnreadNotificationCount() async {
    final response = await _dio.get('/demo/notifications/unread-count');
    return (response.data['unread_count'] as num?)?.toInt() ?? 0;
  }

  Future<int> markAllNotificationsRead() async {
    final response = await _dio.post('/demo/notifications/read-all');
    return (response.data['read_count'] as num?)?.toInt() ?? 0;
  }

  Future<Map<String, dynamic>> createDemoPayment({
    required String appointmentId,
  }) async {
    final response = await _dio.post('/demo/payments/demo', data: {
      'appointment_id': appointmentId,
      'method': 'card',
    });
    orderRevision.value++;
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<Map<String, dynamic>> getProfile() async {
    final response = await _dio.get('/demo/profile');
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<Map<String, dynamic>> updateProfile(
      Map<String, dynamic> payload) async {
    final response = await _dio.put('/demo/profile', data: payload);
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<Map<String, dynamic>> getSettings() async {
    final response = await _dio.get('/demo/settings');
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<Map<String, dynamic>> updateSettings({
    required String language,
    required bool notificationsEnabled,
  }) async {
    final response = await _dio.put('/demo/settings', data: {
      'language': language,
      'notifications_enabled': notificationsEnabled,
    });
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<void> setLanguage(String language) async {
    final settings = await getSettings();
    await updateSettings(
      language: language,
      notificationsEnabled: settings['notifications_enabled'] as bool? ?? true,
    );
  }

  Future<Map<String, dynamic>> getBloodContact() async {
    final profile = await _dio.get('/demo/profile');
    final user = await _dio.get('/auth/me');
    final profileData = Map<String, dynamic>.from(profile.data as Map);
    final userData = Map<String, dynamic>.from(user.data as Map);
    return {
      'name': profileData['name']?.toString() ??
          userData['full_name']?.toString() ??
          '',
      'phone': userData['phone_number']?.toString() ?? '',
    };
  }

  Future<List<Map<String, dynamic>>> getRecords({String? type}) async {
    final response = await _dio.get('/demo/records',
        queryParameters: type == null ? null : {'record_type': type});
    final items = response.data['records'] as List<dynamic>? ?? [];
    return items.map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  Future<Map<String, dynamic>> createRecord(
      Map<String, dynamic> payload) async {
    final response = await _dio.post('/demo/records', data: payload);
    recordRevision.value++;
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<void> updateRecord(String id, Map<String, dynamic> payload) async {
    await _dio.patch('/demo/records/$id', data: payload);
    recordRevision.value++;
  }

  Future<void> deleteRecord(String id) async {
    await _dio.delete('/demo/records/$id');
    recordRevision.value++;
  }

  Future<List<Map<String, dynamic>>> getFamilyMembers() async {
    final response = await _dio.get('/demo/family');
    final items = response.data['members'] as List<dynamic>? ?? [];
    return items.map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  Future<Map<String, dynamic>> createFamilyMember({
    required String name,
    required String relationship,
  }) async {
    final response = await _dio.post(
      '/demo/family',
      data: {'name': name, 'relationship': relationship},
    );
    recordRevision.value++;
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<void> deleteFamilyMember(String id) async {
    await _dio.delete('/demo/family/$id');
    recordRevision.value++;
  }

  Future<Map<String, dynamic>> getPharmacyOwnerDashboard() async {
    final response = await _dio.get('/pharmacy-owner/dashboard');
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<List<Map<String, dynamic>>> getPharmacyOwnerOrders() async {
    final response = await _dio.get('/pharmacy-owner/orders');
    final orders = response.data['orders'] as List<dynamic>? ?? [];
    return orders
        .map((order) => Map<String, dynamic>.from(order as Map))
        .toList();
  }

  Future<void> updatePharmacyOwnerOrderStatus(
    String orderId,
    String status,
  ) async {
    await _dio.patch(
      '/pharmacy-owner/orders/$orderId',
      data: {'status': status},
    );
    orderRevision.value++;
  }

  Future<void> acceptOwnerSos(String alertId) async {
    await _dio.post('/pharmacy-owner/sos/$alertId/accept');
  }

  Future<void> acceptOwnerBlood(
    String requestId, {
    required String donorName,
    required String donorPhone,
  }) async {
    await _dio.post(
      '/pharmacy-owner/blood/$requestId/accept',
      data: {'donor_name': donorName, 'donor_phone': donorPhone},
    );
  }

  Future<Map<String, dynamic>> createOrder({
    required String pharmacyId,
    required List<Map<String, dynamic>> items,
    required int total,
    String deliveryMethod = 'pickup',
    String paymentMethod = 'sslcommerz',
    String? deliveryAddress,
    String? contactPhone,
    double? latitude,
    double? longitude,
  }) async {
    final response = await _dio.post(
      '/orders',
      data: {
        'pharmacy_id': pharmacyId,
        'items': items,
        'total': total,
        'delivery_method': deliveryMethod,
        'payment_method': paymentMethod,
        'delivery_address': deliveryAddress,
        'contact_phone': contactPhone,
        'latitude': latitude,
        'longitude': longitude,
      },
    );
    orderRevision.value++;
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<List<Map<String, dynamic>>> getOrders() async {
    final response = await _dio.get('/orders');
    final items = response.data['orders'] as List<dynamic>? ?? [];
    return items.map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  Future<Map<String, dynamic>> createSos(
    String message, {
    double? latitude,
    double? longitude,
  }) async {
    final response = await _dio.post('/demo/sos', data: {
      'message': message,
      'latitude': latitude?.toString(),
      'longitude': longitude?.toString(),
    });
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<Map<String, dynamic>> getSos() async {
    final response = await _dio.get('/demo/sos');
    return Map<String, dynamic>.from(response.data as Map);
  }

  /// Other people's active alerts, nearest known ones only.
  Future<List<Map<String, dynamic>>> getCommunitySos({
    double? latitude,
    double? longitude,
  }) async {
    final response = await _dio.get(
      '/community/sos',
      queryParameters: {
        if (latitude != null && longitude != null) ...{
          'lat': latitude,
          'lng': longitude,
        },
      },
    );
    final items = response.data['alerts'] as List<dynamic>? ?? [];
    return items.map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  Future<void> respondToSos(String alertId) async {
    await _dio.post('/community/sos/$alertId/respond');
  }

  /// The person who asked for help is safe now.
  Future<void> resolveSos(String alertId) async {
    await _dio.post('/community/sos/$alertId/resolve');
  }

  /// The saved blood group of this user, known after [getBlood].
  String? myBloodGroup;

  Future<Map<String, dynamic>> createBlood(
    String bloodGroup,
    String location,
    String urgency, {
    required String requesterName,
    required String requesterPhone,
    required String hospital,
    required int unitsNeeded,
  }) async {
    final response = await _dio.post('/demo/blood', data: {
      'blood_group': bloodGroup,
      'location': location,
      'urgency': urgency,
      'requester_name': requesterName,
      'requester_phone': requesterPhone,
      'hospital': hospital,
      'units_needed': unitsNeeded,
    });
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<List<Map<String, dynamic>>> getBlood() async {
    final response = await _dio.get('/demo/blood');
    myBloodGroup = response.data['my_blood_group']?.toString();
    final items = response.data['requests'] as List<dynamic>? ?? [];
    return items.map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  Future<Map<String, dynamic>> acceptBlood(
    String requestId, {
    required String donorName,
    required String donorPhone,
  }) async {
    final response = await _dio.post(
      '/demo/blood/$requestId/accept',
      data: {'donor_name': donorName, 'donor_phone': donorPhone},
    );
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<Map<String, dynamic>> fulfillBlood(String requestId) async {
    final response = await _dio.post('/demo/blood/$requestId/fulfill');
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<void> createFeedback(
      String appointmentId, int rating, String comment) async {
    await _dio.post('/demo/feedback', data: {
      'appointment_id': appointmentId,
      'rating': rating,
      'comment': comment,
    });
  }
}
