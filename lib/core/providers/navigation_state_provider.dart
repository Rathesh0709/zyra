import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Clear separation of navigation states
enum NavigationMode {
  idle, // No navigation active
  normal, // Basic navigation mode
  advanced, // Advanced navigation with camera
}

class NavigationModeState {
  final NavigationMode mode;
  final bool isNavigating;

  const NavigationModeState({
    this.mode = NavigationMode.idle,
    this.isNavigating = false,
  });

  NavigationModeState copyWith({
    NavigationMode? mode,
    bool? isNavigating,
  }) {
    return NavigationModeState(
      mode: mode ?? this.mode,
      isNavigating: isNavigating ?? this.isNavigating,
    );
  }
}

final navigationModeProvider = StateNotifierProvider<NavigationModeNotifier, NavigationModeState>((ref) {
  return NavigationModeNotifier();
});

class NavigationModeNotifier extends StateNotifier<NavigationModeState> {
  NavigationModeNotifier() : super(const NavigationModeState());

  void startNormalNavigation() {
    state = state.copyWith(
      mode: NavigationMode.normal,
      isNavigating: true,
    );
  }

  void startAdvancedNavigation() {
    state = state.copyWith(
      mode: NavigationMode.advanced,
      isNavigating: true,
    );
  }

  void stopNavigation() {
    state = const NavigationModeState();
  }
}
