#!/bin/bash
# Restaura el esquema analytics (modelo estrella NEA) desde el dump.
# Postgres lo ejecuta solo la primera vez, después de 01_transaccional.sql.
set -e

echo "Restaurando esquema analytics desde anac_analytics_nea.dump..."
pg_restore \
  --username "$POSTGRES_USER" \
  --dbname "$POSTGRES_DB" \
  --exit-on-error \
  /docker-entrypoint-initdb.d/anac_analytics_nea.dump
echo "Esquema analytics restaurado."
