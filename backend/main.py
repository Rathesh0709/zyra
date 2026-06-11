import sys
from pathlib import Path

# Add database folder to path
sys.path.insert(0, str(Path(__file__).parent.parent))

from fastapi import FastAPI, UploadFile, File, Depends, Query, HTTPException, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select
from ultralytics import YOLO
import cv2
import numpy as np
import base64
from typing import List, Optional
from pydantic import BaseModel, EmailStr
import bcrypt
import hashlib
import secrets
from datetime import datetime, timedelta

from database.database import get_db, init_db, close_db, check_db_health
from database.queries import (
    get_nearby_speed_cameras,
    get_nearby_speed_limits,
    get_nearby_hazards,
    create_speed_camera,
)
from database.models import SpeedCamera, RoadSpeedLimit, User

app = FastAPI(title="Navigation App Backend")

# CORS middleware for Flutter app
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],  # In production, specify your Flutter app's origin
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Load models once
road_model = YOLO("models/best.pt")
general_model = YOLO("yolov8s.pt")

RELEVANT_CLASSES = [0, 1, 2, 3, 5, 7, 9, 11]

# Password hashing (bcrypt directly; no passlib to avoid version clashes)
security = HTTPBearer()

# Pydantic models for requests/responses
class UserRegister(BaseModel):
    email: EmailStr
    username: str
    password: str
    full_name: Optional[str] = None

class UserLogin(BaseModel):
    email: EmailStr
    password: str

class UserResponse(BaseModel):
    id: str
    email: str
    username: str
    full_name: Optional[str] = None

class TokenResponse(BaseModel):
    access_token: str
    user: UserResponse

class CreateCameraRequest(BaseModel):
    latitude: float
    longitude: float
    speed_limit_kmh: int
    camera_type: str = "fixed"
    direction_degrees: Optional[int] = None
    notes: Optional[str] = None

@app.post("/detect-frame")
async def detect_frame(file: UploadFile = File(...)):
    # Decode image
    image_bytes = await file.read()
    frame = cv2.imdecode(
        np.frombuffer(image_bytes, np.uint8),
        cv2.IMREAD_COLOR
    )

    detections = {
        "road_damage": [],
        "general_objects": []
    }

    # ---------- ROAD DAMAGE ----------
    road_results = road_model(frame, conf=0.15, verbose=False)
    for box in road_results[0].boxes:
        x1, y1, x2, y2 = map(int, box.xyxy[0])
        cls = int(box.cls)
        conf = float(box.conf)
        label = f"{road_model.names[cls]} {conf:.2f}"

        detections["road_damage"].append({
            "class": road_model.names[cls],
            "confidence": conf,
            "bbox": [x1, y1, x2, y2]
        })

        cv2.rectangle(frame, (x1, y1), (x2, y2), (0, 0, 255), 2)
        cv2.putText(frame, label, (x1, y1 - 5),
                    cv2.FONT_HERSHEY_SIMPLEX, 0.5, (0, 0, 255), 2)

    # ---------- GENERAL OBJECTS ----------
    general_results = general_model(frame, conf=0.25, verbose=False)
    for box in general_results[0].boxes:
        cls = int(box.cls)
        if cls in RELEVANT_CLASSES:
            x1, y1, x2, y2 = map(int, box.xyxy[0])
            conf = float(box.conf)
            label = f"{general_model.names[cls]} {conf:.2f}"

            detections["general_objects"].append({
                "class": general_model.names[cls],
                "confidence": conf,
                "bbox": [x1, y1, x2, y2]
            })

            cv2.rectangle(frame, (x1, y1), (x2, y2), (0, 255, 0), 2)
            cv2.putText(frame, label, (x1, y1 - 5),
                        cv2.FONT_HERSHEY_SIMPLEX, 0.5, (0, 255, 0), 2)

    # Encode image to Base64
    _, buffer = cv2.imencode(".jpg", frame)
    img_base64 = base64.b64encode(buffer).decode("utf-8")

    return {
        "image": img_base64,
        "detections": detections
    }


# ============================================
# Database Lifecycle Events
# ============================================

@app.on_event("startup")
async def startup():
    """Initialize database on startup."""
    await init_db()
    print("✓ Database initialized")


@app.on_event("shutdown")
async def shutdown():
    """Close database connections on shutdown."""
    await close_db()
    print("✓ Database connections closed")


# ============================================
# Health Check Endpoints
# ============================================

@app.get("/health")
async def health_check():
    """Health check endpoint."""
    db_healthy = await check_db_health()
    return {
        "status": "healthy" if db_healthy else "unhealthy",
        "database": "connected" if db_healthy else "disconnected"
    }


