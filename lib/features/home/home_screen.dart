import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../core/providers/location_provider.dart';
import '../../core/providers/navigation_provider.dart';
import '../../core/providers/speed_camera_provider.dart';
import '../../core/models/location_data.dart';
import '../../core/models/route_data.dart' as nav;
import '../../core/utils/map_helpers.dart';
import '../../core/providers/ui_provider.dart';
import '../speed_camera/speed_camera_alert.dart';
import 'widgets/speed_banner.dart';
import 'widgets/destination_info_card.dart';
import 'widgets/menu_drawer.dart';
import 'widgets/home_top_bar.dart';
import 'widgets/navigation_bottom_panel.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  GoogleMapController? _mapController;
  bool _hasCenteredOnLocation = false;
  BitmapDescriptor? _blueCircleIcon;

  @override
  void initState() {
    super.initState();
    _requestLocationPermission();
    _loadBlueCircleIcon();
  }

  Future<void> _loadBlueCircleIcon() async {
    final icon = await createBlueCircleMarker();
    setState(() {
      _blueCircleIcon = icon;
    });
  }

  Future<void> _requestLocationPermission() async {
    final hasPermission = await ref.read(locationPermissionProvider.future);
    if (hasPermission) {
      ref.read(locationServiceProvider).startLocationUpdates();
    }
  }

  void _onMapCreated(GoogleMapController controller) {
    _mapController = controller;
  }

  void _centerOnLocation(LatLng location) {
    _mapController?.animateCamera(
      CameraUpdate.newLatLngZoom(location, 15.0),
    );
  }

  void _fitToRoute(nav.RouteData route) {
    if (_mapController == null || route.polylinePoints.isEmpty) return;
    double? minLat, maxLat, minLng, maxLng;
    for (final p in route.polylinePoints) {
      minLat = minLat == null ? p.latitude : (p.latitude < minLat ? p.latitude : minLat);
      maxLat = maxLat == null ? p.latitude : (p.latitude > maxLat ? p.latitude : maxLat);
      minLng = minLng == null ? p.longitude : (p.longitude < minLng ? p.longitude : minLng);
      maxLng = maxLng == null ? p.longitude : (p.longitude > maxLng ? p.longitude : maxLng);
    }
    final bounds = LatLngBounds(
      southwest: LatLng(minLat!, minLng!),
      northeast: LatLng(maxLat!, maxLng!),
    );
    
    // Calculate route distance to determine zoom level
    final routeDistance = route.distance;
    // For far destinations (> 10km), use larger padding to zoom out
    // For normal navigation mode, use smaller padding to zoom in closer
    final padding = routeDistance > 10000 ? 100.0 : 50.0;
    
    _mapController!.animateCamera(CameraUpdate.newLatLngBounds(bounds, padding));
  }

  void _updateMapWithLocation(LocationData location) {
    final latLng = LatLng(location.latitude, location.longitude);

    // Center on location only once when first location is received
    if (!_hasCenteredOnLocation && _mapController != null) {
      _centerOnLocation(latLng);
      _hasCenteredOnLocation = true;
    }
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      drawer: const MenuDrawer(),
      body: _buildMapTab(),
    );
  }

  Widget _buildMapTab() {
    final locationAsync = ref.watch(locationProvider);
    final navigationState = ref.watch(navigationProvider);
    final mapStyle = ref.watch(mapStylePreferenceProvider);

    // Only drive camera changes; avoid setState-heavy loops on every tick.
    locationAsync.whenData((location) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _updateMapWithLocation(location);
        }
      });
    });

    // When route changes, adjust camera:
    // - If destination is far, zoom out to fit
    // - If normal navigation mode, keep it relatively close (handled by fit bounds + padding)
    if (navigationState.route != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _fitToRoute(navigationState.route!);
      });
    }

    return Stack(
      children: [
          // Map is driven by provider state to reduce jank.
          locationAsync.when(
            data: (location) {
              final hasRoute = navigationState.route != null && navigationState.destination != null;
              final camerasAsync = hasRoute ? ref.watch(allCamerasProvider) : ref.watch(nearbyCamerasProvider(location));

              final markers = <Marker>{
                Marker(
                  markerId: const MarkerId('current_location'),
                  position: LatLng(location.latitude, location.longitude),
                  icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
                ),
                if (navigationState.destination != null)
                  Marker(
                    markerId: const MarkerId('destination'),
                    position: LatLng(
                      navigationState.destination!.latitude,
                      navigationState.destination!.longitude,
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
                            routePoints: navigationState.route!.polylinePoints,
                            bufferMeters: 100.0,
                          );
                        }).toList()
                      : cameras;

                  return list
                      .map(
                        (c) => Marker(
                          markerId: MarkerId('camera_${c.id}'),
                          position: LatLng(c.latitude, c.longitude),
                          icon: _blueCircleIcon ?? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue),
                          infoWindow: InfoWindow(
                            title: 'Speed Camera',
                            snippet: 'Limit: ${c.speedLimit.round()} km/h',
                          ),
                        ),
                      )
                      .toSet();
                },
                orElse: () => <Marker>{},
              );

              final polylines = <Polyline>{
                if (navigationState.route != null)
                  Polyline(
                    polylineId: const PolylineId('route'),
                    points: navigationState.route!.polylinePoints,
                    color: Colors.blue,
                    width: 5,
                  ),
              };

              return GoogleMap(
                onMapCreated: _onMapCreated,
                initialCameraPosition: CameraPosition(
                  target: LatLng(location.latitude, location.longitude),
                  zoom: 15.0,
                ),
                myLocationEnabled: true,
                myLocationButtonEnabled: false,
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

          // Top bar as a single row => menu becomes reliably clickable.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: HomeTopBar(
              onMenuPressed: () => _scaffoldKey.currentState?.openDrawer(),
              onRecenterPressed: () {
                final loc = ref.read(locationProvider).valueOrNull;
                if (loc == null) return;
                _centerOnLocation(LatLng(loc.latitude, loc.longitude));
              },
            ),
          ),


          // Speed camera alerts - positioned above bottom panel
          Positioned(
            bottom: 140, // Higher to avoid being hidden by NavigationBottomPanel
            left: 0,
            right: 0,
            child: locationAsync.when(
              data: (location) {
                final hasRoute = navigationState.route != null && navigationState.destination != null;
                final camerasAsync = hasRoute ? ref.watch(allCamerasProvider) : ref.watch(nearbyCamerasProvider(location));
                final navState = ref.watch(navigationProvider);
                return camerasAsync.when(
                  data: (cameras) {
                    if (cameras.isEmpty) return const SizedBox.shrink();

                    // If we have a route, only consider cameras close to the route.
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

                    if (filtered.isEmpty) return const SizedBox.shrink();

                    // Compute distance from current location for sorting / alerting.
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
                      ..sort((a, b) => (a.distance ?? double.infinity).compareTo(b.distance ?? double.infinity));

                    final closest = withDistance.first;
                    final closestDist = closest.distance ?? double.infinity;

                    // If a camera is nearby (<= 1km), show the full alert.
                    if (closestDist <= 1000) {
                      return SpeedCameraAlert(
                        camera: closest,
                        currentSpeed: location.speed,
                      );
                    }

                    // Otherwise (route mode), show a simple "ahead" banner if there are cameras on the route.
                    if (hasRoute && navState.destination != null) {
                      final routeKey =
                          '${navState.destination!.latitude.toStringAsFixed(5)},${navState.destination!.longitude.toStringAsFixed(5)}';
                      return SpeedCameraAheadBanner(
                        count: withDistance.length,
                        nextDistanceMeters: closestDist,
                        routeKey: routeKey,
                      );
                    }

                    return const SizedBox.shrink();
                  },
                  loading: () {
                    // Optional: show loading indicator for debugging
                    // return Container(
                    //   margin: const EdgeInsets.all(16),
                    //   padding: const EdgeInsets.all(8),
                    //   decoration: BoxDecoration(
                    //     color: Colors.blue.withOpacity(0.7),
                    //     borderRadius: BorderRadius.circular(8),
                    //   ),
                    //   child: const Text('Loading cameras...', style: TextStyle(color: Colors.white)),
                    // );
                    return const SizedBox.shrink();
                  },
                  error: (error, stack) {
                    // Debug: show error in console
                    print('ERROR loading cameras: $error');
                    // Optional: show error indicator for debugging
                    // return Container(
                    //   margin: const EdgeInsets.all(16),
                    //   padding: const EdgeInsets.all(8),
                    //   decoration: BoxDecoration(
                    //     color: Colors.red.withOpacity(0.7),
                    //     borderRadius: BorderRadius.circular(8),
                    //   ),
                    //   child: Text('Error: $error', style: const TextStyle(color: Colors.white)),
                    // );
                    return const SizedBox.shrink();
                  },
                );
              },
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
            ),
          ),
          // Speed banner at bottom-right
        Positioned(
          bottom: 80,
          right: 16,
          child: locationAsync.when(
            data: (location) => SpeedBanner(speed: location.speed),
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
          ),
        ),
        // Compact bottom panel that opens bottom sheet on tap
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: const NavigationBottomPanel(),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _mapController?.dispose();
    super.dispose();
  }
}
