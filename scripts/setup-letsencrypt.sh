#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
COMPOSE_FILE="${ROOT_DIR}/deploy/docker-compose.yml"
DOMAIN="${DOMAIN:-${1:-}}"
EMAIL="${EMAIL:-${2:-}}"

if [[ -z "${DOMAIN}" || -z "${EMAIL}" ]]; then
    echo "Usage: DOMAIN=example.com EMAIL=ops@example.com ./scripts/setup-letsencrypt.sh"
    exit 1
fi

mkdir -p "${ROOT_DIR}/.deploy/certbot/www"
mkdir -p "${ROOT_DIR}/.deploy/certbot/conf"

SERVER_NAME="${DOMAIN}" "${ROOT_DIR}/scripts/render-nginx-config.sh"

(
    cd "${ROOT_DIR}/deploy" && \
    SERVER_NAME="${DOMAIN}" docker compose -f "${COMPOSE_FILE}" up -d nginx
)

(
    cd "${ROOT_DIR}/deploy" && \
    SERVER_NAME="${DOMAIN}" docker compose -f "${COMPOSE_FILE}" run --rm certbot certonly \
        --webroot \
        --webroot-path /var/www/certbot \
        --email "${EMAIL}" \
        --agree-tos \
        --no-eff-email \
        -d "${DOMAIN}"
)

SERVER_NAME="${DOMAIN}" "${ROOT_DIR}/scripts/render-nginx-config.sh"

(
    cd "${ROOT_DIR}/deploy" && \
    SERVER_NAME="${DOMAIN}" docker compose -f "${COMPOSE_FILE}" exec nginx nginx -s reload
)

echo "Let's Encrypt certificate setup completed for domain=${DOMAIN}"
