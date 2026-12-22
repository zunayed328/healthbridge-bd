import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthbridge_bd/core/services/admin_service.dart';
import 'package:healthbridge_bd/core/services/auth_service.dart';
import 'package:healthbridge_bd/core/services/inventory_service.dart';
import 'package:healthbridge_bd/core/services/location_service.dart';
import 'package:healthbridge_bd/core/services/medicine_cart_service.dart';
import 'package:healthbridge_bd/core/services/pharmacy_service.dart';
import 'package:healthbridge_bd/core/utils/api_error_message.dart';
import 'package:healthbridge_bd/features/admin/admin_doctors_screen.dart';
import 'package:healthbridge_bd/features/pharmacy/nearby_pharmacies_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

double _fromMirpur(double latitude, double longitude) => haversineDistanceKm(
      fromLatitude: 23.7985,
      fromLongitude: 90.3537,
      toLatitude: latitude,
      toLongitude: longitude,
    );

class _SampleLocationService extends LocationService {
  @override
  Future<UserLocation> getUserLocation() async => UserLocation.sample;
}

class _OnePharmacyService extends PharmacyService {
  @override
  Future<List<PharmacyModel>> getNearbyPharmacies({
    double lat = 23.7985,
    double lng = 90.3537,
    double radiusKm = 5.0,
  }) async =>
      [
        PharmacyModel.fromJson(const {
          'id': 'pharmacy-1',
          'name': 'Slow stock pharmacy',
          'latitude': 23.8012,
          'longitude': 90.3537,
          'source': 'partner',
        }),
      ];
}

class _HangingInventoryService extends InventoryService {
  final completer = Completer<PharmacyInventoryData>();

  @override
  Future<PharmacyInventoryData> getPharmacyInventory(
    String pharmacyId, {
    String? stockStatusFilter,
  }) =>
      completer.future;
}

class _FailingAdapter implements HttpClientAdapter {
  int calls = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls++;
    return ResponseBody.fromString('{}', 503);
  }

  @override
  void close({bool force = false}) {}
}

class _ReviewAdminService extends AdminService {
  final decisions = <String>[];

  @override
  Future<List<Map<String, dynamic>>> getDoctorsAwaitingReview() async => [
        {
          'id': 'ready',
          'name': 'Sample doctor',
          'bmdc_registration_number': 'self-reported',
        },
        {
          'id': 'empty',
          'name': 'Sample doctor without number',
          'bmdc_registration_number': '',
        },
      ];

  @override
  Future<void> reviewDoctor(
    String profileId, {
    required bool approve,
    String? reason,
  }) async =>
      decisions.add('$profileId:$approve');
}

void main() {
  test('Distances to known Dhaka areas are correct', () {
    expect(_fromMirpur(23.7925, 90.4078), closeTo(5.54, 0.02)); // Gulshan
    expect(_fromMirpur(23.7465, 90.3760), closeTo(6.21, 0.02)); // Dhanmondi
    expect(_fromMirpur(23.7985, 90.4000), closeTo(4.71, 0.02)); // due east
    expect(_fromMirpur(23.7985, 90.3537), 0);
  });

  test('A failing route service is retried once, then estimated', () async {
    final adapter = _FailingAdapter();
    final dio = Dio()..httpClientAdapter = adapter;

    final route = await LocationService.fetchDrivingRoute(
      originLat: 23.7985,
      originLng: 90.3537,
      destLat: 23.7925,
      destLng: 90.4078,
      dio: dio,
    );

    expect(adapter.calls, 2);
    expect(route.isDirectFallback, isTrue);
    expect(route.distanceKm, closeTo(5.54, 0.02));
  });

  testWidgets('Pharmacies appear before their stock has loaded',
      (tester) async {
    final inventory = _HangingInventoryService();
    await tester.pumpWidget(
      MaterialApp(
        home: NearbyPharmaciesScreen(
          pharmacyService: _OnePharmacyService(),
          inventoryService: inventory,
          locationService: _SampleLocationService(),
          routeFetcher: ({
            required double originLat,
            required double originLng,
            required double destLat,
            required double destLng,
          }) async =>
              LocationService.directRouteFallback(
            originLat: originLat,
            originLng: originLng,
            destLat: destLat,
            destLng: destLng,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('nearby-pharmacies-map')), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -250));
    await tester.pumpAndSettle();
    expect(find.text('Slow stock pharmacy'), findsOneWidget);
    expect(find.text('স্টক লোড হচ্ছে'), findsOneWidget);

    await tester.tap(find.text('Slow stock pharmacy'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('nearby-route-estimate')), findsOneWidget);

    // A reply after the screen has closed must not raise an error.
    await tester.pumpWidget(const SizedBox.shrink());
    inventory.completer.completeError(Exception('late'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Admin can approve only a doctor who gave a number',
      (tester) async {
    final service = _ReviewAdminService();
    await tester.pumpWidget(
      MaterialApp(home: AdminDoctorsScreen(service: service)),
    );
    await tester.pumpAndSettle();

    final approve = find.widgetWithText(FilledButton, 'অনুমোদন');
    expect(approve, findsNWidgets(2));
    expect(tester.widget<FilledButton>(approve.last).onPressed, isNull);

    await tester.tap(approve.first);
    await tester.pumpAndSettle();
    expect(service.decisions, ['ready:true']);
    // The card stays, now with a Verified badge and no Approve button.
    expect(find.text('Sample doctor'), findsOneWidget);
    expect(find.text('যাচাইকৃত'), findsOneWidget);
    expect(approve, findsOneWidget);
  });

  test('Signing out empties the cart on a shared phone', () async {
    SharedPreferences.setMockInitialValues({});
    await medicineCartService.add(id: 'm', name: 'Sample', unitPrice: 5);
    await AuthService().logout();
    expect(medicineCartService.items, isEmpty);
  });

  test('Validation and price errors are shown as readable text', () {
    String message(Object detail) {
      final options = RequestOptions(path: '/');
      return ApiErrorMessage.fromDio(
        DioException(
          requestOptions: options,
          response: Response(
            requestOptions: options,
            data: {'detail': detail},
          ),
        ),
        fallback: 'fallback',
      );
    }

    expect(
      message([
        {'msg': 'Value error, Enter a valid Bangladesh mobile number'},
      ]),
      'Enter a valid Bangladesh mobile number',
    );
    expect(message({'code': 'price_changed', 'message': 'New total'}),
        'New total');
  });
}
