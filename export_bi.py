"""Exporta las vistas analíticas y tablas complementarias a CSV para Tableau Public."""

from decimal import Decimal
from pathlib import Path

import pandas as pd

from src.config import get_settings
from src.load import get_connection

# Objetos del esquema precio_tierra a exportar
VIEWS_TO_EXPORT = [
    "vw_resumen_nacional_anual",
    "vw_depto_anual_cap_rate",
    "vw_depto_semestral",
    "vw_arrendamiento_plazo",
    "vw_arrendamiento_destino",
]

EXTRA_TABLES_TO_EXPORT = [
    "fact_compraventa_escala_sup",
    "fact_compraventa_escala_precio",
    "fact_arrendamiento_escala_precio",
]


def _fetch_dataframe(query: str, db) -> pd.DataFrame:
    """Ejecuta una consulta usando psycopg2 y convierte Decimal a float64."""
    with get_connection(db) as conn:
        with conn.cursor() as cur:
            cur.execute(query)
            cols = [desc[0] for desc in cur.description]
            df = pd.DataFrame(cur.fetchall(), columns=cols)
            for col in df.columns:
                non_null = df[col].dropna()
                if (
                    df[col].dtype == "object"
                    and not non_null.empty
                    and df[col].dropna().map(lambda x: isinstance(x, Decimal)).all()
                ):
                    df[col] = df[col].astype(float)
            return df


def export_for_bi() -> None:
    settings = get_settings()
    schema = settings.db.schema

    # Guarda los CSV junto a tus datos en DATA_DIR/exports_bi (fuera del repo Git)
    output_dir: Path = settings.data_dir / "exports_bi"
    output_dir.mkdir(parents=True, exist_ok=True)

    print(f"[export] Exportando desde esquema '{schema}' hacia: {output_dir}\n")

    for obj_name in VIEWS_TO_EXPORT + EXTRA_TABLES_TO_EXPORT:
        df = _fetch_dataframe(f"SELECT * FROM {schema}.{obj_name};", settings.db)
        out_path = output_dir / f"{obj_name}.csv"
        # utf-8-sig asegura que Tableau reconozca tildes (ej. Paysandú, Río Negro)
        df.to_csv(out_path, index=False, encoding="utf-8-sig")
        print(f"[ok] {obj_name}.csv -> {len(df)} filas")

    print("\n[export] Exportación finalizada.")


if __name__ == "__main__":
    export_for_bi()