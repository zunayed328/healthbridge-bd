import 'package:dio/dio.dart';
import 'api_service.dart';
import '../constants/api_constants.dart';
import '../../shared/localization/tr.dart';

class TriageResult {
  final String triageCategory;
  final String statusLabel;
  final String recommendedSpecialty;
  final List<String> redFlags;
  final String action;
  final List<String> homeCare;
  final bool safetyOverride;
  final String disclaimer;
  final String dataLabel;

  const TriageResult({
    required this.triageCategory,
    required this.statusLabel,
    required this.recommendedSpecialty,
    required this.redFlags,
    required this.action,
    this.homeCare = const [],
    required this.safetyOverride,
    required this.disclaimer,
    required this.dataLabel,
  });

  factory TriageResult.fromJson(Map<String, dynamic> json) {
    return TriageResult(
      triageCategory: json['triage_category'] ?? 'insufficient',
      statusLabel: json['status_label'] ?? 'INSUFFICIENT',
      recommendedSpecialty: json['recommended_specialty'] ?? 'General Medicine',
      redFlags: List<String>.from(json['red_flags'] ?? const []),
      action: json['action'] ?? 'Please consult a doctor.',
      homeCare: List<String>.from(json['home_care'] ?? const []),
      safetyOverride: json['safety_override'] ?? false,
      disclaimer: json['disclaimer'] ?? '',
      dataLabel: json['data_label'] ?? 'Sample data - not a medical diagnosis',
    );
  }
}

class TriageService {
  final ApiService _api = ApiService();

  Future<TriageResult> assess(String symptomText) async {
    try {
      final response = await _api.dio.post(
        ApiConstants.triage,
        data: {'symptom_text': symptomText},
      );
      return TriageResult.fromJson(response.data);
    } on DioException {
      throw Exception(tr('উপসর্গ যাচাই করা যায়নি। জরুরি হলে ৯৯৯-এ কল করুন।',
          'Could not check the symptoms. In an emergency call 999.'));
    }
  }
}
