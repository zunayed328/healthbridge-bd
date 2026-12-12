import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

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
  return earthRadiusKm * 2 * math.asin(math.sqrt(haversine));
}

double _degreesToRadians(double degrees) => degrees * math.pi / 180;

class LocationService {
  Future<UserLocation> getUserLocation() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return UserLocation.sample;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.unableToDetermine) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return UserLocation.sample;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 10),
        ),
      );
      return UserLocation(
        latitude: position.latitude,
        longitude: position.longitude,
        isSample: false,
      );
    } on PermissionDeniedException {
      return UserLocation.sample;
    } on LocationServiceDisabledException {
      return UserLocation.sample;
    } on TimeoutException {
      return UserLocation.sample;
    } on PlatformException {
      return UserLocation.sample;
    } on MissingPluginException {
      return UserLocation.sample;
    }
  }
}
