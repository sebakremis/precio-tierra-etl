"""Orquestador principal del pipeline ETL para Precio de la Tierra (DIEA - MGAP)."""

from dataclasses import dataclass

from src.config import get_settings
from src.extract import read_raw_file
from src.load import upsert_dataframe
from src.transform import transform_anual_categoria, transform_depto


@dataclass(frozen=True)
class DatasetJob:
    """Define la configuración de carga para cada tabla destino."""

    filename: str
    table_name: str
    conflict_cols: list[str]
    transform_type: str  # "depto" o "anual_categoria"
    cat_col: str | None = None
    sheet_name: str | int = 0
    include_contratos: bool = True


# Ajustar los nombres de archivo (.xlsx) para que coincidan con la carpeta DATA_DIR
DATASETS: list[DatasetJob] = [
    # --- Tablas semestrales por departamento ---
    DatasetJob(
        filename="compraventas-por-semestre-ao-y-departamento.xlsx",
        table_name="fact_compraventa_depto",
        conflict_cols=["anio", "semestre", "departamento_id"],
        transform_type="depto",
    ),
    DatasetJob(
        filename="arrendamientos-por-departamento.xlsx",
        table_name="fact_arrendamiento_depto",
        conflict_cols=["anio", "semestre", "departamento_id"],
        transform_type="depto",
    ),
    # --- Tablas anuales por escala y destino ---
    DatasetJob(
        filename="compraventas-por-escala-de-superficie-y-ao.xlsx",
        table_name="fact_compraventa_escala_sup",
        conflict_cols=["anio", "escala_superficie"],
        transform_type="anual_categoria",
        cat_col="escala_superficie",
    ),
    DatasetJob(
        filename="compraventas-por-escala-de-precio-y-ao.xlsx",
        table_name="fact_compraventa_escala_precio",
        conflict_cols=["anio", "escala_precio"],
        transform_type="anual_categoria",
        cat_col="escala_precio",
    ),
    DatasetJob(
        filename="arrendamientos-por-escala-de-plazo.xlsx",
        table_name="fact_arrendamiento_escala_plazo",
        conflict_cols=["anio", "escala_plazo"],
        transform_type="anual_categoria",
        cat_col="escala_plazo",
    ),
    DatasetJob(
        filename="arrendamientos-por-escala-de-precio.xlsx",
        table_name="fact_arrendamiento_escala_precio",
        conflict_cols=["anio", "escala_precio"],
        transform_type="anual_categoria",
        cat_col="escala_precio",
    ),
    DatasetJob(
        filename="arrendamientos-por-destino.xlsx",
        table_name="fact_arrendamiento_destino",
        conflict_cols=["anio", "destino_productivo"],
        transform_type="anual_categoria",
        cat_col="destino_productivo",
        include_contratos=False,
    ),
]


def run_pipeline() -> None:
    settings = get_settings()
    print(f"[pipeline] Iniciando ETL desde: {settings.data_dir}")
    print(f"[pipeline] Esquema destino: {settings.db.schema}\n")

    total_rows = 0
    processed_tables = 0

    for job in DATASETS:
        file_path = settings.data_dir / job.filename
        if not file_path.exists():
            print(f"[skip] Archivo no encontrado, se omite: {file_path.name}")
            continue

        print(f"--- Procesando {job.filename} -> {job.table_name} ---")
        raw_df = read_raw_file(file_path, sheet_name=job.sheet_name)

        if job.transform_type == "depto":
            clean_df = transform_depto(raw_df)
        elif job.transform_type == "anual_categoria" and job.cat_col:
            clean_df = transform_anual_categoria(
                raw_df, 
                cat_col=job.cat_col,
                include_contratos=job.include_contratos,
                )
        else:
            raise ValueError(f"Configuración inválida para el job: {job.table_name}")

        rows = upsert_dataframe(
            df=clean_df,
            table_name=job.table_name,
            conflict_cols=job.conflict_cols,
            db=settings.db,
        )
        total_rows += rows
        processed_tables += 1

    print(
        f"\n[pipeline] Finalizado. Tablas procesadas: {processed_tables} | "
        f"Total de filas (UPSERT): {total_rows}"
    )


if __name__ == "__main__":
    run_pipeline()