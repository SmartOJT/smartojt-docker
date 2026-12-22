#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"

INFRA_ONLY=false
SKIP_GIT=false
NO_BUILD=false

for arg in "$@"; do
  case "$arg" in
    --infra|-i) INFRA_ONLY=true ;;
    --skip-git) SKIP_GIT=true ;;
    --no-build) NO_BUILD=true ;;
  esac
done

if [ ! -f .env ]; then
  cp .env.example .env
  echo "[INIT] Created .env from .env.example"
fi

set -a
# shellcheck disable=SC1091
source <(tr -d '\r' < .env)
set +a

ORG_URL="${GITHUB_ORG_URL:-https://github.com/SmartOJT}"
BE_BRANCH="${BE_BRANCH:-main}"
FE_BRANCH="${FE_BRANCH:-main}"
IOT_BRANCH="${IOT_BRANCH:-main}"
DOCS_BRANCH="${DOCS_BRANCH:-main}"
GW_PORT="${GATEWAY_PORT:-8080}"
DB_PORT="${MYSQL_HOST_PORT:-3307}"
MQTT_PORT="${MQTT_TCP_PORT:-1883}"
MQTT_WS="${MQTT_WS_PORT:-9001}"

sync_repo() {
  local name="$1"
  local branch="$2"
  local url="${ORG_URL}/${name}.git"

  if [ ! -d "${name}/.git" ]; then
    echo "[CLONE] ${name} (branch: ${branch}) ..."
    git clone -b "${branch}" "${url}" "${name}"
  else
    if [ -n "$(git -C "${name}" status --porcelain)" ]; then
      echo "[KEEP LOCAL] ${name} has uncommitted changes -> skipping git pull."
    else
      echo "[PULL] ${name} (branch: ${branch}) ..."
      git -C "${name}" fetch origin "${branch}"
      git -C "${name}" checkout "${branch}"
      git -C "${name}" pull --ff-only origin "${branch}"
    fi
  fi
}

if [ "$SKIP_GIT" = false ]; then
  echo "=== [1/2] Syncing 4 SmartOJT Repositories ==="
  sync_repo "smartojt-docs" "$DOCS_BRANCH"
  sync_repo "smartojt-be"   "$BE_BRANCH"
  sync_repo "smartojt-fe"   "$FE_BRANCH"
  sync_repo "smartojt-iot"  "$IOT_BRANCH"
fi

echo "=== [2/2] Starting Docker Compose Stack ==="
BUILD_ARGS=()
[ "$NO_BUILD" = false ] && BUILD_ARGS+=(--build)

if [ "$INFRA_ONLY" = true ]; then
  docker compose up -d mysql mosquitto adminer gateway
else
  SERVICES=(mysql mosquitto adminer gateway)
  if [ -f "smartojt-fe/package.json" ]; then
    SERVICES+=(smartojt-fe)
  else
    echo "[WARN] smartojt-fe/package.json not found on branch '${FE_BRANCH}' -> skipping smartojt-fe."
  fi

  if find smartojt-be -maxdepth 3 -name "*.csproj" | grep -q .; then
    SERVICES+=(smartojt-be)
  else
    echo "[WARN] smartojt-be has no .csproj on branch '${BE_BRANCH}' yet -> skipping smartojt-be."
  fi

  docker compose up -d "${BUILD_ARGS[@]}" "${SERVICES[@]}"
fi

BASE_URL="http://localhost:${GW_PORT}"
cat <<EOF

========================================================================
  SmartOJT Stack Ready! Unified Gateway: ${BASE_URL}
========================================================================
  /          -> Frontend Web App (React + Vite)   ${BASE_URL}/
  /api       -> Backend REST API (.NET 10)        ${BASE_URL}/api
  /swagger   -> Swagger UI (API Docs & Test)      ${BASE_URL}/swagger
  /hubs      -> SignalR Real-time WebSocket Hubs  ${BASE_URL}/hubs
  /db        -> Adminer MySQL 8.0 Web Console     ${BASE_URL}/db
  /health    -> Nginx Gateway Health Check        ${BASE_URL}/health
------------------------------------------------------------------------
  MySQL 8.0 (UTC) : localhost:${DB_PORT}  (DB: ${MYSQL_DATABASE:-smartojt} | User: root)
  MQTT Broker     : mqtt://localhost:${MQTT_PORT}  (WebSocket: ws://localhost:${MQTT_WS})
  Workspace Repos : ./smartojt-fe | ./smartojt-be | ./smartojt-iot | ./smartojt-docs
========================================================================
EOF
