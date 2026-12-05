import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppThemeController extends ChangeNotifier {
  static const _darkModeKey = 'app_dark_mode';
  ThemeMode _themeMode = ThemeMode.light;

  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;

  Future<void> loadLocal() async {
    final preferences = await SharedPreferences.getInstance();
    final isDark = preferences.getBool(_darkModeKey) ?? false;
    _setMode(isDark ? ThemeMode.dark : ThemeMode.light);
  }

  Future<void> setDarkMode(bool enabled) async {
    _setMode(enabled ? ThemeMode.dark : ThemeMode.light);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_darkModeKey, enabled);
  }

  void _setMode(ThemeMode mode) {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
  }
}

final appThemeController = AppThemeController();

class AppThemeBuilder extends StatelessWidget {
  final Widget Function(BuildContext context, ThemeMode themeMode) builder;

  const AppThemeBuilder({super.key, required this.builder});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appThemeController,
      builder: (context, _) => builder(context, appThemeController.themeMode),
    );
  }
}
