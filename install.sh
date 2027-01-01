#!/usr/bin/env bash
# Agent Smith public installer (website/install repo).
# Checks Docker, prepares models/, tries GHCR pulls, falls back to building from Agent-Smith-src.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT"

UI_IMAGE="${AGENT_SMITH_UI_IMAGE:-ghcr.io/keepdevops/agent-smith:ui}"
BACKEND_IMAGE="${AGENT_SMITH_BACKEND_IMAGE:-ghcr.io/keepdevops/agent-smith:backend}"
SRC_REPO_URL="${AGENT_SMITH_SRC_URL:-https://github.com/keepdevops/Agent-Smith-src.git}"
SRC_DIR="${AGENT_SMITH_SRC_DIR:-$ROOT/../Agent-Smith-src}"

usage() {
  cat <<'EOF'
Agent Smith installer (public website/install repository)

  ./install.sh           Check prerequisites, try GHCR pulls, print next steps
  ./install.sh --help    Show this help

Environment overrides:
  AGENT_SMITH_UI_IMAGE, AGENT_SMITH_BACKEND_IMAGE
  AGENT_SMITH_SRC_URL, AGENT_SMITH_SRC_DIR
EOF
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  usage
  exit 0
fi

echo ""
echo "=== Agent Smith install ==="
echo "    public repo: $ROOT"
echo ""

need_cmd() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "error: required command not found: $1" >&2
    return 1
  fi
}

need_cmd git
need_cmd docker

if docker compose version >/dev/null 2>&1; then
  COMPOSE=(docker compose)
elif command -v docker-compose >/dev/null 2>&1; then
  COMPOSE=(docker-compose)
else
  echo "error: Docker Compose v2 (docker compose) or docker-compose is required" >&2
  exit 1
fi

echo "✓ git $(git --version | awk '{print $3}')"
echo "✓ docker $(docker version --format '{{.Server.Version}}' 2>/dev/null || echo 'client only')"
echo "✓ compose via: ${COMPOSE[*]}"

mkdir -p "$ROOT/models"
echo "✓ models directory: $ROOT/models"
echo "  Place one or more .gguf files here before starting the LLM backend."

echo ""
echo "── Trying prebuilt images"
PULL_OK=1
if ! docker pull "$UI_IMAGE"; then
  echo "    could not pull $UI_IMAGE"
  PULL_OK=0
fi
if ! docker pull "$BACKEND_IMAGE"; then
  echo "    could not pull $BACKEND_IMAGE"
  PULL_OK=0
fi

if [[ "$PULL_OK" -eq 1 ]]; then
  echo ""
  echo "✓ Prebuilt images are available."
  if [[ -f "$ROOT/docker-compose.yml" ]]; then
    echo "  Start with:"
    echo "    ${COMPOSE[*]} up -d"
    echo "    ${COMPOSE[*]} --profile backend up -d"
    echo "  UI: http://localhost:3001"
  else
    echo "  This repo does not yet ship a pull-only docker-compose.yml."
    echo "  See INSTALL.md once images and compose are published together."
  fi
  exit 0
fi

echo ""
echo "○ Prebuilt GHCR images are not available yet."
echo "  Interim path: build from application source (Agent-Smith-src)."
echo ""

if [[ ! -d "$SRC_DIR/.git" ]]; then
  echo "── Cloning $SRC_REPO_URL"
  echo "    into $SRC_DIR"
  git clone --depth 1 "$SRC_REPO_URL" "$SRC_DIR"
else
  echo "✓ Reusing existing source checkout: $SRC_DIR"
fi

mkdir -p "$SRC_DIR/models"
if [[ -d "$ROOT/models" ]]; then
  # Do not overwrite; only hint.
  echo "  Copy or symlink GGUFs into: $SRC_DIR/models"
fi

cat <<EOF

=== Next steps (interim build) ===

  cd "$SRC_DIR"
  # Optional: cp .env.example .env && edit MODELS_DIR / REACT_APP_* / AGENT_MODEL_*
  mkdir -p models   # add .gguf files for the backend profile
  ${COMPOSE[*]} up -d
  ${COMPOSE[*]} --profile backend up -d --build
  # UI: http://localhost:3001

Bare metal (same source tree):

  cp .env.example .env
  npm ci
  ./scripts/agent-smith backend
  npm start

Full detail: $ROOT/INSTALL.md

EOF
