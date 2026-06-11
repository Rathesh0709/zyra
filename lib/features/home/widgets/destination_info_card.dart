import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geocoding/geocoding.dart' as geocoding;
import '../../../core/providers/navigation_provider.dart';

class DestinationInfoCard extends ConsumerStatefulWidget {
  const DestinationInfoCard({super.key});

  @override
  ConsumerState<DestinationInfoCard> createState() => _DestinationInfoCardState();
}

class _DestinationInfoCardState extends ConsumerState<DestinationInfoCard> {
  String? _destinationName;
  bool _isLoadingName = false;
  String? _lastDestinationKey;

  @override
  void initState() {
    super.initState();
    _loadDestinationName();
  }

  Future<void> _loadDestinationName() async {
    final navigationState = ref.read(navigationProvider);
    final destination = navigationState.destination;
    
    if (destination != null) {
      final key = '${destination.latitude.toStringAsFixed(5)},${destination.longitude.toStringAsFixed(5)}';
      if (_lastDestinationKey == key && _destinationName != null) {
        return;
      }
      _lastDestinationKey = key;
      _destinationName = null;
      setState(() {
        _isLoadingName = true;
      });

      try {
        List<geocoding.Placemark> placemarks = await geocoding.placemarkFromCoordinates(
          destination.latitude,
          destination.longitude,
        );

        if (placemarks.isNotEmpty) {
          final place = placemarks.first;
          final name = place.name ?? place.street ?? place.locality ?? 'Unknown Location';
          if (mounted) {
            setState(() {
              _destinationName = name;
              _isLoadingName = false;
            });
          }
        }
      } catch (e) {
        if (mounted) {
          setState(() {
            _destinationName = 'Unknown Location';
            _isLoadingName = false;
          });
        }
      }
    }
  }

  String _formatDistance(double distance) {
    if (distance < 1000) {
      return '${distance.round()} m';
    } else {
      return '${(distance / 1000).toStringAsFixed(1)} km';
    }
  }

  String _formatDuration(double duration) {
    final hours = (duration / 3600).floor();
    final minutes = ((duration % 3600) / 60).floor();
    
    if (hours > 0) {
      return '${hours}h ${minutes}m';
    } else {
      return '${minutes}m';
    }
  }

  @override
  Widget build(BuildContext context) {
    final navigationState = ref.watch(navigationProvider);
    final destination = navigationState.destination;
    final route = navigationState.route;

    if (destination == null) {
      return const SizedBox.shrink();
    }

    // Load name when destination changes (post-frame, avoids build-time work).
    if (!_isLoadingName) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadDestinationName();
      });
    }

    return Container(
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.location_on, color: Colors.red, size: 24),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _isLoadingName ? 'Loading...' : (_destinationName ?? 'Destination'),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 20),
                color: Colors.grey,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () {
                  ref.read(navigationProvider.notifier).clearDestination();
                },
              ),
            ],
          ),
          if (route != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.straighten, color: Colors.blue, size: 20),
                const SizedBox(width: 8),
                Text(
                  _formatDistance(route.distance),
                  style: const TextStyle(fontSize: 14),
                ),
                const SizedBox(width: 16),
                const Icon(Icons.access_time, color: Colors.orange, size: 20),
                const SizedBox(width: 8),
                Text(
                  _formatDuration(route.duration),
                  style: const TextStyle(fontSize: 14),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
