import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/hazard_detection.dart';

/// Simple state holder for the latest hazard detections produced by
/// the backend ML model. Advanced navigation pushes updates here
/// whenever a new camera frame has been analysed.
class HazardsNotifier extends StateNotifier<List<HazardDetection>> {
  HazardsNotifier() : super(const []);

  void setHazards(List<HazardDetection> hazards) {
    state = hazards;
  }

  void clear() {
    state = const [];
  }
}

final hazardsProvider =
    StateNotifierProvider<HazardsNotifier, List<HazardDetection>>(
  (ref) => HazardsNotifier(),
);
