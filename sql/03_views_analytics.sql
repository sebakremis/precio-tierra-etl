-- ==============================================================================
-- 03_views_analytics.sql
-- Capa analítica del esquema precio_tierra (DIEA - MGAP, Uruguay)
-- Propósito: Alimentar directamente el dashboard en Tableau Public / BI
-- ==============================================================================

-- ------------------------------------------------------------------------------
-- 1. Serie anual nacional: USD/ha ponderado, Cap Rate Bruto y variación YoY
-- ------------------------------------------------------------------------------
CREATE OR REPLACE VIEW precio_tierra.vw_resumen_nacional_anual AS
WITH cv_anual AS (
    SELECT
        anio,
        SUM(superficie_ha) AS cv_superficie_ha,
        SUM(monto_usd) AS cv_monto_usd,
        SUM(num_contratos) AS cv_contratos,
        SUM(monto_usd) / NULLIF(SUM(superficie_ha), 0) AS cv_usd_ha
    FROM precio_tierra.fact_compraventa_depto
    GROUP BY anio
),
arr_anual AS (
    SELECT
        anio,
        SUM(superficie_ha) AS arr_superficie_ha,
        SUM(monto_usd) AS arr_monto_usd,
        SUM(num_contratos) AS arr_contratos,
        SUM(monto_usd) / NULLIF(SUM(superficie_ha), 0) AS arr_usd_ha
    FROM precio_tierra.fact_arrendamiento_depto
    GROUP BY anio
),
consolidado AS (
    SELECT
        COALESCE(c.anio, a.anio) AS anio,
        c.cv_superficie_ha,
        c.cv_monto_usd,
        c.cv_contratos,
        c.cv_usd_ha,
        a.arr_superficie_ha,
        a.arr_monto_usd,
        a.arr_contratos,
        a.arr_usd_ha,
        -- Cap Rate Bruto implícito = Renta anual USD/ha / Valor de compra USD/ha
        (a.arr_usd_ha / NULLIF(c.cv_usd_ha, 0)) * 100.0 AS cap_rate_bruto_pct
    FROM cv_anual c
    FULL OUTER JOIN arr_anual a ON c.anio = a.anio
)
SELECT
    anio,
    ROUND(cv_superficie_ha, 2) AS cv_superficie_ha,
    ROUND(cv_monto_usd, 2) AS cv_monto_usd,
    cv_contratos,
    ROUND(cv_usd_ha, 2) AS cv_usd_ha,
    ROUND(
        ((cv_usd_ha - LAG(cv_usd_ha) OVER (ORDER BY anio))
        / NULLIF(LAG(cv_usd_ha) OVER (ORDER BY anio), 0)) * 100.0,
        2
    ) AS cv_usd_ha_yoy_pct,
    ROUND(arr_superficie_ha, 2) AS arr_superficie_ha,
    ROUND(arr_monto_usd, 2) AS arr_monto_usd,
    arr_contratos,
    ROUND(arr_usd_ha, 2) AS arr_usd_ha,
    ROUND(
        ((arr_usd_ha - LAG(arr_usd_ha) OVER (ORDER BY anio))
        / NULLIF(LAG(arr_usd_ha) OVER (ORDER BY anio), 0)) * 100.0,
        2
    ) AS arr_usd_ha_yoy_pct,
    ROUND(cap_rate_bruto_pct, 2) AS cap_rate_bruto_pct,
    ROUND(
        cap_rate_bruto_pct - LAG(cap_rate_bruto_pct) OVER (ORDER BY anio),
        2
    ) AS cap_rate_diff_pp
FROM consolidado
ORDER BY anio;


