import asyncio
import logging
import math
import uuid

import httpx
from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy import func, select, text
from sqlalchemy.exc import IntegrityError, SQLAlchemyError
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db
from app.core.dependencies import get_current_user
from app.models.pharmacy import Pharmacy
from app.models.user import User
from app.schemas.pharmacy import (
    MyPharmacyCreate,
    MyPharmacyResponse,
    NearbyPharmacyResponse,
    PharmacyResponse,
)

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/pharmacies", tags=["Pharmacies"])
OVERPASS_URL = "https://overpass-api.de/api/interpreter"
OVERPASS_TIMEOUT_SECONDS = 4.0
MIN_PARTNER_COUNT = 5
_DHAKA_SAMPLE_PHARMACIES = (
    ("Mirpur", "23.8067", "90.3686", "Road 11, Mirpur-10, Dhaka"),
    ("Dhanmondi", "23.7465", "90.3760", "Road 27, Dhanmondi, Dhaka"),
    ("Uttara", "23.8759", "90.3795", "Road 14, Sector 7, Uttara, Dhaka"),
    ("Gulshan", "23.7925", "90.4078", "Road 71, Gulshan-2, Dhaka"),
)


def _format_road_address(
    address: str | None,
    area: str | None,
    city: str | None,
) -> str:
    if address and address.strip():
        return address.strip()
    parts = [part.strip() for part in (area, city or "Dhaka") if part and part.strip()]
    return ", ".join(parts) if parts else "Dhaka"


def _distance_km(
    from_latitude: float,
    from_longitude: float,
    to_latitude: float,
    to_longitude: float,
) -> float:
    latitude_delta = math.radians(to_latitude - from_latitude)
    longitude_delta = math.radians(to_longitude - from_longitude)
    from_latitude_radians = math.radians(from_latitude)
    to_latitude_radians = math.radians(to_latitude)
    haversine = (
        math.sin(latitude_delta / 2) ** 2
        + math.cos(from_latitude_radians)
        * math.cos(to_latitude_radians)
        * math.sin(longitude_delta / 2) ** 2
    )
    return 6371 * 2 * math.asin(math.sqrt(haversine))


def _osm_pharmacy(element: dict) -> PharmacyResponse | None:
    tags = element.get("tags") or {}
    if not isinstance(tags, dict) or element.get("id") is None:
        return None

    center = element.get("center") or {}
    try:
        latitude = float(
            element["lat"] if element.get("lat") is not None else center["lat"]
        )
        longitude = float(
            element["lon"] if element.get("lon") is not None else center["lon"]
        )
    except (KeyError, TypeError, ValueError):
        return None

    address = tags.get("addr:full")
    if not address:
        address_parts = [
            tags.get("addr:housenumber"),
            tags.get("addr:street"),
            tags.get("addr:suburb"),
        ]
        address = ", ".join(part for part in address_parts if part) or None

    return PharmacyResponse(
        id=f"osm:{element.get('type', 'object')}:{element['id']}",
        name=(
            tags.get("name")
            or tags.get("brand")
            or "Unnamed pharmacy (OpenStreetMap)"
        ),
        address=address,
        road_address=_format_road_address(
            address,
            tags.get("addr:suburb") or tags.get("addr:district"),
            tags.get("addr:city")
            or tags.get("addr:town")
            or tags.get("addr:village"),
        ),
        area=tags.get("addr:suburb") or tags.get("addr:district"),
        city=(
            tags.get("addr:city")
            or tags.get("addr:town")
            or tags.get("addr:village")
        ),
        phone=tags.get("phone") or tags.get("contact:phone"),
        is_active=True,
        is_verified=False,
        latitude=latitude,
        longitude=longitude,
        source="unverified_osm",
        status_badge="Community Map · স্টক তথ্য নেই",
    )


