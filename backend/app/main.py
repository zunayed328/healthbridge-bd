from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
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
from app.api.v1.search import router as search_router
from app.api.v1.pharmacy_owner import router as pharmacy_owner_router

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
app.include_router(search_router, prefix="/api/v1")
app.include_router(pharmacy_owner_router, prefix="/api/v1")


@app.on_event("startup")
async def startup_event():
    from app.core.database import AsyncSessionLocal
    from app.core.seeder import seed_roles

    async with AsyncSessionLocal() as db:
        await seed_roles(db)
        if settings.SEED_DEMO_DATA:
            from app.core.medicine_seeder import seed_medicines
            from app.core.pharmacy_seeder import seed_pharmacies
            from app.core.inventory_seeder import seed_inventory
            from app.core.design_seeder import seed_design_batch2

            await seed_medicines(db)
            await seed_pharmacies(db)
            await seed_inventory(db)
            await seed_design_batch2(db)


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