-- ------------------------------------------------------------------------------
-- 2. Panel anual por departamento: USD/ha ponderado, Cap Rate Bruto y YoY
--    Nota: Incluye semestre = 999 porque en el agregado anual sí es válido.
-- ------------------------------------------------------------------------------
CREATE OR REPLACE VIEW precio_tierra.vw_depto_anual_cap_rate AS
WITH cv_depto AS (
    SELECT
        anio,
        departamento_id,
        SUM(superficie_ha) AS cv_superficie_ha,
        SUM(monto_usd) AS cv_monto_usd,
        SUM(num_contratos) AS cv_contratos,
        SUM(monto_usd) / NULLIF(SUM(superficie_ha), 0) AS cv_usd_ha
    FROM precio_tierra.fact_compraventa_depto
    GROUP BY anio, departamento_id
),
arr_depto AS (
    SELECT
        anio,
        departamento_id,
        SUM(superficie_ha) AS arr_superficie_ha,
        SUM(monto_usd) AS arr_monto_usd,
        SUM(num_contratos) AS arr_contratos,
        SUM(monto_usd) / NULLIF(SUM(superficie_ha), 0) AS arr_usd_ha
    FROM precio_tierra.fact_arrendamiento_depto
    GROUP BY anio, departamento_id
),
consolidado AS (
    SELECT
        COALESCE(c.anio, a.anio) AS anio,
        COALESCE(c.departamento_id, a.departamento_id) AS departamento_id,
        c.cv_superficie_ha,
        c.cv_monto_usd,
        c.cv_contratos,
        c.cv_usd_ha,
        a.arr_superficie_ha,
        a.arr_monto_usd,
        a.arr_contratos,
        a.arr_usd_ha,
        (a.arr_usd_ha / NULLIF(c.cv_usd_ha, 0)) * 100.0 AS cap_rate_bruto_pct
    FROM cv_depto c
    FULL OUTER JOIN arr_depto a
        ON c.anio = a.anio AND c.departamento_id = a.departamento_id
)
SELECT
    con.anio,
    d.departamento_id,
    d.sigla,
    d.nombre AS departamento,
    d.region,
    d.coneat_promedio_referencia,
    ROUND(con.cv_superficie_ha, 2) AS cv_superficie_ha,
    ROUND(con.cv_monto_usd, 2) AS cv_monto_usd,
    con.cv_contratos,
    ROUND(con.cv_usd_ha, 2) AS cv_usd_ha,
    ROUND(
        ((con.cv_usd_ha - LAG(con.cv_usd_ha) OVER (PARTITION BY con.departamento_id ORDER BY con.anio))
        / NULLIF(LAG(con.cv_usd_ha) OVER (PARTITION BY con.departamento_id ORDER BY con.anio), 0)) * 100.0,
        2
    ) AS cv_usd_ha_yoy_pct,
    ROUND(con.arr_superficie_ha, 2) AS arr_superficie_ha,
    ROUND(con.arr_monto_usd, 2) AS arr_monto_usd,
    con.arr_contratos,
    ROUND(con.arr_usd_ha, 2) AS arr_usd_ha,
    ROUND(
        ((con.arr_usd_ha - LAG(con.arr_usd_ha) OVER (PARTITION BY con.departamento_id ORDER BY con.anio))
        / NULLIF(LAG(con.arr_usd_ha) OVER (PARTITION BY con.departamento_id ORDER BY con.anio), 0)) * 100.0,
        2
    ) AS arr_usd_ha_yoy_pct,
    ROUND(con.cap_rate_bruto_pct, 2) AS cap_rate_bruto_pct
FROM consolidado con
JOIN precio_tierra.dim_departamento d
    ON con.departamento_id = d.departamento_id
ORDER BY con.anio, d.departamento_id;


-- ------------------------------------------------------------------------------
-- 3. Vista semestral por departamento (solo semestres reales 1 y 2)
--    Ideal para gráficos de estacionalidad o evolución semestral limpia.
-- ------------------------------------------------------------------------------
CREATE OR REPLACE VIEW precio_tierra.vw_depto_semestral AS
SELECT
    'Compraventa'::VARCHAR(20) AS tipo_operacion,
    f.anio,
    f.semestre,
    (f.anio || '-S' || f.semestre) AS periodo_label,
    d.departamento_id,
    d.sigla,
    d.nombre AS departamento,
    d.region,
    f.superficie_ha,
    f.monto_usd,
    f.num_contratos,
    ROUND(f.monto_usd / NULLIF(f.superficie_ha, 0), 2) AS usd_ha
