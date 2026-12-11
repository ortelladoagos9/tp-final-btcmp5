-- ============================================================================
-- PROYECTO: Analítica de Tráfico Aéreo en el Nordeste Argentino (ANAC)
-- SCRIPT:   02_analitico.sql
-- OBJETIVO: Creación del esquema analítico (OLAP) mediante Modelo Estrella
--           utilizando CTAS (CREATE TABLE AS SELECT) en PostgreSQL.
-- ============================================================================

BEGIN;

-- ============================================================================
-- 1. CREACIÓN Y REINICIO DEL ESQUEMA ANALÍTICO
-- ============================================================================
DROP SCHEMA IF EXISTS analytics CASCADE;
CREATE SCHEMA analytics;

COMMENT ON SCHEMA analytics IS
'Esquema analítico (Modelo Estrella) para análisis de movimientos aéreos y pasajeros en la Región NEA.';

-- ============================================================================
-- 2. CREACIÓN DE DIMENSIONES (CTAS)
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 2.1 DIMENSIÓN AEROPUERTO (dim_aeropuerto)
-- Incluye todos los aeropuertos de la Región NEA (Chaco, Corrientes, Formosa,
-- Misiones), incluso aquellos sin movimientos registrados en el período.
-- ----------------------------------------------------------------------------
CREATE TABLE analytics.dim_aeropuerto AS
SELECT
    a.codigo_oaci AS aeropuerto_key,
    a.codigo_oaci,
    a.nombre AS aeropuerto_nombre,
    p.nombre AS provincia,
    r.nombre AS region
FROM public.aeropuertos a
INNER JOIN public.provincias p
    ON a.provincia_id = p.provincia_id
INNER JOIN public.regiones r
    ON p.region_id = r.region_id
WHERE UPPER(TRIM(r.nombre)) = 'NEA'
   OR UPPER(TRIM(p.nombre)) IN ('CHACO', 'CORRIENTES', 'FORMOSA', 'MISIONES');

-- ----------------------------------------------------------------------------
-- 2.2 DIMENSIÓN TIEMPO (dim_tiempo)
-- Calendario continuo desde la fecha mínima hasta la fecha máxima de
-- operaciones registradas en aeropuertos del NEA.
-- ----------------------------------------------------------------------------
CREATE TABLE analytics.dim_tiempo AS
WITH rango_fechas AS (
    SELECT
        MIN(o.fecha_utc)::DATE AS fecha_min,
        MAX(o.fecha_utc)::DATE AS fecha_max
    FROM public.operaciones_aereas o
    INNER JOIN analytics.dim_aeropuerto da
        ON o.aeropuerto_id = da.aeropuerto_key
),
calendario AS (
    SELECT
        GENERATE_SERIES(fecha_min, fecha_max, INTERVAL '1 day')::DATE AS fecha
    FROM rango_fechas
)
SELECT
    TO_CHAR(fecha, 'YYYYMMDD')::INT AS fecha_key,
    fecha,
    EXTRACT(YEAR FROM fecha)::INT AS anio,
    EXTRACT(QUARTER FROM fecha)::INT AS numero_trimestre,
    'T' || EXTRACT(QUARTER FROM fecha)::TEXT AS trimestre,
    EXTRACT(MONTH FROM fecha)::INT AS numero_mes,
    CASE EXTRACT(MONTH FROM fecha)::INT
        WHEN 1  THEN '01 - Enero'
        WHEN 2  THEN '02 - Febrero'
        WHEN 3  THEN '03 - Marzo'
        WHEN 4  THEN '04 - Abril'
        WHEN 5  THEN '05 - Mayo'
        WHEN 6  THEN '06 - Junio'
        WHEN 7  THEN '07 - Julio'
        WHEN 8  THEN '08 - Agosto'
        WHEN 9  THEN '09 - Septiembre'
        WHEN 10 THEN '10 - Octubre'
        WHEN 11 THEN '11 - Noviembre'
        WHEN 12 THEN '12 - Diciembre'
    END AS mes,
    TO_CHAR(fecha, 'YYYY-MM') AS anio_mes,
    EXTRACT(WEEK FROM fecha)::INT AS semana_iso,
	EXTRACT(ISOYEAR FROM fecha)::INT AS anio_iso,
    EXTRACT(ISODOW FROM fecha)::INT AS numero_dia_semana,
    CASE EXTRACT(ISODOW FROM fecha)::INT
        WHEN 1 THEN '1 - Lunes'
        WHEN 2 THEN '2 - Martes'
        WHEN 3 THEN '3 - Miércoles'
        WHEN 4 THEN '4 - Jueves'
        WHEN 5 THEN '5 - Viernes'
        WHEN 6 THEN '6 - Sábado'
        WHEN 7 THEN '7 - Domingo'
    END AS dia_semana,
    EXTRACT(DOY FROM fecha)::INT AS dia_anio,
    CASE
        WHEN EXTRACT(MONTH FROM fecha)::INT IN (12, 1, 2)  THEN 'Verano'
        WHEN EXTRACT(MONTH FROM fecha)::INT IN (3, 4, 5)   THEN 'Otoño'
        WHEN EXTRACT(MONTH FROM fecha)::INT IN (6, 7, 8)   THEN 'Invierno'
        WHEN EXTRACT(MONTH FROM fecha)::INT IN (9, 10, 11) THEN 'Primavera'
    END AS estacion_hemisferio_sur