async def _fetch_osm_pharmacies(
    lat: float,
    lng: float,
    radius_meters: float,
) -> list[PharmacyResponse]:
    query = (
        "[out:json][timeout:4];"
        "("
        f'node["amenity"="pharmacy"](around:{radius_meters:.0f},{lat:.6f},{lng:.6f});'
        f'way["amenity"="pharmacy"](around:{radius_meters:.0f},{lat:.6f},{lng:.6f});'
        f'relation["amenity"="pharmacy"](around:{radius_meters:.0f},{lat:.6f},{lng:.6f});'
        ");out center tags;"
    )
    try:
        async with asyncio.timeout(OVERPASS_TIMEOUT_SECONDS):
            async with httpx.AsyncClient(
                timeout=OVERPASS_TIMEOUT_SECONDS,
                headers={"User-Agent": "HealthBridgeBD pharmacy discovery"},
            ) as client:
                response = await client.post(
                    OVERPASS_URL,
                    data={"data": query},
                )
                response.raise_for_status()
                payload = response.json()
    except (
        TimeoutError,
        httpx.RequestError,
        httpx.HTTPStatusError,
        ValueError,
    ) as error:
        logger.warning("OpenStreetMap pharmacy lookup failed: %s", error)
        return []

    elements = payload.get("elements") if isinstance(payload, dict) else None
    if not isinstance(elements, list):
        logger.warning("OpenStreetMap pharmacy response has no elements list")
        return []

    pharmacies = []
    for element in elements:
        if isinstance(element, dict):
            pharmacy = _osm_pharmacy(element)
            if pharmacy is not None:
                pharmacies.append(pharmacy)
    return pharmacies


def _sample_pharmacies(lat: float, lng: float) -> list[PharmacyResponse]:
    pharmacies = [
        PharmacyResponse(
            id=f"sample:{area.lower()}",
            name=f"Sample pharmacy - {area}",
            address=address,
            road_address=address,
            area=area,
            city="Dhaka",
            phone=None,
            is_active=True,
            is_verified=False,
            latitude=float(latitude),
            longitude=float(longitude),
            distance_km=_distance_km(
                lat,
                lng,
                float(latitude),
                float(longitude),
            ),
            source="sample",
            status_badge="Sample data",
        )
        for area, latitude, longitude, address in _DHAKA_SAMPLE_PHARMACIES
    ]
    return sorted(
        pharmacies,
        key=lambda pharmacy: pharmacy.distance_km or float("inf"),
    )


async def _seed_dhaka_pharmacies_if_empty(db: AsyncSession) -> None:
    count = await db.scalar(select(func.count()).select_from(Pharmacy))
    if count:
        return
    db.add_all(
        [
            Pharmacy(
                id=uuid.uuid4(),
                name=f"Sample pharmacy - {area}",
                owner_id=None,
                address=address,
                area=area,
                city="Dhaka",
                phone=None,
                opening_hours="Sample hours",
                is_active=True,
                is_verified=False,
                latitude=float(latitude),
                longitude=float(longitude),
                location=func.ST_SetSRID(
                    func.ST_MakePoint(float(longitude), float(latitude)),
                    4326,
                ),
            )
            for area, latitude, longitude, address in _DHAKA_SAMPLE_PHARMACIES
        ]
    )
    await db.commit()


async def _database_fallback_pharmacies(
    db: AsyncSession,
    lat: float,
    lng: float,
) -> list[PharmacyResponse]:
    result = await db.execute(
        select(Pharmacy)
        .where(Pharmacy.is_active.is_(True))
        .order_by(Pharmacy.area.asc(), Pharmacy.name.asc())
    )
    pharmacies = []
    for pharmacy in result.scalars().all():
        latitude = (
            float(pharmacy.latitude) if pharmacy.latitude is not None else None
        )
        longitude = (
            float(pharmacy.longitude) if pharmacy.longitude is not None else None
        )
        is_partner = pharmacy.owner_id is not None or pharmacy.is_verified
        pharmacies.append(
            PharmacyResponse(
                id=str(pharmacy.id),
                name=pharmacy.name,
                address=pharmacy.address,
                road_address=_format_road_address(
                    pharmacy.address,
                    pharmacy.area,
                    pharmacy.city,
                ),
                area=pharmacy.area,
                city=pharmacy.city,
                phone=pharmacy.phone,
                is_active=pharmacy.is_active,
                is_verified=pharmacy.is_verified,
                latitude=latitude,
                longitude=longitude,
                distance_km=(
                    _distance_km(lat, lng, latitude, longitude)
                    if latitude is not None and longitude is not None
                    else None
                ),
                source="partner" if is_partner else "sample",
                status_badge=(
                    "Partner pharmacy" if is_partner else "Sample data"
                ),
            )
        )
    return sorted(
        pharmacies,
        key=lambda pharmacy: (
            pharmacy.distance_km
            if pharmacy.distance_km is not None
            else float("inf")
        ),
    )


