import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../core/providers/location_provider.dart';
import '../../core/providers/speed_camera_provider.dart';
import '../../core/providers/speed_limit_provider.dart';
import '../../core/models/location_data.dart';
import '../../core/models/speed_camera.dart';
import '../../core/services/auth_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/map_helpers.dart';
import 'add_camera_dialog.dart';

class SpeedCameraLocationsScreen extends ConsumerStatefulWidget {
  const SpeedCameraLocationsScreen({super.key});

  @override
  ConsumerState<SpeedCameraLocationsScreen> createState() => _SpeedCameraLocationsScreenState();
}

class _SpeedCameraLocationsScreenState extends ConsumerState<SpeedCameraLocationsScreen> {
  GoogleMapController? _mapController;
  bool _hasCentered = false;
  BitmapDescriptor? _blueCircleIcon;
  final Map<int, BitmapDescriptor> _cameraIconsByLimit = {};
  final AuthService _authService = AuthService();
  bool _showMyCameras = false; // Track bottom sheet visibility
  String _selectedChip = 'Speed Cameras'; // Track selected chip: 'Speed Cameras' or 'Speed Limits'

  @override
  void initState() {
    super.initState();
    _loadBlueCircleIcon();
  }

  Future<void> _loadBlueCircleIcon() async {
    final icon = await createBlueCircleMarker();
    setState(() {
      _blueCircleIcon = icon;
    });
  }

  Future<BitmapDescriptor?> _getCameraIcon(int limit) async {
    if (_cameraIconsByLimit.containsKey(limit)) return _cameraIconsByLimit[limit];
    final icon = await createCameraLimitMarker(limit);
    if (mounted) {
      setState(() {
        _cameraIconsByLimit[limit] = icon;
      });
    }
    return icon;
  }

  void _onMapCreated(GoogleMapController controller) {
    _mapController = controller;
  }

  void _centerOnLocation(LocationData location) {
    if (!_hasCentered && _mapController != null) {
      _mapController!.animateCamera(
        CameraUpdate.newLatLngZoom(
          LatLng(location.latitude, location.longitude),
          12.0,
        ),
      );
      _hasCentered = true;
    }
  }

