-- ============================================================================
-- 1. LIMPIEZA PREVENTIVA 
-- ============================================================================
DROP TABLE IF EXISTS public.operaciones_aereas CASCADE;
DROP TABLE IF EXISTS public.aeropuerto_aerolineas CASCADE;
DROP TABLE IF EXISTS public.aeronaves CASCADE;
DROP TABLE IF EXISTS public.modelos_aeronave CASCADE;
DROP TABLE IF EXISTS public.clases_vuelo CASCADE;
DROP TABLE IF EXISTS public.clasificaciones_vuelo CASCADE;
DROP TABLE IF EXISTS public.tipos_movimiento CASCADE;
DROP TABLE IF EXISTS public.aerolineas CASCADE;
DROP TABLE IF EXISTS public.aeropuertos CASCADE;
DROP TABLE IF EXISTS public.provincias CASCADE;
DROP TABLE IF EXISTS public.regiones CASCADE;
DROP TABLE IF EXISTS public.staging_vuelos CASCADE;

-- ============================================================================
-- 2. CREACIÓN DE TABLAS RELACIONALES (ESQUEMA PUBLIC - 3FN)
-- ============================================================================

-- 2.1 Regiones geográficas
CREATE TABLE public.regiones (
    region_id SERIAL PRIMARY KEY,
    nombre VARCHAR(50) UNIQUE NOT NULL
);

-- 2.2 Provincias 
CREATE TABLE public.provincias (
    provincia_id SERIAL PRIMARY KEY,
    nombre VARCHAR(100) UNIQUE NOT NULL,
    region_id INT NOT NULL REFERENCES public.regiones(region_id)
);

-- 2.3 Aeropuertos (catálogo maestro para aeropuerto local y origen/destino)
CREATE TABLE public.aeropuertos (
    codigo_oaci VARCHAR(10) PRIMARY KEY,
    nombre VARCHAR(150) NOT NULL,
    provincia_id INT NOT NULL REFERENCES public.provincias(provincia_id)
);

-- 2.4 Aerolíneas
CREATE TABLE public.aerolineas (
    aerolinea_id SERIAL PRIMARY KEY,
    nombre VARCHAR(150) UNIQUE NOT NULL
);

-- 2.5 Tabla intermedia N:N entre Aeropuertos y Aerolíneas
CREATE TABLE public.aeropuerto_aerolineas (
    aeropuerto_id VARCHAR(10) NOT NULL REFERENCES public.aeropuertos(codigo_oaci),
    aerolinea_id INT NOT NULL REFERENCES public.aerolineas(aerolinea_id),
    PRIMARY KEY (aeropuerto_id, aerolinea_id)
);

-- 2.6 Modelos de aeronave
CREATE TABLE public.modelos_aeronave (
    modelo_id SERIAL PRIMARY KEY,
    nombre_modelo VARCHAR(100) UNIQUE NOT NULL
);

-- 2.7 Aeronaves individuales 
CREATE TABLE public.aeronaves (
    matricula VARCHAR(50) PRIMARY KEY,
    modelo_id INT NOT NULL REFERENCES public.modelos_aeronave(modelo_id)
);

-- 2.8 Catálogos operativos del vuelo
CREATE TABLE public.clases_vuelo (
    clase_vuelo_id SERIAL PRIMARY KEY,
    descripcion VARCHAR(100) UNIQUE NOT NULL
);

CREATE TABLE public.clasificaciones_vuelo (
    clasificacion_id SERIAL PRIMARY KEY,
    descripcion VARCHAR(50) UNIQUE NOT NULL
);

CREATE TABLE public.tipos_movimiento (
    tipo_movimiento_id SERIAL PRIMARY KEY,
    descripcion VARCHAR(30) UNIQUE NOT NULL
);