FROM calendario;

-- ----------------------------------------------------------------------------
-- 2.3 DIMENSIÓN CLASE DE VUELO (dim_clase_vuelo)
-- Incorpora la agrupación perfil_operativo según reglas de negocio.
-- ----------------------------------------------------------------------------
CREATE TABLE analytics.dim_clase_vuelo AS
SELECT
    cv.clase_vuelo_id AS clase_vuelo_key,
    cv.descripcion AS clase_vuelo_descripcion,
    CASE TRIM(cv.descripcion)
        WHEN 'Regular'                                  THEN 'Regular'
        WHEN 'No Regular'                               THEN 'No regular'
        WHEN 'Vuelo Privado con Matrícula Nacional'     THEN 'Privado'
        WHEN 'Vuelo Privado con Matrícula Extranjera'   THEN 'Privado'
        WHEN 'Vuelo Escuela'                            THEN 'Escuela'
        WHEN 'Vuelo de Adiestramiento'                  THEN 'Adiestramiento'
        WHEN 'Trabajo Aéreo'                            THEN 'Trabajo aéreo'
        WHEN 'Vuelo Oficial Nacional'                   THEN 'Oficial'
        WHEN 'Vuelo Oficial Extranjero'                 THEN 'Oficial'
        ELSE 'Otros / sin clasificar'
    END AS perfil_operativo
FROM public.clases_vuelo cv;

-- ----------------------------------------------------------------------------
-- 2.4 DIMENSIÓN CLASIFICACIÓN DE VUELO (dim_clasificacion_vuelo)
-- Incorpora la agrupación ambito_vuelo (Doméstico vs Internacional).
-- ----------------------------------------------------------------------------
CREATE TABLE analytics.dim_clasificacion_vuelo AS
SELECT
    clv.clasificacion_id AS clasificacion_key,
    clv.descripcion AS clasificacion_descripcion,
    CASE TRIM(clv.descripcion)
        WHEN 'Doméstico'     THEN 'Doméstico'
        WHEN 'Internacional' THEN 'Internacional'
        ELSE 'Sin clasificar'
    END AS ambito_vuelo
FROM public.clasificaciones_vuelo clv;

-- ----------------------------------------------------------------------------
-- 2.5 DIMENSIÓN TIPO DE MOVIMIENTO (dim_tipo_movimiento)
-- ----------------------------------------------------------------------------
CREATE TABLE analytics.dim_tipo_movimiento AS
SELECT
    tm.tipo_movimiento_id AS tipo_movimiento_key,
    tm.descripcion AS tipo_movimiento_descripcion
FROM public.tipos_movimiento tm;

-- ----------------------------------------------------------------------------
-- 2.6 DIMENSIÓN AEROLÍNEA (dim_aerolinea)
-- ----------------------------------------------------------------------------
CREATE TABLE analytics.dim_aerolinea AS
SELECT
    al.aerolinea_id AS aerolinea_key,
    al.nombre AS aerolinea_nombre
FROM public.aerolineas al;

-- ============================================================================
-- 3. CREACIÓN DE LA TABLA DE HECHOS
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 3.1 TABLA DE HECHOS: fact_operaciones
-- Granularidad: 1 fila = 1 movimiento aeroportuario (despegue o aterrizaje)
-- registrado en un aeropuerto perteneciente a la Región NEA.
-- ----------------------------------------------------------------------------
CREATE TABLE analytics.fact_operaciones AS
SELECT
    o.operacion_id AS operacion_id_origen,
    TO_CHAR(o.fecha_utc, 'YYYYMMDD')::INT AS fecha_key,
    o.aeropuerto_id AS aeropuerto_key,
    o.clase_vuelo_id AS clase_vuelo_key,
    o.clasificacion_id AS clasificacion_key,
    o.tipo_movimiento_id AS tipo_movimiento_key,
    o.aerolinea_id AS aerolinea_key,
    o.hora_utc,
    o.origen_destino_id AS origen_destino_codigo,
    o.matricula,
    COALESCE(o.pasajeros, 0)::INT AS pasajeros_totales,
    COALESCE(o.pax, 0)::INT AS pasajeros_comerciales,
    1::INT AS cantidad_movimientos,
    o.calidad_dato
