import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import 'package:medislashapk/core/config/app_config.dart';
import 'package:medislashapk/core/theme/app_theme.dart';
import 'package:medislashapk/shared/widgets/network_media_image.dart';

final class MapPin {
  const MapPin({
    required this.id,
    required this.title,
    required this.lat,
    required this.lng,
    this.subtitle,
    this.imageUrl,
    this.placeholderIcon = Icons.local_hospital_outlined,
    this.onTap,
    this.label = '',
  });

  /// Short text drawn beside the marker, e.g. a discount.
  final String label;

  final String id;
  final String title;
  final double lat;
  final double lng;
  final String? subtitle;
  final String? imageUrl;
  final IconData placeholderIcon;
  final VoidCallback? onTap;
}

double? parseMapCoord(dynamic raw) {
  if (raw == null || raw == '') return null;
  final n = raw is num ? raw.toDouble() : double.tryParse(raw.toString());
  if (n == null || !n.isFinite) return null;
  return n;
}

(double, double)? parseLatLng(Map<String, dynamic> item) {
  final lat = parseMapCoord(
    item['lat'] ?? item['latitude'] ?? item['clinic_latitude'] ?? item['clinic_lat'],
  );
  final lng = parseMapCoord(
    item['lng'] ?? item['longitude'] ?? item['clinic_longitude'] ?? item['clinic_lng'],
  );
  if (lat == null || lng == null) return null;
  return (lat, lng);
}

/// Google Maps discovery map — uses website `google_map_api_key` from configurations.
final class DiscoveryMapView extends ConsumerStatefulWidget {
  const DiscoveryMapView({
    super.key,
    required this.pins,
    this.height = 420,
    this.nearbyZoom = 14,
    this.fullScreen = false,
    this.focus,
    this.locate,
    this.onPinSelected,
    this.onUserLocation,
  });

  /// Fills its box; the caller draws its own cards and controls.
  final bool fullScreen;
  final ValueNotifier<String?>? focus;

  /// Each change asks the map to centre on the user again.
  final Listenable? locate;
  final ValueChanged<String>? onPinSelected;
  final void Function(double lat, double lng)? onUserLocation;

  final List<MapPin> pins;
  final double height;
  final double nearbyZoom;

  @override
  ConsumerState<DiscoveryMapView> createState() => _DiscoveryMapViewState();
}

final class _DiscoveryMapViewState extends ConsumerState<DiscoveryMapView> {
  static const _hyderabadLat = 17.3850;
  static const _hyderabadLng = 78.4867;

  InAppWebViewController? _controller;
  MapPin? _selected;
  double? _userLat;
  double? _userLng;
  String? _locError;
  var _locating = false;
  var _mapReady = false;
  var _mapFailed = false;

  @override
  void initState() {
    super.initState();
    widget.focus?.addListener(_focusPin);
    widget.locate?.addListener(_locateUser);
    WidgetsBinding.instance.addPostFrameCallback((_) => _locateUser());
  }

  @override
  void dispose() {
    widget.focus?.removeListener(_focusPin);
    widget.locate?.removeListener(_locateUser);
    super.dispose();
  }

  Future<void> _focusPin() async {
    final id = widget.focus?.value;
    if (id == null || !_mapReady) return;
    await _controller?.evaluateJavascript(source: 'window.focusPin(${jsonEncode(id)}); true;');
  }

  @override
  void didUpdateWidget(covariant DiscoveryMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Re-sorting (nearest first) must not rebuild the markers.
    if (_mapReady && _signature(oldWidget.pins) != _signature(widget.pins)) {
      _pushPinsToMap();
    }
  }

  static String _signature(List<MapPin> pins) =>
      ([for (final p in pins) '${p.id}:${p.label}:${p.lat}:${p.lng}']..sort()).join('|');

