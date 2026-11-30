import 'package:geolocator/geolocator.dart';

class UserLocation {
  final double latitude;
  final double longitude;
  final bool isSample;

  const UserLocation({
    required this.latitude,
    required this.longitude,
    required this.isSample,
  });

  static const sample = UserLocation(
    latitude: 23.7461,
    longitude: 90.3742,
    isSample: true,
  );

  String get label => isSample
      ? 'নমুনা অবস্থান · Sample location'
      : 'বর্তমান অবস্থান · Current location';
}

class LocationService {
  Future<UserLocation> getUserLocation() async {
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

    try {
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
    }
  }
}
