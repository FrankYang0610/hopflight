from functools import lru_cache

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    """Runtime settings loaded from environment variables or a local .env file."""

    app_name: str = "Multi-Stop Flight Finder API"
    api_v1_prefix: str = "/api/v1"
    duffel_api_token: str | None = None
    duffel_base_url: str = "https://api.duffel.com"
    duffel_version: str = "v2"
    duffel_timeout_seconds: float = 45.0

    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        case_sensitive=False,
        extra="ignore",
    )


@lru_cache
def get_settings() -> Settings:
    return Settings()
