import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../../core/providers/speed_camera_provider.dart';
import '../../../core/models/location_data.dart';
import '../../../core/models/speed_camera.dart';
import '../../../core/utils/map_helpers.dart';

class SpeedCameraList extends ConsumerWidget {
  final LocationData location;
  final List<LatLng>? routePoints;

  const SpeedCameraList({
    super.key,
    required this.location,
    this.routePoints,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasRoute = routePoints != null && routePoints!.isNotEmpty;
    final camerasAsync = hasRoute ? ref.watch(allCamerasProvider) : ref.watch(nearbyCamerasProvider(location));

    return camerasAsync.when(
      data: (cameras) {
        final filtered = hasRoute
            ? cameras.where((c) {
                return isPointNearRoute(
                  pointLat: c.latitude,
                  pointLon: c.longitude,
                  routePoints: routePoints!,
                  bufferMeters: 100.0,
                );
              }).toList()
            : cameras.toList();

        if (filtered.isEmpty) return const SizedBox.shrink();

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

        return DraggableScrollableSheet(
          initialChildSize: 0.4,
          minChildSize: 0.2,
          maxChildSize: 0.8,
          builder: (context, scrollController) {
            return Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(20),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black26,
                    blurRadius: 10,
                    offset: Offset(0, -2),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 8),
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      hasRoute ? 'Speed Cameras on Route (${withDistance.length})' : 'Nearby Speed Cameras (${withDistance.length})',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Expanded(
                    child: ListView.builder(
                      controller: scrollController,
                      itemCount: withDistance.length,
                      itemBuilder: (context, index) {
                        final camera = withDistance[index];
                        return _SpeedCameraListItem(camera: camera);
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
    );
  }
}

class _SpeedCameraListItem extends StatelessWidget {
  final SpeedCamera camera;

  const _SpeedCameraListItem({required this.camera});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: const Icon(Icons.camera_alt, color: Colors.orange),
      title: Text(
        camera.description ?? 'Speed Camera',
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
      subtitle: Text(
        'Limit: ${camera.speedLimit.round()} km/h',
      ),
      trailing: camera.distance != null
          ? Text(
              '${camera.distance!.round()}m',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.orange,
              ),
            )
          : null,
    );
  }
}