-- 2.9 Tabla transaccional principal: Operaciones Aéreas
CREATE TABLE public.operaciones_aereas (
    operacion_id SERIAL PRIMARY KEY,
    fecha_utc DATE NOT NULL,
    hora_utc TIME NOT NULL,
    aeropuerto_id VARCHAR(10) NOT NULL,
    aerolinea_id INT NOT NULL,
    origen_destino_id VARCHAR(10) NOT NULL REFERENCES public.aeropuertos(codigo_oaci),
    matricula VARCHAR(50) REFERENCES public.aeronaves(matricula),
    clase_vuelo_id INT NOT NULL REFERENCES public.clases_vuelo(clase_vuelo_id),
    clasificacion_id INT NOT NULL REFERENCES public.clasificaciones_vuelo(clasificacion_id),
    tipo_movimiento_id INT NOT NULL REFERENCES public.tipos_movimiento(tipo_movimiento_id),
    pasajeros INT NOT NULL DEFAULT 0,
    pax INT NOT NULL DEFAULT 0,
    calidad_dato VARCHAR(30) NOT NULL,
    CONSTRAINT fk_operacion_aeropuerto_aerolinea
        FOREIGN KEY (aeropuerto_id, aerolinea_id)
        REFERENCES public.aeropuerto_aerolineas(aeropuerto_id, aerolinea_id)
);

-- ============================================================================
-- 3. CARGA DEL CSV EN TABLA TEMPORAL (STAGING)
-- ============================================================================

CREATE TEMP TABLE staging_vuelos (
    fecha_utc VARCHAR(20),
    hora_utc VARCHAR(10),
    clase_vuelo VARCHAR(100),
    clasificacion_vuelo VARCHAR(50),
    tipo_movimiento VARCHAR(30),
    aeropuerto VARCHAR(10),
    origen_destino VARCHAR(10),
    aerolinea_nombre VARCHAR(150),
    aeronave VARCHAR(100),
    matricula VARCHAR(50),
    pasajeros INT,
    pax INT,
    calidad_dato VARCHAR(30)
);

COPY staging_vuelos
FROM '/docker-entrypoint-initdb.d/vuelos_2026.csv'
WITH (FORMAT csv, HEADER true, DELIMITER ';', ENCODING 'UTF8');

-- ============================================================================
-- 4. POBLADO ORDENADO DE TABLAS NORMALIZADAS (TODO EL CSV)
-- ============================================================================

-- 4.1 Regiones geográficas de Argentina + Exterior
INSERT INTO public.regiones (nombre) VALUES
('NEA'),
('NOA'),
('PAMPA'),
('CUYO'),
('PATAGONIA'),
('EXTERIOR / NO CLASIFICADO');

-- 4.2 Las 24 jurisdicciones argentinas + Exterior
INSERT INTO public.provincias (nombre, region_id) VALUES
-- NEA
('Chaco', (SELECT region_id FROM public.regiones WHERE nombre = 'NEA')),
('Corrientes', (SELECT region_id FROM public.regiones WHERE nombre = 'NEA')),
('Formosa', (SELECT region_id FROM public.regiones WHERE nombre = 'NEA')),
('Misiones', (SELECT region_id FROM public.regiones WHERE nombre = 'NEA')),
-- NOA
('Catamarca', (SELECT region_id FROM public.regiones WHERE nombre = 'NOA')),
('Jujuy', (SELECT region_id FROM public.regiones WHERE nombre = 'NOA')),
('La Rioja', (SELECT region_id FROM public.regiones WHERE nombre = 'NOA')),
('Salta', (SELECT region_id FROM public.regiones WHERE nombre = 'NOA')),
('Santiago del Estero', (SELECT region_id FROM public.regiones WHERE nombre = 'NOA')),
('Tucumán', (SELECT region_id FROM public.regiones WHERE nombre = 'NOA')),
-- PAMPA
('Ciudad Autónoma de Buenos Aires', (SELECT region_id FROM public.regiones WHERE nombre = 'PAMPA')),
('Buenos Aires', (SELECT region_id FROM public.regiones WHERE nombre = 'PAMPA')),
('Córdoba', (SELECT region_id FROM public.regiones WHERE nombre = 'PAMPA')),
('Entre Ríos', (SELECT region_id FROM public.regiones WHERE nombre = 'PAMPA')),
('La Pampa', (SELECT region_id FROM public.regiones WHERE nombre = 'PAMPA')),
('Santa Fe', (SELECT region_id FROM public.regiones WHERE nombre = 'PAMPA')),
-- CUYO
('Mendoza', (SELECT region_id FROM public.regiones WHERE nombre = 'CUYO')),
('San Juan', (SELECT region_id FROM public.regiones WHERE nombre = 'CUYO')),
('San Luis', (SELECT region_id FROM public.regiones WHERE nombre = 'CUYO')),
-- PATAGONIA
('Chubut', (SELECT region_id FROM public.regiones WHERE nombre = 'PATAGONIA')),
('Neuquén', (SELECT region_id FROM public.regiones WHERE nombre = 'PATAGONIA')),
('Río Negro', (SELECT region_id FROM public.regiones WHERE nombre = 'PATAGONIA')),
('Santa Cruz', (SELECT region_id FROM public.regiones WHERE nombre = 'PATAGONIA')),
('Tierra del Fuego', (SELECT region_id FROM public.regiones WHERE nombre = 'PATAGONIA')),
-- EXTERIOR / OTROS
('Exterior / Aeródromo No Clasificado', (SELECT region_id FROM public.regiones WHERE nombre = 'EXTERIOR / NO CLASIFICADO'));

