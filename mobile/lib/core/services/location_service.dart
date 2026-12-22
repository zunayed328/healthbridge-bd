import 'dart:async';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../../shared/localization/tr.dart';

class UserLocation {
  static const mirpur1Latitude = 23.7985;
  static const mirpur1Longitude = 90.3537;

  final double latitude;
  final double longitude;
  final bool isSample;
  final double? accuracyMeters;

  const UserLocation({
    required this.latitude,
    required this.longitude,
    required this.isSample,
    this.accuracyMeters,
  });

  UserLocation.fromPosition(Position position)
      : latitude = position.latitude,
        longitude = position.longitude,
        isSample = false,
        accuracyMeters = position.accuracy;

  static const sample = UserLocation(
    latitude: mirpur1Latitude,
    longitude: mirpur1Longitude,
    isSample: true,
  );

  String get label => isSample
      ? tr('মিরপুর-১, ঢাকা (নমুনা অবস্থান)', 'Mirpur-1, Dhaka (sample location)')
      : tr('বর্তমান অবস্থান', 'Current location');
}

enum LocationStatus {
  granted,
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  unavailable,
}

double haversineDistanceKm({
  required double fromLatitude,
  required double fromLongitude,
  required double toLatitude,
  required double toLongitude,
}) {
  const earthRadiusKm = 6371.0;
  final latitudeDelta = _degreesToRadians(toLatitude - fromLatitude);
  final longitudeDelta = _degreesToRadians(toLongitude - fromLongitude);
  final fromLatitudeRadians = _degreesToRadians(fromLatitude);
  final toLatitudeRadians = _degreesToRadians(toLatitude);
  final haversine = math.pow(math.sin(latitudeDelta / 2), 2) +
      math.cos(fromLatitudeRadians) *
          math.cos(toLatitudeRadians) *
          math.pow(math.sin(longitudeDelta / 2), 2);
  return earthRadiusKm * 2 * math.asin(math.sqrt(haversine.clamp(0.0, 1.0)));
}

double _degreesToRadians(double degrees) => degrees * math.pi / 180;

class RouteResult {
  final List<LatLng> points;
  final double distanceKm;
  final int durationMinutes;
  final bool isDirectFallback;

  const RouteResult({
    required this.points,
    required this.distanceKm,
    required this.durationMinutes,
    this.isDirectFallback = false,
  });

  /// At an easy walking speed of about 4.8 km/h.
  int get walkingMinutes => (distanceKm / 4.8 * 60).ceil().clamp(1, 999);
}

/// How far a position is from the nearest part of a route.
double distanceToRouteMeters(LatLng position, List<LatLng> route) {
  if (route.isEmpty) return double.infinity;
  const metersPerDegree = 111320.0;
  final eastScale =
      metersPerDegree * math.cos(_degreesToRadians(position.latitude));
  double east(LatLng point) =>
      (point.longitude - position.longitude) * eastScale;
  double north(LatLng point) =>
      (point.latitude - position.latitude) * metersPerDegree;

  var nearest = math.sqrt(
    math.pow(east(route.first), 2) + math.pow(north(route.first), 2),
  );
  for (var i = 1; i < route.length; i++) {
    final x = east(route[i - 1]);
    final y = north(route[i - 1]);
    final dx = east(route[i]) - x;
    final dy = north(route[i]) - y;
    final length = dx * dx + dy * dy;
    final t = length == 0 ? 0.0 : (-(x * dx + y * dy) / length).clamp(0.0, 1.0);
    nearest = math.min(
      nearest,
      math.sqrt(math.pow(x + t * dx, 2) + math.pow(y + t * dy, 2)),
    );
  }
  return nearest;
}

class LocationService {
  static final Map<String, RouteResult> _routeCache = {};

  static RouteResult directRouteFallback({
    required double originLat,
    required double originLng,
    required double destLat,
    required double destLng,
  }) {
    final km = haversineDistanceKm(
      fromLatitude: originLat,
      fromLongitude: originLng,
      toLatitude: destLat,
      toLongitude: destLng,
    );
    final mins = (km / 22.0 * 60).ceil().clamp(2, 240);
    return RouteResult(
      points: [
        LatLng(originLat, originLng),
        LatLng(destLat, destLng),
      ],
      distanceKm: km,
      durationMinutes: mins,
      isDirectFallback: true,
    );
  }

