import 'dart:async';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

class UserLocation {
  static const mirpur1Latitude = 23.7985;
  static const mirpur1Longitude = 90.3537;

  final double latitude;
  final double longitude;
  final bool isSample;

  const UserLocation({
    required this.latitude,
    required this.longitude,
    required this.isSample,
  });

  static const sample = UserLocation(
    latitude: mirpur1Latitude,
    longitude: mirpur1Longitude,
    isSample: true,
  );

  String get label => isSample
      ? 'মিরপুর-১, ঢাকা · Sample location'
      : 'বর্তমান অবস্থান · Current location';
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
  final toLatitudeRadians = _degreesToRadians(toLongitude);
  final haversine = math.pow(math.sin(latitudeDelta / 2), 2) +
      math.cos(fromLatitudeRadians) *
          math.cos(toLatitudeRadians) *
          math.pow(math.sin(longitudeDelta / 2), 2);
  return earthRadiusKm * 2 * math.asin(math.sqrt(haversine));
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
}

class LocationService {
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
    try {
      final client = dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 5),
              receiveTimeout: const Duration(seconds: 5),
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
    } catch (_) {}
    return directRouteFallback(
      originLat: originLat,
      originLng: originLng,
      destLat: destLat,
      destLng: destLng,
    );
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
    final payload = 'HealthBridge BD অবস্থান / Location: $lat, $lng\n$mapsUrl';
    await Clipboard.setData(ClipboardData(text: payload));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'লোকেশন ও গুগল ম্যাপ লিংক কপি হয়েছে · '
          'Location copied ($lat, $lng)',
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
          location: UserLocation(
            latitude: position.latitude,
            longitude: position.longitude,
            isSample: false,
          ),
          status: LocationStatus.granted,
        );
      } on TimeoutException {
        final lastKnown = await Geolocator.getLastKnownPosition();
        if (lastKnown != null) {
          return (
            location: UserLocation(
              latitude: lastKnown.latitude,
              longitude: lastKnown.longitude,
              isSample: false,
            ),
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
              ? 'লোকেশন সেবা বন্ধ · Turn On GPS'
              : 'লোকেশন অনুমতি প্রয়োজন · Location Permission',
        ),
        content: Text(
          isServiceOff
              ? 'কাছের ফার্মেসি ও ডেলিভারির সঠিক অবস্থান পেতে ডিভাইসের GPS / Location চালু করুন।'
              : isPermanent
                  ? 'লোকেশন অনুমতি স্থায়ীভাবে বন্ধ আছে। সেটিংস থেকে HealthBridge BD-কে Location অনুমতি দিন।'
                  : 'সঠিক কাছের ফার্মেসি ও লাইভ ডেলিভারি পিন দেখাতে লোকেশন অনুমতি দিন।',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop('cancel'),
            child: const Text('বাতিল / Cancel'),
          ),
          if (!isServiceOff && !isPermanent)
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop('retry'),
              child: const Text('অনুমতি দিন / Allow'),
            ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop('settings'),
            child: const Text('সেটিংস খুলুন / Open Settings'),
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
