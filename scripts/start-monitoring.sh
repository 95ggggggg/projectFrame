#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
COMPOSE_FILE="${ROOT_DIR}/deploy/docker-compose.yml"

(
    cd "${ROOT_DIR}/deploy" && \
    docker compose -f "${COMPOSE_FILE}" --profile monitoring up -d prometheus alertmanager grafana node-exporter cadvisor nginx-exporter
)

echo "Monitoring stack started: Prometheus(9090), Alertmanager(9093), Grafana(3000)"