def _profile_response(pharmacy: Pharmacy) -> MyPharmacyResponse:
    return MyPharmacyResponse(
        id=str(pharmacy.id),
        name=pharmacy.name,
        address=pharmacy.address or "",
        area=pharmacy.area or "",
        city=pharmacy.city,
        dgda_license_number=pharmacy.dgda_license_number or "",
        phone=pharmacy.phone or "",
        opening_hours=pharmacy.opening_hours or "",
        latitude=(
            float(pharmacy.latitude) if pharmacy.latitude is not None else None
        ),
        longitude=(
            float(pharmacy.longitude) if pharmacy.longitude is not None else None
        ),
        is_verified=pharmacy.is_verified,
    )


def _require_pharmacy_role(user: User) -> None:
    if (
        not user.is_active
        or not user.role
        or user.role.name not in ("pharmacy", "pharmacy_owner")
    ):
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Active pharmacy owner account required",
        )


async def _my_pharmacy(db: AsyncSession, user: User) -> Pharmacy | None:
    result = await db.execute(
        select(Pharmacy)
        .where(Pharmacy.owner_id == user.id)
        .order_by(Pharmacy.id)
        .limit(1)
    )
    return result.scalar_one_or_none()


def _set_profile_fields(
    pharmacy: Pharmacy,
    payload: MyPharmacyCreate,
) -> None:
    for field in (
        "name",
        "address",
        "area",
        "city",
        "dgda_license_number",
        "phone",
        "opening_hours",
        "latitude",
        "longitude",
    ):
        setattr(pharmacy, field, getattr(payload, field))
    pharmacy.location = func.ST_SetSRID(
        func.ST_MakePoint(payload.longitude, payload.latitude),
        4326,
    )


@router.get(
    "/my-pharmacy",
    response_model=MyPharmacyResponse | None,
)
async def get_my_pharmacy(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    _require_pharmacy_role(current_user)
    pharmacy = await _my_pharmacy(db, current_user)
    return _profile_response(pharmacy) if pharmacy is not None else None


@router.post(
    "/my-pharmacy",
    response_model=MyPharmacyResponse,
    status_code=status.HTTP_201_CREATED,
)
async def register_my_pharmacy(
    payload: MyPharmacyCreate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    _require_pharmacy_role(current_user)
    if await _my_pharmacy(db, current_user) is not None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="A pharmacy profile is already registered for this account",
        )

    pharmacy = Pharmacy(
        id=uuid.uuid4(),
        owner_id=current_user.id,
        is_active=True,
        is_verified=False,
    )
    _set_profile_fields(pharmacy, payload)
    db.add(pharmacy)
    try:
        await db.commit()
    except IntegrityError as error:
        await db.rollback()
        logger.warning("Pharmacy registration conflict: %s", error)
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="A pharmacy profile is already registered for this account",
        ) from error
    await db.refresh(pharmacy)
    return _profile_response(pharmacy)


@router.put(
    "/my-pharmacy",
    response_model=MyPharmacyResponse,
)
async def update_my_pharmacy(
    payload: MyPharmacyCreate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
):
    _require_pharmacy_role(current_user)
    pharmacy = await _my_pharmacy(db, current_user)
    if pharmacy is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Register a pharmacy profile before updating it",
        )

    _set_profile_fields(pharmacy, payload)
    pharmacy.is_verified = False
    await db.commit()
    await db.refresh(pharmacy)
    return _profile_response(pharmacy)