FROM precio_tierra.fact_compraventa_depto f
JOIN precio_tierra.dim_departamento d
    ON f.departamento_id = d.departamento_id
WHERE f.semestre IN (1, 2)

UNION ALL

SELECT
    'Arrendamiento'::VARCHAR(20) AS tipo_operacion,
    f.anio,
    f.semestre,
    (f.anio || '-S' || f.semestre) AS periodo_label,
    d.departamento_id,
    d.sigla,
    d.nombre AS departamento,
    d.region,
    f.superficie_ha,
    f.monto_usd,
    f.num_contratos,
    ROUND(f.monto_usd / NULLIF(f.superficie_ha, 0), 2) AS usd_ha
FROM precio_tierra.fact_arrendamiento_depto f
JOIN precio_tierra.dim_departamento d
    ON f.departamento_id = d.departamento_id
WHERE f.semestre IN (1, 2)
ORDER BY tipo_operacion, anio, semestre, departamento_id;


-- ------------------------------------------------------------------------------
-- 4. Análisis de arrendamientos por escala de plazo
--    Calcula participación en hectáreas (total y excluyendo 'Sin dato'),
--    precio ponderado USD/ha y variación YoY por tramo de plazo.
-- ------------------------------------------------------------------------------
CREATE OR REPLACE VIEW precio_tierra.vw_arrendamiento_plazo AS
WITH base AS (
    SELECT
        anio,
        escala_plazo,
        superficie_ha,
        monto_usd,
        num_contratos,
        monto_usd / NULLIF(superficie_ha, 0) AS usd_ha,
        (escala_plazo = 'Sin dato') AS es_sin_dato
    FROM precio_tierra.fact_arrendamiento_escala_plazo
)
SELECT
    anio,
    escala_plazo,
    es_sin_dato,
    superficie_ha,
    monto_usd,
    num_contratos,
    ROUND(usd_ha, 2) AS usd_ha,
    ROUND(
        ((usd_ha - LAG(usd_ha) OVER (PARTITION BY escala_plazo ORDER BY anio))
        / NULLIF(LAG(usd_ha) OVER (PARTITION BY escala_plazo ORDER BY anio), 0)) * 100.0,
        2
    ) AS usd_ha_yoy_pct,
    ROUND(
        (superficie_ha / NULLIF(SUM(superficie_ha) OVER (PARTITION BY anio), 0)) * 100.0,
        2
    ) AS share_ha_total_pct,
    ROUND(
        CASE
            WHEN es_sin_dato THEN NULL
            ELSE (
                superficie_ha
                / NULLIF(SUM(CASE WHEN NOT es_sin_dato THEN superficie_ha ELSE 0 END) OVER (PARTITION BY anio), 0)
            ) * 100.0
        END,
        2
    ) AS share_ha_con_dato_pct
FROM base
ORDER BY anio, es_sin_dato, escala_plazo;


-- ------------------------------------------------------------------------------
-- 5. Análisis de arrendamientos por destino productivo (sin num_contratos)
-- ------------------------------------------------------------------------------
CREATE OR REPLACE VIEW precio_tierra.vw_arrendamiento_destino AS
WITH base AS (
    SELECT
        anio,
        destino_productivo,
        superficie_ha,
        monto_usd,
        monto_usd / NULLIF(superficie_ha, 0) AS usd_ha
    FROM precio_tierra.fact_arrendamiento_destino
)
SELECT
    anio,
    destino_productivo,
    superficie_ha,
    monto_usd,
    ROUND(usd_ha, 2) AS usd_ha,
    ROUND(
        ((usd_ha - LAG(usd_ha) OVER (PARTITION BY destino_productivo ORDER BY anio))
        / NULLIF(LAG(usd_ha) OVER (PARTITION BY destino_productivo ORDER BY anio), 0)) * 100.0,
        2
    ) AS usd_ha_yoy_pct,
    ROUND(
        (superficie_ha / NULLIF(SUM(superficie_ha) OVER (PARTITION BY anio), 0)) * 100.0,
        2
    ) AS share_ha_pct
FROM base
ORDER BY anio, superficie_ha DESC;