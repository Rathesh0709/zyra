import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/speed_camera.dart';
import '../../core/services/audio_service.dart';

final audioServiceProvider = Provider<AudioService>((ref) {
  final service = AudioService();
  ref.onDispose(() => service.dispose());
  return service;
});

class SpeedCameraAlert extends ConsumerStatefulWidget {
  final SpeedCamera camera;
  final double? currentSpeed;

  const SpeedCameraAlert({
    super.key,
    required this.camera,
    this.currentSpeed,
  });

  @override
  ConsumerState<SpeedCameraAlert> createState() => _SpeedCameraAlertState();
}

class _SpeedCameraAlertState extends ConsumerState<SpeedCameraAlert> {
  bool _hasPlayedSound = false;
  bool _isDismissed = false;

  /// Show alert for any camera within 1 km; play sound when over limit and close (< 300 m).
  static const double _showWithinMeters = 1000;
  static const double _soundWithinMeters = 300;

  @override
  void didUpdateWidget(covariant SpeedCameraAlert oldWidget) {
    super.didUpdateWidget(oldWidget);
    // If the closest camera changed, show alerts again.
    if (oldWidget.camera.id != widget.camera.id) {
      _isDismissed = false;
      _hasPlayedSound = false;
    }
    _maybePlayOverLimitSound();
  }

  @override
  void initState() {
    super.initState();
    _maybePlayOverLimitSound();
  }

  bool get _isOverSpeedLimit {
    if (widget.currentSpeed == null) return false;
    final speedKmh = widget.currentSpeed! * 3.6;
    return speedKmh > widget.camera.speedLimit;
  }

  Future<void> _maybePlayOverLimitSound() async {
    final distance = widget.camera.distance;
    if (_hasPlayedSound || distance == null || distance > _soundWithinMeters) return;
    if (!_isOverSpeedLimit) return;
    _hasPlayedSound = true;
    try {
      final audioService = ref.read(audioServiceProvider);
      await audioService.playAlertSound();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final distance = widget.camera.distance;
    if (_isDismissed) return const SizedBox.shrink();
    // Show alert if distance is within 1km, or if distance is null but camera exists (fallback)
    if (distance != null && distance > _showWithinMeters) {
      return const SizedBox.shrink();
    }
    // If distance is null, log for debugging but still show (shouldn't happen)
    if (distance == null) {
      print('WARNING: Camera ${widget.camera.id} has null distance');
    }

    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _isOverSpeedLimit ? Colors.red : Colors.orange,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(
            Icons.camera_alt,
            color: Colors.white,
            size: 32,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _isOverSpeedLimit ? 'Speed camera nearby — slow down!' : 'Speed camera nearby',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${distance?.round() ?? 0} m • Limit: ${widget.camera.speedLimit.round()} km/h',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                  ),
                ),
                if (_isOverSpeedLimit)
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: Text(
                      '⚠️ Slow down!',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            onPressed: () {
              setState(() {
                _isDismissed = true;
              });
            },
            icon: const Icon(Icons.close, color: Colors.white),
            tooltip: 'Dismiss',
          ),
        ],
      ),
    );
  }
}

/// Banner shown during route navigation when there are cameras on the route,
/// but no nearby (<=1km) camera to trigger the full alert.
class SpeedCameraAheadBanner extends StatefulWidget {
  final int count;
  final double? nextDistanceMeters;
  final String routeKey;

  const SpeedCameraAheadBanner({
    super.key,
    required this.count,
    required this.routeKey,
    this.nextDistanceMeters,
  });

  @override
  State<SpeedCameraAheadBanner> createState() => _SpeedCameraAheadBannerState();
}

class _SpeedCameraAheadBannerState extends State<SpeedCameraAheadBanner> {
  bool _isDismissed = false;

  @override
  void didUpdateWidget(covariant SpeedCameraAheadBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.routeKey != widget.routeKey) {
      _isDismissed = false;
    }
  }

  String _formatDistance(double meters) {
    if (meters >= 1000) {
      final km = meters / 1000.0;
      return '${km.toStringAsFixed(km >= 10 ? 0 : 1)} km';
    }
    return '${meters.round()} m';
  }

  @override
  Widget build(BuildContext context) {
    if (_isDismissed) return const SizedBox.shrink();

    final nextText =
        widget.nextDistanceMeters == null ? '' : ' • Next: ${_formatDistance(widget.nextDistanceMeters!)}';

    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.orange,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.25),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.camera_alt, color: Colors.white),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Speed camera nearby (${widget.count})$nextText',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          IconButton(
            onPressed: () => setState(() => _isDismissed = true),
            icon: const Icon(Icons.close, color: Colors.white),
            tooltip: 'Dismiss',
          ),
        ],
      ),
    );
  }
}
