#!/usr/bin/env bash
set -e

# =============================================================================
# SETUP INITIAL - Configuración inicial del stack
# =============================================================================
# Descripción: Script de configuración inicial y generación de .env
# Autor: Morania Team
# Versión: 1.0.0
# =============================================================================

# ===== CONFIGURACIÓN =====
STACK_DIR="/opt/stack"

# Dominios de los servicios
DOMAIN="n8n.morania.pe"
CAL_DOMAIN="reservas.morania.pe"
LE_EMAIL="morania.owner@gmail.com"

# Configuración de n8n
POSTGRES_DB="n8n"
WORKERS="2"

# Cal.com
CALCOM_DB="calcom"

# Contraseñas estáticas (un solo usuario para todo)
POSTGRES_USER="morania_pg"
POSTGRES_PASSWORD="postgres123456"

# ===== CREACIÓN DE DIRECTORIOS =====
echo "Creando estructura de directorios..."
mkdir -p \
  "${STACK_DIR}/nginx/certs" \
  "${STACK_DIR}/nginx/vhost.d" \
  "${STACK_DIR}/nginx/html" \
  "${STACK_DIR}/volumes/n8n" \
  "${STACK_DIR}/volumes/postgres" \
  "${STACK_DIR}/volumes/redis" \
  "${STACK_DIR}/volumes/calcom"

cd "${STACK_DIR}"

# ===== GENERAR .env LIMPIO =====
echo "Generando archivo .env limpio..."
cat > .env <<ENVEOF
# ===== GLOBAL =====
LETSENCRYPT_EMAIL=${LE_EMAIL}
APP_DOMAIN=${DOMAIN}
CAL_DOMAIN=${CAL_DOMAIN}
TZ=America/Lima

# ===== BASE DE DATOS (UN SOLO USUARIO) =====
POSTGRES_USER=${POSTGRES_USER}
POSTGRES_PASSWORD=${POSTGRES_PASSWORD}

# ===== BASES DE DATOS =====
POSTGRES_DB=${POSTGRES_DB}
CALCOM_DB=${CALCOM_DB}

# ===== n8n =====
N8N_BASIC_AUTH_USER=admin
N8N_BASIC_AUTH_PASSWORD=admin123456
N8N_ENCRYPTION_KEY=encryption_key_12345678901234567890123456789012
N8N_REDIS_DB=1
N8N_REDIS_PREFIX=n8n

# ===== Cal.com =====
NEXTAUTH_SECRET=nextauth_secret_12345678901234567890123456789012
CALENDSO_ENCRYPTION_KEY=calendso_encryption_key_12345678901234567890123456789012
WEBHOOK_SECRET=webhook_secret_123456789012345678901234567890
CALCOM_REDIS_URL=redis://redis:6379/2
CALCOM_KEY_PREFIX=calcom:

# ===== IDIOMA ESPAÑOL =====
NEXT_PUBLIC_LANGUAGE=es
NEXT_PUBLIC_LOCALE=es
CALCOM_LOCALE=es

# ===== CONFIGURACIÓN =====
WORKERS=${WORKERS}
ENVEOF

chmod 600 .env
echo "✓ Archivo .env generado exitosamente"

echo
echo "=== CONFIGURACIÓN INICIAL COMPLETADA ==="
echo "Archivo .env: ${STACK_DIR}/.env"
echo "Directorio: ${STACK_DIR}"
echo
echo "=== CREDENCIALES UNIFICADAS ==="
echo "Base de datos: morania_pg:postgres123456"
echo "n8n web: admin:admin123456"
echo
echo "Próximos pasos:"
echo "1. ./setup-infraestructura.sh  # Levantar PostgreSQL, Redis, etc."
echo "2. ./setup-services.sh         # Levantar n8n y Cal.com"
