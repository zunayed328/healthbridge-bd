from pydantic_settings import BaseSettings
from typing import List


class Settings(BaseSettings):
    APP_NAME: str = "HealthBridge BD"
    APP_VERSION: str = "0.1.0"
    DEBUG: bool = False
    SECRET_KEY: str

    DATABASE_URL: str
    DATABASE_SYNC_URL: str
    REDIS_URL: str = "redis://localhost:6379/0"

    FIREBASE_PROJECT_ID: str = ""
    FIREBASE_CREDENTIALS_PATH: str = ""
    GEMINI_API_KEY: str = ""
    GEMINI_MODEL: str = "gemini-3.8-flash"
    SSLCOMMERZ_STORE_ID: str = ""
    SSLCOMMERZ_STORE_PASSWD: str = ""
    SSLCOMMERZ_IS_SANDBOX: bool = True
    PUBLIC_API_URL: str = "http://localhost:8000"
    SMTP_HOST: str = "smtp.gmail.com"
    SMTP_PORT: int = 587
    SMTP_USE_TLS: bool = True
    SMTP_USERNAME: str = ""
    SMTP_PASSWORD: str = ""
    SMTP_FROM_EMAIL: str = ""
    SMTP_FROM_NAME: str = "HealthBridge BD"
    OTP_EXPIRE_SECONDS: int = 300
    OTP_RESEND_COOLDOWN_SECONDS: int = 60
    OTP_MAX_ATTEMPTS: int = 5
    UPLOADS_DIR: str = "uploads"

    ALLOWED_ORIGINS: List[str] = ["http://localhost:3000"]
    # Extra web addresses (such as a custom domain), separated by commas.
    CORS_ORIGINS: str = "http://localhost:3000"
    # Local development on any port, and the free web hosts used for the demo.
    CORS_ORIGIN_REGEX: str = (
        r"http://(localhost|127\.0\.0\.1)(:\d{1,5})?"
        r"|https://([a-z0-9-]+\.)+(vercel\.app|netlify\.app|pages\.dev)"
    )

    class Config:
        env_file = ".env"
        case_sensitive = True
        extra = "ignore"


settings = Settings()
