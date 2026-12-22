import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthbridge_bd/core/services/admin_service.dart';
import 'package:healthbridge_bd/core/services/demo_service.dart';
import 'package:healthbridge_bd/core/services/global_search_service.dart';
import 'package:healthbridge_bd/core/services/inventory_service.dart';
import 'package:healthbridge_bd/features/admin/admin_doctors_screen.dart';
import 'package:healthbridge_bd/features/auth/otp_demo_screen.dart';
import 'package:healthbridge_bd/features/doctor/doctor_verification_banner.dart';
import 'package:healthbridge_bd/features/medicine_finder/medicine_details_screen.dart';
import 'package:healthbridge_bd/features/pharmacy/pharmacy_owner_home_screen.dart';
import 'package:healthbridge_bd/features/pharmacy/pharmacy_owner_stock_screen.dart';
import 'package:healthbridge_bd/features/prescriptions/prescriptions_screen.dart';
import 'package:healthbridge_bd/features/search/global_search_screen.dart';
import 'package:healthbridge_bd/shared/localization/app_locale_controller.dart';
import 'package:healthbridge_bd/shared/localization/tr.dart';
import 'package:healthbridge_bd/shared/theme/app_theme.dart';
import 'package:healthbridge_bd/shared/widgets/glass_components.dart';
import 'package:healthbridge_bd/shared/widgets/service_tile.dart';
import 'package:shared_preferences/shared_preferences.dart';

DemoDoctor _doctor(String id, {double? km, bool verified = false}) =>
    DemoDoctor(
      id: id,
      name: id,
      specialty: 'Cardiology',
      hospital: '',
      experienceYears: 5,
      rating: null,
      fee: 500,
      distanceKm: km,
      available: true,
      isVerified: verified,
    );

final _stock = [
  {
    'medicine_id': 'a',
    'brand_name': 'Napa',
    'stock_status': 'in_stock',
    'quantity': 80,
    'price_per_unit': 2.0,
  },
  {
    'medicine_id': 'b',
    'brand_name': 'Seclo',
    'stock_status': 'in_stock',
    'quantity': 12,
    'price_per_unit': 6.0,
  },
  {
    'medicine_id': 'c',
    'brand_name': 'Ace',
    'stock_status': 'out_of_stock',
    'quantity': 0,
    'price_per_unit': 1.0,
  },
];

class _Inventory extends InventoryService {
  Map<String, dynamic>? saved;
  int saves = 0;
  bool fail = false;

  @override
  Future<List<Map<String, dynamic>>> getOwnerInventory() async =>
      [for (final row in _stock) Map<String, dynamic>.from(row)];

  @override
  Future<void> updateOwnerInventory({
    required String medicineId,
    required String stockStatus,
    required int quantity,
    required double pricePerUnit,
  }) async {
    saves++;
    if (fail) throw Exception('offline');
    saved = {'id': medicineId, 'status': stockStatus, 'quantity': quantity};
  }
}

class _Dashboard extends DemoService {
  @override
  Future<Map<String, dynamic>> getPharmacyOwnerDashboard() async => {
        'pharmacy': {'name': 'Test pharmacy'},
        'today': {'views': 1, 'searches': 2, 'orders': 3, 'sos': 0},
        'inventory': _stock,
        'last_mock_command': {'command': 'STOCK'},
      };
}

class _Admin extends AdminService {
  final statuses = <String>[];
  final reasons = <String?>[];

  @override
  Future<void> reviewDoctor(
    String profileId, {
    required bool approve,
    String? reason,
  }) async =>
      reasons.add(reason);

  @override
  Future<List<Map<String, dynamic>>> getDoctorsByStatus(String status) async {
    statuses.add(status);
    return [
      {
        'id': status,
        'name': 'Doctor $status',
        'email': 'd@example.com',
        'bmdc_registration_number': 'A-1',
        'specialty': 'Cardiology',
        'qualifications': 'MBBS',
        'chamber_address': 'Mirpur',
        'consultation_fee': 700,
        'experience_years': 4,
        'registered_at': '2026-12-20T10:00:00',
      },
    ];
  }
}

class _Search extends GlobalSearchService {
  final queries = <String>[];

  @override
  Future<GlobalSearchResults> search(String query) async {
    queries.add(query);
    return GlobalSearchResults.fromJson({
      'medicines': [
        {
          'id': 'm1',
          'brand_name': 'Napa',
          'generic_name': 'Paracetamol',
          'strength': '500 mg',
          'indications': 'Fever',
        },
      ],
      'counts': {'medicines': 1},
    });
  }
}

Widget _app(Widget home, {bool dark = false}) => MaterialApp(
      theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
      home: home,
    );

