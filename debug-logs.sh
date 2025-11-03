#!/usr/bin/env bash
set -e
cd /opt/stack

# =============================================================================
# SCRIPT DE LOGS INTELIGENTE - Infraestructura y Servicios
# =============================================================================
# Uso:
#   ./logs.sh -i                    # Logs de infraestructura (postgres, redis, nginx, letsencrypt)
#   ./logs.sh -s                    # Logs de servicios (n8n, calcom)
#   ./logs.sh -i postgres          # Logs de postgres específicamente
#   ./logs.sh -s n8n               # Logs de n8n específicamente
#   ./logs.sh -i -t 50             # Logs de infra con 50 líneas
#   ./logs.sh -s --since "10m"     # Logs de servicios desde hace 10 minutos
# =============================================================================

# Opcionales: exporta TAIL=100 o SINCE="10m" antes de ejecutar
TAIL_OPT=()
[ -n "${TAIL:-}" ] && TAIL_OPT+=(--tail="$TAIL")
[ -z "${TAIL:-}" ] && TAIL_OPT+=(--tail=100)   # por defecto 100 líneas
SINCE_OPT=()
[ -n "${SINCE:-}" ] && SINCE_OPT+=(--since "$SINCE")

# Función de ayuda
show_help() {
  echo "Uso: $0 [OPCIÓN] [SERVICIO]"
  echo ""
  echo "Opciones:"
  echo "  -i, --infra      Logs de infraestructura (postgres, redis, nginx-proxy, letsencrypt)"
  echo "  -s, --services   Logs de servicios (n8n, calcom, n8n-worker)"
  echo "  -h, --help       Mostrar esta ayuda"
  echo ""
  echo "Ejemplos:"
  echo "  $0 -i                    # Todos los logs de infraestructura"
  echo "  $0 -s                    # Todos los logs de servicios"
  echo "  $0 -i postgres          # Logs de postgres"
  echo "  $0 -s n8n               # Logs de n8n"
  echo "  $0 -i -t 50             # Infra con 50 líneas (exporta TAIL=50)"
  echo "  $0 -s --since \"10m\"     # Servicios desde hace 10 minutos"
  echo ""
  echo "Variables de entorno:"
  echo "  TAIL=100                 # Número de líneas a mostrar"
  echo "  SINCE=\"10m\"              # Tiempo desde cuando mostrar logs"
}

# Función para logs de infraestructura
logs_infra() {
  local service="$1"
  if [ -z "$service" ]; then
    echo "📊 Mostrando logs de INFRAESTRUCTURA..."
    docker compose -f docker-compose-infra.yml logs -f "${TAIL_OPT[@]}" "${SINCE_OPT[@]}"
  else
    echo "📊 Mostrando logs de $service (infraestructura)..."
    docker compose -f docker-compose-infra.yml logs -f "${TAIL_OPT[@]}" "${SINCE_OPT[@]}" "$service"
  fi
}

# Función para logs de servicios
logs_services() {
  local service="$1"
  if [ -z "$service" ]; then
    echo "🚀 Mostrando logs de SERVICIOS..."
    docker compose -f docker-compose-services.yml logs -f "${TAIL_OPT[@]}" "${SINCE_OPT[@]}"
  else
    echo "🚀 Mostrando logs de $service (servicios)..."
    docker compose -f docker-compose-services.yml logs -f "${TAIL_OPT[@]}" "${SINCE_OPT[@]}" "$service"
  fi
}

# Procesar argumentos
case "${1:-}" in
  -i|--infra)
    logs_infra "$2"
    ;;
  -s|--services)
    logs_services "$2"
    ;;
  -h|--help|help)
    show_help
    ;;
  "")
    echo "❌ Error: Debes especificar una opción"
    echo ""
    show_help
    exit 1
    ;;
  *)
    echo "❌ Error: Opción desconocida '$1'"
    echo ""
    show_help
    exit 1
    ;;
esac