FROM public.operaciones_aereas o
INNER JOIN analytics.dim_aeropuerto da
    ON o.aeropuerto_id = da.aeropuerto_key;

-- ============================================================================
-- 4. RESTRICCIONES (PRIMARY KEYS, UNIQUE Y FOREIGN KEYS)
-- ============================================================================

-- Claves primarias y restricciones UNIQUE en dimensiones
ALTER TABLE analytics.dim_aeropuerto
    ADD CONSTRAINT pk_dim_aeropuerto PRIMARY KEY (aeropuerto_key),
    ADD CONSTRAINT uq_dim_aeropuerto_oaci UNIQUE (codigo_oaci);

ALTER TABLE analytics.dim_tiempo
    ADD CONSTRAINT pk_dim_tiempo PRIMARY KEY (fecha_key),
    ADD CONSTRAINT uq_dim_tiempo_fecha UNIQUE (fecha);

ALTER TABLE analytics.dim_clase_vuelo
    ADD CONSTRAINT pk_dim_clase_vuelo PRIMARY KEY (clase_vuelo_key);

ALTER TABLE analytics.dim_clasificacion_vuelo
    ADD CONSTRAINT pk_dim_clasificacion_vuelo PRIMARY KEY (clasificacion_key);

ALTER TABLE analytics.dim_tipo_movimiento
    ADD CONSTRAINT pk_dim_tipo_movimiento PRIMARY KEY (tipo_movimiento_key);

ALTER TABLE analytics.dim_aerolinea
    ADD CONSTRAINT pk_dim_aerolinea PRIMARY KEY (aerolinea_key);

-- Clave primaria y claves foráneas en tabla de hechos
ALTER TABLE analytics.fact_operaciones
    ADD CONSTRAINT pk_fact_operaciones PRIMARY KEY (operacion_id_origen),
    ADD CONSTRAINT fk_fact_operaciones_tiempo
        FOREIGN KEY (fecha_key) REFERENCES analytics.dim_tiempo (fecha_key),
    ADD CONSTRAINT fk_fact_operaciones_aeropuerto
        FOREIGN KEY (aeropuerto_key) REFERENCES analytics.dim_aeropuerto (aeropuerto_key),
    ADD CONSTRAINT fk_fact_operaciones_clase_vuelo
        FOREIGN KEY (clase_vuelo_key) REFERENCES analytics.dim_clase_vuelo (clase_vuelo_key),
    ADD CONSTRAINT fk_fact_operaciones_clasificacion
        FOREIGN KEY (clasificacion_key) REFERENCES analytics.dim_clasificacion_vuelo (clasificacion_key),
    ADD CONSTRAINT fk_fact_operaciones_tipo_movimiento
        FOREIGN KEY (tipo_movimiento_key) REFERENCES analytics.dim_tipo_movimiento (tipo_movimiento_key),
    ADD CONSTRAINT fk_fact_operaciones_aerolinea
        FOREIGN KEY (aerolinea_key) REFERENCES analytics.dim_aerolinea (aerolinea_key);

-- ============================================================================
-- 5. ÍNDICES DE OPTIMIZACIÓN PARA CONSULTAS ANALÍTICAS (METABASE)
-- ============================================================================

CREATE INDEX idx_fact_operaciones_fecha_key
    ON analytics.fact_operaciones (fecha_key);

CREATE INDEX idx_fact_operaciones_clase_vuelo_key
    ON analytics.fact_operaciones (clase_vuelo_key);

CREATE INDEX idx_fact_operaciones_clasificacion_key
    ON analytics.fact_operaciones (clasificacion_key);

CREATE INDEX idx_fact_operaciones_tipo_movimiento_key
    ON analytics.fact_operaciones (tipo_movimiento_key);

CREATE INDEX idx_fact_operaciones_aerolinea_key
    ON analytics.fact_operaciones (aerolinea_key);

CREATE INDEX idx_fact_operaciones_aeropuerto_fecha
    ON analytics.fact_operaciones (aeropuerto_key, fecha_key);

CREATE INDEX idx_dim_tiempo_anio_mes
    ON analytics.dim_tiempo (anio, numero_mes);

