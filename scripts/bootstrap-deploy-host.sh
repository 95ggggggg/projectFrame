#!/usr/bin/env bash

set -euo pipefail

PROJECT_DIR="${1:-$HOME/projectFrame}"
SERVER_NAME="${2:-localhost}"

mkdir -p "${PROJECT_DIR}"
mkdir -p "${PROJECT_DIR}/.deploy/nginx"
mkdir -p "${PROJECT_DIR}/.deploy/certbot/www"
mkdir -p "${PROJECT_DIR}/.deploy/certbot/conf"

cat > "${PROJECT_DIR}/deploy.env" <<EOF
IMAGE_REPOSITORY=ghcr.io/OWNER/REPOSITORY
APP_VERSION=latest
SERVER_NAME=${SERVER_NAME}
GRAFANA_ADMIN_USER=admin
GRAFANA_ADMIN_PASSWORD=change-me
EOF

echo "${SERVER_NAME}" > "${PROJECT_DIR}/.deploy/server_name"

echo "Created ${PROJECT_DIR}/deploy.env"
echo "Copy repository files into ${PROJECT_DIR} and update IMAGE_REPOSITORY before first deploy."