  Future<void> _useLocation(double lat, double lng) async {
    if (!mounted) return;
    setState(() {
      _userLat = lat;
      _userLng = lng;
    });
    widget.onUserLocation?.call(lat, lng);
    if (_mapReady) await _pushUserToMap();
  }

  Future<void> _locateUser() async {
    if (_locating) return;
    setState(() {
      _locating = true;
      _locError = null;
    });
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        setState(() => _locError = 'Location permission needed for nearby results');
        return;
      }
      if (!await Geolocator.isLocationServiceEnabled()) {
        setState(() => _locError = 'Turn on location services');
        return;
      }
      // The last known position centres the map at once; a fresh fix follows.
      Position? last;
      if (!kIsWeb && _userLat == null) {
        try {
          last = await Geolocator.getLastKnownPosition();
        } catch (_) {}
      }
      if (last != null) await _useLocation(last.latitude, last.longitude);
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium, timeLimit: Duration(seconds: 15)),
      );
      // Skip a second redraw when the user has hardly moved.
      if (last == null || Geolocator.distanceBetween(last.latitude, last.longitude, pos.latitude, pos.longitude) > 250) {
        await _useLocation(pos.latitude, pos.longitude);
      }
    } catch (_) {
      if (mounted) setState(() => _locError = 'Could not get current location');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _pushPinsToMap() async {
    final c = _controller;
    if (c == null) return;
    final payload = jsonEncode([
      for (final p in widget.pins)
        {
          'id': p.id,
          'title': p.title,
          'subtitle': p.subtitle ?? '',
          'lat': p.lat,
          'lng': p.lng,
          'imageUrl': p.imageUrl ?? '',
          'label': p.label,
          'icon': p.placeholderIcon == Icons.science_outlined ? 'lab' : 'hospital',
        },
    ]);
    // A plain value at the end: the iPhone web view may not finish a call without one.
    await c.evaluateJavascript(source: 'window.setPins($payload); true;');
  }

  Future<void> _pushUserToMap() async {
    final c = _controller;
    if (c == null || _userLat == null || _userLng == null) return;
    await c.evaluateJavascript(
      source: 'window.setUserLocation(${_userLat}, ${_userLng}, ${widget.nearbyZoom}); true;',
    );
  }

  /// Hides Google's own points of interest so only MediSlash pins show.
  static const _quietStyle = '[{"featureType":"poi.business","stylers":[{"visibility":"off"}]},'
      '{"featureType":"poi.medical","stylers":[{"visibility":"off"}]},'
      '{"featureType":"poi.attraction","stylers":[{"visibility":"off"}]},'
      '{"featureType":"poi.place_of_worship","stylers":[{"visibility":"off"}]},'
      '{"featureType":"transit","elementType":"labels.icon","stylers":[{"visibility":"off"}]}]';

  static const _darkStyle = '[{"elementType":"geometry","stylers":[{"color":"#111a2d"}]},'
      '{"elementType":"labels.text.fill","stylers":[{"color":"#8d9ab8"}]},'
      '{"elementType":"labels.text.stroke","stylers":[{"color":"#111a2d"}]},'
      '{"featureType":"road","elementType":"geometry","stylers":[{"color":"#2c3b5c"}]},'
      '{"featureType":"water","elementType":"geometry","stylers":[{"color":"#173a5c"}]}]';

  String _mapHtml(String apiKey) {
    final initialLat = _userLat ??
        (widget.pins.isNotEmpty ? widget.pins.first.lat : _hyderabadLat);
    final initialLng = _userLng ??
        (widget.pins.isNotEmpty ? widget.pins.first.lng : _hyderabadLng);
    final zoom = widget.nearbyZoom;
    final keyEsc = apiKey.replaceAll("'", '');
    return '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8"/>
  <meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1"/>
  <link rel="preconnect" href="https://maps.googleapis.com"/>
  <link rel="preconnect" href="https://maps.gstatic.com" crossorigin/>
  <style>
    html, body, #map { margin:0; height:100%; width:100%; background:#F8FAFC; }
  </style>
</head>
<body>
  <div id="map"></div>
  <script>
    let map, markers = [], userMarker = null, info, picked = null;
    // White pill pin with a blue badge and the discount; navy when picked.
    const icons = {};
    // Pins with the same text share one image.
    function pinIcon(pin, on) {
      const key = pin.icon + '|' + (pin.label || '') + '|' + on;
      return icons[key] || (icons[key] = drawPin(pin, on));
    }
    function drawPin(pin, on) {
      const text = pin.label || '';
      const w = text ? 40 + text.length * 8 : 42, h = 30, s = on ? 1.15 : 1;
      const glyph = pin.icon === 'lab'
        ? '<path d="M14 9.500h6M15.500 9.500v4.500l-4 6.500a1.200 1.200 0 0 0 1 1.800h9a1.200 1.200 0 0 0 1-1.800l-4-6.500V9.500"/>'
        : '<path d="M11.500 22V10.500a1 1 0 0 1 1-1h9a1 1 0 0 1 1 1V22M9.500 22h15M17 12.500v5M14.500 15h5"/>';
      const svg = '<svg xmlns="http://www.w3.org/2000/svg" width="' + (w + 8) * s + '" height="' + (h + 14) * s + '" viewBox="0 0 ' + (w + 8) + ' ' + (h + 14) + '">'
        + '<g transform="translate(4,2)"><path d="M0 15a15 15 0 0 1 15-15h' + (w - 30) + 'a15 15 0 0 1 0 30h-' + ((w - 30) / 2 - 6) + 'l-6 7-6-7h-' + ((w - 30) / 2 - 6) + 'a15 15 0 0 1-15-15z" fill="' + (on ? '#1C2740' : '#ffffff') + '" stroke="rgba(35,60,110,.18)"/>'
        + '<circle cx="' + (text ? 15 : w / 2) + '" cy="15" r="11.500" fill="#1E75BD"/>'
        + '<g transform="translate(' + (text ? -2 : w / 2 - 17) + ',-0.800)" fill="none" stroke="#fff" stroke-width="1.700" stroke-linecap="round" stroke-linejoin="round">' + glyph + '</g>'
        + (text ? '<text x="31" y="19.300" font-family="system-ui,sans-serif" font-size="12" font-weight="700" fill="' + (on ? '#ffffff' : '#1C2740') + '">' + text + '</text>' : '')
        + '</g></svg>';
      return {
        url: 'data:image/svg+xml;charset=UTF-8,' + encodeURIComponent(svg),
        anchor: new google.maps.Point((w + 8) * s / 2, 39 * s),
      };
    }
    function paintPins() {
      if (!${widget.fullScreen}) return;
      // Only the pins whose state changed are redrawn.
      markers.forEach(m => {
        const on = m.msId === picked;
        if (m.msOn === on) return;
        m.msOn = on;
        m.setIcon(pinIcon(m.msPin, on));
        m.setZIndex(on ? 1000 : 1);
      });
    }
    function init() {
      map = new google.maps.Map(document.getElementById('map'), {
        center: { lat: $initialLat, lng: $initialLng },
        zoom: $zoom,
        mapTypeControl: false,
        streetViewControl: false,
        fullscreenControl: false,
        clickableIcons: false,
        zoomControl: ${!widget.fullScreen},
        cameraControl: ${!widget.fullScreen},
        styles: (${AppColors.dark ? _darkStyle : '[]'}).concat(${widget.fullScreen ? _quietStyle : '[]'}),
      });
      info = new google.maps.InfoWindow();
      if (window.flutter_inappwebview && window.flutter_inappwebview.callHandler) {
        window.flutter_inappwebview.callHandler('mapReady');
      }
    }
    window.setPins = function(pins) {
      markers.forEach(m => m.setMap(null));
      markers = [];
      if (!map || !Array.isArray(pins)) return;
      const bounds = new google.maps.LatLngBounds();
      pins.forEach(p => {
        const pos = { lat: Number(p.lat), lng: Number(p.lng) };
        if (!Number.isFinite(pos.lat) || !Number.isFinite(pos.lng)) return;
        const options = { map, position: pos, title: p.title || '' };
        if (${widget.fullScreen}) options.icon = pinIcon(p, false);
        const marker = new google.maps.Marker(options);
        marker.msOn = false;
        marker.msPin = p;
        marker.msId = p.id;
        marker.addListener('click', () => {
          info.setContent(
            '<div style="font-family:system-ui,sans-serif;max-width:220px">' +
            '<strong style="color:#0F172A">' + (p.title || '') + '</strong>' +
            (p.subtitle ? '<div style="color:#64748B;font-size:12px;margin-top:4px">' + p.subtitle + '</div>' : '') +
            '</div>'
          );
          if (!${widget.fullScreen}) info.open({ map, anchor: marker });
          picked = p.id;
          paintPins();
          if (window.flutter_inappwebview && window.flutter_inappwebview.callHandler) {
            window.flutter_inappwebview.callHandler('pinTap', p.id);
          }
        });
        markers.push(marker);
        bounds.extend(pos);
      });
      if (!markers.some(m => m.msId === picked)) picked = markers.length ? markers[0].msId : null;
      paintPins();
      if (markers.length > 1 && !userMarker) {
        map.fitBounds(bounds, 48);
      } else if (markers.length === 1 && !userMarker) {
        map.setCenter(markers[0].getPosition());
        map.setZoom($zoom);
      }
    };
    window.setUserLocation = function(lat, lng, z) {
      if (!map) return;
      const pos = { lat: Number(lat), lng: Number(lng) };
      if (userMarker) userMarker.setMap(null);
      userMarker = new google.maps.Marker({
        map,
        position: pos,
        title: 'You',
        icon: {
          path: google.maps.SymbolPath.CIRCLE,
          scale: 8,
          fillColor: '#1FA2E1',
          fillOpacity: 1,
          strokeColor: '#ffffff',
          strokeWeight: 2,
        },
      });
      map.panTo(pos);
      map.setZoom(Number(z) || $zoom);
    };
    window.focusPin = function(id) {
      const m = markers.find(x => x.msId === id);
      if (!map || !m) return;
      picked = id;
      paintPins();
      map.panTo(m.getPosition());
    };
    window.showAllPins = function() {
      if (!map || markers.length === 0) return;
      const bounds = new google.maps.LatLngBounds();
      markers.forEach(m => bounds.extend(m.getPosition()));
      if (userMarker) bounds.extend(userMarker.getPosition());
      map.fitBounds(bounds, 56);
    };
  </script>
  <script async defer
    onerror="window.flutter_inappwebview && window.flutter_inappwebview.callHandler('mapFailed')"
    src="https://maps.googleapis.com/maps/api/js?key=$keyEsc&callback=init&loading=async">
  </script>
</body>
</html>
''';
  }

  void _onPinTap(String id) {
    for (final p in widget.pins) {
      if (p.id == id) {
        widget.onPinSelected?.call(id);
        if (!widget.fullScreen) setState(() => _selected = p);
        p.onTap?.call();
        break;
      }
    }
  }

  Widget _mapView(String apiKey) {
    final view = InAppWebView(
                  initialData: InAppWebViewInitialData(
                    data: _mapHtml(apiKey),
                    mimeType: 'text/html',
                    encoding: 'utf-8',
                    baseUrl: WebUri('https://mobileapp.medislash.in/'),
                  ),
                  initialSettings: InAppWebViewSettings(
                    javaScriptEnabled: true,
                    transparentBackground: true,
                    supportZoom: false,
                    disableHorizontalScroll: false,
                    disableVerticalScroll: false,
                    mediaPlaybackRequiresUserGesture: false,
                    allowsInlineMediaPlayback: true,
                    isInspectable: kDebugMode,
                  ),
                  onWebViewCreated: (controller) {
                    _controller = controller;
                    controller.addJavaScriptHandler(
                      handlerName: 'mapReady',
                      callback: (args) {
                        _mapReady = true;
                        // Show the map first; filling it must never hold the loading cover up.
                        if (mounted) setState(() => _mapFailed = false);
                        _pushPinsToMap();
                        _pushUserToMap();
                        return null;
                      },
                    );
                    controller.addJavaScriptHandler(
                      handlerName: 'mapFailed',
                      callback: (args) {
                        if (mounted) setState(() => _mapFailed = true);
                        return null;
                      },
                    );
                    controller.addJavaScriptHandler(
                      handlerName: 'pinTap',
                      callback: (args) {
                        if (args.isEmpty) return null;
                        _onPinTap(args.first.toString());
                        return null;
                      },
                    );
                  },
                );
    // Something to look at while the web engine and map tiles load.
    return Stack(
      children: [
        Positioned.fill(child: view),
        if (!_mapReady)
          Positioned.fill(
            child: ColoredBox(
              color: AppColors.listBackground,
              child: Center(
                child: _mapFailed
                    ? TextButton(
                        onPressed: () {
                          setState(() => _mapFailed = false);
                          _controller?.loadData(data: _mapHtml(apiKey), baseUrl: WebUri('https://mobileapp.medislash.in/'));
                        },
                        child: const Text('Map could not load. Tap to retry.'),
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.5)),
                          const SizedBox(height: 10),
                          Text('Opening the map', style: TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
                        ],
                      ),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final apiKey = ref.watch(googleMapApiKeyProvider);

    if (apiKey.isEmpty) {
      return SizedBox(
        height: widget.height,
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Google Maps key is not configured yet. Add google_map_api_key in admin settings.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textMuted),
            ),
          ),
        ),
      );
    }

    // Web InAppWebView support varies; still preferred for shared Google Maps JS key.
    if (widget.fullScreen) return _mapView(apiKey);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_locError != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Material(
              color: AppColors.primaryTint,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, size: 18, color: AppColors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(_locError!, style: TextStyle(fontSize: 12.5, color: AppColors.textPrimary)),
                    ),
                    TextButton(onPressed: _locateUser, child: const Text('Retry')),
                  ],
                ),
              ),
            ),
          ),
        SizedBox(
          height: widget.height,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: Stack(
              children: [
                _mapView(apiKey),
                Positioned(
                  right: 10,
                  bottom: 10,
                  child: Column(
                    children: [
                      _MapFab(
                        icon: Icons.my_location_rounded,
                        tooltip: 'Near me',
                        loading: _locating,
                        onTap: _locateUser,
                      ),
                      const SizedBox(height: 8),
                      _MapFab(
                        icon: Icons.zoom_out_map_rounded,
                        tooltip: 'Show all',
                        onTap: () => _controller?.evaluateJavascript(source: 'window.showAllPins(); true;'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_selected != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 10, 0, 0),
            child: Material(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.md),
                onTap: _selected!.onTap,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: SizedBox(
                          width: 48,
                          height: 48,
                          child: NetworkMediaImage(
                            url: _selected!.imageUrl,
                            fit: BoxFit.cover,
                            placeholderIcon: _selected!.placeholderIcon,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _selected!.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                            ),
                            if ((_selected!.subtitle ?? '').isNotEmpty)
                              Text(
                                _selected!.subtitle!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                              ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: AppColors.primary),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

final class _MapFab extends StatelessWidget {
  const _MapFab({
    required this.icon,
    required this.onTap,
    this.tooltip,
    this.loading = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      elevation: 2,
      shadowColor: const Color(0x220F172A),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: loading ? null : onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: loading
              ? Padding(
                  padding: EdgeInsets.all(12),
                  child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                )
              : Icon(icon, color: AppColors.primary, size: 22, semanticLabel: tooltip),
        ),
      ),
    );
  }
}
