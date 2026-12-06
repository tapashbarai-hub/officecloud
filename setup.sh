#!/usr/bin/env bash
set -euo pipefail

if ! command -v docker >/dev/null 2>&1; then
  echo "ERROR: docker is not installed or not in PATH." >&2
  exit 1
fi

if ! docker compose version >/dev/null 2>&1; then
  echo "ERROR: Docker Compose v2 ('docker compose') is required." >&2
  exit 1
fi

gen_secret() {
  if command -v openssl >/dev/null 2>&1; then
    openssl rand -hex 24
  else
    tr -dc 'A-Za-z0-9' </dev/urandom | head -c 40
  fi
}

if [[ ! -f .env ]]; then
  echo "Creating .env from .env.example with generated secrets..."
  cp .env.example .env

  read -rp "Primary domain or leave blank for universal IP/hostname access [localhost]: " PRIMARY_HOST
  PRIMARY_HOST="${PRIMARY_HOST:-localhost}"

  read -rp "Host port to expose [8080]: " EXPOSE_PORT
  EXPOSE_PORT="${EXPOSE_PORT:-8080}"

  read -rp "ownCloud admin username [admin]: " ADMIN_USER
  ADMIN_USER="${ADMIN_USER:-admin}"

  read -rsp "ownCloud admin password (leave blank to auto-generate): " ADMIN_PASS
  echo ""
  if [[ -z "${ADMIN_PASS}" ]]; then
    ADMIN_PASS="$(gen_secret)"
    echo "Generated ownCloud admin password: ${ADMIN_PASS}"
  fi

  read -rp "Optional Cloudflare Tunnel token (leave blank to expose directly on port ${EXPOSE_PORT}): " CF_TOKEN

  DB_ROOT_PASS="$(gen_secret)"
  DB_PASS="$(gen_secret)"
  JWT_KEY="$(gen_secret)"

  sed -i "s|^PRIMARY_DOMAIN=.*|PRIMARY_DOMAIN=${PRIMARY_HOST}|" .env
  sed -i "s|^APP_PORT=.*|APP_PORT=${EXPOSE_PORT}|" .env
  sed -i "s|^OWNCLOUD_ADMIN_USERNAME=.*|OWNCLOUD_ADMIN_USERNAME=${ADMIN_USER}|" .env
  sed -i "s|^OWNCLOUD_ADMIN_PASSWORD=.*|OWNCLOUD_ADMIN_PASSWORD=${ADMIN_PASS}|" .env
  sed -i "s|^MARIADB_ROOT_PASSWORD=.*|MARIADB_ROOT_PASSWORD=${DB_ROOT_PASS}|" .env
  sed -i "s|^MARIADB_PASSWORD=.*|MARIADB_PASSWORD=${DB_PASS}|" .env
  sed -i "s|^JWT_SECRET=.*|JWT_SECRET=${JWT_KEY}|" .env
  sed -i "s|^CLOUDFLARE_TUNNEL_TOKEN=.*|CLOUDFLARE_TUNNEL_TOKEN=${CF_TOKEN}|" .env
fi

echo "Building and starting ownCloud + ONLYOFFICE stack..."
if grep -qE '^CLOUDFLARE_TUNNEL_TOKEN=.+$' .env; then
  docker compose --profile tunnel up -d --build
else
  docker compose up -d --build
fi

echo ""
echo "Stack started! Wait ~60 seconds on first boot for ONLYOFFICE and ownCloud initialization."
echo "Check status with: docker compose ps"
echo "Verify ONLYOFFICE: docker compose exec owncloud occ onlyoffice:documentserver --check"