-- 4.3 Catálogo de los 50 Aeropuertos locales argentinos presentes en el CSV
INSERT INTO public.aeropuertos (codigo_oaci, nombre, provincia_id) VALUES
-- NEA
('SIS', 'Aeropuerto Internacional de Resistencia', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Chaco')),
('CHP', 'Aeropuerto de Presidencia Roque Sáenz Peña', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Chaco')),
('CRR', 'Aeropuerto Internacional Dr. Fernando Piragine Niveyro', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Corrientes')),
('GOY', 'Aeropuerto de Goya', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Corrientes')),
('MCS', 'Aeródromo de Monte Caseros', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Corrientes')),
('PAS', 'Aeropuerto Internacional de Paso de los Libres', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Corrientes')),
('LIB', 'Aeródromo Paso de los Libres', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Corrientes')),
('FSA', 'Aeropuerto Internacional El Pucú', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Formosa')),
('POS', 'Aeropuerto Internacional Libertador Gral. José de San Martín', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Misiones')),
('IGU', 'Aeropuerto Internacional Cataratas del Iguazú', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Misiones')),
('OBE', 'Aeródromo de Oberá', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Misiones')),
('ELD', 'Aeródromo de Eldorado', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Misiones')),
-- NOA
('CAT', 'Aeropuerto Coronel Felipe Varela', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Catamarca')),
('JUJ', 'Aeropuerto Internacional Gobernador Horacio Guzmán', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Jujuy')),
('LAR', 'Aeropuerto Capitán Vicente Almandos Almonacid', (SELECT provincia_id FROM public.provincias WHERE nombre = 'La Rioja')),
('SAL', 'Aeropuerto Internacional Martín Miguel de Güemes', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Salta')),
('SDE', 'Aeropuerto Vicecomodoro Ángel de la Paz Aragonés', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Santiago del Estero')),
('TRH', 'Aeropuerto Internacional Termas de Río Hondo', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Santiago del Estero')),
('TUC', 'Aeropuerto Internacional Teniente Benjamín Matienzo', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Tucumán')),
-- PAMPA
('AER', 'Aeroparque Jorge Newbery', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Ciudad Autónoma de Buenos Aires')),
('EZE', 'Aeropuerto Internacional Ministro Pistarini (Ezeiza)', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Buenos Aires')),
('FDO', 'Aeropuerto Internacional de San Fernando', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Buenos Aires')),
('MOR', 'Aeropuerto de Morón', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Buenos Aires')),
('PAL', 'Aeropuerto El Palomar', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Buenos Aires')),
('MDP', 'Aeropuerto Internacional Astor Piazzolla (Mar del Plata)', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Buenos Aires')),
('BCA', 'Aeropuerto Comandante Espora (Bahía Blanca)', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Buenos Aires')),
('DIL', 'Aeropuerto de Tandil', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Buenos Aires')),
('DOL', 'Aeródromo de Dolores', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Buenos Aires')),
('DRY', 'Aeródromo de Don Torcuato / Derqui', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Buenos Aires')),
('CBA', 'Aeropuerto Internacional Ing. Aeronáutico Ambrosio Taravella', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Córdoba')),
('TRC', 'Aeropuerto de Río Cuarto', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Córdoba')),
('PAR', 'Aeropuerto General Justo José de Urquiza (Paraná)', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Entre Ríos')),
('DIA', 'Aeropuerto Comodoro Pierrestegui (Concordia)', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Entre Ríos')),
('OSA', 'Aeropuerto de Santa Rosa', (SELECT provincia_id FROM public.provincias WHERE nombre = 'La Pampa')),
('GPI', 'Aeropuerto de General Pico', (SELECT provincia_id FROM public.provincias WHERE nombre = 'La Pampa')),
('ROS', 'Aeropuerto Internacional Islas Malvinas (Rosario)', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Santa Fe')),
('SVO', 'Aeropuerto de Sauce Viejo (Santa Fe)', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Santa Fe')),
-- CUYO
('DOZ', 'Aeropuerto Internacional El Plumerillo (Mendoza)', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Mendoza')),
('SRA', 'Aeropuerto Suboficial Ayudante Santiago Germano (San Rafael)', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Mendoza')),
('MLG', 'Aeropuerto Internacional Comodoro Ricardo Salomón (Malargüe)', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Mendoza')),
('JUA', 'Aeropuerto Domingo Faustino Sarmiento (San Juan)', (SELECT provincia_id FROM public.provincias WHERE nombre = 'San Juan')),
('UIS', 'Aeropuerto Brigadier Mayor César Raúl Ojeda (San Luis)', (SELECT provincia_id FROM public.provincias WHERE nombre = 'San Luis')),
('RYD', 'Aeropuerto de Villa Reynolds', (SELECT provincia_id FROM public.provincias WHERE nombre = 'San Luis')),
-- PATAGONIA
('CRV', 'Aeropuerto Internacional General Enrique Mosconi (Comodoro Rivadavia)', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Chubut')),
('TRE', 'Aeropuerto Almirante Marcos A. Zar (Trelew)', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Chubut')),
('ESQ', 'Aeropuerto Brigadier General Antonio Parodi (Esquel)', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Chubut')),
('NEU', 'Aeropuerto Internacional Presidente Perón (Neuquén)', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Neuquén')),
('BAR', 'Aeropuerto Internacional Teniente Luis Candelaria (Bariloche)', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Río Negro')),
('VIE', 'Aeropuerto Gobernador Edgardo Castello (Viedma)', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Río Negro')),
('GAL', 'Aeropuerto Internacional Piloto Civil Norberto Fernández (Río Gallegos)', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Santa Cruz')),
('ECA', 'Aeropuerto Internacional Comandante Armando Tola (El Calafate)', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Santa Cruz')),
('SRC', 'Aeropuerto de Santa Cruz', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Santa Cruz')),
('RTA', 'Aeródromo de Río Turbio / 28 de Noviembre', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Santa Cruz')),
('USU', 'Aeropuerto Internacional Malvinas Argentinas (Ushuaia)', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Tierra del Fuego')),
('GRA', 'Aeropuerto Internacional Gobernador Ramón Trejo Noel (Río Grande)', (SELECT provincia_id FROM public.provincias WHERE nombre = 'Tierra del Fuego'));

-- Insertar automáticamente los 1.104 códigos restantes de Origen/Destino (internacionales y aeródromos menores)
INSERT INTO public.aeropuertos (codigo_oaci, nombre, provincia_id)
SELECT DISTINCT
    codigo,
    'Aeropuerto / Punto ' || codigo,
    (SELECT provincia_id FROM public.provincias WHERE nombre = 'Exterior / Aeródromo No Clasificado')
FROM (
    SELECT TRIM(aeropuerto) AS codigo FROM staging_vuelos WHERE aeropuerto IS NOT NULL
    UNION
    SELECT TRIM(origen_destino) AS codigo FROM staging_vuelos WHERE origen_destino IS NOT NULL
) todos_codigos
WHERE codigo <> ''
ON CONFLICT (codigo_oaci) DO NOTHING;

-- 4.4 Aerolíneas (todas las presentes en el CSV)
INSERT INTO public.aerolineas (nombre)
SELECT DISTINCT TRIM(aerolinea_nombre)
FROM staging_vuelos
WHERE aerolinea_nombre IS NOT NULL AND TRIM(aerolinea_nombre) <> '';

-- 4.5 Tabla intermedia N:N (Aeropuerto <-> Aerolínea)
INSERT INTO public.aeropuerto_aerolineas (aeropuerto_id, aerolinea_id)
SELECT DISTINCT
    TRIM(s.aeropuerto),
    a.aerolinea_id
FROM staging_vuelos s
JOIN public.aerolineas a ON TRIM(s.aerolinea_nombre) = a.nombre;

-- 4.6 Modelos de aeronave
INSERT INTO public.modelos_aeronave (nombre_modelo)
SELECT DISTINCT
    CASE WHEN TRIM(aeronave) = '0' OR aeronave IS NULL THEN 'NO ESPECIFICADO' ELSE TRIM(aeronave) END
FROM staging_vuelos;

-- 4.7 Aeronaves individuales
INSERT INTO public.aeronaves (matricula, modelo_id)
SELECT DISTINCT ON (TRIM(s.matricula))
    TRIM(s.matricula),
    m.modelo_id
FROM staging_vuelos s
JOIN public.modelos_aeronave m
    ON (CASE WHEN TRIM(s.aeronave) = '0' OR s.aeronave IS NULL THEN 'NO ESPECIFICADO' ELSE TRIM(s.aeronave) END) = m.nombre_modelo
WHERE s.matricula IS NOT NULL AND TRIM(s.matricula) <> '0' AND TRIM(s.matricula) <> '';

-- 4.8 Catálogos de vuelo
INSERT INTO public.clases_vuelo (descripcion)
SELECT DISTINCT TRIM(clase_vuelo)
FROM staging_vuelos
WHERE clase_vuelo IS NOT NULL;

INSERT INTO public.clasificaciones_vuelo (descripcion)
SELECT DISTINCT TRIM(clasificacion_vuelo)
FROM staging_vuelos
WHERE clasificacion_vuelo IS NOT NULL;

INSERT INTO public.tipos_movimiento (descripcion)
SELECT DISTINCT TRIM(tipo_movimiento)
FROM staging_vuelos
WHERE tipo_movimiento IS NOT NULL;

-- 4.9 Operaciones Aéreas (las 463.994 filas completas del CSV)
INSERT INTO public.operaciones_aereas (
    fecha_utc,
    hora_utc,
    aeropuerto_id,
    aerolinea_id,
    origen_destino_id,
    matricula,
    clase_vuelo_id,
    clasificacion_id,
    tipo_movimiento_id,
    pasajeros,
    pax,
    calidad_dato
)
SELECT
    TO_DATE(s.fecha_utc, 'DD/MM/YYYY'),
    s.hora_utc::TIME,
    TRIM(s.aeropuerto),
    a.aerolinea_id,
    TRIM(s.origen_destino),
    CASE WHEN TRIM(s.matricula) = '0' OR TRIM(s.matricula) = '' THEN NULL ELSE TRIM(s.matricula) END,
    cv.clase_vuelo_id,
    clv.clasificacion_id,
    tm.tipo_movimiento_id,
    COALESCE(s.pasajeros, 0),
    COALESCE(s.pax, 0),
    TRIM(s.calidad_dato)
FROM staging_vuelos s
JOIN public.aerolineas a ON TRIM(s.aerolinea_nombre) = a.nombre
JOIN public.clases_vuelo cv ON TRIM(s.clase_vuelo) = cv.descripcion
JOIN public.clasificaciones_vuelo clv ON TRIM(s.clasificacion_vuelo) = clv.descripcion
JOIN public.tipos_movimiento tm ON TRIM(s.tipo_movimiento) = tm.descripcion;

-- ============================================================================
-- 5. VERIFICACIÓN DE CONTEOS
-- ============================================================================
SELECT 'regiones' AS tabla, COUNT(*) AS registros FROM public.regiones
UNION ALL SELECT 'provincias', COUNT(*) FROM public.provincias
UNION ALL SELECT 'aeropuertos', COUNT(*) FROM public.aeropuertos
UNION ALL SELECT 'aerolineas', COUNT(*) FROM public.aerolineas
UNION ALL SELECT 'aeropuerto_aerolineas', COUNT(*) FROM public.aeropuerto_aerolineas
UNION ALL SELECT 'modelos_aeronave', COUNT(*) FROM public.modelos_aeronave
UNION ALL SELECT 'aeronaves', COUNT(*) FROM public.aeronaves
UNION ALL SELECT 'clases_vuelo', COUNT(*) FROM public.clases_vuelo
UNION ALL SELECT 'clasificaciones_vuelo', COUNT(*) FROM public.clasificaciones_vuelo
UNION ALL SELECT 'tipos_movimiento', COUNT(*) FROM public.tipos_movimiento
UNION ALL SELECT 'operaciones_aereas', COUNT(*) FROM public.operaciones_aereas;