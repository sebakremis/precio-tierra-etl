-- ==============================================================================
-- Proyecto: Análisis de Precio de la Tierra en Uruguay (DIEA - MGAP)
-- Archivo: sql/01_schema.sql
-- Descripción: Creación del esquema, tablas dimensionales, tablas de hechos,
--              restricciones de integridad referencial e índices.
-- Motor: PostgreSQL
-- ==============================================================================

-- 1. Creación del esquema
CREATE SCHEMA IF NOT EXISTS precio_tierra;

-- ==============================================================================
-- 2. TABLA DIMENSIONAL
-- ==============================================================================

CREATE TABLE IF NOT EXISTS precio_tierra.dim_departamento (
    departamento_id SMALLINT PRIMARY KEY CHECK (departamento_id BETWEEN 1 AND 19),
    sigla CHAR(2) NOT NULL UNIQUE,
    nombre VARCHAR(50) NOT NULL UNIQUE,
    coneat_promedio_referencia NUMERIC(6, 2) CHECK (coneat_promedio_referencia > 0),
    region VARCHAR(50) NOT NULL
);

COMMENT ON TABLE precio_tierra.dim_departamento IS 'Catálogo de los 19 departamentos de Uruguay con región y referencia promedio del índice CONEAT.';

-- ==============================================================================
-- 3. TABLAS DE HECHOS POR DEPARTAMENTO (Compraventa y Arrendamiento semestral)
-- ==============================================================================

