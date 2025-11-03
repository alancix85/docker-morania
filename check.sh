#!/usr/bin/env bash
set -e

echo "==> Contenedores activos (docker ps)"
docker ps --format "table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}"
echo

echo "==> Estado de servicios del stack (docker compose ps)"
docker compose ps
echo

echo "==> Últimos logs de proxy"
docker compose logs --tail=10 proxy
echo

echo "==> Últimos logs de letsencrypt"
docker compose logs --tail=10 letsencrypt
echo

echo "==> Últimos logs de n8n-web"
docker compose logs --tail=10 n8n-web
echo

echo "==> Últimos logs de n8n-worker"
docker compose logs --tail=10 n8n-worker
echo
