import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../../core/providers/location_provider.dart';
import '../../../core/providers/navigation_provider.dart';
import '../../../core/providers/night_mode_provider.dart';
import '../../../core/models/location_data.dart';
import '../../../core/theme/app_theme.dart';

class MiniMapOverlay extends ConsumerStatefulWidget {
  const MiniMapOverlay({super.key});

  @override
  ConsumerState<MiniMapOverlay> createState() => _MiniMapOverlayState();
}

class _MiniMapOverlayState extends ConsumerState<MiniMapOverlay> {
  GoogleMapController? _mapController;

  void _onMapCreated(GoogleMapController controller) {
    _mapController = controller;
  }

  void _updateMap(LocationData location) {
    final latLng = LatLng(location.latitude, location.longitude);
    _mapController?.animateCamera(
      CameraUpdate.newLatLngZoom(latLng, 16.0),
    );
  }

  @override
  Widget build(BuildContext context) {
    final locationAsync = ref.watch(locationProvider);
    final navigationState = ref.watch(navigationProvider);

    locationAsync.whenData((location) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _updateMap(location);
      });
    });

    final nightMode = ref.watch(nightModeProvider);
    
    return Container(
      width: 160,
      height: 160,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        border: Border.all(
          color: nightMode ? AppTheme.nightAccent : Colors.white,
          width: 3,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.4),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
        child: locationAsync.when(
          data: (location) => GoogleMap(
            onMapCreated: _onMapCreated,
            initialCameraPosition: CameraPosition(
              target: LatLng(location.latitude, location.longitude),
              zoom: 16.0,
            ),
            myLocationEnabled: true,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            mapToolbarEnabled: false,
            markers: {
              Marker(
                markerId: const MarkerId('current'),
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
            },
            polylines: navigationState.route != null
                ? {
                    Polyline(
                      polylineId: const PolylineId('route'),
                      points: navigationState.route!.polylinePoints,
                      color: nightMode ? AppTheme.nightAccent : AppTheme.primaryBlue,
                      width: 4,
                    ),
                  }
                : {},
          ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => const Center(child: Icon(Icons.error)),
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
