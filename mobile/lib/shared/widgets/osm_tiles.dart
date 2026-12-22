import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:url_launcher/url_launcher.dart';

const _appId = 'com.healthbridge.healthbridge_bd';

/// Tiles kept on the phone, so that a place opens instantly the next time and
/// still shows when the connection drops. Create once per map, not per build.
/// Browsers have no file storage for this and use their own cache instead.
TileProvider osmTileProvider() => NetworkTileProvider(
      cachingProvider: kIsWeb
          ? const DisabledMapCachingProvider()
          : BuiltInMapCachingProvider.getOrCreateInstance(
              maxCacheSize: 150 * 1000 * 1000,
              overrideFreshAge: const Duration(days: 30),
            ),
    );

TileLayer osmTileLayer({
  required TileProvider provider,
  Stream<void>? reset,
  ErrorTileCallBack? onTileError,
}) {
  return TileLayer(
    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    userAgentPackageName: _appId,
    maxNativeZoom: 19,
    maxZoom: 19,
    keepBuffer: 4,
    reset: reset,
    evictErrorTileStrategy: EvictErrorTileStrategy.notVisible,
    errorTileCallback: onTileError,
    tileProvider: provider,
  );
}

/// The credit that OpenStreetMap's licence asks every map to show.
Widget osmAttribution() => SimpleAttributionLayer.singleLink(
      text: '© OpenStreetMap contributors',
      alignment: Alignment.bottomLeft,
      textStyle: const TextStyle(fontSize: 10, color: Colors.black87),
      onTap: () => launchUrl(
        Uri.parse('https://www.openstreetmap.org/copyright'),
        mode: LaunchMode.externalApplication,
      ),
    );
