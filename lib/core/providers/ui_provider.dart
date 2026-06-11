import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Controls whether "Start navigation" opens Advanced Navigation mode.
final advancedModeProvider = StateProvider<bool>((ref) => true);

/// User-configurable alert distance for speed camera warnings (in meters).
final alertDistanceProvider = StateProvider<double>((ref) => 500.0);

/// Whether audio warnings are enabled.
final audioWarningsEnabledProvider = StateProvider<bool>((ref) => true);

/// Whether haptic feedback is enabled.
final hapticFeedbackEnabledProvider = StateProvider<bool>((ref) => true);

/// Map type preference for the main map.
enum MapStylePreference { standard, satellite, hybrid }

final mapStylePreferenceProvider = StateProvider<MapStylePreference>(
  (ref) => MapStylePreference.standard,
);