  Future<void> _showAddCameraDialog() async {
    final locationAsync = ref.read(locationProvider);
    final location = await locationAsync.when(
      data: (loc) => loc,
      loading: () => null,
      error: (_, __) => null,
    );

    // Use current location if available, otherwise Chennai center; user can change via Current / Pick on map
    final initialLat = location?.latitude ?? 13.0827;
    final initialLon = location?.longitude ?? 80.2707;

    if (location == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Location unknown. Use "Current" or "Pick on map" in the dialog.'),
          backgroundColor: Colors.orange,
        ),
      );
    }

    final result = await showDialog<SpeedCamera>(
      context: context,
      builder: (context) => AddCameraDialog(
        initialLatitude: initialLat,
        initialLongitude: initialLon,
      ),
    );

    if (result != null) {
      // Refresh the cameras list
      ref.invalidate(allCamerasProvider);
      // Also refresh nearby cameras used by Home/Navigation alerts.
      ref.invalidate(nearbyCamerasProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Speed camera added successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  Future<void> _showMyCamerasSheet() async {
    final token = await _authService.getToken();
    if (token == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please log in to manage your cameras')),
      );
      return;
    }
    final all = await ref.read(allCamerasProvider.future);
    final myCameras = all.where((c) => c.reportedByUserId == token).toList();
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.5,
        minChildSize: 0.3,
        maxChildSize: 0.9,
        expand: false,
        builder: (context, scrollController) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(AppTheme.spacingM),
                child: Text(
                  'Cameras you added (${myCameras.length})',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: myCameras.isEmpty
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(AppTheme.spacingL),
                          child: Text(
                            'You haven\'t added any speed cameras yet. Use "Add Camera" to add one.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    : ListView.builder(
                        controller: scrollController,
                        itemCount: myCameras.length,
                        itemBuilder: (context, index) {
                          final camera = myCameras[index];
                          return ListTile(
                            leading: const Icon(Icons.camera_alt, color: AppTheme.primaryBlue),
                            title: Text(
                              'Limit ${camera.speedLimit.round()} km/h',
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(
                              '${camera.latitude.toStringAsFixed(4)}, ${camera.longitude.toStringAsFixed(4)}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline, color: AppTheme.errorRed),
                              tooltip: 'Delete this camera',
                              onPressed: () => _confirmDeleteCamera(context, camera, scrollController),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmDeleteCamera(
    BuildContext sheetContext,
    SpeedCamera camera,
    ScrollController scrollController,
  ) async {
    final confirmed = await showDialog<bool>(
      context: sheetContext,
      builder: (context) => AlertDialog(
        title: const Text('Delete speed camera?'),
        content: Text(
          'This will remove the camera at limit ${camera.speedLimit.round()} km/h. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppTheme.errorRed),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final service = ref.read(speedCameraServiceProvider);
      await service.deleteCamera(camera.id);
      if (!mounted) return;
      Navigator.of(sheetContext).pop(); // close bottom sheet
      ref.invalidate(allCamerasProvider);
      ref.invalidate(nearbyCamerasProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Speed camera removed'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final locationAsync = ref.watch(locationProvider);
    
    final now = DateTime.now();
    final currentLocation = locationAsync.value ?? LocationData(
      latitude: 0, 
      longitude: 0,
      timestamp: now,
    );

    final camerasAsync = ref.watch(nearbyCamerasProvider(
      LocationData(
        latitude: currentLocation.latitude, 
        longitude: currentLocation.longitude,
        timestamp: now,
      ),
    ));
    final speedLimitsAsync = ref.watch(allSpeedLimitsProvider(
      LocationData(
        latitude: currentLocation.latitude, 
        longitude: currentLocation.longitude,
        timestamp: now,
      ),
    ));

    final activeAsync = _selectedChip == 'Speed Limits' ? speedLimitsAsync : camerasAsync;

    return Scaffold(
      body: locationAsync.when(
        data: (location) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _centerOnLocation(location);
          });
          return Stack(
            children: [
                  // Base map with camera markers
                  activeAsync.when(
                    data: (cameras) {
                      // Filter cameras based on selected chip
                      List<SpeedCamera> filteredCameras;
                      if (_selectedChip == 'Speed Limits') {
                         filteredCameras = cameras; // Show all speed limits from DB
                      } else {
                         // Show only user-reported cameras for 'Speed Cameras' chip
                         // (Assuming 'reportedByUserId != null' means user-reported)
                         filteredCameras = cameras.where((c) => c.reportedByUserId != null).toList(); 
                      }
                      
                      final markers = filteredCameras.map((camera) {
                        final limit = camera.speedLimit.round();
                        final icon = _cameraIconsByLimit[limit];
                        if (icon == null) {
                          _getCameraIcon(limit);
                        }
                        
                        // Different info window based on selected chip
                        final title = _selectedChip == 'Speed Cameras' ? 'Speed Camera' : 'Speed Limit';
                        final snippet = _selectedChip == 'Speed Cameras'
                            ? 'Limit: ${camera.speedLimit.round()} km/h${camera.description != null ? '\n${camera.description}' : ''}'
                            : '${camera.speedLimit.round()} km/h';
                        
                        return Marker(
                          markerId: MarkerId('camera_${camera.id}'),
                          position: LatLng(camera.latitude, camera.longitude),
                          icon: icon ??
                              _blueCircleIcon ??
                              BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
                          infoWindow: InfoWindow(
                            title: title,
                            snippet: snippet,
                          ),
                        );
                      }).toSet();

                  return GoogleMap(
                    onMapCreated: _onMapCreated,
                    initialCameraPosition: CameraPosition(
                      target: LatLng(location.latitude, location.longitude),
                      zoom: 12.5,
                    ),
                    myLocationEnabled: true,
                    markers: markers,
                    mapType: MapType.normal,
                  );
                },
                loading: () => GoogleMap(
                  onMapCreated: _onMapCreated,
                  initialCameraPosition: CameraPosition(
                    target: LatLng(location.latitude, location.longitude),
                    zoom: 12.5,
                  ),
                  myLocationEnabled: true,
                  markers: {},
                  mapType: MapType.normal,
                ),
                error: (error, stack) => GoogleMap(
                  onMapCreated: _onMapCreated,
                  initialCameraPosition: CameraPosition(
                    target: LatLng(location.latitude, location.longitude),
                    zoom: 12.5,
                  ),
                  myLocationEnabled: true,
                  markers: {},
                  mapType: MapType.normal,
                ),
              ),

              // Top gradient header with title + bell
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 40, 16, 12),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withOpacity(0.9),
                        Colors.black.withOpacity(0.35),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back, color: Colors.white),
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Community Hub',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        icon: Icon(
                          _showMyCameras ? Icons.close : Icons.list,
                          color: Colors.white,
                        ),
                        onPressed: () {
                          setState(() {
                            _showMyCameras = !_showMyCameras;
                          });
                        },
                      ),
                    ],
                  ),
                ),
              ),

              // Chip row (Speed Cameras / Speed Limits)
              Positioned(
                top: 96,
                left: 16,
                right: 16,
                child: Row(
                  children: [
                    Flexible(
                      child: _chip(
                        label: 'Speed Cameras',
                        selected: _selectedChip == 'Speed Cameras',
                        icon: Icons.shield_moon,
                        onTap: () {
                          setState(() {
                            _selectedChip = 'Speed Cameras';
                          });
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: _chip(
                        label: 'Speed Limits',
                        selected: _selectedChip == 'Speed Limits',
                        icon: Icons.speed,
                        onTap: () {
                          setState(() {
                            _selectedChip = 'Speed Limits';
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ),

              // Draggable bottom sheet with "My reported cameras" list (conditionally shown)
              if (_showMyCameras)
                DraggableScrollableSheet(
                  initialChildSize: 0.3,
                  minChildSize: 0.2,
                  maxChildSize: 0.7,
                  builder: (context, scrollController) {
                    return Container(
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.95),
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                      ),
                      child: FutureBuilder<String?>(
                        future: _authService.getToken(),
                        builder: (context, tokenSnapshot) {
                          if (!tokenSnapshot.hasData) {
                            return Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox(height: 12),
                                Center(
                                  child: Container(
                                    width: 46,
                                    height: 5,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.24),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                const Text(
                                  'Please log in to see your cameras',
                                  style: TextStyle(color: Colors.white70),
                                ),
                              ],
                            );
                          }

                          final token = tokenSnapshot.data;
                          return camerasAsync.when(
                            data: (allCameras) {
                              // Filter to show only user-added cameras
                              final myCameras = allCameras.where((c) => c.reportedByUserId == token).toList();
                              
                              return ListView(
                                controller: scrollController,
                                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                                children: [
                                  Center(
                                    child: Container(
                                      width: 46,
                                      height: 5,
                                      decoration: BoxDecoration(
                                        color: Colors.white.withOpacity(0.24),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  const Text(
                                    'My reported cameras',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${myCameras.length} cameras added by you',
                                    style: TextStyle(
                                      color: Colors.white.withOpacity(0.7),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  ...myCameras.map((camera) => _buildCameraItem(camera)),
                                ],
                              );
                            },
                            loading: () => Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox(height: 12),
                                Center(
                                  child: Container(
                                    width: 46,
                                    height: 5,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.24),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                const Padding(
                                  padding: EdgeInsets.all(16),
                                  child: LinearProgressIndicator(),
                                ),
                              ],
                            ),
                            error: (error, stack) => Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox(height: 12),
                                Center(
                                  child: Container(
                                    width: 46,
                                    height: 5,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.24),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Text(
                                    'Error loading cameras',
                                    style: TextStyle(color: Colors.red.shade200),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),

              // Floating "Add Camera" button
              Positioned(
                right: 16,
                bottom: 24,
                child: FloatingActionButton.extended(
                  onPressed: () async {
                    final token = await _authService.getToken();
                    if (token == null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Please login to add speed cameras'),
                          backgroundColor: Colors.orange,
                        ),
                      );
                      return;
                    }
                    _showAddCameraDialog();
                  },
                  backgroundColor: AppTheme.primaryBlue,
                  icon: const Icon(Icons.add, color: Colors.white),
                  label: const Text('Add Camera', style: TextStyle(color: Colors.white)),
                ),
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(
          child: Text(
            'Location error',
            style: TextStyle(color: Colors.red.shade200),
          ),
        ),
      ),
    );
  }

  Widget _buildCameraItem(SpeedCamera camera) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppTheme.primaryBlue.withOpacity(0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.camera_alt, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Speed Camera',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Limit ${camera.speedLimit.round()} km/h • '
                  '${camera.latitude.toStringAsFixed(4)}, ${camera.longitude.toStringAsFixed(4)}',
                  style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCameraList(List<SpeedCamera> cameras) {
    if (cameras.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Text(
          'No cameras reported yet',
          style: TextStyle(color: Colors.white),
        ),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: cameras.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final camera = cameras[index];
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.05),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(0.08)),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppTheme.primaryBlue.withOpacity(0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.camera_alt, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Speed Camera',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Limit ${camera.speedLimit.round()} km/h • '
                      '${camera.latitude.toStringAsFixed(4)}, ${camera.longitude.toStringAsFixed(4)}',
                      style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 12),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.white70),
                onPressed: () => _confirmDeleteCamera(context, camera, ScrollController()),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _chip({
    required String label,
    required bool selected,
    required IconData icon,
    VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.black.withOpacity(0.7),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 18,
              color: selected ? Colors.black : Colors.white,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.black : Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _mapController?.dispose();
    super.dispose();
  }
}
