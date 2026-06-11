class AppConfig {
  /// Google Maps API Key for map rendering (not used for routing)
  /// Routing is handled by OSRM (Open Source Routing Machine)
  /// Make sure Maps SDK is enabled in Google Cloud Console
  static const googleMapsApiKey = 'AIzaSyDIVHbT8Oq6S6CcUtbY-fJBYChth5PanO4';

  /// Base URL for the FastAPI backend that performs hazard detection.
  ///
  /// For your current setup (phone + PC on same Wi‑Fi), we use the PC's
  /// Wi‑Fi IPv4 address from `ipconfig` so the phone can reach the server.
  /// PC Wi‑Fi IPv4: 192.168.1.16 (update if your IP changes)
  //static const backendBaseUrl = 'http://192.168.1.34:8020';
  static const backendBaseUrl = 'http://172.16.125.52:8020';
}

