import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthbridge_bd/core/services/auth_service.dart';
import 'package:healthbridge_bd/features/auth/login_screen.dart';
import 'package:healthbridge_bd/features/auth/register_screen.dart';
import 'package:healthbridge_bd/features/doctor/doctor_navigation.dart';
import 'package:healthbridge_bd/features/doctor/doctor_workspace_screen.dart';
import 'package:healthbridge_bd/features/reminders/medicine_reminder_service.dart';
import 'package:healthbridge_bd/main.dart';
import 'package:healthbridge_bd/shared/localization/app_locale_controller.dart';
import 'package:healthbridge_bd/shared/widgets/app_locale_toggle.dart';
import 'package:healthbridge_bd/shared/widgets/desktop_shell.dart';
import 'package:healthbridge_bd/shared/widgets/glass_components.dart';
import 'package:shared_preferences/shared_preferences.dart';

void _window(WidgetTester tester, double width, [double height = 768]) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

class _Page extends StatelessWidget {
  final String name;

  const _Page(this.name);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          leading: const HealthBridgeBackButton(),
          actions: const [AppLocaleToggle()],
        ),
        body: Column(
          children: [
            Text('page $name'),
            const TextField(),
            TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => _Page('$name detail')),
              ),
              child: Text('open $name detail'),
            ),
          ],
        ),
      );
}

Widget _patientApp() => MaterialApp(
      routes: {'/login': (_) => const Text('login page')},
      home: MainNavigation(
        screens: const [
          _Page('home'),
          _Page('doctors'),
          _Page('medicine'),
          _Page('records'),
          _Page('more'),
        ],
      ),
    );

class _Workspace extends StatefulWidget {
  const _Workspace({super.key});

  @override
  State<_Workspace> createState() => _WorkspaceState();
}

class _WorkspaceState extends State<_Workspace>
    implements DoctorWorkspaceActions {
  @override
  Future<void> writePrescription() => Navigator.of(context).push<void>(
        MaterialPageRoute<void>(builder: (_) => const _Page('prescription')),
      );

  @override
  Future<void> openProfile() async {}

  @override
  Widget build(BuildContext context) => const _Page('workspace');
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await appLocaleController.applyServerLanguage('bn');
  });

  test('Signing out removes the medicine reminders of that person', () async {
    final reminders = MedicineReminderService.instance;
    await reminders.addReminder(name: 'Sample', doses: {'Morning': '08:00'});
    expect(reminders.reminders, hasLength(1));

    await AuthService().logout();

    expect(reminders.reminders, isEmpty);
    final saved = await SharedPreferences.getInstance();
    expect(saved.getString('medicine_reminders'), '[]');
  });

  testWidgets('Below 900 px the bottom navigation stays', (tester) async {
    _window(tester, 899);
    await tester.pumpWidget(_patientApp());
    await tester.pumpAndSettle();
    expect(find.byType(BottomNavigationBar), findsOneWidget);
    expect(find.byKey(const ValueKey('desktop-sidebar')), findsNothing);
    expect(find.byKey(const ValueKey('desktop-top-bar')), findsNothing);
  });

  testWidgets('From 900 px a sidebar and top bar replace it', (tester) async {
    _window(tester, 900);
    await tester.pumpWidget(_patientApp());
    await tester.pumpAndSettle();
    expect(find.byType(BottomNavigationBar), findsNothing);
    expect(find.byKey(const ValueKey('desktop-sidebar')), findsOneWidget);
    expect(find.byKey(const ValueKey('desktop-role-badge')), findsNothing);
    // One language switch only, and no Back on a main page.
    expect(find.byType(LanguageSwitch), findsOneWidget);
    expect(find.byType(TextButton), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back), findsNothing);

    await tester.tap(find.byKey(const ValueKey('sidebar.Medicine')));
    await tester.pumpAndSettle();
    expect(find.text('page medicine'), findsOneWidget);
    expect(find.text('page home'), findsNothing);
  });

  testWidgets('Pages open beside the sidebar and close again', (tester) async {
    _window(tester, 1366);
    await tester.pumpWidget(_patientApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('open home detail'));
    await tester.pumpAndSettle();
    expect(find.text('page home detail'), findsOneWidget);
    expect(find.byKey(const ValueKey('desktop-sidebar')), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.text('page home'), findsOneWidget);

    // The browser's Back button arrives as a system "pop route".
    await tester.tap(find.text('open home detail'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('page home'), findsOneWidget);

    // Choosing another main page closes what was open.
    await tester.tap(find.text('open home detail'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sidebar.Doctors')));
    await tester.pumpAndSettle();
    expect(find.text('page doctors'), findsOneWidget);
  });

  testWidgets('Resizing across the limit keeps typed text', (tester) async {
    _window(tester, 1366);
    await tester.pumpWidget(_patientApp());
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'napa');

    for (final width in [600.0, 1366.0]) {
      tester.view.physicalSize = Size(width, 768);
      await tester.pumpAndSettle();
      expect(find.text('napa'), findsOneWidget, reason: '$width');
    }
  });

  testWidgets('Sidebar collapses, language switches, logout leaves',
      (tester) async {
    _window(tester, 1366);
    await tester.pumpWidget(_patientApp());
    await tester.pumpAndSettle();
    final sidebar = find.byKey(const ValueKey('desktop-sidebar'));
    expect(tester.getSize(sidebar).width, 248);
    await tester.tap(find.byKey(const ValueKey('desktop-sidebar-toggle')));
    await tester.pumpAndSettle();
    expect(tester.getSize(sidebar).width, 76);
    await tester.tap(find.byKey(const ValueKey('desktop-sidebar-toggle')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('language-switch.en')));
    await tester.pumpAndSettle();
    expect(appLocaleController.languageCode, 'en');
    expect(find.text('Medicine reminders'), findsOneWidget);
    expect(find.text('Patient'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('desktop-logout')));
    // The reminder service is shared with the tests above, so it needs real time.
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(find.text('login page'), findsOneWidget);
    expect(sidebar, findsNothing);
  });

  testWidgets('Doctor sidebar opens the workspace actions', (tester) async {
    _window(tester, 1366);
    await tester.pumpWidget(
      MaterialApp(
        home: DoctorNavigation(workspaceBuilder: (key) => _Workspace(key: key)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('page workspace'), findsOneWidget);
    await tester
        .tap(find.byKey(const ValueKey('sidebar.Write e-prescription')));
    await tester.pumpAndSettle();
    expect(find.text('page prescription'), findsOneWidget);
    expect(find.byKey(const ValueKey('desktop-sidebar')), findsOneWidget);
  });

  for (final width in [900.0, 1366.0, 1920.0]) {
    testWidgets('Sign-in is a split screen at $width px', (tester) async {
      _window(tester, width, 660);
      for (final code in ['bn', 'en']) {
        await appLocaleController.applyServerLanguage(code);
        await tester.pumpWidget(MaterialApp(home: LoginScreen(key: Key(code))));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('auth-hero-banner')), findsOneWidget);
        expect(find.text('21,700+'), findsOneWidget);
        expect(find.byType(TextFormField), findsNWidgets(2));
      }
      await tester.pumpWidget(const MaterialApp(home: RegisterScreen()));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('auth-hero-banner')), findsOneWidget);
      expect(find.byType(TextFormField), findsNWidgets(4));
      expect(find.byType(AppBar), findsNothing);
    });
  }

  testWidgets('Sign-in on a phone has no banner', (tester) async {
    _window(tester, 480, 860);
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('auth-hero-banner')), findsNothing);
    expect(find.byType(AppLocaleToggle), findsOneWidget);
  });
}
