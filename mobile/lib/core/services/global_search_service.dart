import 'package:dio/dio.dart';
import 'api_service.dart';
import '../../shared/localization/tr.dart';
import '../utils/api_error_message.dart';

class GlobalSearchResults {
  final List<Map<String, dynamic>> doctors;
  final List<Map<String, dynamic>> medicines;
  final List<Map<String, dynamic>> pharmacies;
  final Map<String, int> counts;

  const GlobalSearchResults({
    required this.doctors,
    required this.medicines,
    required this.pharmacies,
    required this.counts,
  });

  factory GlobalSearchResults.fromJson(Map<String, dynamic> json) {
    final rawCounts = json['counts'] as Map<String, dynamic>? ?? {};
    List<Map<String, dynamic>> itemsFor(String key) =>
        (json[key] as List<dynamic>? ?? [])
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();

    return GlobalSearchResults(
      doctors: itemsFor('doctors'),
      medicines: itemsFor('medicines'),
      pharmacies: itemsFor('pharmacies'),
      counts: {
        'doctors': (rawCounts['doctors'] as num?)?.toInt() ?? 0,
        'medicines': (rawCounts['medicines'] as num?)?.toInt() ?? 0,
        'pharmacies': (rawCounts['pharmacies'] as num?)?.toInt() ?? 0,
      },
    );
  }
}

class GlobalSearchService {
  final Dio _dio = ApiService().dio;

  Future<GlobalSearchResults> search(String query) async {
    try {
      final response = await _dio.get(
        '/search/global',
        queryParameters: {'q': query},
      );
      return GlobalSearchResults.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (error) {
      throw Exception(
        ApiErrorMessage.fromDio(error,
            fallback: tr('খোঁজা যায়নি। আবার চেষ্টা করুন।',
                'Could not search. Please try again.')),
      );
    }
  }
}
