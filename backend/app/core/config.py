"""Configuration lue dans l'environnement (préfixe DGP_). Aucun secret par défaut."""
from functools import lru_cache

from pydantic import field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_prefix="DGP_", env_file=".env", extra="ignore")

    env: str = "development"
    database_url: str = "postgresql+psycopg://dgp:dgp@localhost:5432/dgp"
    jwt_secret: str = ""
    jwt_algorithm: str = "HS256"
    jwt_issuer: str = "douane-guinee-pro"
    access_token_minutes: int = 15
    refresh_token_days: int = 30
    login_max_failures: int = 5
    login_max_failures_per_ip: int = 30
    login_window_seconds: int = 900
    rate_limit_per_minute: int = 120
    password_min_length: int = 10
    cors_origins: list[str] = []
    page_size_max: int = 100

    @field_validator("jwt_secret")
    @classmethod
    def secret_strength(cls, v: str) -> str:
        if len(v) < 32:
            raise ValueError("DGP_JWT_SECRET doit contenir au moins 32 caractères")
        return v


@lru_cache
def get_settings() -> Settings:
    return Settings()
