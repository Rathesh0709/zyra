# zyra — Navigation & Driving Assistant

**zyra** is a smartphone-based **navigation and driving-assistant** app. It combines a
**Flutter** frontend (live maps, navigation, speed display) with a **Python/YOLO backend**
for real-time hazard / speed-camera detection and a **geospatial database** of speed
cameras and speed limits. This repo contains all three layers.

## Repository layout

```
lib/ , android/ , web/ , windows/ , assets/   # Flutter app (frontend)
backend/        # FastAPI + YOLOv8 detection server (main.py, yolov8s.pt)
database/       # speed-camera / speed-limit data + import scripts + schema.sql
pubspec.yaml    # Flutter package manifest
```

## Frontend — Flutter app

- **Authentication:** login flow.
- **Live map:** full-screen Google Maps with location tracking, a live **speed banner**,
  and destination search.
- **Navigation:** destination selection, route polyline, navigation state.
- **Speed-camera awareness:** camera markers, proximity **alert banners + audio alerts**,
  and speed-limit warnings.
- **Advanced navigation:** full-screen camera preview with a mini-map overlay and an ML
  **hazard-detection** overlay, plus a slide-in speed-camera list.
- **Night mode:** dark theme for night driving.

**Stack:** Flutter / Dart, Riverpod (state), go_router (routing),
`google_maps_flutter`, `geolocator`, `geocoding`, `camera`, `audioplayers`. Clean,
feature-based architecture under `lib/core` and `lib/features`.

## Backend — `backend/`

- **FastAPI** server running **YOLOv8** (`yolov8s.pt`) to detect road hazards / speed
  cameras from the camera feed. Entry point: `backend/main.py`.

## Database — `database/`

- Speed-camera locations and **speed limits** (e.g. `chennai_speed_limit.json`), with
  `schema.sql`, import scripts, and helper modules. See `database/QUICK_START.md`,
  `database/START_BACKEND.md`, and `database/INTEGRATION_SUMMARY.md`.

## Getting started

### Flutter app
```bash
flutter pub get
# add your Google Maps API key (android/app/src/main/AndroidManifest.xml, iOS AppDelegate)
flutter run
```
Optional alert sound: place a file at `assets/sounds/alert.mp3`.

### Backend
```bash
cd backend
pip install -r requirements.txt    # (see database/requirements.txt too)
uvicorn main:app --reload
```

### Database
```bash
cd database
cp .env.example .env               # set your DB connection
python check_setup.py              # then run the import scripts
```

## Notes

- Uses real GPS tracking; camera preview requires a physical device (not an emulator).
- Point the Flutter app at your running backend to replace the earlier mock services with
  live hazard detection and DB-backed speed-camera data.