# ============================================
# Speed Camera Endpoints
# ============================================

@app.get("/api/cameras/nearby")
async def get_cameras_nearby(
    latitude: float = Query(..., ge=-90, le=90, description="Latitude"),
    longitude: float = Query(..., ge=-180, le=180, description="Longitude"),
    radius_meters: float = Query(1000.0, gt=0, le=100000, description="Search radius in meters (max 100km)"),
    limit: int = Query(50, gt=0, le=500, description="Max number of cameras to return"),
    min_confidence: float = Query(0.0, ge=0.0, le=1.0, description="Minimum confidence score"),
    verified_only: bool = Query(False, description="Only return verified cameras"),
    db: AsyncSession = Depends(get_db),
):
    """
    Get speed cameras near a location.
    """
    try:
        cameras = await get_nearby_speed_cameras(
            db=db,
            latitude=latitude,
            longitude=longitude,
            radius_meters=radius_meters,
            min_confidence=min_confidence,
            verified_only=verified_only,
            limit=limit,
        )
        
        # Convert to response format
        # Extract coordinates: cast geography to geometry for ST_X/ST_Y (PostGIS requirement)
        from sqlalchemy import cast, func, select
        from geoalchemy2.types import Geometry

        camera_ids = [camera.id for camera in cameras]
        coords_dict = {}
        if camera_ids:
            coords_result = await db.execute(
                select(
                    SpeedCamera.id,
                    func.ST_Y(cast(SpeedCamera.location, Geometry)).label('lat'),
                    func.ST_X(cast(SpeedCamera.location, Geometry)).label('lon'),
                ).where(SpeedCamera.id.in_(camera_ids))
            )
            for row in coords_result:
                lat = float(row.lat) if row.lat is not None else None
                lon = float(row.lon) if row.lon is not None else None
                coords_dict[row.id] = (lat, lon)

        result = []
        for camera in cameras:
            lat, lon = coords_dict.get(camera.id, (None, None))
            # Omit cameras with invalid coords so app doesn't get null
            if lat is None or lon is None:
                continue
            result.append({
                "id": str(camera.id),
                "latitude": lat,
                "longitude": lon,
                "speed_limit_kmh": camera.speed_limit_kmh,
                "camera_type": camera.camera_type,
                "direction_degrees": camera.direction_degrees,
                "verified": camera.verified,
                "confidence_score": float(camera.confidence_score or 0),
                "notes": camera.notes,
                "reported_by": str(camera.reported_by) if camera.reported_by else None,
            })

        return {"cameras": result, "count": len(result)}
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Error fetching cameras: {str(e)}")


@app.get("/api/cameras/count")
async def get_cameras_count(db: AsyncSession = Depends(get_db)):
    """Get total count of speed cameras."""
    from sqlalchemy import select, func
    result = await db.execute(select(func.count(SpeedCamera.id)))
    count = result.scalar()
    return {"total_cameras": count}


# ============================================
# Speed Limit Endpoints
# ============================================

@app.get("/api/speed-limits/nearby")
async def get_speed_limits_nearby(
    latitude: float = Query(..., ge=-90, le=90),
    longitude: float = Query(..., ge=-180, le=180),
    radius_meters: float = Query(500.0, gt=0, le=5000),
    min_confidence: float = Query(0.0, ge=0.0, le=1.0),
    verified_only: bool = Query(False),
    db: AsyncSession = Depends(get_db),
):
    """
    Get road speed limits near a location.
    """
    try:
        speed_limits = await get_nearby_speed_limits(
            db=db,
            latitude=latitude,
            longitude=longitude,
            radius_meters=radius_meters,
            min_confidence=min_confidence,
            verified_only=verified_only,
        )
        
        result = []
        for speed_limit in speed_limits:
            result.append({
                "id": str(speed_limit.id),
                "speed_limit_kmh": speed_limit.speed_limit_kmh,
                "road_name": speed_limit.road_name,
                "road_type": speed_limit.road_type,
                "direction": speed_limit.direction,
                "verified": speed_limit.verified,
                "confidence_score": float(speed_limit.confidence_score),
                "notes": speed_limit.notes,
            })
        
        return {"speed_limits": result, "count": len(result)}
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Error fetching speed limits: {str(e)}")


@app.get("/api/speed-limits/count")
async def get_speed_limits_count(db: AsyncSession = Depends(get_db)):
    """Get total count of speed limits."""
    from sqlalchemy import select, func
    result = await db.execute(select(func.count(RoadSpeedLimit.id)))
    count = result.scalar()
    return {"total_speed_limits": count}


