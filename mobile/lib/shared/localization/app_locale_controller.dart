import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/services/demo_service.dart';

class LocaleController extends ChangeNotifier {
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
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_languageKey, languageCode);
    if (_languageCode == languageCode) return;
    _languageCode = languageCode;
    notifyListeners();
  }

  Future<void> setLanguage(
    String languageCode, {
    required DemoService service,
  }) async {
    if (languageCode != 'bn' && languageCode != 'en') {
      throw ArgumentError.value(languageCode, 'languageCode');
    }
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_languageKey, languageCode);
    if (_languageCode != languageCode) {
      _languageCode = languageCode;
      notifyListeners();
    }
    await service.setLanguage(languageCode);
  }
}

typedef AppLocaleController = LocaleController;

final appLocaleController = LocaleController();
