import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:healthbridge_bd/features/reminders/medicine_reminder_service.dart';
import 'package:healthbridge_bd/core/services/medicine_cart_service.dart';
import 'core/services/auth_service.dart';
import 'core/theme/app_theme.dart';
import 'shared/theme/app_theme_controller.dart';
import 'shared/localization/app_locale_controller.dart';
import 'shared/localization/app_strings.dart';
import 'shared/widgets/api_connectivity_banner.dart';
import 'features/auth/login_screen.dart';
import 'features/home/home_screen.dart';
import 'features/medicine_finder/medicine_finder_screen.dart';
import 'features/doctor/doctor_screen.dart';
import 'features/health_records/health_records_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/pharmacy/pharmacy_owner_home_screen.dart';
import 'features/pharmacy/pharmacy_owner_navigation.dart';
import 'features/doctor/doctor_workspace_screen.dart';
import 'features/admin/admin_navigation.dart';

final _navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await appLocaleController.loadLocal();
  await appThemeController.loadLocal();
  await medicineCartService.load();
  await MedicineReminderService.instance.initialize(_navigatorKey);
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);
  runApp(const HealthBridgeApp());
}

class HealthBridgeApp extends StatelessWidget {
  const HealthBridgeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AppLocaleBuilder(
      builder: (context) => AppThemeBuilder(
        builder: (context, themeMode) => MaterialApp(
          title: 'HealthBridge BD',
          navigatorKey: _navigatorKey,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: themeMode,
          routes: {
            '/login': (_) => const LoginScreen(),
            '/home': (_) {
              final profile = AuthService.profile.value;
              final roleData = profile == null ? null : profile['role'];
              final role = roleData is Map
                  ? roleData['name']?.toString() ?? 'patient'
                  : 'patient';
              return MainNavigation(role: role);
            },
          },
          locale: Locale(appLocaleController.languageCode),
          supportedLocales: const [Locale('bn'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) => ApiConnectivityBanner(
            child: child ?? const SizedBox.shrink(),
          ),
          home: const StartupScreen(),
        ),
      ),
    );
  }
}

class AppLocaleBuilder extends StatelessWidget {
  final WidgetBuilder builder;

  const AppLocaleBuilder({super.key, required this.builder});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appLocaleController,
      builder: (context, _) => builder(context),
    );
  }
}

class StartupScreen extends StatefulWidget {
  const StartupScreen({super.key});

  @override
  State<StartupScreen> createState() => _StartupScreenState();
}

class _StartupScreenState extends State<StartupScreen> {
  Widget? _destination;

  @override
  void initState() {
    super.initState();
    _checkAuthentication();
  }

  Future<void> _checkAuthentication() async {
    final authService = AuthService();
    final token = await authService.getToken();
    if (!mounted) return;
    if (token != null && token.isNotEmpty) {
      try {
        final me = await authService.getMe();
        final role = me['role'] is Map
            ? (me['role']['name']?.toString() ?? 'patient')
            : 'patient';
        if (!mounted) return;
        setState(() => _destination = MainNavigation(role: role));
        return;
      } on DioException catch (error) {
        final status = error.response?.statusCode;
        if (status == 401 || status == 403) {
          await authService.logout();
          if (!mounted) return;
          setState(() => _destination = const LoginScreen());
          return;
        }
        final cached = await authService.getCachedSession();
        if (cached != null) {
          if (cached.profile.isNotEmpty) {
            AuthService.profile.value = cached.profile;
          }
          if (!mounted) return;
          setState(() => _destination = MainNavigation(role: cached.role));
          return;
        }
      } catch (_) {
        final cached = await authService.getCachedSession();
        if (cached != null) {
          if (cached.profile.isNotEmpty) {
            AuthService.profile.value = cached.profile;
          }
          if (!mounted) return;
          setState(() => _destination = MainNavigation(role: cached.role));
          return;
        }
      }
    }
    if (!mounted) return;
    setState(() => _destination = const LoginScreen());
  }

  @override
  Widget build(BuildContext context) {
    return _destination ?? const SplashScreen();
  }
}

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: CircularProgressIndicator(),
      ),
    );
  }
}

class MainNavigation extends StatefulWidget {
  final String role;
  final List<Widget>? screens;

  const MainNavigation({
    super.key,
    this.role = 'patient',
    this.screens,
  }) : assert(screens == null || screens.length == 5);

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    if ((widget.role == 'pharmacy' || widget.role == 'pharmacy_owner') &&
        widget.screens == null) {
      return const PharmacyOwnerNavigation();
    }
    if (widget.role == 'doctor' && widget.screens == null) {
      return const DoctorWorkspaceScreen();
    }
    if (widget.role == 'admin' && widget.screens == null) {
      return const AdminNavigation();
    }
    final screens = widget.screens ??
        [
          (widget.role == 'pharmacy' || widget.role == 'pharmacy_owner')
              ? const PharmacyOwnerHomeScreen()
              : const HomeScreen(),
          const DoctorScreen(),
          const MedicineFinderScreen(),
          const HealthRecordsScreen(),
          SettingsScreen(role: widget.role),
        ];
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: screens,
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        items: [
          BottomNavigationBarItem(
            icon: const Icon(Icons.home_outlined),
            activeIcon: const Icon(Icons.home),
            label: AppStrings.text(context, 'nav.home'),
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.medical_services_outlined),
            activeIcon: const Icon(Icons.medical_services),
            label: AppStrings.text(context, 'nav.doctors'),
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.medication_outlined),
            activeIcon: const Icon(Icons.medication),
            label: AppStrings.text(context, 'nav.medicine'),
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.folder_outlined),
            activeIcon: const Icon(Icons.folder),
            label: AppStrings.text(context, 'nav.records'),
          ),
          BottomNavigationBarItem(
            icon: const Icon(Icons.person_outline),
            activeIcon: const Icon(Icons.person),
            label: AppStrings.text(context, 'nav.more'),
          ),
        ],
      ),
    );
  }
}
