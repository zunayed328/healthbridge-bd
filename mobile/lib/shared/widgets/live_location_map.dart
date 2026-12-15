import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../core/services/location_service.dart';

class LiveLocationMap extends StatefulWidget {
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
  State<LiveLocationMap> createState() => _LiveLocationMapState();
}

class _LiveLocationMapState extends State<LiveLocationMap> {
  late final MapController _controller =
      widget.mapController ?? MapController();
  late final bool _ownsController = widget.mapController == null;
  bool _mapReady = false;

  @override
  void didUpdateWidget(covariant LiveLocationMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_mapReady &&
        (oldWidget.location.latitude != widget.location.latitude ||
            oldWidget.location.longitude != widget.location.longitude)) {
      try {
        _controller.move(
          LatLng(widget.location.latitude, widget.location.longitude),
          _controller.camera.zoom,
        );
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final userMarker = Marker(
      point: LatLng(widget.location.latitude, widget.location.longitude),
      width: 44,
      height: 44,
      child: Tooltip(
        message: widget.location.isSample
            ? 'Sample location'
            : 'Current GPS location',
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: Colors.blue.withValues(alpha: 0.22),
                shape: BoxShape.circle,
              ),
            ),
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: Colors.blue.shade600,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2.5),
                boxShadow: [
                  BoxShadow(
                    color: Colors.blue.withValues(alpha: 0.4),
                    blurRadius: 6,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return SizedBox(
      height: widget.height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: FlutterMap(
          mapController: _controller,
          options: MapOptions(
            initialCenter:
                LatLng(widget.location.latitude, widget.location.longitude),
            initialZoom: 12,
            onMapReady: () {
              if (mounted) {
                _mapReady = true;
              }
            },
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.healthbridge.bd',
              maxNativeZoom: 19,
              maxZoom: 19,
              evictErrorTileStrategy: EvictErrorTileStrategy.notVisible,
            ),
            const RichAttributionWidget(
              attributions: [
                TextSourceAttribution('© OpenStreetMap contributors'),
              ],
            ),
            MarkerLayer(markers: [userMarker, ...widget.markers]),
          ],
        ),
      ),
    );
  }
}
