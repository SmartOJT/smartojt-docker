#!/usr/bin/env bash
# ============================================================================
# SmartOJT 1-Step Bootstrapper (macOS / Linux / WSL / Git Bash)
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/SmartOJT/smartojt-docker/main/run.sh | bash
# ============================================================================
set -euo pipefail

main() {
  local orchestrator_url="${SMARTOJT_DOCKER_REPO:-https://github.com/SmartOJT/smartojt-docker.git}"
  local orchestrator_branch="${SMARTOJT_DOCKER_BRANCH:-main}"
  local target_dir=""

  echo "========================================================================"
  echo "  SmartOJT One-Step Bootstrapper"
  echo "========================================================================"

  # 1. Pre-flight check: git & docker CLI
  if ! command -v git >/dev/null 2>&1; then
    echo "[ERROR] 'git' is not installed. Please install Git and re-run." >&2
    exit 1
  fi

  if ! command -v docker >/dev/null 2>&1; then
    echo "[ERROR] 'docker' is not installed. Please install Docker Desktop and re-run." >&2
    exit 1
  fi

  if ! docker compose version >/dev/null 2>&1; then
    echo "[ERROR] 'docker compose' v2 plugin is unavailable. Please update Docker Desktop." >&2
    exit 1
  fi

  # 2. Ensure Docker daemon is running (auto-launch Docker Desktop on macOS / Windows Git Bash if stopped)
  if ! docker info >/dev/null 2>&1; then
    echo "[INFO] Docker daemon is not running yet. Attempting to start Docker Desktop..."
    if [ -d "/Applications/Docker.app" ] && command -v open >/dev/null 2>&1; then
      open -a Docker || true
    elif [ -f "/c/Program Files/Docker/Docker/Docker Desktop.exe" ]; then
      "/c/Program Files/Docker/Docker/Docker Desktop.exe" >/dev/null 2>&1 &
    fi

    local waited=0
    while ! docker info >/dev/null 2>&1; do
      if [ "$waited" -ge 90 ]; then
        echo "[ERROR] Docker daemon did not become ready within 90s. Please start Docker Desktop and re-run." >&2
        exit 1
      fi
      sleep 3
      waited=$((waited + 3))
      echo "  ... waiting for Docker engine (${waited}s)"
    done
    echo "[OK] Docker engine is ready."
  fi

  # 3. Locate, clone, or update smartojt-docker without creating nested directories
  if [ -f "docker-compose.yml" ] && [ -f "up.sh" ] && [ -d ".git" ]; then
    target_dir="."
  elif [ -d "smartojt-docker/.git" ]; then
    target_dir="smartojt-docker"
  elif [ -e "smartojt-docker" ]; then
    echo "[ERROR] './smartojt-docker' exists but is not a Git repository. Remove or rename it first." >&2
    exit 1
  else
    echo "[CLONE] Cloning smartojt-docker (${orchestrator_branch}) ..."
    git clone -b "${orchestrator_branch}" "${orchestrator_url}" "smartojt-docker"
    target_dir="smartojt-docker"
  fi

  cd "${target_dir}"

  if [ -z "$(git status --porcelain)" ]; then
    local current_branch
    current_branch="$(git rev-parse --abbrev-ref HEAD)"
    if [ "${current_branch}" = "${orchestrator_branch}" ]; then
      echo "[SYNC] Updating smartojt-docker (${orchestrator_branch}) ..."
      git fetch origin "${orchestrator_branch}"
      git pull --ff-only origin "${orchestrator_branch}"
    else
      echo "[KEEP BRANCH] smartojt-docker is on branch '${current_branch}' -> skipping self-pull."
    fi
  else
    echo "[KEEP LOCAL] smartojt-docker has local changes -> skipping self-pull."
  fi

  # 4. Delegate to local orchestrator (clones/pulls 4 projects, runs compose, prints /slash routes)
  bash ./up.sh "$@"
}

main "$@"
