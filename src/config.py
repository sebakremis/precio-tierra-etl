"""Carga y validación de configuración del entorno para el ETL."""

import os
from dataclasses import dataclass
from pathlib import Path

from dotenv import load_dotenv

# Carga el archivo .env ubicado en la raíz del repositorio
ROOT_DIR = Path(__file__).resolve().parent.parent
load_dotenv(ROOT_DIR / ".env")


def _get_required_env(name: str) -> str:
    """Obtiene una variable de entorno obligatoria o lanza un error claro."""
    value = os.getenv(name)
    if not value:
        raise ValueError(f"Falta la variable de entorno obligatoria: {name}")
    return value


@dataclass(frozen=True)
class DBConfig:
    host: str
    port: int
    name: str
    user: str
    password: str
    schema: str


@dataclass(frozen=True)
class Settings:
    db: DBConfig
    data_dir: Path


def get_settings() -> Settings:
    """Construye y valida la configuración del proyecto."""
    db_config = DBConfig(
        host=_get_required_env("DB_HOST"),
        port=int(os.getenv("DB_PORT", "5432")),
        name=_get_required_env("DB_NAME"),
        user=_get_required_env("DB_USER"),
        password=_get_required_env("DB_PASSWORD"),
        schema=os.getenv("DB_SCHEMA", "precio_tierra"),
    )

    data_dir = Path(_get_required_env("DATA_DIR")).expanduser().resolve()
    if not data_dir.exists():
        raise FileNotFoundError(
            f"La ruta DATA_DIR no existe o no está montada: {data_dir}"
        )

    return Settings(db=db_config, data_dir=data_dir)