# TP Final Bootcamp 5.0 · AeroNea - Analítica de Tráfico Aéreo en el Nordeste Argentino

Trabajo final del módulo Data & Cloud. A partir de los movimientos aéreos publicados por la ANAC (enero a octubre de 2026) se arma una base transaccional normalizada, se la desnormaliza en un modelo estrella enfocado en la Región NEA (Chaco, Corrientes, Formosa y Misiones) y se la conecta a Metabase para construir dashboards. Todo corre en contenedores Docker sobre una instancia AWS EC2.

## Estructura del repositorio

| Ruta | Contenido |
|------|-----------|
| `docker-compose.yml` | Servicios: PostgreSQL 16, pgAdmin y Metabase |
| `.env.example` | Variables de entorno de ejemplo (copiar a `.env` y cambiar las contraseñas) |
| `dataset/01_transaccional.sql` | Base transaccional completa (esquema `public`, 3FN) |
| `dataset/02_analitico.sh` | Restaura el modelo estrella desde `anac_analytics_nea.dump` |
| `dataset/anac_analytics_nea.dump` | Dump del esquema `analytics` (modelo estrella NEA) |
| `dataset/03_correcciones_texto.sql` | Corrige tildes que quedaron como `??` en el dump |
| `docs/script_carga_relacional.sql` | Script de carga del CSV de ANAC al modelo relacional |
| `docs/script_carga_analitica.sql` | Script de creación del modelo estrella (CTAS) |

## Modelo de datos

**Transaccional (`public`)**: 11 tablas en tercera forma normal, con 463.994 operaciones aéreas de todo el país. La tabla central es `operaciones_aereas`; alrededor están `aeropuertos`, `provincias`, `regiones`, `aerolineas`, `aeronaves`, `modelos_aeronave` y los catálogos de vuelo. La relación N:N entre aeropuertos y aerolíneas se resuelve con `aeropuerto_aerolineas`.

**Analítico (`analytics`)**: modelo estrella con una tabla de hechos y seis dimensiones.

- `fact_operaciones`: 1 fila = 1 movimiento (despegue o aterrizaje) en un aeropuerto del NEA. Métricas: `cantidad_movimientos`, `pasajeros_comerciales` y `pasajeros_totales`.
- Dimensiones: `dim_tiempo`, `dim_aeropuerto`, `dim_aerolinea`, `dim_clase_vuelo`, `dim_clasificacion_vuelo` y `dim_tipo_movimiento`.

## Cómo levantarlo

```bash
cp .env.example .env     # cambiar TODAS las contraseñas (solo letras y números)
docker compose up -d
docker logs -f anac_postgres   # esperar "database system is ready to accept connections"
```

La primera vez (volumen vacío) Postgres ejecuta en orden los archivos de `dataset/`: carga la base transaccional, restaura el modelo estrella y corrige los textos. Tarda uno o dos minutos.

| Servicio | URL | Acceso |
|----------|-----|--------|
| pgAdmin | `http://<IP>:8080` | `PGADMIN_EMAIL` / `PGADMIN_PASSWORD` del `.env` |
| Metabase | `http://<IP>:4000` | el usuario se crea en el primer ingreso |
| PostgreSQL | `127.0.0.1:5433` (solo desde la misma máquina) | usuario `admin` / `POSTGRES_PASSWORD` |

Para conectar pgAdmin o Metabase a la base: host **`postgres`**, puerto **`5432`**, base **`anac_db`**, usuario **`admin`**.

## Despliegue en AWS EC2

1. Lanzar una instancia Amazon Linux elegible para la capa gratuita, con IP pública y un Security Group con SSH (22).
2. Instalar Git, Docker y Docker Compose:
   ```bash
   sudo dnf update -y
   sudo dnf install -y git docker
   sudo systemctl enable --now docker
   sudo mkdir -p /usr/local/lib/docker/cli-plugins
   sudo curl -SL https://github.com/docker/compose/releases/latest/download/docker-compose-linux-x86_64 \
     -o /usr/local/lib/docker/cli-plugins/docker-compose
   sudo chmod +x /usr/local/lib/docker/cli-plugins/docker-compose
   ```
3. Clonar el repo, crear el `.env` y levantar los servicios con `sudo docker compose up -d`.
4. Abrir en el Security Group los puertos 8080 (pgAdmin) y 4000 (Metabase).
5. Entrar con `http://` (no `https://`).

La IP pública cambia cada vez que se reinicia la instancia, porque no usamos Elastic IP. Una vez corregido el TP, hay que apagar la instancia para no salir de la capa gratuita.

## Notas

- Para recargar todo desde cero: `docker compose down -v && docker compose up -d`. **Borra los datos y los dashboards de Metabase.**
- Metabase guarda su configuración en un volumen propio, separado de `anac_db`.
- Las credenciales y el link del dashboard van solo en la entrega de Academy, nunca en este repositorio.
