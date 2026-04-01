#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STATE_DIR="${ROOT_DIR}/.deploy"
NGINX_STATE_DIR="${STATE_DIR}/nginx"
GENERATED_DIR="${NGINX_STATE_DIR}/generated"
SERVER_NAME_FILE="${STATE_DIR}/server_name"
CERTBOT_CONF_DIR="${STATE_DIR}/certbot/conf"
SERVER_NAME="${SERVER_NAME:-}"

mkdir -p "${GENERATED_DIR}"
mkdir -p "${CERTBOT_CONF_DIR}"

if [[ -z "${SERVER_NAME}" && -f "${SERVER_NAME_FILE}" ]]; then
    SERVER_NAME="$(cat "${SERVER_NAME_FILE}")"
fi

if [[ -z "${SERVER_NAME}" ]]; then
    SERVER_NAME="localhost"
fi

echo "${SERVER_NAME}" > "${SERVER_NAME_FILE}"

HTTP_TEMPLATE="${ROOT_DIR}/deploy/nginx/http.conf.template"
HTTPS_TEMPLATE="${ROOT_DIR}/deploy/nginx/https.conf.template"
OUTPUT_FILE="${GENERATED_DIR}/default.conf"
CERT_FILE="${CERTBOT_CONF_DIR}/live/${SERVER_NAME}/fullchain.pem"
KEY_FILE="${CERTBOT_CONF_DIR}/live/${SERVER_NAME}/privkey.pem"

if [[ "${SERVER_NAME}" != "localhost" && -f "${CERT_FILE}" && -f "${KEY_FILE}" ]]; then
    TEMPLATE_FILE="${HTTPS_TEMPLATE}"
else
    TEMPLATE_FILE="${HTTP_TEMPLATE}"
fi

SERVER_NAME="${SERVER_NAME}" envsubst '${SERVER_NAME}' < "${TEMPLATE_FILE}" > "${OUTPUT_FILE}"

echo "Rendered nginx config for server_name=${SERVER_NAME}"
