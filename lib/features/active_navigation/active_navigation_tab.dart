import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../core/models/location_data.dart';
import '../../core/providers/location_provider.dart';
import '../../core/providers/navigation_provider.dart';
import '../../core/providers/speed_camera_provider.dart';
import '../../core/providers/speed_limit_provider.dart';
import '../../core/providers/ui_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/map_helpers.dart';
import '../speed_camera/speed_camera_alert.dart';
import '../advanced_navigation/advanced_navigation_screen.dart';

class ActiveNavigationScreen extends ConsumerStatefulWidget {
  const ActiveNavigationScreen({super.key});

  @override
  ConsumerState<ActiveNavigationScreen> createState() => _ActiveNavigationScreenState();
}

class _ActiveNavigationScreenState extends ConsumerState<ActiveNavigationScreen> {
  GoogleMapController? _mapController;
  bool _hasCenteredOnLocation = false;
  final Map<int, BitmapDescriptor> _cameraIconsByLimit = {};
  DateTime _lastCameraUpdate = DateTime.fromMillisecondsSinceEpoch(0);

  void _onMapCreated(GoogleMapController controller) {
    _mapController = controller;
  }

  Future<void> _ensureCameraIconForLimit(int limit) async {
    if (_cameraIconsByLimit.containsKey(limit)) return;
    final icon = await createCameraLimitMarker(limit);
    if (!mounted) return;
    setState(() {
      _cameraIconsByLimit[limit] = icon;
    });
  }

