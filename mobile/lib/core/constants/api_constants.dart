class ApiConstants {
  static const String baseUrl = 'http://localhost:8000/api/v1';

  static const String register = '/auth/register';
  static const String login = '/auth/login';
  static const String me = '/auth/me';

  static const String medicineSearch = '/medicines/search';
  static const String medicineBarcode = '/medicines/barcode';
  static const String pharmaciesNearby = '/pharmacies/nearby';
}
