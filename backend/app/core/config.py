from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env")

    app_name: str = "Fleet Maintenance & Parts Inventory API"
    database_url: str
    redis_url: str = "redis://localhost:6379/0"
    secret_key: str


settings = Settings()