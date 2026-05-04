#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [ -f "${SCRIPT_DIR}/.env" ]; then
  set -a
  source "${SCRIPT_DIR}/.env"
  set +a
fi

: "${HETZNER_API_TOKEN:?Error: HETZNER_API_TOKEN is not set}"
: "${CF_TUNNEL_TOKEN:?Error: CF_TUNNEL_TOKEN is not set}"

SERVER_NAME="${SERVER_NAME:-ghost-blog}"
SERVER_TYPE="${SERVER_TYPE:-cx22}"
SERVER_LOCATION="${SERVER_LOCATION:-nbg1}"
SERVER_IMAGE="${SERVER_IMAGE:-ubuntu-24.04}"

if ! command -v hcloud &>/dev/null; then
  echo "Error: hcloud CLI not found."
  echo "Install it from: https://github.com/hetznercloud/cli/releases"
  exit 1
fi

CLOUD_INIT_FILE=$(mktemp)
sed "s|__CF_TUNNEL_TOKEN__|${CF_TUNNEL_TOKEN}|g" \
  "${SCRIPT_DIR}/cloud-init.yaml" > "${CLOUD_INIT_FILE}"

echo "==> Creating Hetzner VPS '${SERVER_NAME}'..."
echo "    Type: ${SERVER_TYPE} | Location: ${SERVER_LOCATION} | Image: ${SERVER_IMAGE}"

HCLOUD_TOKEN="${HETZNER_API_TOKEN}" hcloud server create \
  --name "${SERVER_NAME}" \
  --type "${SERVER_TYPE}" \
  --image "${SERVER_IMAGE}" \
  --location "${SERVER_LOCATION}" \
  --user-data-from-file "${CLOUD_INIT_FILE}"

rm -f "${CLOUD_INIT_FILE}"

SERVER_IP=$(HCLOUD_TOKEN="${HETZNER_API_TOKEN}" hcloud server describe "${SERVER_NAME}" \
  -o format='{{.PublicNet.IPv4.IP}}')

echo "==> VPS created: ${SERVER_IP}"
echo "    cloud-init will install Ghost + cloudflared automatically (takes ~2 min)"

if [[ -n "${CF_API_TOKEN:-}" && -n "${CF_ACCOUNT_ID:-}" && -n "${CF_TUNNEL_ID:-}" && -n "${GHOST_DOMAIN:-}" ]]; then
  echo ""
  echo "==> Configuring Cloudflare Tunnel public hostnames..."

  INGRESS='[{"hostname":"'"${GHOST_DOMAIN}"'","service":"http://localhost:2368"}'
  if [[ -n "${SSH_DOMAIN:-}" ]]; then
    INGRESS="${INGRESS}"',{"hostname":"'"${SSH_DOMAIN}"'","service":"ssh://localhost:22"}'
  fi
  INGRESS="${INGRESS}"',{"service":"http_status:404"}]'

  CF_RESPONSE=$(curl -fsSL -X PUT \
    "https://api.cloudflare.com/client/v4/accounts/${CF_ACCOUNT_ID}/cfd_tunnel/${CF_TUNNEL_ID}/configurations" \
    -H "Authorization: Bearer ${CF_API_TOKEN}" \
    -H "Content-Type: application/json" \
    -d '{"config":{"ingress":'"${INGRESS}"'}}')

  if echo "${CF_RESPONSE}" | grep -q '"success":true'; then
    echo "    Ghost : https://${GHOST_DOMAIN}"
    echo "    Admin : https://${GHOST_DOMAIN}/ghost"
    [[ -n "${SSH_DOMAIN:-}" ]] && echo "    SSH   : cloudflared access ssh --hostname ${SSH_DOMAIN}"
  else
    echo "    Warning: Cloudflare API call failed. Configure hostnames manually in the dashboard."
    echo "    ${CF_RESPONSE}"
    exit 1
  fi
else
  echo ""
  echo "==> Next steps:"
  echo "    1. Wait ~2 min for cloud-init to finish."
  echo "    2. In the Cloudflare Tunnel dashboard, add public hostnames:"
  echo "         ghost.<your-domain>  ->  http://localhost:2368"
  echo "         ssh.<your-domain>    ->  ssh://localhost:22"
fi
