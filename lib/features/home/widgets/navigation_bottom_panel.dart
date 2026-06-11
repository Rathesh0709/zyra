import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:geocoding/geocoding.dart' as geocoding;

import '../../../core/providers/location_provider.dart';
import '../../../core/providers/navigation_provider.dart';
import '../../../core/providers/speed_limit_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/providers/ui_provider.dart';
import 'route_selection_bottom_sheet.dart';

/// Compact bottom panel that shows route info and opens bottom sheet on tap
class NavigationBottomPanel extends ConsumerStatefulWidget {
  const NavigationBottomPanel({super.key});

  @override
  ConsumerState<NavigationBottomPanel> createState() => _NavigationBottomPanelState();
}

class _NavigationBottomPanelState extends ConsumerState<NavigationBottomPanel> {
  String? _destinationName;
  bool _isLoadingName = false;
  String? _lastDestinationKey;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadDestinationName();
    });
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

  @override
  Widget build(BuildContext context) {
    final nav = ref.watch(navigationProvider);
    final route = nav.route;
    final locationAsync = ref.watch(locationProvider);
    final advancedMode = ref.watch(advancedModeProvider);

    if (nav.destination == null) {
      return const SizedBox.shrink();
    }

    // Load name when destination changes
    if (!_isLoadingName) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadDestinationName();
      });
    }

    // Get speed limit if navigating - watch the provider directly
    final speedLimitAsync = nav.isNavigating && locationAsync.hasValue
        ? ref.watch(currentSpeedLimitProvider(locationAsync.value!))
        : null;

    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(
          AppTheme.spacingM,
          0,
          AppTheme.spacingM,
          AppTheme.spacingM,
        ),
        padding: const EdgeInsets.all(AppTheme.spacingM),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.8),
          borderRadius: BorderRadius.circular(AppTheme.radiusXLarge),
          border: Border.all(color: Colors.white.withOpacity(0.12)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.45),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Destination name at the top
            Row(
              children: [
                const Icon(Icons.location_on, color: Colors.red, size: 20),
                const SizedBox(width: AppTheme.spacingS),
                Expanded(
                  child: Text(
                    _isLoadingName ? 'Loading...' : (_destinationName ?? 'Destination'),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  color: Colors.white70,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: () {
                    ref.read(navigationProvider.notifier).clearDestination();
                  },
                ),
              ],
            ),
            const SizedBox(height: AppTheme.spacingM),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(AppTheme.spacingS),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryBlue.withOpacity(0.16),
                    borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                  ),
                  child: const Icon(
                    Icons.route,
                    color: AppTheme.primaryBlue,
                    size: 22,
                  ),
                ),
                const SizedBox(width: AppTheme.spacingM),
                Expanded(
                  child: route == null
                      ? Text(
                          'Calculating route…',
                          style: Theme.of(context).textTheme.bodyMedium,
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'via best route',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: Colors.white70,
                                  ),
                            ),
                            const SizedBox(height: AppTheme.spacingXS),
                            Row(
                              children: [
                                Text(
                                  _formatDuration(route.duration),
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                                const SizedBox(width: AppTheme.spacingS),
                                const Text(
                                  '•',
                                  style: TextStyle(color: AppTheme.textSecondary),
                                ),
                                const SizedBox(width: AppTheme.spacingS),
                                Text(
                                  _formatDistance(route.distance),
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                              ],
                            ),
                          ],
                        ),
                ),
                if (nav.isNavigating && speedLimitAsync != null)
                  speedLimitAsync.when(
                    data: (speedLimit) {
                      if (speedLimit == null) return const SizedBox.shrink();
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppTheme.spacingS,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                        ),
                        child: Text(
                          '$speedLimit km/h',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      );
                    },
                    loading: () => const SizedBox.shrink(),
                    error: (_, __) => const SizedBox.shrink(),
                  ),
              ],
            ),
            const SizedBox(height: AppTheme.spacingM),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: SizedBox(
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: route == null
                          ? null
                          : () {
                              ref.read(navigationProvider.notifier).startNavigation();
                              final useAdvanced = ref.read(advancedModeProvider);
                              if (useAdvanced) {
                                context.push('/advanced-navigation');
                              } else {
                                context.push('/active-navigation');
                              }
                            },
                      icon: const Icon(Icons.navigation),
                      label: const Text(
                        'START',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryBlue,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppTheme.spacingM),
                SizedBox(
                  height: 52,
                  child: OutlinedButton(
                    onPressed: () {
                      showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (context) => const RouteSelectionBottomSheet(),
                      );
                    },
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: Colors.white.withOpacity(0.18)),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
                      ),
                    ),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: AppTheme.spacingM),
                      child: Text(
                        'Routes',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTheme.spacingS),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Mode',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.white70,
                        fontWeight: FontWeight.w500,
                      ),
                ),
                Row(
                  children: [
                    Text(
                      advancedMode ? 'Advanced (Camera)' : 'Active (3D map)',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const SizedBox(width: AppTheme.spacingXS),
                    Switch(
                      value: advancedMode,
                      activeColor: AppTheme.primaryBlue,
                      onChanged: (value) {
                        ref.read(advancedModeProvider.notifier).state = value;
                      },
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatDistance(double distance) {
    if (distance < 1000) return '${distance.round()} m';
    return '${(distance / 1000).toStringAsFixed(1)} km';
  }

  String _formatDuration(double durationSeconds) {
    final minutes = (durationSeconds / 60).round();
    if (minutes < 60) return '$minutes min';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return '${h}h ${m}m';
  }
}

