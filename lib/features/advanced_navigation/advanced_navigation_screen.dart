import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:camera/camera.dart';
import 'package:geolocator/geolocator.dart';
import '../../core/providers/location_provider.dart';
import '../../core/providers/navigation_provider.dart';
import '../../core/providers/speed_camera_provider.dart';
import '../../core/providers/hazard_provider.dart';
import '../../core/services/hazard_detection_service.dart';
import '../../core/providers/night_mode_provider.dart';
import '../../core/models/location_data.dart';
import '../../core/models/hazard_detection.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/map_helpers.dart';
import '../speed_camera/speed_camera_alert.dart';
import 'widgets/mini_map_overlay.dart';
import 'widgets/camera_preview_widget.dart';

class AdvancedNavigationScreen extends ConsumerStatefulWidget {
  const AdvancedNavigationScreen({super.key});

  @override
  ConsumerState<AdvancedNavigationScreen> createState() => _AdvancedNavigationScreenState();
}

class _AdvancedNavigationScreenState extends ConsumerState<AdvancedNavigationScreen> {
  CameraController? _cameraController;
  List<CameraDescription>? _cameras;
  bool _isCameraInitialized = false;
  bool _isSendingFrame = false;
  Duration _frameInterval = const Duration(milliseconds: 800);
  DateTime? _lastFrameSentAt;

