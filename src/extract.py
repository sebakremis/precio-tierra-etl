"""Lectura de archivos Excel (.xlsx) crudos de DIEA-MGAP."""

from pathlib import Path

import pandas as pd


def read_raw_file(file_path: Path, sheet_name: str | int = 0) -> pd.DataFrame:
    """
    Lee un archivo .xlsx y devuelve un DataFrame con encabezados limpios.
    Por defecto lee la primera hoja (sheet_name=0).
    """
    if not file_path.exists():
        raise FileNotFoundError(f"No se encontró el archivo: {file_path}")

    if file_path.suffix.lower() != ".xlsx":
        raise ValueError(f"Se esperaba un archivo .xlsx, se recibió: {file_path.name}")

    df = pd.read_excel(file_path, sheet_name=sheet_name, engine="openpyxl")
    df.columns = [str(col).strip() for col in df.columns]
    return df