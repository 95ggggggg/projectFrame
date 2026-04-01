#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
COMPOSE_FILE="${ROOT_DIR}/deploy/docker-compose.yml"
STATE_DIR="${ROOT_DIR}/.deploy"
ACTIVE_SLOT_FILE="${STATE_DIR}/active_slot"
STANDBY_SLOT_FILE="${STATE_DIR}/standby_slot"
CURRENT_VERSION_FILE="${STATE_DIR}/current_version"
PREVIOUS_VERSION_FILE="${STATE_DIR}/previous_version"
UPSTREAM_FILE="${STATE_DIR}/nginx/upstream.conf"
IMAGE_REPOSITORY="${IMAGE_REPOSITORY:-}"
HEALTH_CHECK_RETRY_COUNT="${HEALTH_CHECK_RETRY_COUNT:-20}"
HEALTH_CHECK_DELAY_SECONDS="${HEALTH_CHECK_DELAY_SECONDS:-3}"

"${ROOT_DIR}/scripts/init-zero-downtime.sh"

ACTIVE_SLOT="$(cat "${ACTIVE_SLOT_FILE}")"
STANDBY_SLOT="$(cat "${STANDBY_SLOT_FILE}")"
CURRENT_VERSION="$(cat "${CURRENT_VERSION_FILE}")"
PREVIOUS_VERSION="$(cat "${PREVIOUS_VERSION_FILE}")"

if [[ "${STANDBY_SLOT}" == "blue" ]]; then
    TARGET_SERVICE="app-blue"
    TARGET_PORT="8081"
    OLD_SERVICE="app-green"
else
    TARGET_SERVICE="app-green"
    TARGET_PORT="8082"
    OLD_SERVICE="app-blue"
fi

if [[ "${PREVIOUS_VERSION}" == "unknown" ]]; then
    echo "Rollback aborted: no previous deployment version is recorded."
    exit 1
fi

echo "Rolling back from slot=${ACTIVE_SLOT}, version=${CURRENT_VERSION} to slot=${STANDBY_SLOT}, version=${PREVIOUS_VERSION}"
(
    cd "${ROOT_DIR}/deploy" && \
    APP_VERSION="${PREVIOUS_VERSION}" IMAGE_REPOSITORY="${IMAGE_REPOSITORY}" docker compose -f "${COMPOSE_FILE}" up -d "${TARGET_SERVICE}" nginx
)

for attempt in $(seq 1 "${HEALTH_CHECK_RETRY_COUNT}"); do
    if curl -fsS "http://localhost:${TARGET_PORT}/health" >/dev/null; then
        echo "Rollback health check passed on attempt ${attempt}"
        break
    fi

    if [[ "${attempt}" == "${HEALTH_CHECK_RETRY_COUNT}" ]]; then
        echo "Rollback health check failed for slot=${STANDBY_SLOT}"
        exit 1
    fi

    sleep "${HEALTH_CHECK_DELAY_SECONDS}"
done

cat > "${UPSTREAM_FILE}" <<EOF
upstream projectframe_upstream {
    server projectframe-${STANDBY_SLOT}:8080;
}
EOF

"${ROOT_DIR}/scripts/render-nginx-config.sh"

(
    cd "${ROOT_DIR}/deploy" && \
    APP_VERSION="${PREVIOUS_VERSION}" IMAGE_REPOSITORY="${IMAGE_REPOSITORY}" docker compose -f "${COMPOSE_FILE}" exec nginx nginx -s reload
)

echo "${STANDBY_SLOT}" > "${ACTIVE_SLOT_FILE}"
echo "${ACTIVE_SLOT}" > "${STANDBY_SLOT_FILE}"
echo "${PREVIOUS_VERSION}" > "${CURRENT_VERSION_FILE}"
echo "${CURRENT_VERSION}" > "${PREVIOUS_VERSION_FILE}"

echo "Stopping rolled-back slot=${ACTIVE_SLOT}"
(
    cd "${ROOT_DIR}/deploy" && \
    APP_VERSION="${CURRENT_VERSION}" IMAGE_REPOSITORY="${IMAGE_REPOSITORY}" docker compose -f "${COMPOSE_FILE}" stop "${OLD_SERVICE}"
)

echo "Rollback completed. active_slot=${STANDBY_SLOT}, version=${PREVIOUS_VERSION}"
