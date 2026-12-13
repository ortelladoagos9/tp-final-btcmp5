-- ============================================================================
-- PROYECTO: Analítica de Tráfico Aéreo en el Nordeste Argentino (ANAC)
-- SCRIPT:   03_correcciones_texto.sql
-- OBJETIVO: Corregir textos del esquema analytics después del restore.
--           En el dump algunas letras con tilde quedaron guardadas como "??"
--           (problema de codificación al exportar). No cambia ningún número.
-- ============================================================================

BEGIN;

-- 1. dim_tiempo: días de la semana y estación
UPDATE analytics.dim_tiempo SET dia_semana = '3 - Miércoles' WHERE dia_semana = '3 - Mi??rcoles';
UPDATE analytics.dim_tiempo SET dia_semana = '6 - Sábado'    WHERE dia_semana = '6 - S??bado';
UPDATE analytics.dim_tiempo SET estacion_hemisferio_sur = 'Otoño' WHERE estacion_hemisferio_sur = 'Oto??o';

-- 2. dim_clase_vuelo
UPDATE analytics.dim_clase_vuelo SET clase_vuelo_descripcion = 'Vuelo Privado con Matrícula Extranjera' WHERE clase_vuelo_key = 1;
UPDATE analytics.dim_clase_vuelo SET clase_vuelo_descripcion = 'Vuelo Privado con Matrícula Nacional'   WHERE clase_vuelo_key = 9;
UPDATE analytics.dim_clase_vuelo SET clase_vuelo_descripcion = 'Trabajo Aéreo',
                                     perfil_operativo        = 'Trabajo aéreo'                          WHERE clase_vuelo_key = 7;

-- 3. dim_clasificacion_vuelo
UPDATE analytics.dim_clasificacion_vuelo SET ambito_vuelo = 'Doméstico' WHERE ambito_vuelo = 'Dom??stico';

-- 4. dim_aerolinea: nombres con tilde o eñe
UPDATE analytics.dim_aerolinea AS d
SET aerolinea_nombre = v.nombre
FROM (VALUES
    (1,   'MILENIUM AIR SOCIEDAD ANÓNIMA'),
    (16,  'FB LÍNEAS AÉREAS - FLYBONDI'),
    (105, 'GOL LINHAS AÉREAS S.A.'),
    (160, 'ENRIQUE PIÑEYRO'),
    (188, 'IBERIA - LINEAS AÉREAS DE ESPAÑA'),
    (287, 'MD HELICÓPTEROS S.A.'),
    (335, 'ANDES LÍNEAS AÉREAS S.A.'),
    (581, 'TRANSPORTADORA CONCEPCIÓN S.A'),
    (698, 'COMPAÑÍA DE AVIACIÓN PARAGUAYA S.A.'),
    (701, 'SALVUCCI AVIACIÓN S.A.'),
    (718, 'SERV. Y EMPRENDIMIENTOS AERONÁUTICOS S.A'),
    (745, 'ESPAÑOLA ALBA STAR'),
    (803, 'COMPAÑIA DE BEBIDAS DAS AMERICAS AMBEV'),
    (909, 'COMPAÑIA PANAMEÑA DE AVIACION'),
    (977, 'AERONÁUTICA DE MENDOZA SOCIEDAD ANÓNIMA CON PARTICIPACIÓN ESTATAL MAYORITARIA (AEMSA)')
) AS v(aerolinea_key, nombre)
WHERE d.aerolinea_key = v.aerolinea_key
  AND d.aerolinea_nombre LIKE '%??%';

-- 5. dim_aerolinea: en el CSV de ANAC los vuelos sin aerolínea
--    (aviación general: privados, escuela, oficiales) vienen como "0".
UPDATE analytics.dim_aerolinea
SET aerolinea_nombre = 'Sin aerolínea (aviación general)'
WHERE aerolinea_nombre = '0';

-- 6. Comentarios del esquema y las tablas (también se exportaron con "??")
COMMENT ON SCHEMA analytics IS
'Esquema analítico (Modelo Estrella) para análisis de movimientos aéreos y pasajeros en la Región NEA.';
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

-- Control: no debería quedar ningún texto con "??" en las dimensiones.
SELECT 'textos con ?? restantes' AS control,
       (SELECT COUNT(*) FROM analytics.dim_aerolinea            WHERE aerolinea_nombre LIKE '%??%')
     + (SELECT COUNT(*) FROM analytics.dim_clase_vuelo          WHERE clase_vuelo_descripcion || perfil_operativo LIKE '%??%')
     + (SELECT COUNT(*) FROM analytics.dim_clasificacion_vuelo  WHERE ambito_vuelo LIKE '%??%')
     + (SELECT COUNT(*) FROM analytics.dim_tiempo               WHERE dia_semana || estacion_hemisferio_sur LIKE '%??%')
       AS cantidad;
