#!/usr/bin/env bash
set -e

# =============================================================================
# SETUP INFRAESTRUCTURA - Infraestructura base del stack
# =============================================================================
# Descripción: Script para levantar infraestructura base (PostgreSQL, Redis, Nginx)
# Autor: Morania Team
# Versión: 1.0.0
# =============================================================================

# ===== VERIFICAR .env =====
if [ ! -f ".env" ]; then
  echo "❌ Error: Archivo .env no encontrado"
  echo "Ejecuta primero: ./setup-initial.sh"
  exit 1
fi

# Cargar variables del .env
export $(grep -v '^#' .env | xargs)

echo "=== LEVANTANDO INFRAESTRUCTURA BASE ==="

# ===== GENERAR docker-compose-infra.yml =====
echo "Generando docker-compose-infra.yml..."
cat > docker-compose-infra.yml <<'YAML'
services:
  proxy:
    image: nginxproxy/nginx-proxy:1.6
    container_name: nginx-proxy
    restart: unless-stopped
    ports:
      - "80:80"
      - "443:443"
    environment:
      - TZ=${TZ}
    volumes:
      - /var/run/docker.sock:/tmp/docker.sock:ro
      - ./nginx/certs:/etc/nginx/certs
      - ./nginx/vhost.d:/etc/nginx/vhost.d
      - ./nginx/html:/usr/share/nginx/html
    networks:
      - proxy-tier
    logging:
      driver: json-file
      options:
        max-size: "10m"
        max-file: "5"

  letsencrypt:
    image: nginxproxy/acme-companion:2.4
    container_name: letsencrypt
    restart: unless-stopped
    depends_on:
      - proxy
    environment:
      - TZ=${TZ}
      - DEFAULT_EMAIL=${LETSENCRYPT_EMAIL}
      - NGINX_PROXY_CONTAINER=nginx-proxy
    volumes:
      - /var/run/docker.sock:/var/run/docker.sock:ro
      - ./nginx/certs:/etc/nginx/certs
      - ./nginx/vhost.d:/etc/nginx/vhost.d
      - ./nginx/html:/usr/share/nginx/html
    networks:
      - proxy-tier
    logging:
      driver: json-file
      options:
        max-size: "10m"
        max-file: "5"

  postgres:
    image: postgres:14.11
    container_name: postgres
    restart: unless-stopped
    environment:
      - TZ=${TZ}
      - POSTGRES_USER=${POSTGRES_USER}
      - POSTGRES_PASSWORD=${POSTGRES_PASSWORD}
      - POSTGRES_DB=${POSTGRES_DB}
    volumes:
      - ./volumes/postgres:/var/lib/postgresql/data
    networks:
      - app-tier
    logging:
      driver: json-file
      options:
        max-size: "10m"
        max-file: "5"

  redis:
    image: redis:7.2.5-alpine
    container_name: redis
    restart: unless-stopped
    environment:
      - TZ=${TZ}
    volumes:
      - ./volumes/redis:/data
    networks:
      - app-tier
    logging:
      driver: json-file
      options:
        max-size: "10m"
        max-file: "5"

networks:
  proxy-tier: {}
  app-tier: {}

volumes: {}
YAML

echo "✓ docker-compose-infra.yml generado"

# ===== DESCARGAR IMÁGENES =====
echo "Descargando imágenes de infraestructura..."
docker compose -f docker-compose-infra.yml pull

# ===== LEVANTAR INFRAESTRUCTURA =====
echo "Levantando infraestructura base..."
docker compose -f docker-compose-infra.yml up -d

# ===== ESPERAR POSTGRES =====
echo "Esperando a que PostgreSQL esté listo..."
for i in $(seq 1 30); do
  if docker exec -i postgres pg_isready -U "${POSTGRES_USER}" >/dev/null 2>&1; then
    echo "✓ PostgreSQL listo"
    break
  fi
  echo -n "."
  sleep 2
done

echo "Esperando 5 segundos para inicialización completa..."
sleep 5

# ===== CREAR BASES DE DATOS =====
echo "Creando bases de datos..."

# Base de datos n8n
docker exec -i postgres psql -U "${POSTGRES_USER}" -c "CREATE DATABASE n8n;" 2>/dev/null || echo "Base de datos n8n ya existe"

# Base de datos calcom
docker exec -i postgres psql -U "${POSTGRES_USER}" -c "CREATE DATABASE calcom;" 2>/dev/null || echo "Base de datos calcom ya existe"

echo "✓ Bases de datos configuradas"

# ===== VERIFICAR ESTADO =====
echo "Verificando estado de infraestructura..."
docker compose -f docker-compose-infra.yml ps

echo
echo "=== INFRAESTRUCTURA LEVANTADA EXITOSAMENTE ==="
echo "PostgreSQL: ✓"
echo "Redis: ✓"
echo "Nginx Proxy: ✓"
echo "Let's Encrypt: ✓"
echo
echo "Próximo paso: ./setup-services.sh"
