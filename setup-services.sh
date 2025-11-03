#!/usr/bin/env bash
set -e

# =============================================================================
# SETUP SERVICES - Aplicaciones del stack
# =============================================================================
# Descripción: Script para levantar servicios (n8n, Cal.com)
# Autor: Morania Team
# Versión: 1.0.0
# =============================================================================

# ===== VERIFICAR .env =====
if [ ! -f ".env" ]; then
  echo "❌ Error: Archivo .env no encontrado"
  echo "Ejecuta primero: ./setup-initial.sh"
  exit 1
fi

# ===== VERIFICAR INFRAESTRUCTURA =====
if ! docker ps | grep -q postgres; then
  echo "❌ Error: PostgreSQL no está corriendo"
  echo "Ejecuta primero: ./setup-infraestructura.sh"
  exit 1
fi

if ! docker ps | grep -q redis; then
  echo "❌ Error: Redis no está corriendo"
  echo "Ejecuta primero: ./setup-infraestructura.sh"
  exit 1
fi

# Cargar variables del .env
export $(grep -v '^#' .env | xargs)

echo "=== LEVANTANDO SERVICIOS ==="

# ===== GENERAR docker-compose-services.yml =====
echo "Generando docker-compose-services.yml..."
cat > docker-compose-services.yml <<'YAML'
services:
  n8n:
    image: n8nio/n8n:stable
    container_name: n8n
    restart: unless-stopped
    expose:
      - "5678"
    environment:
      - TZ=${TZ}
      - N8N_REVERSE_PROXY=true
      - N8N_BASIC_AUTH_ACTIVE=true
      - N8N_BASIC_AUTH_USER=${N8N_BASIC_AUTH_USER}
      - N8N_BASIC_AUTH_PASSWORD=${N8N_BASIC_AUTH_PASSWORD}
      - N8N_ENCRYPTION_KEY=${N8N_ENCRYPTION_KEY}
      - N8N_ENFORCE_SETTINGS_FILE_PERMISSIONS=true

      - EXECUTIONS_MODE=queue
      - DB_TYPE=postgresdb
      - DB_POSTGRESDB_HOST=postgres
      - DB_POSTGRESDB_PORT=5432
      - DB_POSTGRESDB_DATABASE=${POSTGRES_DB}
      - DB_POSTGRESDB_USER=${POSTGRES_USER}
      - DB_POSTGRESDB_PASSWORD=${POSTGRES_PASSWORD}

      # Redis de n8n
      - QUEUE_BULL_REDIS_HOST=redis
      - QUEUE_BULL_REDIS_PORT=6379
      - QUEUE_BULL_REDIS_DB=${N8N_REDIS_DB}
      - QUEUE_BULL_PREFIX=${N8N_REDIS_PREFIX}

      - N8N_HOST=${APP_DOMAIN}
      - N8N_PROTOCOL=https
      - WEBHOOK_URL=https://${APP_DOMAIN}/
      - N8N_EDITOR_BASE_URL=https://${APP_DOMAIN}/
      - GENERIC_TIMEZONE=${TZ}

      - VIRTUAL_HOST=${APP_DOMAIN}
      - VIRTUAL_PORT=5678
      - LETSENCRYPT_HOST=${APP_DOMAIN}
      - LETSENCRYPT_EMAIL=${LETSENCRYPT_EMAIL}
    volumes:
      - ./volumes/n8n:/home/node/.n8n
    # Los servicios postgres y redis están en docker-compose-infra.yml
    # Se comunican a través de la red compartida
    networks:
      - app-tier
      - proxy-tier
    logging:
      driver: json-file
      options:
        max-size: "10m"
        max-file: "5"

  n8n-worker:
    image: n8nio/n8n:stable
    restart: unless-stopped
    command: worker
    environment:
      - TZ=${TZ}
      - EXECUTIONS_MODE=queue
      - DB_TYPE=postgresdb
      - DB_POSTGRESDB_HOST=postgres
      - DB_POSTGRESDB_PORT=5432
      - DB_POSTGRESDB_DATABASE=${POSTGRES_DB}
      - DB_POSTGRESDB_USER=${POSTGRES_USER}
      - DB_POSTGRESDB_PASSWORD=${POSTGRES_PASSWORD}

      # Redis de n8n
      - QUEUE_BULL_REDIS_HOST=redis
      - QUEUE_BULL_REDIS_PORT=6379
      - QUEUE_BULL_REDIS_DB=${N8N_REDIS_DB}
      - QUEUE_BULL_PREFIX=${N8N_REDIS_PREFIX}

      - N8N_ENCRYPTION_KEY=${N8N_ENCRYPTION_KEY}
      - GENERIC_TIMEZONE=${TZ}
      - N8N_RUN_MIGRATIONS=false
    # Los servicios postgres y redis están en docker-compose-infra.yml
    # Se comunican a través de la red compartida
    networks:
      - app-tier
    logging:
      driver: json-file
      options:
        max-size: "10m"
        max-file: "5"

  calcom:
    image: calcom/cal.com:latest
    container_name: calcom
    restart: unless-stopped
    expose:
      - "3000"
    # Los servicios postgres y redis están en docker-compose-infra.yml
    # Se comunican a través de la red compartida
    environment:
      - TZ=${TZ}
      - NODE_ENV=production

      # Base de datos
      - DATABASE_URL=postgres://${POSTGRES_USER}:${POSTGRES_PASSWORD}@postgres:5432/${CALCOM_DB}
      - DATABASE_DIRECT_URL=postgres://${POSTGRES_USER}:${POSTGRES_PASSWORD}@postgres:5432/${CALCOM_DB}

      # Redis
      - REDIS_URL=${CALCOM_REDIS_URL}
      - KEY_PREFIX=${CALCOM_KEY_PREFIX}

      # URLs de la app
      - NEXTAUTH_URL=https://${CAL_DOMAIN}
      - NEXT_PUBLIC_WEBAPP_URL=https://${CAL_DOMAIN}
      - NEXT_PUBLIC_LICENSE_CONSENT=agree
      - NEXT_TELEMETRY_DISABLED=1

      # Secrets Cal.com
      - NEXTAUTH_SECRET=${NEXTAUTH_SECRET}
      - CALENDSO_ENCRYPTION_KEY=${CALENDSO_ENCRYPTION_KEY}
      - WEBHOOK_SECRET=${WEBHOOK_SECRET}

      # Idioma Español
      - NEXT_PUBLIC_LANGUAGE=${NEXT_PUBLIC_LANGUAGE}
      - NEXT_PUBLIC_LOCALE=${NEXT_PUBLIC_LOCALE}
      - CALCOM_LOCALE=${CALCOM_LOCALE}

      # Integración con nginx-proxy + Let's Encrypt
      - VIRTUAL_HOST=${CAL_DOMAIN}
      - VIRTUAL_PORT=3000
      - LETSENCRYPT_HOST=${CAL_DOMAIN}
      - LETSENCRYPT_EMAIL=${LETSENCRYPT_EMAIL}
    volumes:
      - ./volumes/calcom:/app/.config
    networks:
      - app-tier
      - proxy-tier
    logging:
      driver: json-file
      options:
        max-size: "10m"
        max-file: "5"

