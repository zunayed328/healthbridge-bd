class ApiConstants {
  static const String baseUrl = 'http://localhost:8000/api/v1';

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