CREATE INDEX idx_dim_aeropuerto_provincia
    ON analytics.dim_aeropuerto (provincia);

-- ============================================================================
-- 6. DOCUMENTACIÓN DE TABLAS Y MEDIDAS (COMMENT ON)
-- ============================================================================

COMMENT ON TABLE analytics.fact_operaciones IS
'Tabla de hechos del modelo estrella NEA. Granularidad: 1 fila por movimiento aeroportuario (despegue o aterrizaje) ocurrido en un aeropuerto de la Región NEA.';

COMMENT ON COLUMN analytics.fact_operaciones.operacion_id_origen IS
'Identificador único de la operación aérea en el esquema transaccional public.operaciones_aereas.';

COMMENT ON COLUMN analytics.fact_operaciones.origen_destino_codigo IS
'Código OACI del aeropuerto de origen o destino contraparte. Puede corresponder a aeropuertos nacionales fuera del NEA o internacionales.';

COMMENT ON COLUMN analytics.fact_operaciones.pasajeros_totales IS
'Cantidad total de personas a bordo de la aeronave (origen: pasajeros), independientemente de la clase de vuelo (incluye comercial, privado, escuela, oficial y trabajo aéreo).';

COMMENT ON COLUMN analytics.fact_operaciones.pasajeros_comerciales IS
'Cantidad de pasajeros transportados exclusivamente en servicios comerciales regulares y no regulares (origen: pax).';

COMMENT ON COLUMN analytics.fact_operaciones.cantidad_movimientos IS
'Métrica aditiva unitaria (= 1 por fila) que contabiliza cada movimiento aeroportuario (despegue o aterrizaje). No equivale a vuelos únicos.';

COMMENT ON TABLE analytics.dim_aeropuerto IS
'Dimensión de aeropuertos pertenecientes a la Región NEA (Chaco, Corrientes, Formosa y Misiones), incluyendo aeródromos sin actividad en el período.';

COMMENT ON TABLE analytics.dim_tiempo IS
'Dimensión calendario continua entre la fecha mínima y máxima de operaciones del NEA, con atributos temporales y estaciones del hemisferio sur.';

COMMENT ON TABLE analytics.dim_clase_vuelo IS
'Dimensión de clases de vuelo con agrupación analítica en perfil_operativo.';

COMMENT ON TABLE analytics.dim_clasificacion_vuelo IS
'Dimensión de clasificación de vuelo con agrupación en ambito_vuelo (Doméstico vs Internacional).';

COMMENT ON TABLE analytics.dim_tipo_movimiento IS
'Dimensión que distingue si el movimiento registrado corresponde a un Despegue o un Aterrizaje.';

COMMENT ON TABLE analytics.dim_aerolinea IS
'Dimensión de aerolíneas y operadores aéreos registrados.';

COMMIT;

-- ============================================================================
-- 7. ACTUALIZACIÓN DE ESTADÍSTICAS DEL OPTIMIZADOR
-- ============================================================================
ANALYZE analytics.dim_aeropuerto;
ANALYZE analytics.dim_tiempo;
ANALYZE analytics.dim_clase_vuelo;
ANALYZE analytics.dim_clasificacion_vuelo;
ANALYZE analytics.dim_tipo_movimiento;
ANALYZE analytics.dim_aerolinea;
ANALYZE analytics.fact_operaciones;

-- ============================================================================
-- 8. VALIDACIONES POSTERIORES A LA CARGA
-- ============================================================================

-- 8.1 Comparar cantidad de registros del NEA en origen vs fact_operaciones
SELECT
    (SELECT COUNT(*)
     FROM public.operaciones_aereas o
     INNER JOIN public.aeropuertos a ON o.aeropuerto_id = a.codigo_oaci
     INNER JOIN public.provincias p ON a.provincia_id = p.provincia_id
     INNER JOIN public.regiones r ON p.region_id = r.region_id
     WHERE UPPER(TRIM(r.nombre)) = 'NEA'
        OR UPPER(TRIM(p.nombre)) IN ('CHACO', 'CORRIENTES', 'FORMOSA', 'MISIONES')
    ) AS registros_origen_nea,
    (SELECT COUNT(*) FROM analytics.fact_operaciones) AS registros_fact_operaciones,
    (SELECT COUNT(*)
     FROM public.operaciones_aereas o
     INNER JOIN public.aeropuertos a ON o.aeropuerto_id = a.codigo_oaci
     INNER JOIN public.provincias p ON a.provincia_id = p.provincia_id
     INNER JOIN public.regiones r ON p.region_id = r.region_id
     WHERE UPPER(TRIM(r.nombre)) = 'NEA'
        OR UPPER(TRIM(p.nombre)) IN ('CHACO', 'CORRIENTES', 'FORMOSA', 'MISIONES')
    ) - (SELECT COUNT(*) FROM analytics.fact_operaciones) AS diferencia;

