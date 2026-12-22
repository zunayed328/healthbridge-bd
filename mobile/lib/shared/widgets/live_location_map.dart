import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../core/services/location_service.dart';
import '../theme/app_colors.dart';
import 'osm_tiles.dart';
import '../../shared/localization/tr.dart';

class LiveLocationMap extends StatefulWidget {
  final UserLocation location;
  final List<Marker> markers;
  final List<LatLng>? routePoints;

  /// Draws the route dashed, because it is a straight line and not a road.
  final bool routeIsEstimate;
  final double? height;
  final MapController? mapController;

  /// Area to show instead of the user's surroundings, such as a searched area.
  final LatLng? focus;

  /// A new value frames the content again, even after the user moved the map.
  final int frameRequest;

  /// Starts the live GPS position. Only used once [location] is a real one.
  final Stream<UserLocation> Function()? watchLocation;
  final ValueChanged<UserLocation>? onLocationChanged;

  /// Shown under the map in full screen, such as the route summary.
  final Widget? fullScreenFooter;

  const LiveLocationMap({
    super.key,
    required this.location,
    this.markers = const [],
    this.routePoints,
    this.routeIsEstimate = false,
    this.height = 220,
    this.mapController,
    this.focus,
    this.frameRequest = 0,
    this.watchLocation,
    this.onLocationChanged,
    this.fullScreenFooter,
  });

  @override
  State<LiveLocationMap> createState() => _LiveLocationMapState();
}

