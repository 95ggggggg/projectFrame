#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
COMPOSE_FILE="${ROOT_DIR}/deploy/docker-compose.yml"
SERVER_NAME="${SERVER_NAME:-}"

if [[ -z "${SERVER_NAME}" && -f "${ROOT_DIR}/.deploy/server_name" ]]; then
    SERVER_NAME="$(cat "${ROOT_DIR}/.deploy/server_name")"
fi

(
    cd "${ROOT_DIR}/deploy" && \
    docker compose -f "${COMPOSE_FILE}" run --rm certbot renew
)

if [[ -n "${SERVER_NAME}" ]]; then
    SERVER_NAME="${SERVER_NAME}" "${ROOT_DIR}/scripts/render-nginx-config.sh"
fi

(
    cd "${ROOT_DIR}/deploy" && \
    docker compose -f "${COMPOSE_FILE}" exec nginx nginx -s reload
)

echo "Let's Encrypt renewal completed"
