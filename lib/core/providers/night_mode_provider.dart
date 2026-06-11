import 'package:flutter_riverpod/flutter_riverpod.dart';

final nightModeProvider = StateNotifierProvider<NightModeNotifier, bool>((ref) {
  return NightModeNotifier();
});

class NightModeNotifier extends StateNotifier<bool> {
  NightModeNotifier() : super(false);

  void toggle() {
    state = !state;
  }

  void setNightMode(bool enabled) {
    state = enabled;
  }
}
