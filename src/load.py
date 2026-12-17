"""Carga idempotente (UPSERT) de DataFrames limpios hacia PostgreSQL."""

from collections.abc import Sequence

import pandas as pd
import psycopg2
from psycopg2 import sql
from psycopg2.extras import execute_values

from src.config import DBConfig


def get_connection(db: DBConfig):
    """Abre y devuelve una conexión a PostgreSQL."""
    return psycopg2.connect(
        host=db.host,
        port=db.port,
        dbname=db.name,
        user=db.user,
        password=db.password,
    )


def upsert_dataframe(
    df: pd.DataFrame,
    table_name: str,
    conflict_cols: Sequence[str],
    db: DBConfig,
    page_size: int = 1000,
) -> int:
    """
    Inserta o actualiza un DataFrame en PostgreSQL usando ON CONFLICT DO UPDATE.

    Args:
        df: DataFrame ya validado y con columnas exactas de la tabla destino.
        table_name: Nombre de la tabla (sin esquema), ej. 'fact_compraventa_depto'.
        conflict_cols: Columnas que forman la restricción UNIQUE/PK.
        db: Configuración de conexión (DBConfig desde src.config).
        page_size: Tamaño del lote para execute_values.

    Returns:
        Cantidad de filas procesadas.
    """
    if df.empty:
        print(f"[load] {db.schema}.{table_name}: DataFrame vacío, sin cambios.")
        return 0

    columns = list(df.columns)
    update_cols = [col for col in columns if col not in conflict_cols]

    # Construye la sentencia INSERT ... ON CONFLICT ... DO UPDATE de forma segura
    col_identifiers = sql.SQL(", ").join(map(sql.Identifier, columns))
    conflict_identifiers = sql.SQL(", ").join(map(sql.Identifier, conflict_cols))

    if update_cols:
        update_assignments = sql.SQL(", ").join(
            sql.SQL("{col} = EXCLUDED.{col}").format(col=sql.Identifier(col))
            for col in update_cols
        )
        conflict_action = sql.SQL("DO UPDATE SET {}").format(update_assignments)
    else:
        conflict_action = sql.SQL("DO NOTHING")

    query = sql.SQL(
        """
        INSERT INTO {schema}.{table} ({cols})
        VALUES %s
        ON CONFLICT ({conflict_cols})
        {conflict_action};
        """
    ).format(
        schema=sql.Identifier(db.schema),
        table=sql.Identifier(table_name),
        cols=col_identifiers,
        conflict_cols=conflict_identifiers,
        conflict_action=conflict_action,
    )

    # Convierte filas a tuplas nativas de Python (itertuples evita tipos numpy incompatibles)
    rows = [tuple(row) for row in df.itertuples(index=False, name=None)]

    with get_connection(db) as conn:
        with conn.cursor() as cur:
            execute_values(cur, query, rows, page_size=page_size)

    print(f"[load] {db.schema}.{table_name}: {len(rows)} filas procesadas (UPSERT).")
    return len(rows)