networks:
  app-tier:
    external: true
    name: stack_app-tier
  proxy-tier:
    external: true
    name: stack_proxy-tier

volumes: {}
YAML

echo "✓ docker-compose-services.yml generado"

# ===== DESCARGAR IMÁGENES =====
echo "Descargando imágenes de servicios..."
docker compose -f docker-compose-services.yml pull

# ===== LEVANTAR SERVICIOS =====
echo "Levantando n8n y Cal.com..."
docker compose -f docker-compose-services.yml up -d

# ===== ESCALAR WORKERS =====
echo "Escalando workers de n8n a ${WORKERS}..."
docker compose -f docker-compose-services.yml up -d --scale n8n-worker="${WORKERS}"

# ===== VERIFICAR ESTADO =====
echo "Verificando estado de servicios..."
docker compose -f docker-compose-services.yml ps

echo
echo "=== SERVICIOS LEVANTADOS EXITOSAMENTE ==="
echo "n8n: ✓"
echo "n8n-worker: ✓ (${WORKERS} instancias)"
echo "Cal.com: ✓"
echo
echo "=== ACCESO A SERVICIOS ==="
echo "n8n:     https://${APP_DOMAIN} (admin/admin123456)"
echo "Cal.com: https://${CAL_DOMAIN}"
echo
echo "=== CONTRASEÑAS BASE DE DATOS ==="
echo "n8n: n8n123456"
echo "calcom: calcom123456"