  static Future<RouteResult> fetchDrivingRoute({
    required double originLat,
    required double originLng,
    required double destLat,
    required double destLng,
    Dio? dio,
  }) async {
    // Opening the same pharmacy again should not ask the shared server twice.
    final cacheKey = [originLat, originLng, destLat, destLng]
        .map((value) => value.toStringAsFixed(4))
        .join(',');
    final cached = _routeCache[cacheKey];
    if (dio == null && cached != null) return cached;
    // One retry covers the short drop-outs that are common on mobile data.
    for (var attempt = 0; attempt < 2; attempt++) {
      if (attempt > 0) {
        await Future<void>.delayed(const Duration(milliseconds: 600));
      }
      try {
        final route = await _requestDrivingRoute(
          originLat: originLat,
          originLng: originLng,
          destLat: destLat,
          destLng: destLng,
          dio: dio,
        );
        if (route != null) {
          if (dio == null) {
            if (_routeCache.length >= 30) {
              _routeCache.remove(_routeCache.keys.first);
            }
            _routeCache[cacheKey] = route;
          }
          return route;
        }
        break;
      } on DioException catch (error) {
        final status = error.response?.statusCode;
        if (status != null && status < 500) break;
      } catch (error) {
        debugPrint('Route response could not be read: $error');
        break;
      }
    }
    return directRouteFallback(
      originLat: originLat,
      originLng: originLng,
      destLat: destLat,
      destLng: destLng,
    );
  }

