#!/usr/bin/env bash
set -euo pipefail
cd /opt/stack

TARGET="${1:-1.106.3}"  # versión destino (p.ej. 1.106.3)
TS=$(date +%F_%H%M)
PROJECT=$(basename "$PWD")
source .env

echo "==> Backup DB y n8n_data (TS=$TS)"
mkdir -p backups
docker exec -e PGPASSWORD="$POSTGRES_PASSWORD" postgres \
  pg_dump -U "$POSTGRES_USER" -d "$POSTGRES_DB" -Fc -f /tmp/n8n_db_$TS.dump
docker cp postgres:/tmp/n8n_db_$TS.dump backups/
docker run --rm -v ${PROJECT}_n8n_data:/src -v "$PWD/backups":/backup alpine \
  tar -C /src -czf /backup/n8n_data_$TS.tgz .

echo "==> Fijando imágenes a n8nio/n8n:$TARGET"
sed -i -E "s|(image:\s*)(n8nio/n8n|docker\.n8n\.io/n8nio/n8n):[0-9.]+|\\1n8nio/n8n:$TARGET|g" docker-compose.yml

echo "==> Parando y borrando workers"
docker compose stop n8n-worker || true
docker compose rm -f n8n-worker || true

echo "==> Actualizando n8n-web -> $TARGET"
docker compose pull n8n-web
docker compose up -d --no-deps n8n-web
echo "==> Espera a que termine migraciones (Ctrl+C para salir cuando veas 'Editor is now accessible')"
docker compose logs -f --since=2m n8n-web || true

echo "==> Subiendo workers"
docker compose pull n8n-worker
docker compose up -d --no-deps --scale n8n-worker=2 n8n-worker

echo "==> Versión en contenedor:"
docker exec n8n-web n8n --version || true

echo "==> Hecho. Backups en $(pwd)/backups"
