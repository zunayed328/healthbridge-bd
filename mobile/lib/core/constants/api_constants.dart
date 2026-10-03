import 'package:flutter/foundation.dart';

class ApiConstants {
  static const String _configuredHost = String.fromEnvironment(
    'API_BASE_URL',
  );

  static String _withoutTrailingSlash(String value) {
    var result = value;
    while (result.endsWith('/')) {
      result = result.substring(0, result.length - 1);
    }
    return result;
  }

  static String _resolveHost() {
    if (_configuredHost.isNotEmpty) {
      return _withoutTrailingSlash(_configuredHost);
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000';
    }
    return 'http://localhost:8000';
  }

  static final String baseUrl = '${_resolveHost()}/api/v1';

  static const String register = '/auth/register';
  static const String login = '/auth/login';
  static const String me = '/auth/me';

  static const String medicineSearch = '/medicines/search';
  static const String medicineBarcode = '/medicines/barcode';
  static const String scanBarcode = '/medicines/barcode';
  static const String reportSuspicious = '/medicines/report-suspicious';
  static const String pharmaciesNearby = '/pharmacies/nearby';
  static const String pharmacyInventory = '/inventory/pharmacy';
  static const String medicineAvailability = '/inventory/medicine';
  static const String triage = '/ml/triage';
}
