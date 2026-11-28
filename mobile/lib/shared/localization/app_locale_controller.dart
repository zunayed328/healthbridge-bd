import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/services/demo_service.dart';

class AppLocaleController extends ChangeNotifier {
  static const _languageKey = 'app_language';
  String _languageCode = 'bn';

  String get languageCode => _languageCode;

  Future<void> loadLocal() async {
    final preferences = await SharedPreferences.getInstance();
    final savedLanguage = preferences.getString(_languageKey);
    if (savedLanguage == 'bn' || savedLanguage == 'en') {
      _languageCode = savedLanguage!;
      notifyListeners();
    }
  }

  Future<void> applyServerLanguage(String languageCode) async {
    if (languageCode != 'bn' && languageCode != 'en') return;
    _languageCode = languageCode;
    notifyListeners();
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_languageKey, languageCode);
  }

  Future<void> setLanguage(
    String languageCode, {
    required DemoService service,
  }) async {
    if (languageCode != 'bn' && languageCode != 'en') {
      throw ArgumentError.value(languageCode, 'languageCode');
    }
    _languageCode = languageCode;
    notifyListeners();
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_languageKey, languageCode);
    await service.setLanguage(languageCode);
  }
}

final appLocaleController = AppLocaleController();