# ============================================
# Combined Navigation Data Endpoint
# ============================================

@app.get("/api/navigation/nearby")
async def get_navigation_data_nearby(
    latitude: float = Query(..., ge=-90, le=90),
    longitude: float = Query(..., ge=-180, le=180),
    radius_meters: float = Query(1000.0, gt=0, le=100000),
    db: AsyncSession = Depends(get_db),
):
    """
    Get all navigation data (cameras, speed limits, hazards) near a location.
    Useful for Flutter app to get all data in one request.
    """
    try:
        cameras = await get_nearby_speed_cameras(
            db=db,
            latitude=latitude,
            longitude=longitude,
            radius_meters=radius_meters,
            min_confidence=0.0,
            verified_only=False,
        )
        
        speed_limits = await get_nearby_speed_limits(
            db=db,
            latitude=latitude,
            longitude=longitude,
            radius_meters=radius_meters,
            min_confidence=0.0,
            verified_only=False,
        )
        
        hazards = await get_nearby_hazards(
            db=db,
            latitude=latitude,
            longitude=longitude,
            radius_meters=radius_meters,
            min_confidence=0.0,
            active_only=True,
        )
        
        # Format cameras
        cameras_data = []
        for camera in cameras:
            cameras_data.append({
                "id": str(camera.id),
                "speed_limit_kmh": camera.speed_limit_kmh,
                "camera_type": camera.camera_type,
                "direction_degrees": camera.direction_degrees,
                "verified": camera.verified,
                "confidence_score": float(camera.confidence_score),
            })
        
        # Format speed limits
        speed_limits_data = []
        for speed_limit in speed_limits:
            speed_limits_data.append({
                "id": str(speed_limit.id),
                "speed_limit_kmh": speed_limit.speed_limit_kmh,
                "road_name": speed_limit.road_name,
                "road_type": speed_limit.road_type,
                "verified": speed_limit.verified,
                "confidence_score": float(speed_limit.confidence_score),
            })
        
        # Format hazards
        hazards_data = []
        for hazard in hazards:
            hazards_data.append({
                "id": str(hazard.id),
                "hazard_type": hazard.hazard_type,
                "severity": hazard.severity,
                "confidence_score": float(hazard.confidence_score),
                "is_active": hazard.is_active,
            })
        
        return {
            "cameras": cameras_data,
            "speed_limits": speed_limits_data,
            "hazards": hazards_data,
            "counts": {
                "cameras": len(cameras_data),
                "speed_limits": len(speed_limits_data),
                "hazards": len(hazards_data),
            }
        }
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Error fetching navigation data: {str(e)}")


# ============================================
# Authentication Endpoints
# ============================================

# Bcrypt accepts at most 72 bytes. We use SHA-256 to get a fixed 64-byte input (no limit on user password length).
def _password_to_bcrypt_bytes(password: str) -> bytes:
    """Normalize password to a fixed 64-byte value for bcrypt (SHA-256 hex)."""
    raw = password.encode("utf-8")
    if len(raw) > 72:
        raw = raw[:72]
    return hashlib.sha256(raw).hexdigest().encode("utf-8")

def verify_password(plain_password: str, hashed_password: str) -> bool:
    """Verify a password against a stored bcrypt hash."""
    if not hashed_password or not hashed_password.startswith("$2"):
        return False
    try:
        return bcrypt.checkpw(
            _password_to_bcrypt_bytes(plain_password),
            hashed_password.encode("utf-8"),
        )
    except Exception:
        return False

def get_password_hash(password: str) -> str:
    """Hash a password (any length) with SHA-256 + bcrypt. Returns str for DB storage."""
    hashed = bcrypt.hashpw(
        _password_to_bcrypt_bytes(password),
        bcrypt.gensalt(),
    )
    return hashed.decode("utf-8")

async def get_current_user(
    credentials: HTTPAuthorizationCredentials = Depends(security),
    db: AsyncSession = Depends(get_db)
) -> User:
    """Get current authenticated user from token."""
    from uuid import UUID
    token = credentials.credentials
    # Simple token validation - in production, use JWT
    try:
        user_id = UUID(token)
    except ValueError:
        raise HTTPException(status_code=401, detail="Invalid token format")
    
    result = await db.execute(select(User).where(User.id == user_id))
    user = result.scalar_one_or_none()
    if not user:
        raise HTTPException(status_code=401, detail="Invalid token")
    return user