  void _centerOnLocation3D(LatLng latLng) {
    _mapController?.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(
          target: latLng,
          zoom: 18,
          tilt: 65,
          bearing: 0,
        ),
      ),
    );
  }

  void _updateCameraWithLocation(LocationData location) {
    final latLng = LatLng(location.latitude, location.longitude);

    if (!_hasCenteredOnLocation && _mapController != null) {
      _centerOnLocation3D(latLng);
      _hasCenteredOnLocation = true;
    }
  }

  void _followUser(LocationData location) {
    if (_mapController == null) return;
    if (!_hasCenteredOnLocation) return;

    // Throttle camera updates to avoid jank / buffer queue issues.
    final now = DateTime.now();
    if (now.difference(_lastCameraUpdate) < const Duration(milliseconds: 700)) return;
    _lastCameraUpdate = now;

    final latLng = LatLng(location.latitude, location.longitude);
    final bearing = (location.heading ?? 0).isFinite ? (location.heading ?? 0) : 0.0;

    _mapController!.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(
          target: latLng,
          zoom: 18,
          tilt: 65,
          bearing: bearing,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _mapController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final advancedMode = ref.watch(advancedModeProvider);
    final navState = ref.watch(navigationProvider);
    final locationAsync = ref.watch(locationProvider);
    final mapStyle = ref.watch(mapStylePreferenceProvider);

    if (navState.route == null || navState.destination == null) {
      return Scaffold(
        backgroundColor: AppTheme.backgroundDark,
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Select a destination on the map to start active navigation.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white70,
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      );
    }

    locationAsync.whenData((location) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _updateCameraWithLocation(location);
          _followUser(location);
        }
      });
    });

    return Scaffold(
      backgroundColor: const Color(0xFF0B0E14),
      body: SafeArea(
        child: Stack(
          children: [
            // 3D-style map view
            locationAsync.when(
              data: (location) {
                final hasRoute = navState.route != null && navState.destination != null;
                final camerasAsync = hasRoute
                    ? ref.watch(allCamerasProvider)
                    : ref.watch(nearbyCamerasProvider(location));

                final markers = <Marker>{
                  Marker(
                    markerId: const MarkerId('current_location'),
                    position: LatLng(location.latitude, location.longitude),
                    icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
                  ),
                  if (navState.destination != null)
                    Marker(
                      markerId: const MarkerId('destination'),
                      position: LatLng(
                        navState.destination!.latitude,
                        navState.destination!.longitude,
                      ),
                      icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
                    ),
                };

                final cameraMarkers = camerasAsync.maybeWhen(
                  data: (cameras) {
                    final list = hasRoute
                        ? cameras.where((c) {
                            return isPointNearRoute(
                              pointLat: c.latitude,
                              pointLon: c.longitude,
                              routePoints: navState.route!.polylinePoints,
                              bufferMeters: 100.0,
                            );
                          }).toList()
                        : cameras;

                    return list.map((c) {
                      final limit = c.speedLimit.round();
                      final icon = _cameraIconsByLimit[limit];
                      if (icon == null) {
                        // Kick off async generation; use default marker until ready.
                        _ensureCameraIconForLimit(limit);
                      }
                      return Marker(
                        markerId: MarkerId('camera_${c.id}'),
                        position: LatLng(c.latitude, c.longitude),
                        icon: icon ?? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
                      );
                    }).toSet();
                  },
                  orElse: () => <Marker>{},
                );

                final polylines = <Polyline>{
                  if (navState.route != null)
                    Polyline(
                      polylineId: const PolylineId('route'),
                      points: navState.route!.polylinePoints,
                      color: const Color(0xFF2E7DFF),
                      width: 6,
                    ),
                };

                return GoogleMap(
                  onMapCreated: _onMapCreated,
                  initialCameraPosition: CameraPosition(
                    target: LatLng(location.latitude, location.longitude),
                    zoom: 18,
                    tilt: 65,
                    bearing: 0,
                  ),
                  myLocationEnabled: true,
                  myLocationButtonEnabled: false,
                  tiltGesturesEnabled: true,
                  rotateGesturesEnabled: true,
                  markers: {...markers, ...cameraMarkers},
                  polylines: polylines,
                  mapType: switch (mapStyle) {
                    MapStylePreference.satellite => MapType.satellite,
                    MapStylePreference.hybrid => MapType.hybrid,
                    _ => MapType.normal,
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, __) => const Center(child: Text('Location error')),
            ),

            // Top app bar + stats card
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.arrow_back, color: Colors.white),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        const SizedBox(width: 4),
                        const Text(
                          'Active Navigation',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Spacer(),
                        Row(
                          children: [
                            const Text(
                              'Camera mode',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Switch(
                              value: advancedMode,
                              activeColor: AppTheme.primaryBlue,
                              onChanged: (value) {
                                ref.read(advancedModeProvider.notifier).state = value;
                                if (value) {
                                  Navigator.of(context)
                                      .push(MaterialPageRoute(
                                        builder: (_) => const AdvancedNavigationScreen(),
                                      ))
                                      .then((_) {
                                    ref.read(advancedModeProvider.notifier).state = false;
                                  });
                                }
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  locationAsync.when(
                    data: (loc) => _TopStatsCard(
                      routeDurationSeconds: navState.route!.duration,
                      routeDistanceMeters: navState.route!.distance,
                      currentLocation: loc,
                      destination: navState.destination!,
                    ),
                    loading: () => const SizedBox.shrink(),
                    error: (_, __) => const SizedBox.shrink(),
                  ),
                ],
              ),
            ),

            // Center overlays: hazards + speed cards
            Positioned(
              left: 0,
              right: 0,
              bottom: 150,
              child: locationAsync.when(
                data: (loc) => _CenterAlertsAndSpeeds(location: loc),
                loading: () => const SizedBox.shrink(),
                error: (_, __) => const SizedBox.shrink(),
              ),
            ),

            // Bottom controls: End Drive + recenter
            Positioned(
              left: 0,
              right: 0,
              bottom: 16,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 56,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            ref.read(navigationProvider.notifier).clearDestination();
                            ref.read(navigationProvider.notifier).stopNavigation();
                            Navigator.of(context).pop();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.black.withOpacity(0.7),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                          icon: const Icon(Icons.close),
                          label: const Text(
                            'End Drive',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      height: 56,
                      width: 56,
                      child: ElevatedButton(
                        onPressed: () {
                          final loc = ref.read(locationProvider).valueOrNull;
                          if (loc == null) return;
                          _centerOnLocation3D(LatLng(loc.latitude, loc.longitude));
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white.withOpacity(0.9),
                          foregroundColor: AppTheme.primaryBlue,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        child: const Icon(Icons.near_me),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopStatsCard extends StatelessWidget {
  final double routeDurationSeconds;
  final double routeDistanceMeters;
  final LocationData currentLocation;
  final LocationData destination;

  const _TopStatsCard({
    required this.routeDurationSeconds,
    required this.routeDistanceMeters,
    required this.currentLocation,
    required this.destination,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();

    // Remaining distance is computed live from current -> destination.
    final remainingMeters = Geolocator.distanceBetween(
      currentLocation.latitude,
      currentLocation.longitude,
      destination.latitude,
      destination.longitude,
    );

    // Compute a reasonable speed:
    // - Prefer live GPS speed if available and non-zero
    // - Otherwise fall back to route average speed
    // - Clamp to avoid divide-by-zero + unrealistic ETAs when stationary
    final routeAvgMps = routeDistanceMeters > 0 && routeDurationSeconds > 0
        ? (routeDistanceMeters / routeDurationSeconds)
        : 0.0;
    final liveMps = (currentLocation.speed ?? 0.0);
    final usedMps = (liveMps > 1.0 ? liveMps : routeAvgMps).clamp(3.0, 45.0); // 10.8km/h .. 162km/h

    final remainingSeconds = (remainingMeters / usedMps).round();
    final eta = now.add(Duration(seconds: remainingSeconds));

    String formatDuration(double seconds) {
      final minutes = (seconds / 60).round();
      if (minutes < 60) return '$minutes min';
      final h = minutes ~/ 60;
      final m = minutes % 60;
      return '${h}h ${m}m';
    }

    String formatDistance(double meters) {
      if (meters < 1000) return '${meters.round()} m';
      final km = meters / 1000;
      return '${km.toStringAsFixed(1)} km';
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.7),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withOpacity(0.12)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.45),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _TopStatColumn(
              label: 'ARRIVAL',
              primary: TimeOfDay.fromDateTime(eta).format(context),
              secondary: '',
            ),
            _TopStatColumn(
              label: 'TIME',
              primary: formatDuration(remainingSeconds.toDouble()),
              secondary: '',
            ),
            _TopStatColumn(
              label: 'DISTANCE',
              primary: formatDistance(remainingMeters),
              secondary: '',
            ),
          ],
        ),
      ),
    );
  }
}

class _TopStatColumn extends StatelessWidget {
  final String label;
  final String primary;
  final String secondary;

  const _TopStatColumn({
    required this.label,
    required this.primary,
    required this.secondary,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppTheme.primaryBlue,
            fontSize: 11,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          primary,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        if (secondary.isNotEmpty)
          Text(
            secondary,
            style: TextStyle(
              color: Colors.white.withOpacity(0.6),
              fontSize: 12,
            ),
          ),
      ],
    );
  }
}

class _CenterAlertsAndSpeeds extends ConsumerWidget {
  final LocationData location;

  const _CenterAlertsAndSpeeds({required this.location});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final navState = ref.watch(navigationProvider);
    final hasRoute = navState.route != null && navState.destination != null;
    final camerasAsync = hasRoute
        ? ref.watch(allCamerasProvider)
        : ref.watch(nearbyCamerasProvider(location));

    final speedLimitAsync = ref.watch(currentSpeedLimitProvider(location));

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Left: camera alert / banner
          Expanded(
            child: camerasAsync.when(
              data: (cameras) {
                if (cameras.isEmpty) {
                  return const SizedBox.shrink();
                }

                final filtered = (hasRoute && navState.route != null)
                    ? cameras.where((c) {
                        return isPointNearRoute(
                          pointLat: c.latitude,
                          pointLon: c.longitude,
                          routePoints: navState.route!.polylinePoints,
                          bufferMeters: 100.0,
                        );
                      }).toList()
                    : cameras.toList();

                if (filtered.isEmpty) {
                  return const SizedBox.shrink();
                }

                final withDistance = filtered
                    .map((c) {
                      final dist = Geolocator.distanceBetween(
                        location.latitude,
                        location.longitude,
                        c.latitude,
                        c.longitude,
                      );
                      return c.copyWith(distance: dist);
                    })
                    .toList()
                  ..sort((a, b) => (a.distance ?? double.infinity)
                      .compareTo(b.distance ?? double.infinity));

                final closest = withDistance.first;
                final closestDist = closest.distance ?? double.infinity;

                if (closestDist <= 1000) {
                  return Align(
                    alignment: Alignment.topLeft,
                    child: SpeedCameraAlert(
                      camera: closest,
                      currentSpeed: location.speed,
                    ),
                  );
                }

                if (hasRoute && navState.destination != null) {
                  final routeKey =
                      '${navState.destination!.latitude.toStringAsFixed(5)},${navState.destination!.longitude.toStringAsFixed(5)}';
                  return Align(
                    alignment: Alignment.topLeft,
                    child: SpeedCameraAheadBanner(
                      count: withDistance.length,
                      nextDistanceMeters: closestDist,
                      routeKey: routeKey,
                    ),
                  );
                }

                return const SizedBox.shrink();
              },
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
              ),
          ),
          const SizedBox(width: 16),
          // Right: speed + limit cards
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              _SpeedCard(
                label: 'KM/H',
                value: _formatSpeed(location.speed),
                highlight: true,
              ),
              const SizedBox(height: 12),
              speedLimitAsync.when(
                data: (limit) {
                  if (limit == null) {
                    return const SizedBox.shrink();
                  }
                  return _SpeedCard(
                    label: 'LIMIT',
                    value: limit.toString(),
                    highlight: false,
                  );
                },
                loading: () => const SizedBox.shrink(),
                error: (_, __) => const SizedBox.shrink(),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatSpeed(double? speed) {
    if (speed == null || speed < 0) return '0';
    final kmh = (speed * 3.6).round();
    return kmh.toString();
  }
}

class _SpeedCard extends StatelessWidget {
  final String label;
  final String value;
  final bool highlight;

  const _SpeedCard({
    required this.label,
    required this.value,
    required this.highlight,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 88,
      height: 88,
      decoration: BoxDecoration(
        color: highlight
            ? Colors.black.withOpacity(0.8)
            : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: highlight ? Colors.white.withOpacity(0.18) : Colors.red,
          width: highlight ? 1.2 : 3,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.45),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            value,
            style: TextStyle(
              color: highlight ? Colors.white : Colors.black,
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: highlight
                  ? Colors.white.withOpacity(0.7)
                  : Colors.black.withOpacity(0.6),
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

