"""Limpieza, normalización y validación de DataFrames de DIEA-MGAP."""

import pandas as pd

# Mapeo base de columnas de DIEA -> esquema PostgreSQL
BASE_COLUMN_MAP = {
    "ano": "anio",
    "Sem": "semestre",
    "idDepto": "departamento_id",
    "DEPCOD": "departamento_id",
    "montous_sum": "monto_usd",
    "montot_sum": "monto_usd",
    "suptran_sum": "superficie_ha",
    "cuenta_sum": "num_contratos",
    "Escala_Plazo": "escala_plazo",
    "ESCALA SUP": "escala_superficie",
    "EscalaPrecioDeLaTierra_2": "escala_precio",
    "Escala_Precio": "escala_precio",
    "destino": "destino_productivo",
}


def _normalize_columns(df: pd.DataFrame) -> pd.DataFrame:
    """Renombra columnas conocidas ignorando mayúsculas/minúsculas."""
    lower_map = {k.lower(): v for k, v in BASE_COLUMN_MAP.items()}
    rename_dict = {
        col: lower_map[col.lower()]
        for col in df.columns
        if col.lower() in lower_map
    }
    return df.rename(columns=rename_dict)


def _clean_metrics(df: pd.DataFrame, include_contratos: bool = True) -> pd.DataFrame:
    """Convierte métricas a numérico y filtra filas inválidas para los CHECK de BD."""
    df = df.copy()

    df["anio"] = pd.to_numeric(df["anio"], errors="raise").astype("int64")
    df["monto_usd"] = pd.to_numeric(df["monto_usd"], errors="coerce").round(2)
    df["superficie_ha"] = pd.to_numeric(df["superficie_ha"], errors="coerce").round(2)

    valid_mask = (
        df["anio"].between(1990, 2100)
        & df["superficie_ha"].notna()
        & (df["superficie_ha"] > 0)
        & df["monto_usd"].notna()
        & (df["monto_usd"] >= 0)
    )

    if include_contratos:
        df["num_contratos"] = pd.to_numeric(df["num_contratos"], errors="coerce")
        valid_mask &= df["num_contratos"].notna() & (df["num_contratos"] > 0)

    dropped = (~valid_mask).sum()
    if dropped > 0:
        print(f"[transform] Advertencia: se descartaron {dropped} filas inválidas.")

    df = df.loc[valid_mask].copy()
    if include_contratos:
        df["num_contratos"] = df["num_contratos"].astype("int64")
    return df


def transform_depto(df: pd.DataFrame) -> pd.DataFrame:
    """
    Transforma tablas semestrales por departamento
    (fact_compraventa_depto y fact_arrendamiento_depto).
    """
    df = _normalize_columns(df)
    required = [
        "anio",
        "semestre",
        "departamento_id",
        "superficie_ha",
        "monto_usd",
        "num_contratos",
    ]
    _validate_required_columns(df, required)

    df = _clean_metrics(df)
    df["semestre"] = pd.to_numeric(df["semestre"], errors="raise").astype("int64")
    df["departamento_id"] = pd.to_numeric(df["departamento_id"], errors="raise").astype("int64")

    # Valida códigos oficiales de semestre y departamento
    df = df[
        df["semestre"].isin([1, 2, 999])
        & df["departamento_id"].between(1, 19)
    ].copy()

    return df[required].reset_index(drop=True)


def transform_anual_categoria(
    df: pd.DataFrame,
    cat_col: str,
    include_contratos: bool = True,
) -> pd.DataFrame:
    """
    Transforma tablas anuales agrupadas por categoría.
    Usar include_contratos=False cuando el archivo fuente no incluya 'num_contratos'
    (ej. fact_arrendamiento_destino).
    """
    df = _normalize_columns(df)
    required = ["anio", cat_col, "superficie_ha", "monto_usd"]
    if include_contratos:
        required.append("num_contratos")

    _validate_required_columns(df, required)

    df = _clean_metrics(df, include_contratos=include_contratos)
    df[cat_col] = df[cat_col].astype(str).str.strip()
    df = df[df[cat_col] != ""].copy()

    return df[required].reset_index(drop=True)


def _validate_required_columns(df: pd.DataFrame, required: list[str]) -> None:
    missing = [col for col in required if col not in df.columns]
    if missing:
        raise ValueError(
            f"Faltan columnas requeridas tras renombrar: {missing}. "
            f"Columnas encontradas: {list(df.columns)}"
        )