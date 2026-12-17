import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../core/services/location_service.dart';
import '../theme/app_colors.dart';

class LiveLocationMap extends StatefulWidget {
  final UserLocation location;
  final List<Marker> markers;
  final List<LatLng>? routePoints;
  final double? height;
  final MapController? mapController;

  const LiveLocationMap({
    super.key,
    required this.location,
    this.markers = const [],
    this.routePoints,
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

  void _fitRouteOrCenter() {
    if (!_mapReady) return;
    final route = widget.routePoints;
    if (route != null && route.length >= 2) {
      try {
        final bounds = LatLngBounds.fromPoints(route);
        final ne = bounds.northEast;
        final sw = bounds.southWest;
        if ((ne.latitude - sw.latitude).abs() > 0.0005 ||
            (ne.longitude - sw.longitude).abs() > 0.0005) {
          _controller.fitCamera(
            CameraFit.bounds(
              bounds: bounds,
              padding: const EdgeInsets.all(42),
            ),
          );
          return;
        }
        _controller.move(route.first, 14);
        return;
      } catch (_) {}
    }
    try {
      _controller.move(
        LatLng(widget.location.latitude, widget.location.longitude),
        _controller.camera.zoom,
      );
    } catch (_) {}
  }

  @override
  void didUpdateWidget(covariant LiveLocationMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_mapReady) return;
    final routeChanged = widget.routePoints != oldWidget.routePoints;
    final locationChanged =
        oldWidget.location.latitude != widget.location.latitude ||
            oldWidget.location.longitude != widget.location.longitude;
    if (routeChanged &&
        widget.routePoints != null &&
        widget.routePoints!.length >= 2) {
      _fitRouteOrCenter();
    } else if (locationChanged) {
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
    final route = widget.routePoints;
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
                if (route != null && route.length >= 2) {
                  _fitRouteOrCenter();
                }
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
            if (route != null && route.length >= 2)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: route,
                    color: AppColors.primaryTeal,
                    strokeWidth: 5.0,
                    borderColor: Colors.white,
                    borderStrokeWidth: 2.0,
                  ),
                ],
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