@router.get("/nearby", response_model=NearbyPharmacyResponse)
async def find_nearby_pharmacies(
    lat: float = Query(..., ge=-90, le=90, description="User latitude"),
    lng: float = Query(..., ge=-180, le=180, description="User longitude"),
    radius_km: float = Query(
        5.0,
        gt=0,
        le=50,
        description="Search radius in kilometers",
    ),
    db: AsyncSession = Depends(get_db),
) -> NearbyPharmacyResponse:
    radius_meters = radius_km * 1000
    query = text(
        """
        SELECT
            id,
            name,
            address,
            area,
            city,
            phone,
            is_active,
            is_verified,
            owner_id,
            latitude,
            longitude,
            ST_Distance(
                location::geography,
                ST_SetSRID(ST_MakePoint(:lng, :lat), 4326)::geography
            ) / 1000 AS distance_km
        FROM pharmacies
        WHERE is_active = true
          AND ST_DWithin(
              location::geography,
              ST_SetSRID(ST_MakePoint(:lng, :lat), 4326)::geography,
              :radius_meters
          )
        ORDER BY distance_km ASC
        """
    )
    local_pharmacies = []
    partner_count = 0
    try:
        result = await db.execute(
            query,
            {
                "lat": lat,
                "lng": lng,
                "radius_meters": radius_meters,
            },
        )
        for row in result.mappings().all():
            data = dict(row)
            # The database returns a UUID object, not text.
            data["id"] = str(data["id"])
            owner_id = data.pop("owner_id", None)
            is_partner = owner_id is not None or bool(data["is_verified"])
            partner_count += int(is_partner)
            data["source"] = "partner" if is_partner else "sample"
            data["status_badge"] = (
                "Partner pharmacy" if is_partner else "Sample data"
            )
            data["road_address"] = _format_road_address(
                data.get("address"),
                data.get("area"),
                data.get("city"),
            )
            local_pharmacies.append(PharmacyResponse.model_validate(data))
    except SQLAlchemyError as error:
        logger.warning("Geospatial pharmacy query failed: %s", error)
        await db.rollback()
    except Exception as error:
        logger.warning("Unexpected geospatial pharmacy error: %s", error)
        try:
            await db.rollback()
        except Exception:
            pass

    if not local_pharmacies:
        try:
            await _seed_dhaka_pharmacies_if_empty(db)
            local_pharmacies = await _database_fallback_pharmacies(
                db,
                lat,
                lng,
            )
        except Exception as error:
            logger.warning("Database pharmacy fallback failed: %s", error)
            try:
                await db.rollback()
            except Exception:
                pass

    osm_pharmacies = []
    if partner_count < MIN_PARTNER_COUNT:
        try:
            osm_pharmacies = await _fetch_osm_pharmacies(
                lat,
                lng,
                radius_meters,
            )
        except (httpx.HTTPError, TimeoutError, ValueError) as error:
            logger.warning("OpenStreetMap pharmacy lookup failed: %s", error)
            osm_pharmacies = []
        partner_locations = [
            pharmacy
            for pharmacy in local_pharmacies
            if pharmacy.source == "partner"
            and pharmacy.latitude is not None
            and pharmacy.longitude is not None
        ]
        for osm_pharmacy in osm_pharmacies:
            if osm_pharmacy.latitude is None or osm_pharmacy.longitude is None:
                continue
            if any(
                _distance_km(
                    float(partner.latitude),
                    float(partner.longitude),
                    osm_pharmacy.latitude,
                    osm_pharmacy.longitude,
                )
                < 0.05
                for partner in partner_locations
            ):
                continue
            osm_pharmacy.distance_km = _distance_km(
                lat,
                lng,
                osm_pharmacy.latitude,
                osm_pharmacy.longitude,
            )
            if osm_pharmacy.distance_km <= radius_km:
                local_pharmacies.append(osm_pharmacy)

    if not local_pharmacies:
        local_pharmacies = _sample_pharmacies(lat, lng)

    for item in local_pharmacies:
        if not item.road_address:
            item.road_address = _format_road_address(
                item.address,
                item.area,
                item.city,
            )
        if (
            item.distance_km is None
            and item.latitude is not None
            and item.longitude is not None
        ):
            item.distance_km = _distance_km(
                lat,
                lng,
                float(item.latitude),
                float(item.longitude),
            )

    pharmacies = sorted(
        local_pharmacies,
        key=lambda pharmacy: (
            pharmacy.distance_km
            if pharmacy.distance_km is not None
            else float("inf")
        ),
    )
    if any(item.source == "unverified_osm" for item in pharmacies):
        data_label = (
            "Partner and sample entries plus unverified OpenStreetMap data"
        )
    elif any(item.source == "sample" for item in pharmacies):
        data_label = "Sample pharmacy entries; registered partner data may vary"
    else:
        data_label = "Registered partner pharmacy data"

    return NearbyPharmacyResponse(
        total=len(pharmacies),
        pharmacies=pharmacies,
        data_label=data_label,
    )
