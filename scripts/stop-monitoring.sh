#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
COMPOSE_FILE="${ROOT_DIR}/deploy/docker-compose.yml"

(
    cd "${ROOT_DIR}/deploy" && \
    docker compose -f "${COMPOSE_FILE}" --profile monitoring stop prometheus alertmanager grafana node-exporter cadvisor nginx-exporter
)

echo "Monitoring stack stopped"
