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
APP_VERSION="${APP_VERSION:-$(date +%Y%m%d%H%M%S)}"
IMAGE_REPOSITORY="${IMAGE_REPOSITORY:-}"
HEALTH_CHECK_RETRY_COUNT="${HEALTH_CHECK_RETRY_COUNT:-20}"
HEALTH_CHECK_DELAY_SECONDS="${HEALTH_CHECK_DELAY_SECONDS:-3}"

"${ROOT_DIR}/scripts/init-zero-downtime.sh"

CURRENT_SLOT="$(cat "${ACTIVE_SLOT_FILE}")"
CURRENT_VERSION="$(cat "${CURRENT_VERSION_FILE}")"

if [[ "${CURRENT_SLOT}" == "blue" ]]; then
    TARGET_SLOT="green"
    TARGET_PORT="8082"
    OLD_SERVICE="app-blue"
    TARGET_SERVICE="app-green"
else
    TARGET_SLOT="blue"
    TARGET_PORT="8081"
    OLD_SERVICE="app-green"
    TARGET_SERVICE="app-blue"
fi

if [[ -n "${IMAGE_REPOSITORY}" ]]; then
    echo "Pulling image from registry: ${IMAGE_REPOSITORY}:${APP_VERSION}"
    (
        cd "${ROOT_DIR}/deploy" && \
        APP_VERSION="${APP_VERSION}" IMAGE_REPOSITORY="${IMAGE_REPOSITORY}" docker compose -f "${COMPOSE_FILE}" pull "${TARGET_SERVICE}"
    )
    echo "Deploying slot=${TARGET_SLOT}, version=${APP_VERSION}"
    (
        cd "${ROOT_DIR}/deploy" && \
        APP_VERSION="${APP_VERSION}" IMAGE_REPOSITORY="${IMAGE_REPOSITORY}" docker compose -f "${COMPOSE_FILE}" up -d "${TARGET_SERVICE}" nginx
    )
else
    echo "Building application jar"
    (cd "${ROOT_DIR}" && ./gradlew clean build)
    echo "Deploying slot=${TARGET_SLOT}, version=${APP_VERSION}"
    (
        cd "${ROOT_DIR}/deploy" && \
        APP_VERSION="${APP_VERSION}" docker compose -f "${COMPOSE_FILE}" up -d --build "${TARGET_SERVICE}" nginx
    )
fi

for attempt in $(seq 1 "${HEALTH_CHECK_RETRY_COUNT}"); do
    if curl -fsS "http://localhost:${TARGET_PORT}/health" >/dev/null; then
        echo "Health check passed on attempt ${attempt}"
        break
    fi

    if [[ "${attempt}" == "${HEALTH_CHECK_RETRY_COUNT}" ]]; then
        echo "Health check failed for slot=${TARGET_SLOT}"
        exit 1
    fi

    sleep "${HEALTH_CHECK_DELAY_SECONDS}"
done

cat > "${UPSTREAM_FILE}" <<EOF
upstream projectframe_upstream {
    server projectframe-${TARGET_SLOT}:8080;
}
EOF

"${ROOT_DIR}/scripts/render-nginx-config.sh"

(
    cd "${ROOT_DIR}/deploy" && \
    APP_VERSION="${APP_VERSION}" IMAGE_REPOSITORY="${IMAGE_REPOSITORY}" docker compose -f "${COMPOSE_FILE}" exec nginx nginx -s reload
)
echo "${TARGET_SLOT}" > "${ACTIVE_SLOT_FILE}"
echo "${CURRENT_SLOT}" > "${STANDBY_SLOT_FILE}"
echo "${APP_VERSION}" > "${CURRENT_VERSION_FILE}"
echo "${CURRENT_VERSION}" > "${PREVIOUS_VERSION_FILE}"

echo "Stopping old slot=${CURRENT_SLOT}"
(
    cd "${ROOT_DIR}/deploy" && \
    APP_VERSION="${APP_VERSION}" IMAGE_REPOSITORY="${IMAGE_REPOSITORY}" docker compose -f "${COMPOSE_FILE}" stop "${OLD_SERVICE}"
)

echo "Zero-downtime deployment completed. active_slot=${TARGET_SLOT}, version=${APP_VERSION}, previous_version=${CURRENT_VERSION}"