@app.post("/api/auth/register", response_model=UserResponse, status_code=status.HTTP_201_CREATED)
async def register(user_data: UserRegister, db: AsyncSession = Depends(get_db)):
    """Register a new user."""
    try:
        # Check if email already exists
        result = await db.execute(select(User).where(User.email == user_data.email))
        if result.scalar_one_or_none():
            raise HTTPException(status_code=400, detail="Email already registered")

        # Check if username already exists
        result = await db.execute(select(User).where(User.username == user_data.username))
        if result.scalar_one_or_none():
            raise HTTPException(status_code=400, detail="Username already taken")

        # Create new user
        hashed_password = get_password_hash(user_data.password)
        user = User(
            email=user_data.email,
            username=user_data.username,
            password_hash=hashed_password,
            full_name=user_data.full_name,
            is_active=True,
            is_verified=False,
        )

        db.add(user)
        await db.commit()
        await db.refresh(user)

        return UserResponse(
            id=str(user.id),
            email=user.email,
            username=user.username,
            full_name=user.full_name,
        )
    except HTTPException:
        raise
    except Exception as e:
        import traceback
        traceback.print_exc()
        raise HTTPException(
            status_code=500,
            detail=f"Registration failed: {str(e)}",
        )

@app.post("/api/auth/login", response_model=TokenResponse)
async def login(credentials: UserLogin, db: AsyncSession = Depends(get_db)):
    """Login and get access token."""
    # Find user by email
    result = await db.execute(select(User).where(User.email == credentials.email))
    user = result.scalar_one_or_none()
    
    if not user or not verify_password(credentials.password, user.password_hash):
        raise HTTPException(status_code=401, detail="Invalid email or password")
    
    if not user.is_active:
        raise HTTPException(status_code=403, detail="User account is inactive")
    
    # Generate simple token (in production, use JWT)
    token = str(user.id)
    
    return TokenResponse(
        access_token=token,
        user=UserResponse(
            id=str(user.id),
            email=user.email,
            username=user.username,
            full_name=user.full_name,
        )
    )

@app.get("/api/auth/me", response_model=UserResponse)
async def get_me(current_user: User = Depends(get_current_user)):
    """Get current user information."""
    return UserResponse(
        id=str(current_user.id),
        email=current_user.email,
        username=current_user.username,
        full_name=current_user.full_name,
    )


# ============================================
# Speed Camera Creation
# ============================================

@app.post("/api/cameras", response_model=dict, status_code=status.HTTP_201_CREATED)
async def create_camera(
    request: CreateCameraRequest,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Create a new speed camera report."""
    try:
        camera = await create_speed_camera(
            db=db,
            latitude=request.latitude,
            longitude=request.longitude,
            speed_limit_kmh=request.speed_limit_kmh,
            camera_type=request.camera_type,
            direction_degrees=request.direction_degrees,
            confidence_score=0.50,  # User-reported cameras start with lower confidence
            reported_by=current_user.id,
            notes=request.notes,
        )
        await db.commit()
        
        # Get coordinates for response (cast geography to geometry for ST_X/ST_Y)
        from sqlalchemy import cast, func, select
        from geoalchemy2.types import Geometry

        coords_result = await db.execute(
            select(
                func.ST_Y(cast(SpeedCamera.location, Geometry)).label('lat'),
                func.ST_X(cast(SpeedCamera.location, Geometry)).label('lon'),
            ).where(SpeedCamera.id == camera.id)
        )
        coords_row = coords_result.first()
        lat, lon = (float(coords_row.lat), float(coords_row.lon)) if coords_row else (request.latitude, request.longitude)
        
        return {
            "id": str(camera.id),
            "latitude": lat,
            "longitude": lon,
            "speed_limit_kmh": camera.speed_limit_kmh,
            "camera_type": camera.camera_type,
            "direction_degrees": camera.direction_degrees,
            "verified": camera.verified,
            "confidence_score": float(camera.confidence_score),
            "notes": camera.notes,
        }
    except Exception as e:
        await db.rollback()
        raise HTTPException(status_code=500, detail=f"Error creating camera: {str(e)}")


@app.delete("/api/cameras/{camera_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_camera(
    camera_id: str,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    """Delete a speed camera. Only the user who reported it can delete."""
    from uuid import UUID
    try:
        cam_uuid = UUID(camera_id)
    except ValueError:
        raise HTTPException(status_code=400, detail="Invalid camera ID")
    result = await db.execute(select(SpeedCamera).where(SpeedCamera.id == cam_uuid))
    camera = result.scalar_one_or_none()
    if not camera:
        raise HTTPException(status_code=404, detail="Camera not found")
    if camera.reported_by != current_user.id:
        raise HTTPException(status_code=403, detail="You can only delete cameras you added")
    await db.delete(camera)
    await db.commit()
