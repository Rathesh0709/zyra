import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/location_data.dart';
import '../models/route_data.dart';
import '../services/map_service.dart';

final mapServiceProvider = Provider<MapService>((ref) => MapService());

class NavigationState {
  final LocationData? destination;
  final RouteData? route;
  final bool isNavigating;

  const NavigationState({
    this.destination,
    this.route,
    this.isNavigating = false,
  });

  NavigationState copyWith({
    LocationData? destination,
    RouteData? route,
    bool? isNavigating,
    bool clearDestination = false,
    bool clearRoute = false,
  }) {
    return NavigationState(
      destination: clearDestination ? null : (destination ?? this.destination),
      route: clearRoute ? null : (route ?? this.route),
      isNavigating: isNavigating ?? this.isNavigating,
    );
  }
}

final navigationProvider = StateNotifierProvider<NavigationNotifier, NavigationState>((ref) {
  return NavigationNotifier(ref.read(mapServiceProvider));
});

class NavigationNotifier extends StateNotifier<NavigationState> {
  final MapService _mapService;

  NavigationNotifier(this._mapService) : super(const NavigationState());

  Future<void> setDestination(LocationData destination) async {
    state = state.copyWith(destination: destination);
  }

  Future<void> calculateRoute(LocationData origin, LocationData destination) async {
    final route = await _mapService.calculateRoute(origin, destination);
    state = state.copyWith(route: route);
  }

  void startNavigation() {
    state = state.copyWith(isNavigating: true);
  }

  void stopNavigation() {
    state = state.copyWith(
      isNavigating: false,
      clearDestination: true,
      clearRoute: true,
    );
  }

  void clearRoute() {
    state = state.copyWith(clearRoute: true);
  }

  void clearDestination() {
    state = state.copyWith(
      clearDestination: true,
      clearRoute: true,
      isNavigating: false,
    );
  }
}
