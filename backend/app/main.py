from pathlib import Path

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles
from app.core.config import settings
from app.api.v1.auth import router as auth_router
from app.api.v1.medicines import router as medicines_router
from app.api.v1.pharmacies import router as pharmacies_router
from app.api.v1.inventory import router as inventory_router
from app.api.v1.passport import router as passport_router
from app.api.v1.ml import router as ml_router
from app.api.v1.admin import router as admin_router
from app.api.v1.webhooks import router as webhooks_router
from app.api.v1.demo import router as demo_router
from app.api.v1.community import router as community_router
from app.api.v1.search import router as search_router
from app.api.v1.pharmacy_owner import router as pharmacy_owner_router
from app.api.v1.ai_assistant import router as ai_assistant_router
from app.api.v1.health_chat import router as health_chat_router
from app.api.v1.doctors import router as doctors_router
from app.api.v1.clinical import router as clinical_router
from app.api.v1.prescriptions import router as prescriptions_router
from app.api.v1.payments import router as payments_router
from app.api.v1.users import router as users_router
from app.api.v1.orders import router as orders_router

app = FastAPI(
    title=settings.APP_NAME,
    version=settings.APP_VERSION,
    debug=settings.DEBUG,
    docs_url="/docs",
    redoc_url="/redoc",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=[
        origin.strip()
        for origin in settings.CORS_ORIGINS.split(",")
        if origin.strip()
    ],
    allow_origin_regex=settings.CORS_ORIGIN_REGEX or None,
    allow_credentials=True,
    allow_methods=["GET", "POST", "PUT", "PATCH", "DELETE"],
    allow_headers=["Authorization", "Content-Type"],
)

app.include_router(auth_router, prefix="/api/v1")
app.include_router(medicines_router, prefix="/api/v1")
app.include_router(pharmacies_router, prefix="/api/v1")
app.include_router(inventory_router, prefix="/api/v1")
app.include_router(passport_router, prefix="/api/v1")
app.include_router(ml_router, prefix="/api/v1")
app.include_router(admin_router, prefix="/api/v1")
app.include_router(webhooks_router, prefix="/api/v1")
app.include_router(demo_router, prefix="/api/v1")
app.include_router(community_router, prefix="/api/v1")
app.include_router(search_router, prefix="/api/v1")
app.include_router(pharmacy_owner_router, prefix="/api/v1")
app.include_router(ai_assistant_router, prefix="/api/v1")
app.include_router(health_chat_router, prefix="/api/v1")
app.include_router(doctors_router, prefix="/api/v1")
app.include_router(clinical_router, prefix="/api/v1")
app.include_router(prescriptions_router, prefix="/api/v1")
app.include_router(payments_router, prefix="/api/v1")
app.include_router(users_router, prefix="/api/v1")
app.include_router(orders_router, prefix="/api/v1")
uploads_directory = Path(settings.UPLOADS_DIR)
uploads_directory.mkdir(parents=True, exist_ok=True)
app.mount("/uploads", StaticFiles(directory=uploads_directory), name="uploads")


@app.on_event("startup")
async def startup_event():
    from app.core.database import AsyncSessionLocal
    from app.core.seeder import seed_initial_data

    async with AsyncSessionLocal() as db:
        await seed_initial_data(db)


@app.get("/")
async def root():
    return {
        "app": settings.APP_NAME,
        "version": settings.APP_VERSION,
        "status": "running",
        "message": "HealthBridge BD API is live!",
    }


@app.get("/health")
async def health_check():
    return {"status": "ok"}
