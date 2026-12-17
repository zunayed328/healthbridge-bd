import 'package:dio/dio.dart';

import 'api_service.dart';

class ClinicalService {
  final ApiService _api;

  ClinicalService({ApiService? api}) : _api = api ?? ApiService();

  Future<Map<String, dynamic>?> getMyDoctorProfile() async {
    try {
      final response = await _api.dio.get('/doctors/my-profile');
      return Map<String, dynamic>.from(response.data as Map);
    } on DioException catch (error) {
      if (error.response?.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<Map<String, dynamic>> saveDoctorProfile(
    Map<String, dynamic> data, {
    required bool exists,
  }) async {
    final response = exists
        ? await _api.dio.put('/doctors/my-profile', data: data)
        : await _api.dio.post('/doctors/my-profile', data: data);
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<Map<String, dynamic>> getMyAppointments() async {
    final response = await _api.dio.get('/doctors/my-appointments');
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<Map<String, dynamic>> updateAppointmentStatus(
    String appointmentId,
    String status,
  ) async {
    final response = await _api.dio.patch(
      '/doctors/appointments/$appointmentId/status',
      data: {'status': status},
    );
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<Map<String, dynamic>> createPrescription({
    required String patientId,
    required List<Map<String, dynamic>> items,
    String? advice,
  }) async {
    final response = await _api.dio.post(
      '/prescriptions',
      data: {
        'patient_id': patientId,
        'advice': advice,
        'items': items,
      },
    );
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<Map<String, dynamic>> issueClinicalPrescription({
    String? patientId,
    String? patientEmail,
    String? patientName,
    String? appointmentId,
    String? diagnosis,
    String? advice,
    required List<Map<String, dynamic>> items,
  }) async {
    final response = await _api.dio.post(
      '/clinical/prescriptions',
      data: {
        if (patientId != null && patientId.isNotEmpty) 'patient_id': patientId,
        if (patientEmail != null && patientEmail.isNotEmpty)
          'patient_email': patientEmail,
        if (patientName != null && patientName.isNotEmpty)
          'patient_name': patientName,
        if (appointmentId != null && appointmentId.isNotEmpty)
          'appointment_id': appointmentId,
        if (diagnosis != null && diagnosis.isNotEmpty) 'diagnosis': diagnosis,
        if (advice != null && advice.isNotEmpty) 'advice': advice,
        'items': items,
      },
    );
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<List<Map<String, dynamic>>> getDoctorPrescriptions() async {
    final response = await _api.dio.get('/clinical/doctor/prescriptions');
    final rows = response.data['prescriptions'] as List<dynamic>? ?? [];
    return rows.map((row) => Map<String, dynamic>.from(row as Map)).toList();
  }

  Future<List<Map<String, dynamic>>> getMyPrescriptions() async {
    final response = await _api.dio.get('/prescriptions/my');
    final rows = response.data['prescriptions'] as List<dynamic>? ?? [];
    return rows.map((row) => Map<String, dynamic>.from(row as Map)).toList();
  }

  Future<Map<String, dynamic>> getNearbyPrescriptionStock({
    required String prescriptionId,
    required double latitude,
    required double longitude,
    double radiusKm = 10,
  }) async {
    final response = await _api.dio.get(
      '/prescriptions/$prescriptionId/nearby-stock',
      queryParameters: {
        'lat': latitude,
        'lng': longitude,
        'radius_km': radiusKm,
      },
    );
    return Map<String, dynamic>.from(response.data as Map);
  }
}