-- 8.2 Cantidad de movimientos y pasajeros por aeropuerto (incluye sin actividad)
SELECT
    da.aeropuerto_key,
    da.aeropuerto_nombre,
    da.provincia,
    COALESCE(SUM(fo.cantidad_movimientos), 0) AS total_movimientos,
    COALESCE(SUM(fo.pasajeros_totales), 0) AS total_pasajeros_totales,
    COALESCE(SUM(fo.pasajeros_comerciales), 0) AS total_pasajeros_comerciales
FROM analytics.dim_aeropuerto da
LEFT JOIN analytics.fact_operaciones fo
    ON da.aeropuerto_key = fo.aeropuerto_key
GROUP BY da.aeropuerto_key, da.aeropuerto_nombre, da.provincia
ORDER BY total_movimientos DESC, da.aeropuerto_nombre ASC;

-- 8.3 Movimientos y pasajeros por clase de vuelo y perfil operativo
SELECT
    dcv.perfil_operativo,
    dcv.clase_vuelo_descripcion,
    SUM(fo.cantidad_movimientos) AS total_movimientos,
    SUM(fo.pasajeros_totales) AS total_pasajeros_totales,
    SUM(fo.pasajeros_comerciales) AS total_pasajeros_comerciales
FROM analytics.fact_operaciones fo
INNER JOIN analytics.dim_clase_vuelo dcv
    ON fo.clase_vuelo_key = dcv.clase_vuelo_key
GROUP BY dcv.perfil_operativo, dcv.clase_vuelo_descripcion
ORDER BY total_movimientos DESC;

-- 8.4 Movimientos y pasajeros por clasificación doméstica vs internacional
SELECT
    dcl.ambito_vuelo,
    dcl.clasificacion_descripcion,
    SUM(fo.cantidad_movimientos) AS total_movimientos,
    SUM(fo.pasajeros_totales) AS total_pasajeros_totales,
    SUM(fo.pasajeros_comerciales) AS total_pasajeros_comerciales
FROM analytics.fact_operaciones fo
INNER JOIN analytics.dim_clasificacion_vuelo dcl
    ON fo.clasificacion_key = dcl.clasificacion_key
GROUP BY dcl.ambito_vuelo, dcl.clasificacion_descripcion
ORDER BY total_movimientos DESC;

-- 8.5 Movimientos por tipo de movimiento (Despegue vs Aterrizaje)
SELECT
    dtm.tipo_movimiento_descripcion,
    SUM(fo.cantidad_movimientos) AS total_movimientos,
    SUM(fo.pasajeros_totales) AS total_pasajeros_totales,
    SUM(fo.pasajeros_comerciales) AS total_pasajeros_comerciales
FROM analytics.fact_operaciones fo
INNER JOIN analytics.dim_tipo_movimiento dtm
    ON fo.tipo_movimiento_key = dtm.tipo_movimiento_key
GROUP BY dtm.tipo_movimiento_descripcion
ORDER BY total_movimientos DESC;

-- 8.6 Evolución mensual de movimientos y pasajeros 
SELECT
    dt.anio,
    dt.numero_mes,
    dt.mes,
    dt.estacion_hemisferio_sur,
    COALESCE(SUM(fo.cantidad_movimientos), 0) AS total_movimientos,
    COALESCE(SUM(fo.pasajeros_totales), 0) AS total_pasajeros_totales,
    COALESCE(SUM(fo.pasajeros_comerciales), 0) AS total_pasajeros_comerciales
FROM analytics.dim_tiempo dt
LEFT JOIN analytics.fact_operaciones fo
    ON dt.fecha_key = fo.fecha_key
GROUP BY dt.anio, dt.numero_mes, dt.mes, dt.estacion_hemisferio_sur
ORDER BY dt.anio ASC, dt.numero_mes ASC;

-- 8.7 Totales generales del modelo analítico NEA
SELECT
    SUM(fo.cantidad_movimientos) AS total_movimientos_registrados,
    SUM(fo.pasajeros_totales) AS total_personas_a_bordo,
    SUM(fo.pasajeros_comerciales) AS total_pasajeros_comerciales,
    COUNT(DISTINCT fo.aeropuerto_key) AS aeropuertos_con_actividad,
    (SELECT COUNT(*) FROM analytics.dim_aeropuerto) AS total_aeropuertos_nea
FROM analytics.fact_operaciones fo;