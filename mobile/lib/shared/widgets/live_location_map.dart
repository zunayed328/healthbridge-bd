import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../core/services/location_service.dart';
import '../theme/app_colors.dart';

class LiveLocationMap extends StatelessWidget {
  final UserLocation location;
  final List<Marker> markers;
  final double? height;
  final MapController? mapController;

  const LiveLocationMap({
    super.key,
    required this.location,
    this.markers = const [],
    this.height = 220,
    this.mapController,
  });

  @override
  Widget build(BuildContext context) {
    final userMarker = Marker(
      point: LatLng(location.latitude, location.longitude),
      width: 44,
      height: 44,
      child: Tooltip(
        message: location.isSample ? 'Sample location' : 'Current location',
        child: const Icon(
          Icons.my_location,
          color: AppColors.primary,
          size: 30,
        ),
      ),
    );
    return SizedBox(
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: FlutterMap(
          mapController: mapController,
          options: MapOptions(
            initialCenter: LatLng(location.latitude, location.longitude),
            initialZoom: 12,
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.healthbridge.bd',
            ),
            const RichAttributionWidget(
              attributions: [
                TextSourceAttribution('© OpenStreetMap contributors'),
              ],
            ),
            MarkerLayer(markers: [userMarker, ...markers]),
          ],
        ),
      ),
    );
  }
}