  static Future<RouteResult?> _requestDrivingRoute({
    required double originLat,
    required double originLng,
    required double destLat,
    required double destLng,
    Dio? dio,
  }) async {
      final client = dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 5),
              receiveTimeout: const Duration(seconds: 5),
              // Browsers send their own and refuse this header.
              headers: kIsWeb
                  ? null
                  : {'User-Agent': 'com.healthbridge.healthbridge_bd'},
            ),
          );
      final url =
          'https://router.project-osrm.org/route/v1/driving/$originLng,$originLat;$destLng,$destLat';
      final response = await client.get(
        url,
        queryParameters: {'overview': 'full', 'geometries': 'geojson'},
      );
      final data = response.data;
      if (data is Map &&
          data['routes'] is List &&
          (data['routes'] as List).isNotEmpty) {
        final route = (data['routes'] as List).first as Map;
        final geometry = route['geometry'];
        final rawCoords =
            geometry is Map ? geometry['coordinates'] as List? : null;
        if (rawCoords != null && rawCoords.length >= 2) {
          final points = <LatLng>[];
          for (final coord in rawCoords) {
            if (coord is List && coord.length >= 2) {
              final lng = (coord[0] as num).toDouble();
              final lat = (coord[1] as num).toDouble();
              points.add(LatLng(lat, lng));
            }
          }
          if (points.length >= 2) {
            final meters = (route['distance'] as num?)?.toDouble();
            final seconds = (route['duration'] as num?)?.toDouble();
            final km = meters != null
                ? meters / 1000.0
                : haversineDistanceKm(
                    fromLatitude: originLat,
                    fromLongitude: originLng,
                    toLatitude: destLat,
                    toLongitude: destLng,
                  );
            final mins = seconds != null
                ? (seconds / 60.0).ceil().clamp(1, 240)
                : (km / 22.0 * 60).ceil().clamp(2, 240);
            return RouteResult(
              points: points,
              distanceKm: km,
              durationMinutes: mins,
              isDirectFallback: false,
            );
          }
        }
      }
    return null;
  }

  static String googleMapsLink(UserLocation location) =>
      'https://maps.google.com/?q=${location.latitude.toStringAsFixed(6)},${location.longitude.toStringAsFixed(6)}';

  static Future<void> shareLocation(
    BuildContext context,
    UserLocation location,
  ) async {
    final lat = location.latitude.toStringAsFixed(5);
    final lng = location.longitude.toStringAsFixed(5);
    final mapsUrl = googleMapsLink(location);
    final payload = tr('হেলথব্রিজ অবস্থান: $lat, $lng\n$mapsUrl', 'HealthBridge BD location: $lat, $lng\n$mapsUrl');
    await Clipboard.setData(ClipboardData(text: payload));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          tr('অবস্থান ও গুগল ম্যাপ লিংক কপি হয়েছে ($lat, $lng)', 'Location and Google Maps link copied ($lat, $lng)'),
        ),
      ),
    );
  }

  Future<UserLocation> getUserLocation() async {
    final result = await getUserLocationWithStatus();
    return result.location;
  }

  Future<({UserLocation location, LocationStatus status})>
      getUserLocationWithStatus() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return (
          location: UserLocation.sample,
          status: LocationStatus.serviceDisabled,
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.unableToDetermine) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        return (
          location: UserLocation.sample,
          status: LocationStatus.permissionDeniedForever,
        );
      }
      if (permission == LocationPermission.denied) {
        return (
          location: UserLocation.sample,
          status: LocationStatus.permissionDenied,
        );
      }

      try {
        final position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 10),
          ),
        );
        return (
          location: UserLocation.fromPosition(position),
          status: LocationStatus.granted,
        );
      } on TimeoutException {
        final lastKnown = await Geolocator.getLastKnownPosition();
        if (lastKnown != null) {
          return (
            location: UserLocation.fromPosition(lastKnown),
            status: LocationStatus.granted,
          );
        }
        return (
          location: UserLocation.sample,
          status: LocationStatus.unavailable,
        );
      }
    } on PermissionDeniedException {
      return (
        location: UserLocation.sample,
        status: LocationStatus.permissionDenied,
      );
    } on LocationServiceDisabledException {
      return (
        location: UserLocation.sample,
        status: LocationStatus.serviceDisabled,
      );
    } on PlatformException {
      return (
        location: UserLocation.sample,
        status: LocationStatus.unavailable,
      );
    } on MissingPluginException {
      return (
        location: UserLocation.sample,
        status: LocationStatus.unavailable,
      );
    } catch (error) {
      debugPrint('Location lookup failed: $error');
      return (
        location: UserLocation.sample,
        status: LocationStatus.unavailable,
      );
    }
  }

  /// Live GPS positions while the app is open. Never asks for permission, and
  /// stays silent when it was not granted.
  Stream<UserLocation> watchUserLocation() async* {
    // Subclasses such as test mocks have no GPS.
    if (runtimeType != LocationService) return;
    try {
      final permission = await Geolocator.checkPermission();
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse) {
        return;
      }
      yield* Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 5,
        ),
      )
          // A very rough fix would make the marker jump between streets.
          .where((position) => position.accuracy <= 200)
          .map(UserLocation.fromPosition);
    } catch (error) {
      debugPrint('Live position is unavailable: $error');
    }
  }

  Future<UserLocation> resolveLocationInteractive(BuildContext context) async {
    // Subclasses such as test mocks override getUserLocation() directly.
    if (runtimeType != LocationService) {
      return getUserLocation();
    }
    var result = await getUserLocationWithStatus();
    if (result.status == LocationStatus.granted ||
        result.status == LocationStatus.unavailable ||
        !context.mounted) {
      return result.location;
    }

    final isServiceOff = result.status == LocationStatus.serviceDisabled;
    final isPermanent = result.status == LocationStatus.permissionDeniedForever;
    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          isServiceOff
              ? tr('লোকেশন সেবা বন্ধ', 'Turn On GPS')
              : tr('লোকেশন অনুমতি প্রয়োজন', 'Location Permission'),
        ),
        content: Text(
          isServiceOff
              ? tr('কাছের ফার্মেসি ও ডেলিভারির সঠিক অবস্থান পেতে ডিভাইসের GPS চালু করুন।', 'Turn on GPS to find nearby pharmacies and deliver to the right place.')
              : isPermanent
                  ? tr('লোকেশন অনুমতি স্থায়ীভাবে বন্ধ আছে। সেটিংস থেকে এই অ্যাপকে অনুমতি দিন।', 'Location permission is permanently off. Allow it for this app in Settings.')
                  : tr('সঠিক কাছের ফার্মেসি ও লাইভ ডেলিভারি পিন দেখাতে লোকেশন অনুমতি দিন।', 'Allow location to show nearby pharmacies and your delivery pin correctly.'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop('cancel'),
            child: Text(tr('বাতিল', 'Cancel')),
          ),
          if (!isServiceOff && !isPermanent)
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop('retry'),
              child: Text(tr('অনুমতি দিন', 'Allow')),
            ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop('settings'),
            child: Text(tr('সেটিংস খুলুন', 'Open Settings')),
          ),
        ],
      ),
    );

    if (action == 'settings') {
      if (isServiceOff) {
        await Geolocator.openLocationSettings();
      } else {
        await Geolocator.openAppSettings();
      }
      result = await getUserLocationWithStatus();
    } else if (action == 'retry') {
      result = await getUserLocationWithStatus();
    }
    return result.location;
  }
}
