#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

if [[ "${1:-}" == "--reset-db" ]]; then
  echo "[RESET] Stopping stack and removing volumes (will re-seed SQL from smartojt-docs on next up)..."
  docker compose down -v
else
  echo "[DOWN] Stopping SmartOJT containers (preserving MySQL data)..."
  docker compose down
fi