Future<void> _language(String code) =>
    appLocaleController.applyServerLanguage(code);

Iterable<String> _shownTexts(WidgetTester tester) => tester
    .widgetList<RichText>(find.byType(RichText))
    .map((widget) => widget.text.toPlainText());

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await _language('bn');
  });
  tearDown(() => _language('bn'));

  group('Languages', () {
    test('server text with two languages shows one', () async {
      const both = 'অর্ডার প্রস্তুত / Order ready';
      const chat =
          'এটি ডাক্তারের বিকল্প নয়। This is not a substitute for a doctor.';
      expect(serverText(both), 'অর্ডার প্রস্তুত');
      expect(serverText('পানি পান করুন। (Drink water.)'), 'পানি পান করুন।');
      expect(hasBengali(serverText(chat)), isTrue);
      expect(serverText(chat), isNot(contains('This')));
      expect(serverText('Updated 5 minutes ago'), '৫ মিনিট আগে হালনাগাদ');
      expect(serverText('📋 Catalog match — information found'),
          '📋 তালিকায় মিলেছে, তথ্য পাওয়া গেছে');
      await _language('en');
      expect(serverText(both), 'Order ready');
      expect(serverText('পানি পান করুন। (Drink water.)'), 'Drink water.');
      expect(serverText(chat), 'This is not a substitute for a doctor.');
      expect(statusText('out_of_stock'), 'Out of Stock');
      expect(serverText('শিশু'), 'Pediatrics');
    });

    test('nothing a doctor typed is dropped', () async {
      for (final code in ['bn', 'en']) {
        await _language(code);
        final note = writtenText('খাবারের পর · After meal · Drink water');
        expect(note, contains('Drink water'));
        expect(note, contains(code == 'bn' ? 'খাবারের পর' : 'After meal'));
        expect(
          writtenText('Take rest. প্রচুর পানি পান করুন।'),
          'Take rest. প্রচুর পানি পান করুন।',
        );
      }
    });

    for (final (code, foreign) in [
      ('bn', RegExp('[A-Za-z]')),
      ('en', RegExp('[\u0980-\u09f1]')),
    ]) {
      testWidgets('Pharmacy home and stock are pure $code', (tester) async {
        await _language(code);
        tester.view.physicalSize = const Size(1000, 1800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        const names = ['Test pharmacy', 'Napa', 'Seclo', 'Ace', 'SOS'];
        for (final screen in [
          PharmacyOwnerHomeScreen(service: _Dashboard()),
          PharmacyOwnerStockScreen(inventoryService: _Inventory()),
        ]) {
          await tester.pumpWidget(_app(screen));
          await tester.pumpAndSettle();
          for (var text in _shownTexts(tester)) {
            for (final name in names) {
              text = text.replaceAll(name, '');
            }
            expect(foreign.hasMatch(text), isFalse, reason: text);
          }
        }
      });
    }
  });

  group('Doctors', () {
    test('approved doctors come before nearer sample doctors', () {
      final doctors = [
        _doctor('sample near', km: 0.1),
        _doctor('real unknown', verified: true),
        _doctor('real far', km: 9, verified: true),
      ]..sort(compareDoctorsByDistance);
      expect(doctors.map((doctor) => doctor.name),
          ['real far', 'real unknown', 'sample near']);
    });

    testWidgets('banner shows each review state', (tester) async {
      var opened = 0;
      for (final (state, profile) in [
        ('verified', {'is_verified': true}),
        (
          'pending',
          {
            'bmdc_registration_number': 'A-1',
            'verification_status': 'pending_admin_review',
          }
        ),
        ('actionRequired', {'bmdc_registration_number': ''}),
        (
          'actionRequired',
          {
            'bmdc_registration_number': 'A-1',
            'verification_status': 'rejected',
          }
        ),
      ]) {
        await tester.pumpWidget(
          _app(
            Scaffold(
              body: DoctorVerificationBanner(
                profile: profile,
                onEdit: () => opened++,
              ),
            ),
          ),
        );
        expect(find.byKey(ValueKey('doctor-status-$state')), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('doctor-status-action')));
      }
      expect(opened, 4);
    });

    testWidgets('admin sees pending, approved and rejected doctors',
        (tester) async {
      final service = _Admin();
      await tester.pumpWidget(_app(AdminDoctorsScreen(service: service)));
      await tester.pumpAndSettle();
      expect(find.text('Doctor pending_admin_review'), findsOneWidget);
      expect(find.text('অনুমোদন'), findsOneWidget);
      expect(find.text('প্রত্যাখ্যান'), findsOneWidget);
      await tester
          .tap(find.byKey(const ValueKey('doctor-filter-admin_approved')));
      await tester.pumpAndSettle();
      expect(find.text('Doctor admin_approved'), findsOneWidget);
      expect(find.text('অনুমোদন'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('doctor-filter-rejected')));
      await tester.pumpAndSettle();
      expect(find.text('প্রত্যাখ্যান'), findsNothing);
      expect(service.statuses,
          ['pending_admin_review', 'admin_approved', 'rejected']);
    });
  });

  testWidgets('admin rejects with a reason, and the doctor reads it',
      (tester) async {
    final service = _Admin();
    await tester.pumpWidget(_app(AdminDoctorsScreen(service: service)));
    await tester.pumpAndSettle();
    await tester
        .tap(find.byKey(const ValueKey('doctor-reject-pending_admin_review')));
    await tester.pumpAndSettle();
    final confirm = find.byKey(const ValueKey('doctor-reject-confirm'));
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
    await tester.tap(find.text('তথ্য অসম্পূর্ণ'));
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(service.reasons, ['তথ্য অসম্পূর্ণ / Details are incomplete']);
    expect(find.byKey(const ValueKey('doctor-approve-pending_admin_review')),
        findsOneWidget);

    // A long reason in one language must not hide or mix the message.
    for (final reason in [
      'The number belongs to another doctor, please check it carefully again',
      'এই নম্বরটি অন্য একজন ডাক্তারের নামে নিবন্ধিত, অনুগ্রহ করে ভালোভাবে মিলিয়ে দেখে আবার জমা দিন, ধন্যবাদ আপনাকে',
    ]) {
      final message = 'তথ্য ঠিক করে আবার জমা দিন। কারণ: $reason। / '
          'Please correct your details and submit them again. Reason: $reason.';
      await _language('bn');
      expect(serverText(message), startsWith('তথ্য ঠিক করে'));
      expect(serverText(message), contains(reason.substring(0, 20)));
      expect(serverText(message), isNot(contains('Please correct')));
      await _language('en');
      expect(serverText(message), startsWith('Please correct'));
      expect(serverText(message), contains(reason.substring(0, 20)));
    }
  });

  group('Pharmacy owner', () {
    testWidgets('home counts stock and opens a group', (tester) async {
      String? opened;
      await tester.pumpWidget(
        _app(
          PharmacyOwnerHomeScreen(
            service: _Dashboard(),
            onOpenStock: (group) => opened = group,
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final (group, count) in [
        ('all', '3'),
        ('in_stock', '1'),
        ('low_stock', '1'),
        ('out_of_stock', '1'),
      ]) {
        expect(
          find.descendant(
            of: find.byKey(ValueKey('owner-kpi-$group')),
            matching: find.text(count),
          ),
          findsOneWidget,
        );
      }
      await tester.tap(find.byKey(const ValueKey('owner-kpi-low_stock')));
      expect(opened, 'low_stock');
    });

    testWidgets('stock filters, and a quick +50 adds pieces', (tester) async {
      final inventory = _Inventory();
      await tester.pumpWidget(
        _app(PharmacyOwnerStockScreen(inventoryService: inventory)),
      );
      await tester.pumpAndSettle();
      await tester
          .tap(find.byKey(const ValueKey('owner-stock-filter-low_stock')));
      await tester.pumpAndSettle();
      expect(find.text('Seclo'), findsOneWidget);
      expect(find.text('Napa'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('owner-stock-edit-b')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('+50'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('সংরক্ষণ'));
      await tester.pumpAndSettle();
      expect(
          inventory.saved, {'id': 'b', 'status': 'in_stock', 'quantity': 62});
    });

    testWidgets('+ and - change the count and are saved once', (tester) async {
      final inventory = _Inventory();
      await tester.pumpWidget(
        _app(PharmacyOwnerStockScreen(inventoryService: inventory)),
      );
      await tester.pumpAndSettle();
      await tester
          .tap(find.byKey(const ValueKey('owner-stock-filter-low_stock')));
      await tester.pumpAndSettle();
      final plus = find.byKey(const ValueKey('owner-stock-plus-b'));
      for (var i = 0; i < 8; i++) {
        await tester.tap(plus);
        await tester.pump(const Duration(milliseconds: 100));
      }
      // 20 pieces are no longer low, but the row must not jump away mid-tap.
      expect(find.text('20'), findsOneWidget);
      expect(inventory.saves, 0);
      await tester.pump(const Duration(seconds: 1));
      expect(inventory.saves, 1);
      expect(
          inventory.saved, {'id': 'b', 'status': 'in_stock', 'quantity': 20});

      inventory.fail = true;
      await tester.tap(find.byKey(const ValueKey('owner-stock-minus-b')));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      // A failed save shows the last saved number again.
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('owner-stock-quantity-b')))
            .data,
        '20',
      );
    });

    testWidgets('an empty medicine cannot go below zero', (tester) async {
      await tester.pumpWidget(
        _app(PharmacyOwnerStockScreen(inventoryService: _Inventory())),
      );
      await tester.pumpAndSettle();
      await tester
          .tap(find.byKey(const ValueKey('owner-stock-filter-out_of_stock')));
      await tester.pumpAndSettle();
      final minus = find.byTooltip('একটি কমান');
      expect(minus, findsOneWidget);
      expect(
        tester
            .widget<IconButton>(
              find.ancestor(of: minus, matching: find.byType(IconButton)),
            )
            .onPressed,
        isNull,
      );
    });
  });

  testWidgets('Search answers while typing and opens the medicine',
      (tester) async {
    final search = _Search();
    await tester.pumpWidget(_app(GlobalSearchScreen(service: search)));
    await tester.pumpAndSettle();
    final input = find.byKey(const ValueKey('global-search-input'));
    await tester.enterText(input, 'na');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(input, 'napa');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(search.queries, ['napa']);

    await tester.tap(find.byKey(const ValueKey('search-medicines-m1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(MedicineDetailsScreen), findsOneWidget);
    expect(find.text('Fever'), findsOneWidget);
  });

  testWidgets('A pasted code fills all six OTP boxes', (tester) async {
    tester.view.physicalSize = const Size(1000, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(const OtpDemoScreen(email: 'a@example.com')));
    await tester.pump();
    final boxes = find.byType(EditableText);
    expect(boxes, findsNWidgets(6));
    await tester.showKeyboard(boxes.first);
    tester.testTextInput
        .updateEditingValue(const TextEditingValue(text: '48 25-19'));
    await tester.pump();
    expect(
      tester
          .widgetList<EditableText>(boxes)
          .map((box) => box.controller.text)
          .join(),
      '482519',
    );
    // Wide enough to show the digit.
    expect(tester.getSize(boxes.first).width, greaterThan(30));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 70));
  });

  testWidgets('A prescription is readable in dark mode', (tester) async {
    await tester.pumpWidget(
      _app(
        PrescriptionDetailScreen(
          prescription: const {
            'prescription_number': 'RX-1',
            'doctor_name': 'Dr. Test',
            'advice': 'Rest well',
            'items': [
              {
                'brand_name': 'Napa',
                'generic_name': 'Paracetamol',
                'dosage_schedule': '1+0+1',
                'duration_days': 5,
                'instructions': 'খাবারের পর · After meal',
              },
            ],
          },
          onFindStock: () {},
        ),
        dark: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('ডোজ: 1+0+1 (সকাল 1, দুপুর 0, রাত 1)'),
      findsOneWidget,
    );
    expect(find.text('কত দিন: 5 দিন'), findsOneWidget);
    expect(find.text('নির্দেশনা: খাবারের পর'), findsOneWidget);
    final name = tester.widget<Text>(find.text('Napa')).style!.color!;
    expect(
      (name.computeLuminance() + 0.05) /
          (AppColors.darkSurface.computeLuminance() + 0.05),
      greaterThan(7),
    );
  });

  testWidgets('A service tile keeps its colour and lifts on hover',
      (tester) async {
    const red = Color(0xFFDC2626);
    await tester.pumpWidget(
      _app(
        Center(
          child: SizedBox.square(
            dimension: 130,
            child: ServiceTile(
              label: 'SOS',
              icon: Icons.emergency,
              color: red,
              onTap: () {},
            ),
          ),
        ),
      ),
    );
    BoxDecoration box() => tester
        .widget<AnimatedContainer>(find.byType(AnimatedContainer))
        .decoration! as BoxDecoration;
    final before = (box().border! as Border).top.color;
    expect(before.withValues(alpha: 1), red);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.byType(ServiceTile)));
    await tester.pumpAndSettle();
    expect((box().border! as Border).top.color.a, greaterThan(before.a));
  });

  test('stock pills keep their colour in both languages', () {
    for (final (code, bn, en) in [
      ('in_stock', 'মজুত আছে', 'In Stock'),
      ('low_stock', 'কম মজুত', 'Low Stock'),
      ('out_of_stock', 'মজুত নেই', 'Out of Stock'),
    ]) {
      final type = StatusPillBadge.fromStatus(code).type;
      expect(type, isNot(StatusPillType.neutral));
      expect(StatusPillBadge.fromStatus(bn).type, type);
      expect(StatusPillBadge.fromStatus(en).type, type);
    }
  });
}