class _LiveLocationMapState extends State<LiveLocationMap>
    with TickerProviderStateMixin {
  static const _framedMarkers = 6;
  static const _closeZoom = 15.5;

  late final MapController _controller =
      widget.mapController ?? MapController();
  late final bool _ownsController = widget.mapController == null;
  late final AnimationController _camera = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 550),
  )..addListener(_moveCamera);
  late final AnimationController _marker = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );
  final _resetTiles = StreamController<void>.broadcast();
  late final TileProvider _tiles = osmTileProvider();
  // The full-screen page follows this widget while both are open.
  late final ValueNotifier<LiveLocationMap> _latest = ValueNotifier(widget);

  late UserLocation _location = widget.location;
  late LatLng _markerFrom = _point(widget.location);
  StreamSubscription<UserLocation>? _positions;
  LatLng _fromCenter = const LatLng(0, 0);
  LatLng _toCenter = const LatLng(0, 0);
  double _fromZoom = 0;
  double _toZoom = 0;
  bool _mapReady = false;
  bool _following = false;
  bool _userMoved = false;
  bool _tilesFailing = false;

  static LatLng _point(UserLocation location) =>
      LatLng(location.latitude, location.longitude);

  bool get _hasRoute => (widget.routePoints?.length ?? 0) >= 2;

  @override
  void initState() {
    super.initState();
    _marker.value = 1;
    _startLivePosition();
  }

  void _startLivePosition() {
    final watch = widget.watchLocation;
    if (_positions != null || watch == null || widget.location.isSample) return;
    _positions = watch().listen(
      (location) {
        if (!mounted) return;
        _showPosition(location);
        widget.onLocationChanged?.call(location);
      },
      onError: (Object error) => debugPrint('Live position stopped: $error'),
    );
  }

  void _showPosition(UserLocation location) {
    if (location.latitude == _location.latitude &&
        location.longitude == _location.longitude) {
      return;
    }
    setState(() {
      _markerFrom = _markerPoint;
      _location = location;
    });
    _marker.forward(from: 0);
    if (_following) _animateTo(_point(location));
  }

  LatLng get _markerPoint {
    final t = Curves.easeOut.transform(_marker.value);
    return LatLng(
      _markerFrom.latitude + (_location.latitude - _markerFrom.latitude) * t,
      _markerFrom.longitude + (_location.longitude - _markerFrom.longitude) * t,
    );
  }

  void _moveCamera() {
    if (!_mapReady) return;
    final t = Curves.easeInOutCubic.transform(_camera.value);
    _controller.move(
      LatLng(
        _fromCenter.latitude + (_toCenter.latitude - _fromCenter.latitude) * t,
        _fromCenter.longitude +
            (_toCenter.longitude - _fromCenter.longitude) * t,
      ),
      _fromZoom + (_toZoom - _fromZoom) * t,
    );
  }

  void _animateTo(LatLng center, {double? zoom}) {
    if (!_mapReady) return;
    final camera = _controller.camera;
    _fromCenter = camera.center;
    _fromZoom = camera.zoom;
    _toCenter = center;
    _toZoom = (zoom ?? camera.zoom).clamp(3.0, 19.0);
    _camera.forward(from: 0);
  }

  void _zoomBy(double change) {
    if (!_mapReady) return;
    // Quick taps add up instead of restarting from a half-finished zoom.
    final zoom = _camera.isAnimating ? _toZoom : _controller.camera.zoom;
    final center = _camera.isAnimating ? _toCenter : _controller.camera.center;
    _animateTo(center, zoom: zoom + change);
  }

  void _recenter() {
    _following = true;
    _animateTo(
      _point(_location),
      zoom: math.max(_controller.camera.zoom, _closeZoom),
    );
  }

  /// Shows the whole route, or the nearest places around the user.
  void _frameContent() {
    if (!_mapReady) return;
    _following = false;
    final center = widget.focus ?? _point(_location);
    final List<LatLng> points;
    if (_hasRoute) {
      points = widget.routePoints!;
    } else {
      const distance = Distance();
      final places = [for (final marker in widget.markers) marker.point]..sort(
          (a, b) => distance(center, a).compareTo(distance(center, b)),
        );
      points = [center, ...places.take(_framedMarkers)];
    }
    final bounds = LatLngBounds.fromPoints(points);
    if (bounds.north - bounds.south < 0.0005 &&
        bounds.east - bounds.west < 0.0005) {
      _animateTo(bounds.center, zoom: 15);
      return;
    }
    try {
      final target = CameraFit.bounds(
        bounds: bounds,
        padding: EdgeInsets.all((widget.height ?? 400) < 160 ? 20 : 42),
        maxZoom: 16,
      ).fit(_controller.camera);
      _animateTo(target.center, zoom: target.zoom);
    } catch (error) {
      debugPrint('Map could not be framed: $error');
    }
  }

  @override
  void didUpdateWidget(covariant LiveLocationMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    _startLivePosition();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _latest.value = widget;
    });
    final location = widget.location;
    final moved = oldWidget.location.latitude != location.latitude ||
        oldWidget.location.longitude != location.longitude;
    // A parent that only stored a live position sends the same one back.
    final jumped =
        moved && const Distance()(_point(_location), _point(location)) > 30;
    if (jumped) {
      _markerFrom = _markerPoint;
      _location = location;
      _marker.forward(from: 0);
    }
    if (!_mapReady) return;
    final hadPlaces = oldWidget.markers.isNotEmpty;
    if (widget.routePoints != oldWidget.routePoints) {
      if (_hasRoute) _userMoved = false;
      if (!_userMoved) _frameContent();
    } else if (widget.focus != oldWidget.focus ||
        widget.frameRequest != oldWidget.frameRequest) {
      _userMoved = false;
      _frameContent();
    } else if (!_hasRoute && !_userMoved && !hadPlaces && _hasPlaces) {
      _frameContent();
    } else if (jumped && !_hasRoute) {
      _userMoved = false;
      _frameContent();
    }
  }

  bool get _hasPlaces => widget.markers.isNotEmpty;

  void _onGesture() {
    _camera.stop();
    _following = false;
    _userMoved = true;
  }

  void _onTileError() {
    if (_tilesFailing) return;
    _tilesFailing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  void _retryTiles() {
    setState(() => _tilesFailing = false);
    _resetTiles.add(null);
  }

  void _openFullScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => _FullScreenMap(latest: _latest),
      ),
    );
  }

  @override
  void dispose() {
    _positions?.cancel();
    _camera.dispose();
    _marker.dispose();
    _resetTiles.close();
    _latest.dispose();
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  Widget _userDot() {
    return Tooltip(
      message: _location.isSample
          ? tr('নমুনা অবস্থান', 'Sample location')
          : tr('বর্তমান GPS অবস্থান', 'Current GPS location'),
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
              color: _location.isSample ? Colors.grey : Colors.blue.shade600,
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
    );
  }

  Widget _control(String tooltip, IconData icon, VoidCallback onPressed) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Material(
        color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.94),
        elevation: 2,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: IconButton(
          tooltip: tooltip,
          onPressed: onPressed,
          constraints: const BoxConstraints.tightFor(width: 40, height: 40),
          padding: EdgeInsets.zero,
          color: AppColors.primaryTeal,
          icon: Icon(icon, size: 20),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final route = widget.routePoints;
    final accuracy = _location.accuracyMeters;
    final isInline = widget.height != null;
    final isTall = !isInline || widget.height! >= 200;
    final map = FlutterMap(
      mapController: _controller,
      options: MapOptions(
        initialCenter: widget.focus ?? _point(_location),
        initialZoom: 13,
        minZoom: 3,
        maxZoom: 19,
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
        ),
        onPositionChanged: (_, hasGesture) {
          if (hasGesture) _onGesture();
        },
        onMapReady: () {
          if (!mounted) return;
          _mapReady = true;
          if (_hasRoute || _hasPlaces) _frameContent();
        },
      ),
      children: [
        osmTileLayer(
          provider: _tiles,
          reset: _resetTiles.stream,
          onTileError: (_, __, ___) => _onTileError(),
        ),
        if (!_location.isSample && accuracy != null && accuracy <= 500)
          AnimatedBuilder(
            animation: _marker,
            builder: (_, __) => CircleLayer(
              circles: [
                CircleMarker(
                  point: _markerPoint,
                  radius: accuracy,
                  useRadiusInMeter: true,
                  color: Colors.blue.withValues(alpha: 0.10),
                  borderColor: Colors.blue.withValues(alpha: 0.30),
                  borderStrokeWidth: 1,
                ),
              ],
            ),
          ),
        if (_hasRoute)
          PolylineLayer(
            polylines: [
              Polyline(
                points: route!,
                color: AppColors.primaryTeal,
                strokeWidth: 5.0,
                borderColor: Colors.white,
                borderStrokeWidth: widget.routeIsEstimate ? 0 : 2,
                pattern: widget.routeIsEstimate
                    ? StrokePattern.dashed(segments: const [12, 10])
                    : const StrokePattern.solid(),
              ),
            ],
          ),
        MarkerLayer(markers: widget.markers),
        AnimatedBuilder(
          animation: _marker,
          builder: (_, __) => MarkerLayer(
            markers: [
              Marker(
                point: _markerPoint,
                width: 44,
                height: 44,
                child: _userDot(),
              ),
            ],
          ),
        ),
        osmAttribution(),
      ],
    );
    return SizedBox(
      height: widget.height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(isInline ? 14 : 0),
        child: Stack(
          fit: StackFit.expand,
          children: [
            map,
            Positioned(
              right: 8,
              top: 2,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isInline)
                    _control(
                      tr('বড় করে দেখুন', 'Full screen'),
                      Icons.fullscreen_rounded,
                      _openFullScreen,
                    ),
                  _control(
                    tr('আমার অবস্থান', 'My location'),
                    Icons.my_location_rounded,
                    _recenter,
                  ),
                  if (isTall) ...[
                    _control(
                      tr('বড় করুন', 'Zoom in'),
                      Icons.add_rounded,
                      () => _zoomBy(1),
                    ),
                    _control(
                      tr('ছোট করুন', 'Zoom out'),
                      Icons.remove_rounded,
                      () => _zoomBy(-1),
                    ),
                  ],
                ],
              ),
            ),
            if (_tilesFailing)
              Positioned(
                left: 8,
                top: 8,
                right: 60,
                child: Align(
                  alignment: Alignment.topLeft,
                  child: ActionChip(
                    avatar: const Icon(Icons.cloud_off_rounded, size: 16),
                    label: Text(
                      tr('মানচিত্রের কিছু অংশ আসেনি · আবার আনুন',
                          'Part of the map is missing · Retry'),
                      overflow: TextOverflow.ellipsis,
                    ),
                    onPressed: _retryTiles,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FullScreenMap extends StatelessWidget {
  final ValueNotifier<LiveLocationMap> latest;

  const _FullScreenMap({required this.latest});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('মানচিত্র', 'Map'))),
      body: ValueListenableBuilder<LiveLocationMap>(
        valueListenable: latest,
        builder: (_, map, __) => Column(
          children: [
            Expanded(
              child: LiveLocationMap(
                location: map.location,
                markers: map.markers,
                routePoints: map.routePoints,
                routeIsEstimate: map.routeIsEstimate,
                focus: map.focus,
                frameRequest: map.frameRequest,
                watchLocation: map.watchLocation,
                height: null,
              ),
            ),
            if (map.fullScreenFooter != null)
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  child: map.fullScreenFooter,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
