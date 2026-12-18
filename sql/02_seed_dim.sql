-- ==============================================================================
-- Proyecto: Análisis de Precio de la Tierra en Uruguay (DIEA - MGAP)
-- Archivo: sql/02_seed_dim.sql
-- Descripción: Carga inicial (seed) de los 19 departamentos con su código
--              numérico oficial (1-19), sigla y región.
-- ==============================================================================

INSERT INTO precio_tierra.dim_departamento (
    departamento_id, sigla, nombre, coneat_promedio_referencia, region
)
VALUES
    (1,  'AR', 'Artigas',        NULL, 'Norte'),
    (2,  'CA', 'Canelones',      NULL, 'Sur'),
    (3,  'CL', 'Cerro Largo',    NULL, 'Este'),
    (4,  'CO', 'Colonia',        NULL, 'Litoral Oeste'),
    (5,  'DU', 'Durazno',        NULL, 'Centro'),
    (6,  'FS', 'Flores',         NULL, 'Centro'),
    (7,  'FD', 'Florida',        NULL, 'Centro'),
    (8,  'LA', 'Lavalleja',      NULL, 'Este'),
    (9,  'MA', 'Maldonado',      NULL, 'Este'),
    (10, 'MO', 'Montevideo',     NULL, 'Sur'),
    (11, 'PA', 'Paysandú',       NULL, 'Litoral Oeste'),
    (12, 'RN', 'Río Negro',      NULL, 'Litoral Oeste'),
    (13, 'RV', 'Rivera',         NULL, 'Norte'),
    (14, 'RO', 'Rocha',          NULL, 'Este'),
    (15, 'SA', 'Salto',          NULL, 'Litoral Oeste'),
    (16, 'SJ', 'San José',       NULL, 'Sur'),
    (17, 'SO', 'Soriano',        NULL, 'Litoral Oeste'),
    (18, 'TA', 'Tacuarembó',     NULL, 'Norte'),
    (19, 'TT', 'Treinta y Tres', NULL, 'Este')

ON CONFLICT (departamento_id) DO UPDATE
SET
    sigla = EXCLUDED.sigla,
    nombre = EXCLUDED.nombre,
    region = EXCLUDED.region,
    coneat_promedio_referencia = COALESCE(
        EXCLUDED.coneat_promedio_referencia,
        precio_tierra.dim_departamento.coneat_promedio_referencia
    );