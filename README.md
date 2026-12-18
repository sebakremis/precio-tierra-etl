# 🌾 Precio de la Tierra en Uruguay — ETL & Analytics Dashboard

Pipeline de ingeniería de datos (*end-to-end*) y capa analítica en PostgreSQL para procesar, auditar y visualizar los datos históricos del mercado de tierras en Uruguay (compraventas y arrendamientos), publicados por **DIEA – MGAP**.

### 📥 Origen de los datos

Los datos se descargan buscando `serie precio de la tierra` en el Catálogo de Datos Abiertos de Uruguay: [catalogodatos.gub.uy](https://catalogodatos.gub.uy).

| Compraventas | Arrendamientos |
| :--- | :--- |
| Por semestre, año y departamento | Por departamento |
| Por escala de superficie y año | Por escala de precio |
| Por escala de precio y año | Por escala de plazo |
| | Por destino |

El proyecto transforma los 7 archivos Excel heterogéneos en un esquema relacional normalizado (`precio_tierra`), aplica lógica de negocio en vistas SQL (promedios ponderados reales, **Cap Rate Bruto** implícito y variaciones interanuales) y exporta los datos listos para un dashboard interactivo en **Tableau Public**.

---

## 🏗️ Arquitectura del Proyecto

```text
Archivos Excel (DIEA - MGAP)
        │
        ▼
  [ main.py ]  ──► Extracción, limpieza, normalización y validación (Python / Pandas)
        │
        ▼
  PostgreSQL (esquema: precio_tierra)
   ├── 7 Tablas de hechos (fact_*) con carga idempotente (UPSERT)
   ├── Dimensión departamental (dim_departamento)
   └── 5 Vistas analíticas (03_views_analytics.sql)
        │
        ├──► [ notebooks/01_eda_audit.ipynb ]  ──► Auditoría de calidad y reconciliación
        │
        └──► [ export_bi.py ]  ──► 8 CSVs (utf-8-sig) ──► Tableau Public Dashboard
```

---

## 📁 Estructura del Repositorio

```text
precio-tierra-etl/
├── sql/
│   ├── 01_schema.sql              # Definición de tablas y restricciones del esquema precio_tierra
│   ├── 02_seed_dim.sql            # Carga de la dimensión de los 19 departamentos de Uruguay
│   └── 03_views_analytics.sql     # Vistas analíticas (USD/ha ponderado, Cap Rate Bruto, YoY)
├── src/
│   ├── config.py                  # Gestión de configuración y variables de entorno
│   ├── extract.py                 # Lectura de archivos Excel de origen
│   ├── transform.py               # Limpieza y normalización de métricas y dimensiones
│   └── load.py                    # Conexión psycopg2 y carga UPSERT idempotente
├── notebooks/
│   └── 01_eda_audit.ipynb         # Auditoría de conteos, nulos, reconciliación cruzada y calidad
├── main.py                        # Orquestador principal del pipeline ETL
├── export_bi.py                   # Exportador de vistas y tablas complementarias a CSV para BI
├── .env.example                   # Plantilla de variables de entorno
└── requirements.txt               # Dependencias de Python
```

*(Nota: Los archivos `.xlsx` originales y los CSV exportados en `exports_bi/` se almacenan fuera del repositorio, definidos mediante la variable `DATA_DIR`).*

---

## 📊 Fuentes de Datos y Modelo en PostgreSQL

El pipeline procesa **7 archivos Excel** de origen y carga **2.722 filas** mediante `UPSERT` idempotente en las siguientes tablas del esquema `precio_tierra`:

| Tabla | Descripción | Filas procesadas |
| :--- | :--- | ---: |
| `fact_compraventa_depto` | Compraventas por semestre, año y departamento | 911 |
| `fact_arrendamiento_depto` | Arrendamientos por semestre, año y departamento | 817 |
| `fact_compraventa_escala_sup` | Compraventas por escala de superficie y año | 157 |
| `fact_compraventa_escala_precio` | Compraventas por escala de precio y año | 286 |
| `fact_arrendamiento_escala_plazo` | Arrendamientos por escala de plazo | 112 |
| `fact_arrendamiento_escala_precio` | Arrendamientos por escala de precio | 177 |
| `fact_arrendamiento_destino` | Arrendamientos por destino productivo | 262 |
| **Total** | | **2.722** |

---

## 🧮 Capa Analítica (`sql/03_views_analytics.sql`)

Toda la lógica de negocio vive en PostgreSQL para garantizar una **única fuente de la verdad (*Single Source of Truth*)**:

* **Promedios ponderados reales:** Se calcula `SUM(monto_usd) / NULLIF(SUM(superficie_ha), 0)` en lugar de promediar promedios simples, evitando distorsiones por departamentos o años con bajo volumen.
* **Cap Rate Bruto implícito:** Relación entre la renta anual ponderada y el valor de compra ponderado: `(arr_usd_ha / cv_usd_ha) * 100`.
* **Variación interanual (YoY):** Calculada con funciones de ventana (`LAG()`) tanto a nivel nacional como por departamento, plazo y destino.
* **Control de calidad de datos:**
  * `semestre = 999` (registros sin dato semestral) se conserva en los agregados anuales y se excluye en `vw_depto_semestral`.
  * La categoría `'Sin dato'` en plazos se aisla en `vw_arrendamiento_plazo` mediante la bandera `es_sin_dato`, exponiendo la participación tanto sobre el total como sobre los contratos con dato (`share_ha_con_dato_pct`).

### Vistas creadas
1. `vw_resumen_nacional_anual` — Serie anual nacional con USD/ha, Cap Rate Bruto y variación YoY.
2. `vw_depto_anual_cap_rate` — Panel anual por departamento listo para mapas coropléticos.
3. `vw_depto_semestral` — Evolución semestral limpia (`S1` y `S2`) por departamento.
4. `vw_arrendamiento_plazo` — Distribución y precios por tramo de plazo.
5. `vw_arrendamiento_destino` — Composición y evolución por destino productivo.

---

## 📈 Dashboard en Tableau Public

El script `export_bi.py` genera **8 archivos CSV** en `DATA_DIR/exports_bi/` con codificación `utf-8-sig` (para preservar tildes en nombres como *Paysandú*, *Río Negro* y *Tacuarembó* en la geocodificación de mapas):

* **5 vistas analíticas** (`vw_*.csv`).
* **3 tablas de escala** sin vista propia (`fact_compraventa_escala_sup.csv`, `fact_compraventa_escala_precio.csv`, `fact_arrendamiento_escala_precio.csv`).

### Características clave del dashboard
* **Fuentes independientes** para evitar productos cartesianos entre distintas granularidades.
* **Parámetro global de año (`P_Anio`)** que sincroniza en simultáneo KPIs nacionales/departamentales y el mapa coroplético.
* **KPIs ponderados dinámicos** (`SUM/SUM`) que responden al filtro de selección del mapa por departamento.

---

## ⚙️ Cómo reproducir el proyecto

### 1. Clonar el repositorio y crear el entorno virtual
```bash
git clone https://github.com/sebakremis/precio-tierra-etl.git
cd precio-tierra-etl
python -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
```

### 2. Configurar variables de entorno
Copiá `.env.example` a `.env` y completá tus credenciales de PostgreSQL y la ruta local a los archivos Excel:
```env
DB_HOST=localhost
DB_PORT=5432
DB_NAME=tu_base
DB_USER=tu_usuario
DB_PASSWORD=tu_password
DB_SCHEMA=precio_tierra
DATA_DIR=/ruta/a/tus/datos/precio-tierra
```

### 3. Crear el esquema y ejecutar el pipeline
1. Ejecutá en PostgreSQL los scripts en orden: `sql/01_schema.sql`, `sql/02_dim_departamento.sql`.
2. Corré el ETL:
   ```bash
   python main.py
   ```
3. Ejecutá `sql/03_views_analytics.sql` en PostgreSQL para crear las vistas analíticas.
4. *(Opcional)* Abrí `notebooks/01_eda_audit.ipynb` en VS Code para correr la auditoría de calidad y reconciliación.
5. Exportá los CSVs para Tableau Public:
   ```bash
   python export_bi.py
   ```

---

## 🛠️ Stack Tecnológico

* **Lenguaje:** Python 3.14 (Pandas, psycopg2, Matplotlib, ipykernel)
* **Base de datos:** PostgreSQL (esquema dedicado, `UPSERT`, CTEs y *window functions*)
* **Visualización:** Tableau Public
* **Entorno:** Ubuntu Linux, VS Code, Git