-- 3.1 Compraventa por departamento
CREATE TABLE IF NOT EXISTS precio_tierra.fact_compraventa_depto (
    id SERIAL PRIMARY KEY,
    anio SMALLINT NOT NULL CHECK (anio >= 1990 AND anio <= 2100),
    semestre SMALLINT NOT NULL CHECK (semestre IN (1, 2, 999)),
    departamento_id SMALLINT NOT NULL,
    superficie_ha NUMERIC(14, 2) NOT NULL CHECK (superficie_ha > 0),
    monto_usd NUMERIC(16, 2) NOT NULL CHECK (monto_usd >= 0),
    num_contratos INTEGER NOT NULL CHECK (num_contratos > 0),
    
    -- Restricción para evitar registros duplicados en recargas del pipeline
    CONSTRAINT uq_cv_depto_periodo UNIQUE (anio, semestre, departamento_id),
    
    -- Integridad referencial
    CONSTRAINT fk_cv_depto FOREIGN KEY (departamento_id)
        REFERENCES precio_tierra.dim_departamento (departamento_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT
);

-- 3.2 Arrendamiento por departamento
CREATE TABLE IF NOT EXISTS precio_tierra.fact_arrendamiento_depto (
    id SERIAL PRIMARY KEY,
    anio SMALLINT NOT NULL CHECK (anio >= 1990 AND anio <= 2100),
    semestre SMALLINT NOT NULL CHECK (semestre IN (1, 2, 999)),
    departamento_id SMALLINT NOT NULL,
    superficie_ha NUMERIC(14, 2) NOT NULL CHECK (superficie_ha > 0),
    monto_usd NUMERIC(16, 2) NOT NULL CHECK (monto_usd >= 0),
    num_contratos INTEGER NOT NULL CHECK (num_contratos > 0),
    
    CONSTRAINT uq_arr_depto_periodo UNIQUE (anio, semestre, departamento_id),
    CONSTRAINT fk_arr_depto FOREIGN KEY (departamento_id)
        REFERENCES precio_tierra.dim_departamento (departamento_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT
);

-- ==============================================================================
-- 4. TABLAS DE HECHOS POR ESCALA (granularidad anual)
-- ==============================================================================

-- 4.1 Compraventa por escala de superficie
CREATE TABLE precio_tierra.fact_compraventa_escala_sup (
    id SERIAL PRIMARY KEY,
    anio SMALLINT NOT NULL CHECK (anio >= 1990 AND anio <= 2100),
    escala_superficie VARCHAR(50) NOT NULL,
    superficie_ha NUMERIC(14, 2) NOT NULL CHECK (superficie_ha > 0),
    monto_usd NUMERIC(16, 2) NOT NULL CHECK (monto_usd >= 0),
    num_contratos INTEGER NOT NULL CHECK (num_contratos > 0),
    CONSTRAINT uq_cv_escala_sup_anio UNIQUE (anio, escala_superficie)
);

-- 4.2 Compraventa por escala de precio
CREATE TABLE precio_tierra.fact_compraventa_escala_precio (
    id SERIAL PRIMARY KEY,
    anio SMALLINT NOT NULL CHECK (anio >= 1990 AND anio <= 2100),
    escala_precio VARCHAR(50) NOT NULL,
    superficie_ha NUMERIC(14, 2) NOT NULL CHECK (superficie_ha > 0),
    monto_usd NUMERIC(16, 2) NOT NULL CHECK (monto_usd >= 0),
    num_contratos INTEGER NOT NULL CHECK (num_contratos > 0),
    CONSTRAINT uq_cv_escala_precio_anio UNIQUE (anio, escala_precio)
);

-- 4.3 Arrendamiento por escala de plazo
CREATE TABLE precio_tierra.fact_arrendamiento_escala_plazo (
    id SERIAL PRIMARY KEY,
    anio SMALLINT NOT NULL CHECK (anio >= 1990 AND anio <= 2100),
    escala_plazo VARCHAR(60) NOT NULL,
    superficie_ha NUMERIC(14, 2) NOT NULL CHECK (superficie_ha > 0),
    monto_usd NUMERIC(16, 2) NOT NULL CHECK (monto_usd >= 0),
    num_contratos INTEGER NOT NULL CHECK (num_contratos > 0),
    CONSTRAINT uq_arr_escala_plazo_anio UNIQUE (anio, escala_plazo)
);

COMMENT ON TABLE precio_tierra.fact_arrendamiento_escala_plazo IS 
'Arrendamientos anuales agrupados por duración del contrato. Entre 2000 y 2006 todo figura como "Sin dato"; entre 2007 y 2019 coexisten plazos clasificados y registros "Sin dato".';

-- 4.4 Arrendamiento por escala de precio
CREATE TABLE precio_tierra.fact_arrendamiento_escala_precio (
    id SERIAL PRIMARY KEY,
    anio SMALLINT NOT NULL CHECK (anio >= 1990 AND anio <= 2100),
    escala_precio VARCHAR(50) NOT NULL,
    superficie_ha NUMERIC(14, 2) NOT NULL CHECK (superficie_ha > 0),
    monto_usd NUMERIC(16, 2) NOT NULL CHECK (monto_usd >= 0),
    num_contratos INTEGER NOT NULL CHECK (num_contratos > 0),
    CONSTRAINT uq_arr_escala_precio_anio UNIQUE (anio, escala_precio)
);

CREATE TABLE precio_tierra.fact_arrendamiento_destino (
    id SERIAL PRIMARY KEY,
    anio SMALLINT NOT NULL CHECK (anio >= 1990 AND anio <= 2100),
    destino_productivo VARCHAR(80) NOT NULL,
    superficie_ha NUMERIC(14, 2) NOT NULL CHECK (superficie_ha > 0),
    monto_usd NUMERIC(16, 2) NOT NULL CHECK (monto_usd >= 0),
    CONSTRAINT uq_arr_destino_anio UNIQUE (anio, destino_productivo)
);

-- ==============================================================================
-- 5. ÍNDICES ADICIONALES PARA CONSULTAS ANALÍTICAS
-- Nota: Las restricciones PRIMARY KEY y UNIQUE ya crean índices B-Tree automáticos.
-- Estos índices aceleran los filtros y JOINs frecuentes por departamento.
-- ==============================================================================

CREATE INDEX IF NOT EXISTS idx_cv_depto_fk
    ON precio_tierra.fact_compraventa_depto (departamento_id);

CREATE INDEX IF NOT EXISTS idx_arr_depto_fk
    ON precio_tierra.fact_arrendamiento_depto (departamento_id);