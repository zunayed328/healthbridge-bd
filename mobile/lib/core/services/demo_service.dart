import 'package:dio/dio.dart';
import 'api_service.dart';

class DemoDoctor {
  final String id;
  final String name;
  final String specialty;
  final String hospital;
  final int experienceYears;
  final double rating;
  final int fee;
  final double distanceKm;
  final bool available;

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
  });

  factory DemoDoctor.fromJson(Map<String, dynamic> json) => DemoDoctor(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        specialty: json['specialty']?.toString() ?? '',
        hospital: json['hospital']?.toString() ?? '',
        experienceYears: (json['experience_years'] as num?)?.toInt() ?? 0,
        rating: (json['rating'] as num?)?.toDouble() ?? 0,
        fee: (json['fee'] as num?)?.toInt() ?? 0,
        distanceKm: (json['distance_km'] as num?)?.toDouble() ?? 0,
        available: json['available'] as bool? ?? false,
      );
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

  DemoAppointment({
    required this.id,
    required this.doctorName,
    required this.specialty,
    required this.date,
    required this.time,
    required this.consultationType,
    required this.fee,
    required this.status,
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
      );
}

class DemoNotification {
  final String id;
  final String title;
  final String message;
  final String category;
  final String timeLabel;

  DemoNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.category,
    required this.timeLabel,
  });

  factory DemoNotification.fromJson(Map<String, dynamic> json) =>
      DemoNotification(
        id: json['id']?.toString() ?? '',
        title: json['title']?.toString() ?? '',
        message: json['message']?.toString() ?? '',
        category: json['category']?.toString() ?? 'health',
        timeLabel: json['time_label']?.toString() ?? '',
      );
}

class DemoService {
  final Dio _dio = ApiService().dio;

  Future<List<DemoDoctor>> getDoctors() async {
    final response = await _dio.get('/demo/doctors');
    final items = response.data['doctors'] as List<dynamic>? ?? [];
    return items
        .map((item) => DemoDoctor.fromJson(item as Map<String, dynamic>))
        .toList();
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
    return DemoAppointment.fromJson(
      response.data as Map<String, dynamic>,
    );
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
    return DemoAppointment.fromJson(response.data as Map<String, dynamic>);
  }

  Future<List<DemoNotification>> getNotifications() async {
    final response = await _dio.get('/demo/notifications');
    final items = response.data['notifications'] as List<dynamic>? ?? [];
    return items
        .map((item) => DemoNotification.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<Map<String, dynamic>> createDemoPayment({
    required String appointmentId,
  }) async {
    final response = await _dio.post('/demo/payments/demo', data: {
      'appointment_id': appointmentId,
      'method': 'card',
    });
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

  Future<List<Map<String, dynamic>>> getRecords({String? type}) async {
    final response = await _dio.get('/demo/records',
        queryParameters: type == null ? null : {'record_type': type});
    final items = response.data['records'] as List<dynamic>? ?? [];
    return items.map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  Future<Map<String, dynamic>> createRecord(
      Map<String, dynamic> payload) async {
    final response = await _dio.post('/demo/records', data: payload);
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<void> updateRecord(String id, Map<String, dynamic> payload) async {
    await _dio.patch('/demo/records/$id', data: payload);
  }

  Future<void> deleteRecord(String id) async {
    await _dio.delete('/demo/records/$id');
  }

  Future<Map<String, dynamic>> createOrder({
    required List<Map<String, dynamic>> items,
    required int total,
  }) async {
    final response =
        await _dio.post('/demo/orders', data: {'items': items, 'total': total});
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<List<Map<String, dynamic>>> getOrders() async {
    final response = await _dio.get('/demo/orders');
    final items = response.data['orders'] as List<dynamic>? ?? [];
    return items.map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  Future<Map<String, dynamic>> createSos(String message) async {
    final response = await _dio.post('/demo/sos', data: {'message': message});
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<Map<String, dynamic>> getSos() async {
    final response = await _dio.get('/demo/sos');
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<Map<String, dynamic>> createBlood(
      String bloodGroup, String location, String urgency) async {
    final response = await _dio.post('/demo/blood', data: {
      'blood_group': bloodGroup,
      'location': location,
      'urgency': urgency,
    });
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<List<Map<String, dynamic>>> getBlood() async {
    final response = await _dio.get('/demo/blood');
    final items = response.data['requests'] as List<dynamic>? ?? [];
    return items.map((item) => Map<String, dynamic>.from(item as Map)).toList();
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
