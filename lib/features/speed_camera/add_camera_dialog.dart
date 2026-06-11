import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../core/providers/speed_camera_provider.dart';
import '../../core/theme/app_theme.dart';
import 'map_picker_screen.dart';

class AddCameraDialog extends ConsumerStatefulWidget {
  final double initialLatitude;
  final double initialLongitude;

  const AddCameraDialog({
    super.key,
    required this.initialLatitude,
    required this.initialLongitude,
  });

  @override
  ConsumerState<AddCameraDialog> createState() => _AddCameraDialogState();
}

class _AddCameraDialogState extends ConsumerState<AddCameraDialog> {
  final _formKey = GlobalKey<FormState>();
  final _speedLimitController = TextEditingController();
  final _notesController = TextEditingController();
  final _latController = TextEditingController();
  final _lonController = TextEditingController();
  final _directionController = TextEditingController();

  late double _latitude;
  late double _longitude;
  String _cameraType = 'fixed';
  int? _directionDegrees;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _latitude = widget.initialLatitude;
    _longitude = widget.initialLongitude;
    _latController.text = _latitude.toStringAsFixed(6);
    _lonController.text = _longitude.toStringAsFixed(6);
    if (_directionDegrees != null) {
      _directionController.text = _directionDegrees.toString();
    }
  }

  @override
  void dispose() {
    _speedLimitController.dispose();
    _notesController.dispose();
    _latController.dispose();
    _lonController.dispose();
    _directionController.dispose();
    super.dispose();
  }

  void _updateLocation(double lat, double lon) {
    setState(() {
      _latitude = lat;
      _longitude = lon;
      _latController.text = lat.toStringAsFixed(6);
      _lonController.text = lon.toStringAsFixed(6);
    });
  }

  Future<void> _useCurrentLocation() async {
    try {
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        final requested = await Geolocator.requestPermission();
        if (requested == LocationPermission.denied ||
            requested == LocationPermission.deniedForever) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Location permission is required'),
                backgroundColor: Colors.orange,
              ),
            );
          }
          return;
        }
      }
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      if (mounted) _updateLocation(position.latitude, position.longitude);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not get location: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _pickOnMap() async {
    final result = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute(
        builder: (context) => MapPickerScreen(
          initialLatitude: _latitude,
          initialLongitude: _longitude,
        ),
      ),
    );
    if (result != null && mounted) {
      _updateLocation(result.latitude, result.longitude);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    final lat = double.tryParse(_latController.text.trim());
    final lon = double.tryParse(_lonController.text.trim());
    if (lat == null || lon == null || lat < -90 || lat > 90 || lon < -180 || lon > 180) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter valid coordinates'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final service = ref.read(speedCameraServiceProvider);
      final camera = await service.createCamera(
        latitude: lat,
        longitude: lon,
        speedLimitKmh: int.parse(_speedLimitController.text),
        cameraType: _cameraType,
        directionDegrees: _directionDegrees,
        notes: _notesController.text.isEmpty ? null : _notesController.text,
      );

      if (!mounted) return;

      Navigator.of(context).pop(camera);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.spacingL),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.add_location_alt, color: AppTheme.primaryBlue),
                    const SizedBox(width: AppTheme.spacingM),
                    Text(
                      'Add Speed Camera',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: AppTheme.spacingL),
                // Location section
                Text(
                  'Location',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: AppTheme.primaryBlue,
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: AppTheme.spacingS),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _useCurrentLocation,
                        icon: const Icon(Icons.my_location, size: 18),
                        label: const Text('Current'),
                      ),
                    ),
                    const SizedBox(width: AppTheme.spacingS),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickOnMap,
                        icon: const Icon(Icons.map, size: 18),
                        label: const Text('Pick on map'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppTheme.spacingM),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _latController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Latitude',
                          prefixIcon: Icon(Icons.north, size: 20, color: AppTheme.primaryBlue),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Required';
                          }
                          final n = double.tryParse(value);
                          if (n == null || n < -90 || n > 90) {
                            return '−90 to 90';
                          }
                          return null;
                        },
                        onChanged: (value) {
                          final n = double.tryParse(value);
                          if (n != null && n >= -90 && n <= 90) {
                            setState(() {
                              _latitude = n;
                            });
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: AppTheme.spacingM),
                    Expanded(
                      child: TextFormField(
                        controller: _lonController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Longitude',
                          prefixIcon: Icon(Icons.east, size: 20, color: AppTheme.primaryBlue),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Required';
                          }
                          final n = double.tryParse(value);
                          if (n == null || n < -180 || n > 180) {
                            return '−180 to 180';
                          }
                          return null;
                        },
                        onChanged: (value) {
                          final n = double.tryParse(value);
                          if (n != null && n >= -180 && n <= 180) {
                            setState(() {
                              _longitude = n;
                            });
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppTheme.spacingL),
                TextFormField(
                  controller: _speedLimitController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Speed Limit (km/h)',
                    prefixIcon: Icon(Icons.speed, color: AppTheme.primaryBlue),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter speed limit';
                    }
                    final speed = int.tryParse(value);
                    if (speed == null || speed <= 0 || speed > 200) {
                      return 'Please enter a valid speed limit (1-200)';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppTheme.spacingM),
                DropdownButtonFormField<String>(
                  value: _cameraType,
                  decoration: const InputDecoration(
                    labelText: 'Camera Type',
                    prefixIcon: Icon(Icons.camera_alt, color: AppTheme.primaryBlue),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'fixed', child: Text('Fixed')),
                    DropdownMenuItem(value: 'mobile', child: Text('Mobile')),
                    DropdownMenuItem(value: 'average_speed', child: Text('Average Speed')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() {
                        _cameraType = value;
                      });
                    }
                  },
                ),
                const SizedBox(height: AppTheme.spacingM),
                TextFormField(
                  controller: _directionController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Direction (degrees, optional)',
                    prefixIcon: Icon(Icons.explore, color: AppTheme.primaryBlue),
                    helperText: '0-360, leave empty if omnidirectional',
                  ),
                  onChanged: (value) {
                    if (value.isEmpty) {
                      setState(() {
                        _directionDegrees = null;
                      });
                    } else {
                      final degrees = int.tryParse(value);
                      if (degrees != null && degrees >= 0 && degrees <= 360) {
                        setState(() {
                          _directionDegrees = degrees;
                        });
                      }
                    }
                  },
                ),
                const SizedBox(height: AppTheme.spacingM),
                TextFormField(
                  controller: _notesController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Notes (optional)',
                    prefixIcon: Icon(Icons.note, color: AppTheme.primaryBlue),
                  ),
                ),
                const SizedBox(height: AppTheme.spacingXL),
                ElevatedButton(
                  onPressed: _isLoading ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryBlue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: AppTheme.spacingM),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                    ),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : const Text(
                          'Add Camera',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