  @override
  void initState() {
    super.initState();
    _initializeCamera();
    // Delay provider modification to avoid Riverpod error
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(navigationProvider.notifier).startNavigation();
      }
    });
  }

  Future<void> _initializeCamera() async {
    try {
      _cameras = await availableCameras();
      if (_cameras != null && _cameras!.isNotEmpty) {
        _cameraController = CameraController(
          _cameras![0],
          ResolutionPreset.high,
          enableAudio: false,
        );

        await _cameraController!.initialize();

        // Start low-FPS frame capture for backend hazard detection
        _startFrameCapture();
        if (mounted) {
          setState(() {
            _isCameraInitialized = true;
          });
        }
      }
    } catch (e) {
      print('Error initializing camera: $e');
    }
  }

  @override
  void dispose() {
    _stopFrameCapture();
    _cameraController?.dispose();
    ref.read(navigationProvider.notifier).stopNavigation();
    super.dispose();
  }

  void _startFrameCapture() {
    _lastFrameSentAt = DateTime.now();
  }

  void _stopFrameCapture() {
    _isSendingFrame = false;
  }

  Future<void> _captureAndSendFrame() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) return;
    if (_isSendingFrame) return;

    final now = DateTime.now();
    if (_lastFrameSentAt != null &&
        now.difference(_lastFrameSentAt!) < _frameInterval) {
      return;
    }
    _lastFrameSentAt = now;
    _isSendingFrame = true;

    try {
      final picture = await _cameraController!.takePicture();
      final bytes = await picture.readAsBytes();

      final service = HazardDetectionService();
      final hazards = await service.detectHazardsFromFrame(bytes);

      if (mounted) {
        ref.read(hazardsProvider.notifier).setHazards(hazards);
      }
    } catch (e) {
      print('Error capturing/sending frame: $e');
    } finally {
      _isSendingFrame = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final nightMode = ref.watch(nightModeProvider);
    final locationAsync = ref.watch(locationProvider);
    final hazards = ref.watch(hazardsProvider);
    final navState = ref.watch(navigationProvider);

    return Theme(
      data: nightMode ? AppTheme.nightTheme : Theme.of(context),
      child: Scaffold(
        backgroundColor: nightMode ? AppTheme.nightBackground : Colors.black,
        body: locationAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => const Center(child: Text('Location error', style: TextStyle(color: Colors.white))),
          data: (location) {
            return Stack(
              children: [
                // Camera preview or dark background
                if (!nightMode && _isCameraInitialized && _cameraController != null)
                  GestureDetector(
                    onTap: () {},
                    child: CameraPreviewWidget(
                      controller: _cameraController!,
                      onFrameTick: _captureAndSendFrame,
                    ),
                  )
                else
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          const Color(0xFF0B0E14),
                          Colors.black.withOpacity(0.9),
                        ],
                      ),
                    ),
                  ),

                // Mini map overlay (top-right)
                const Positioned(
                  top: 50,
                  right: 16,
                  child: MiniMapOverlay(),
                ),

                // Exit button (top-left)
                Positioned(
                  top: 50,
                  left: 16,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.6),
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ),

                // Hazard badge or night mode toggle (below exit button)
                Positioned(
                  top: 110,
                  left: 16,
                  child: hazards.isNotEmpty
                      ? _buildHazardChip(hazards.first)
                      : _buildNightModeToggle(),
                ),

                // Nearest speed camera card (center-bottom)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 140,
                  child: _buildSpeedCameraPrimaryCard(location, navState),
                ),

                // Bottom HUD: speed + GPS lock + action buttons
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 32,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildSpeedHud(location),
                      Row(
                        children: [
                          _roundIcon(
                            icon: Icons.near_me,
                            onTap: () => Navigator.of(context).pop(),
                          ),
                          const SizedBox(width: 12),
                          _roundIcon(
                            icon: Icons.videocam,
                            onTap: () {},
                            activeColor: AppTheme.primaryBlue,
                          ),
                          const SizedBox(width: 12),
                          _roundIcon(
                            icon: Icons.more_horiz,
                            onTap: () {},
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildHazardChip(HazardDetection hazard) {
    final title = hazard.description ?? hazard.type.name;
    final distance = hazard.distance;
    final distanceText = distance == null
        ? ''
        : distance >= 1000
            ? '${(distance / 1000).toStringAsFixed(1)} km ahead'
            : '${distance.round()} m ahead';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.75),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.orangeAccent.withOpacity(0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 18),
              SizedBox(width: 6),
              Text('HAZARD DETECTED', style: TextStyle(color: Colors.orange, fontWeight: FontWeight.w700, fontSize: 12)),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            title,
            style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
          ),
          if (distanceText.isNotEmpty)
            Text(
              distanceText,
              style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 13),
            ),
        ],
      ),
    );
  }

  Widget _buildSpeedHud(LocationData location) {
    final speed = (location.speed ?? 0) * 3.6;
    final speedText = speed < 1 ? '0' : speed.round().toString();
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.8),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white.withOpacity(0.12)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(Icons.gps_fixed, color: Colors.greenAccent, size: 14),
                  const SizedBox(width: 6),
                  Text('GPS LOCKED', style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 12, fontWeight: FontWeight.w600)),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '$speedText KM/H',
                style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _roundIcon({required IconData icon, required VoidCallback onTap, Color? activeColor}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: activeColor ?? Colors.black.withOpacity(0.7),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withOpacity(0.15)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.4),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Icon(icon, color: Colors.white),
      ),
    );
  }

  Widget _buildSpeedCameraPrimaryCard(LocationData location, NavigationState navState) {
    final hasRoute = navState.route != null && navState.destination != null;
    final camerasAsync = hasRoute ? ref.watch(allCamerasProvider) : ref.watch(nearbyCamerasProvider(location));

    return camerasAsync.when(
      data: (cameras) {
        if (cameras.isEmpty) return const SizedBox.shrink();

        final filtered = (hasRoute && navState.route != null)
            ? cameras.where((c) {
                return isPointNearRoute(
                  pointLat: c.latitude,
                  pointLon: c.longitude,
                  routePoints: navState.route!.polylinePoints,
                  bufferMeters: 120.0,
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

        final closest = withDistance.first;
        final distText = closest.distance == null
            ? ''
            : closest.distance! >= 1000
                ? '${(closest.distance! / 1000).toStringAsFixed(1)} km'
                : '${closest.distance!.round()} m';

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.85),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white.withOpacity(0.1)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.4),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.camera_alt, color: Colors.white, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Speed Camera Ahead',
                      style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Limit: ${closest.speedLimit.round()} km/h • High probability',
                      style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 14),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    distText,
                    style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const Text(
                    'DISTANCE',
                    style: TextStyle(color: Colors.white70, fontSize: 11, letterSpacing: 1.1, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ],
          ),
        );
      },
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
    );
  }

  Widget _buildSpeedCameraAlerts(LocationData location) {
    final currentSpeed = location.speed;
    final navState = ref.watch(navigationProvider);
    final hasRoute = navState.route != null && navState.destination != null;
    final camerasAsync = hasRoute ? ref.watch(allCamerasProvider) : ref.watch(nearbyCamerasProvider(location));

    return camerasAsync.when(
      data: (cameras) {
        if (cameras.isEmpty) return const SizedBox.shrink();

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

        if (closestDist <= 1000) {
          return SpeedCameraAlert(
            camera: closest,
            currentSpeed: currentSpeed,
          );
        }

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
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
    );
  }

  Widget _buildNightModeToggle() {
    final nightMode = ref.watch(nightModeProvider);
    return Container(
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.6),
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
      ),
      child: IconButton(
        icon: Icon(
          nightMode ? Icons.wb_sunny : Icons.nightlight_round,
          color: Colors.white,
          size: 24,
        ),
        onPressed: () {
          ref.read(nightModeProvider.notifier).toggle();
        },
      ),
    );
  }

  Widget _buildNightModeHazards() {
    // Mock DB-based hazards for night mode
    return Container(
      padding: const EdgeInsets.all(AppTheme.spacingM),
      decoration: BoxDecoration(
        color: AppTheme.nightSurface,
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        border: Border.all(
          color: AppTheme.nightAccent.withOpacity(0.5),
          width: 2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                Icons.storage,
                color: AppTheme.nightAccent,
                size: 20,
              ),
              const SizedBox(width: AppTheme.spacingS),
              Text(
                'DB Hazards',
                style: TextStyle(
                  color: AppTheme.nightTextPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.spacingS),
          _buildNightHazardItem('Road work ahead', '500m'),
          const SizedBox(height: AppTheme.spacingXS),
          _buildNightHazardItem('Speed bump', '200m'),
        ],
      ),
    );
  }

  Widget _buildNightHazardItem(String text, String distance) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: AppTheme.nightAccent,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: AppTheme.spacingS),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              color: AppTheme.nightTextPrimary,
              fontSize: 14,
            ),
          ),
        ),
        Text(
          distance,
          style: TextStyle(
            color: AppTheme.nightTextSecondary,
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}
