import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geocoding/geocoding.dart' as geocoding;
import '../../../core/providers/navigation_provider.dart';
import '../../../core/providers/location_provider.dart';
import '../../../core/models/location_data.dart';

class SearchBarWidget extends ConsumerStatefulWidget {
  const SearchBarWidget({super.key});

  @override
  ConsumerState<SearchBarWidget> createState() => _SearchBarWidgetState();
}

class _SearchBarWidgetState extends ConsumerState<SearchBarWidget> {
  final _searchController = TextEditingController();
  bool _isSearching = false;
  bool _hadDestination = false; // Track previous destination state

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _searchDestination(String query) async {
    if (query.isEmpty) return;

    setState(() {
      _isSearching = true;
    });

    try {
      // Use geocoding to find location
      List<geocoding.Location> locations = await geocoding.locationFromAddress(query);
      
      if (locations.isNotEmpty) {
        final location = locations.first;
        final destination = LocationData(
          latitude: location.latitude,
          longitude: location.longitude,
          timestamp: DateTime.now(),
        );

        // Set destination in navigation provider (delay to avoid Riverpod error)
        await Future(() {});
        ref.read(navigationProvider.notifier).setDestination(destination);

        // Get current location and calculate route
        final currentLocationAsync = ref.read(locationProvider);
        currentLocationAsync.whenData((currentLocation) {
          // Delay route calculation to avoid modifying provider during build
          Future.delayed(const Duration(milliseconds: 100), () {
            ref.read(navigationProvider.notifier).calculateRoute(
                  currentLocation,
                  destination,
                );
          });
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Destination set: $query'),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Location not found'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSearching = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Watch navigation state to clear search text when destination is cleared
    final navigationState = ref.watch(navigationProvider);
    final hasDestination = navigationState.destination != null;
    
    // Only clear search text when destination transitions from set to cleared
    // (not when user is typing and destination is already null)
    if (_hadDestination && !hasDestination && _searchController.text.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _searchController.clear();
        }
      });
    }
    
    // Update the tracked state
    _hadDestination = hasDestination;
    
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.55),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.12)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.45),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: TextField(
        controller: _searchController,
        style: const TextStyle(color: Colors.white),
        cursorColor: Colors.white,
        decoration: InputDecoration(
          hintText: 'Where to?',
          hintStyle: TextStyle(color: Colors.white.withOpacity(0.6)),
          prefixIcon: const Icon(Icons.search, color: Colors.white),
          suffixIcon: _isSearching
              ? const Padding(
                  padding: EdgeInsets.all(12.0),
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  ),
                )
              : (hasDestination || _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, color: Colors.white),
                      onPressed: () {
                        _searchController.clear();
                        // Clear destination and route immediately
                        ref.read(navigationProvider.notifier).clearDestination();
                      },
                    )
                  : null),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 12,
          ),
        ),
        onSubmitted: _searchDestination,
        onChanged: (value) {
          // Update UI when text changes to show/hide clear button
          setState(() {});
        },
      ),
    );
  }
}
