# Navigation & Driving Assistant App

A production-ready Flutter frontend for a smartphone-based navigation and driving assistant application.

## Features

### Phase 1: Authentication
- Login screen with email and password
- Mock authentication service
- Automatic navigation to home screen on successful login

### Phase 2: Home Map Screen
- Full-screen Google Maps integration
- Automatic location tracking and centering
- Location permission handling
- Live speed banner (bottom-right)
- Destination search bar (top)
- "Start Navigation" floating button

### Phase 3: Navigation
- Destination selection via search
- Route polyline visualization
- Navigation state management

### Phase 4: Speed Camera Awareness
- Speed camera markers on map
- Alert banners when approaching cameras
- Audio alerts for nearby cameras
- Speed limit warnings

### Phase 5: Advanced Navigation Mode
- Full-screen camera preview
- Mini Google Map overlay (top-right)
- ML hazard detection overlay (mocked)
- Slide-in speed camera list
- Real-time speed camera alerts

### Phase 6: Night Mode
- Toggle night mode in advanced navigation
- Camera preview disabled in night mode
- Dark theme support
- DB-based hazard warnings (mocked)

## Architecture

- **State Management**: Riverpod
- **Folder Structure**: Clean, feature-based architecture
- **Services**: Separated core services from UI
- **Backend Integration**: Mock services ready for FastAPI integration

## Project Structure

```
lib/
├── core/
│   ├── models/          # Data models
│   ├── providers/        # Riverpod providers
│   ├── services/         # Business logic services
│   └── utils/            # Utility functions
├── features/
│   ├── auth/             # Authentication feature
│   ├── home/             # Home map screen
│   ├── navigation/       # Navigation logic
│   ├── speed_camera/     # Speed camera features
│   └── advanced_navigation/ # Advanced navigation mode
└── main.dart            # App entry point
```

## Setup Instructions

1. **Install Dependencies**
   ```bash
   flutter pub get
   ```

2. **Configure Google Maps API Key**
   - Get a Google Maps API key from [Google Cloud Console](https://console.cloud.google.com/)
   - For Android: Add to `android/app/src/main/AndroidManifest.xml`:
     ```xml
     <meta-data
         android:name="com.google.android.geo.API_KEY"
         android:value="YOUR_API_KEY"/>
     ```
   - For iOS: Add to `ios/Runner/AppDelegate.swift`:
     ```swift
     GMSServices.provideAPIKey("YOUR_API_KEY")
     ```

3. **Configure Permissions**
   - Android: Permissions are already configured in `AndroidManifest.xml`
   - iOS: Add to `ios/Runner/Info.plist`:
     ```xml
     <key>NSLocationWhenInUseUsageDescription</key>
     <string>We need your location for navigation</string>
     <key>NSCameraUsageDescription</key>
     <string>We need camera access for advanced navigation</string>
     ```

4. **Add Alert Sound (Optional)**
   - Place an alert sound file at `assets/sounds/alert.mp3`
   - The app will gracefully handle missing sound files

5. **Run the App**
   ```bash
   flutter run
   ```

## Demo Credentials

- Email: `user@example.com`
- Password: `password123`

Or:
- Email: `test@test.com`
- Password: `test123`

## Mock Services

All backend services are currently mocked and ready for FastAPI integration:

- `AuthService`: Mock authentication
- `LocationService`: Real GPS location tracking
- `MapService`: Mock route calculation
- `SpeedCameraService`: Mock speed camera data
- `HazardDetectionService`: Mock ML hazard detection
- `AudioService`: Audio alert playback

## Backend Integration

To integrate with FastAPI backend:

1. Replace mock services in `lib/core/services/` with actual HTTP calls
2. Update providers to handle API responses
3. Add error handling and retry logic
4. Implement token-based authentication

## Dependencies

- `flutter_riverpod`: State management
- `google_maps_flutter`: Maps integration
- `geolocator`: Location services
- `camera`: Camera preview
- `geocoding`: Address geocoding
- `audioplayers`: Audio alerts
- `go_router`: Navigation routing

## Notes

- The app uses real GPS location tracking
- Camera preview requires physical device (not available in emulator)
- Speed camera data is mocked with sample locations
- ML hazard detection is mocked with random detections
- All services are designed for easy backend integration

## License

This project is a starting point for a Flutter application.
