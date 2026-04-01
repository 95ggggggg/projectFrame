#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STATE_DIR="${ROOT_DIR}/.deploy"
NGINX_DIR="${STATE_DIR}/nginx"
ACTIVE_SLOT_FILE="${STATE_DIR}/active_slot"
STANDBY_SLOT_FILE="${STATE_DIR}/standby_slot"
CURRENT_VERSION_FILE="${STATE_DIR}/current_version"
PREVIOUS_VERSION_FILE="${STATE_DIR}/previous_version"
SERVER_NAME_FILE="${STATE_DIR}/server_name"
UPSTREAM_FILE="${NGINX_DIR}/upstream.conf"

mkdir -p "${NGINX_DIR}"

if [[ ! -f "${ACTIVE_SLOT_FILE}" ]]; then
    echo "blue" > "${ACTIVE_SLOT_FILE}"
fi

ACTIVE_SLOT="$(cat "${ACTIVE_SLOT_FILE}")"
if [[ "${ACTIVE_SLOT}" == "blue" ]]; then
    STANDBY_SLOT="green"
else
    STANDBY_SLOT="blue"
fi

if [[ ! -f "${STANDBY_SLOT_FILE}" ]]; then
    echo "${STANDBY_SLOT}" > "${STANDBY_SLOT_FILE}"
fi

if [[ ! -f "${CURRENT_VERSION_FILE}" ]]; then
    echo "unknown" > "${CURRENT_VERSION_FILE}"
fi

if [[ ! -f "${PREVIOUS_VERSION_FILE}" ]]; then
    echo "unknown" > "${PREVIOUS_VERSION_FILE}"
fi

if [[ ! -f "${SERVER_NAME_FILE}" ]]; then
    echo "${SERVER_NAME:-localhost}" > "${SERVER_NAME_FILE}"
fi

cat > "${UPSTREAM_FILE}" <<EOF
upstream projectframe_upstream {
    server projectframe-${ACTIVE_SLOT}:8080;
}
EOF

"${ROOT_DIR}/scripts/render-nginx-config.sh"

echo "Initialized zero-downtime deployment state. active_slot=${ACTIVE_SLOT}, standby_slot=${STANDBY_SLOT}"
