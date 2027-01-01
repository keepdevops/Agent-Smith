#!/usr/bin/env bash
# Agent Smith one-command installer (public website/install repository).
# Installs Docker if needed, downloads the offline image bundle from GitHub Releases,
# loads images, starts Compose (UI + llama.cpp backend), and prints the dashboard URL.
set -euo pipefail

VERSION="${AGENT_SMITH_VERSION:-v0.1.0}"
REPO="${AGENT_SMITH_REPO:-keepdevops/Agent-Smith}"
INSTALL_DIR="${AGENT_SMITH_HOME:-$HOME/.agent-smith}"
RELEASE_BASE="${AGENT_SMITH_RELEASE_BASE:-https://github.com/${REPO}/releases/download/${VERSION}}"
DEFAULT_GGUF_URL="${AGENT_SMITH_DEFAULT_GGUF_URL:-https://huggingface.co/QuantFactory/SmolLM2-135M-Instruct-GGUF/resolve/main/SmolLM2-135M-Instruct.Q4_K_M.gguf}"
DEFAULT_GGUF_NAME="${AGENT_SMITH_DEFAULT_GGUF_NAME:-SmolLM2-135M-Instruct.Q4_K_M.gguf}"
UI_URL="${AGENT_SMITH_UI_URL:-http://localhost:3001}"
LLM_PROPS_URL="${AGENT_SMITH_LLM_PROPS_URL:-http://localhost:8080/props}"

YES=0
NO_MODELS=0
DO_UNINSTALL=0
SHOW_VERSION=0
DOCKER_SUDO=0

usage() {
  cat <<EOF
Agent Smith installer ${VERSION}

Usage:
  curl -fsSL https://keepdevops.github.io/Agent-Smith/install.sh | bash
  curl -fsSL https://keepdevops.github.io/Agent-Smith/install.sh | bash -s -- [options]
  ./install.sh [options]

Options:
  --yes          Do not prompt before using sudo / installing Docker
  --no-models    Skip downloading the default GGUF into models/
  --uninstall    Stop containers and remove ${INSTALL_DIR} (keeps Docker Engine)
  --version      Print installer / bundle version and exit
  -h, --help     Show this help

Environment:
  AGENT_SMITH_VERSION, AGENT_SMITH_HOME, AGENT_SMITH_REPO
  AGENT_SMITH_DEFAULT_GGUF_URL, AGENT_SMITH_DEFAULT_GGUF_NAME
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --yes|-y) YES=1 ;;
    --no-models) NO_MODELS=1 ;;
    --uninstall) DO_UNINSTALL=1 ;;
    --version) SHOW_VERSION=1 ;;
    -h|--help) usage; exit 0 ;;
    *)
      echo "error: unknown option: $1 (try --help)" >&2
      exit 1
      ;;
  esac
  shift
done

if [[ "$SHOW_VERSION" -eq 1 ]]; then
  echo "agent-smith ${VERSION}"
  exit 0
fi

log() { printf '%s\n' "$*"; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

need_cmd() {
  command -v "$1" >/dev/null 2>&1 || die "required command not found: $1"
}

d() {
  if [[ "$DOCKER_SUDO" -eq 1 ]]; then
    sudo docker "$@"
  else
    docker "$@"
  fi
}

confirm_sudo() {
  local reason="$1"
  if [[ "$(id -u)" -eq 0 ]]; then
    return 0
  fi
  if [[ "$YES" -eq 1 ]]; then
    return 0
  fi
  if [[ ! -t 0 ]]; then
    die "sudo required to ${reason}. Re-run with --yes, or run from an interactive terminal."
  fi
  printf 'Agent Smith needs permission to %s (may use sudo). Continue? [y/N] ' "$reason"
  local ans
  read -r ans
  case "$ans" in
    y|Y|yes|YES) return 0 ;;
    *) die "aborted" ;;
  esac
}

run_root() {
  if [[ "$(id -u)" -eq 0 ]]; then
    "$@"
  else
    sudo "$@"
  fi
}

detect_os_arch() {
  local uname_s uname_m
  uname_s="$(uname -s | tr '[:upper:]' '[:lower:]')"
  uname_m="$(uname -m)"
  case "$uname_s" in
    linux) OS=linux ;;
    darwin) OS=macos ;;
    *) die "unsupported OS: $(uname -s). Supported: Linux, macOS." ;;
  esac
  case "$uname_m" in
    x86_64|amd64) ARCH=amd64 ;;
    aarch64|arm64) ARCH=arm64 ;;
    *) die "unsupported CPU architecture: $uname_m (need amd64 or arm64)" ;;
  esac
  # macOS uses the linux image bundle (Docker/Colima runs Linux containers).
  BUNDLE_NAME="agent-smith-${VERSION}-linux-${ARCH}.tar.gz"
}

docker_info_ok() {
  d info >/dev/null 2>&1
}

compose_version_ok() {
  d compose version >/dev/null 2>&1 || command -v docker-compose >/dev/null 2>&1
}

docker_ready() {
  command -v docker >/dev/null 2>&1 || return 1
  docker_info_ok || return 1
  compose_version_ok
}

compose_run() {
  if d compose version >/dev/null 2>&1; then
    d compose "$@"
  else
    if [[ "$DOCKER_SUDO" -eq 1 ]]; then
      sudo docker-compose "$@"
    else
      docker-compose "$@"
    fi
  fi
}

ensure_docker_linux() {
  DOCKER_SUDO=0
  if command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1 && (docker compose version >/dev/null 2>&1 || command -v docker-compose >/dev/null 2>&1); then
    log "✓ Docker is ready"
    return 0
  fi
  if command -v docker >/dev/null 2>&1 && [[ "$(id -u)" -ne 0 ]] && sudo docker info >/dev/null 2>&1; then
    DOCKER_SUDO=1
    if compose_version_ok; then
      log "✓ Docker is ready (via sudo)"
      return 0
    fi
  fi
  confirm_sudo "install Docker Engine + Compose via get.docker.com"
  need_cmd curl
  log "── Installing Docker Engine (get.docker.com)"
  curl -fsSL https://get.docker.com | run_root sh
  if command -v systemctl >/dev/null 2>&1; then
    run_root systemctl enable --now docker >/dev/null 2>&1 || true
  fi
  if [[ "$(id -u)" -ne 0 ]]; then
    run_root usermod -aG docker "$USER" >/dev/null 2>&1 || true
  fi
  DOCKER_SUDO=0
  if docker info >/dev/null 2>&1; then
    :
  elif [[ "$(id -u)" -ne 0 ]] && sudo docker info >/dev/null 2>&1; then
    DOCKER_SUDO=1
    log "○ Docker installed; using sudo for docker until you re-login (docker group)."
  else
    die "Docker installed but not usable in this session. Log out/in, then re-run."
  fi
  compose_version_ok || die "Docker Compose plugin missing after install"
  log "✓ Docker Engine ready"
}

ensure_docker_macos() {
  DOCKER_SUDO=0
  if docker_ready; then
    log "✓ Docker is ready"
    return 0
  fi
  if [[ -d "/Applications/Docker.app" ]]; then
    log "── Starting Docker Desktop"
    open -a Docker || true
    local _try
    for _try in $(seq 1 60); do
      if docker_ready; then
        log "✓ Docker Desktop ready"
        return 0
      fi
      sleep 2
    done
    die "Docker Desktop is installed but not ready. Start it, then re-run."
  fi
  if ! command -v brew >/dev/null 2>&1; then
    die "macOS needs Docker Desktop or Homebrew (for Colima). Install one, then re-run."
  fi
  confirm_sudo "install Colima + Docker CLI via Homebrew"
  log "── Installing Colima + Docker via Homebrew"
  brew install docker docker-compose colima
  colima start
  docker_ready || die "Colima started but docker is not ready"
  log "✓ Colima + Docker ready"
}

ensure_docker() {
  case "$OS" in
    linux) ensure_docker_linux ;;
    macos) ensure_docker_macos ;;
  esac
}

sha256_file() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  else
    shasum -a 256 "$1" | awk '{print $1}'
  fi
}

download() {
  local url="$1" dest="$2"
  if command -v curl >/dev/null 2>&1; then
    curl -fL --retry 3 --retry-delay 2 -o "$dest" "$url"
  elif command -v wget >/dev/null 2>&1; then
    wget -O "$dest" "$url"
  else
    die "need curl or wget to download $url"
  fi
}

wait_http() {
  local url="$1" name="$2" tries="${3:-90}"
  local _try code
  for _try in $(seq 1 "$tries"); do
    code="$(curl -s -o /dev/null -w '%{http_code}' --connect-timeout 2 --max-time 5 "$url" 2>/dev/null || true)"
    if [[ "$code" =~ ^[123][0-9][0-9]$ ]]; then
      log "✓ ${name} responding (${code}) at ${url}"
      return 0
    fi
    sleep 2
  done
  die "timed out waiting for ${name} at ${url}"
}

do_uninstall() {
  detect_os_arch
  log "=== Agent Smith uninstall ==="
  DOCKER_SUDO=0
  if command -v docker >/dev/null 2>&1; then
    if docker info >/dev/null 2>&1; then
      DOCKER_SUDO=0
    elif sudo docker info >/dev/null 2>&1; then
      DOCKER_SUDO=1
    fi
  fi
  if [[ -d "$INSTALL_DIR" ]]; then
    if command -v docker >/dev/null 2>&1 && docker_info_ok; then
      if [[ -f "$INSTALL_DIR/docker-compose.yml" ]]; then
        (cd "$INSTALL_DIR" && compose_run --profile backend down --remove-orphans) || true
      fi
      d rm -f agent-smith-dashboard agent-smith-backend >/dev/null 2>&1 || true
      d rmi agent-smith:ui agent-smith:backend >/dev/null 2>&1 || true
    fi
    rm -rf "$INSTALL_DIR"
    log "✓ removed ${INSTALL_DIR}"
  else
    log "○ ${INSTALL_DIR} not present"
  fi
  log "Docker Engine was left installed."
}

install_main() {
  detect_os_arch
  need_cmd curl
  log ""
  log "=== Agent Smith install ${VERSION} ==="
  log "    OS=${OS} arch=${ARCH}"
  log "    install dir: ${INSTALL_DIR}"
  log ""

  ensure_docker

  mkdir -p "$INSTALL_DIR/models" "$INSTALL_DIR/cache"
  local bundle="$INSTALL_DIR/cache/${BUNDLE_NAME}"
  local sums="$INSTALL_DIR/cache/SHA256SUMS"

  log "── Downloading release bundle"
  download "${RELEASE_BASE}/SHA256SUMS" "$sums"
  if [[ ! -f "$bundle" ]]; then
    download "${RELEASE_BASE}/${BUNDLE_NAME}" "$bundle"
  else
    local expected0 actual0
    expected0="$(awk -v f="$BUNDLE_NAME" '$2 == f {print $1; exit}' "$sums" || true)"
    actual0="$(sha256_file "$bundle")"
    if [[ -n "$expected0" && "$expected0" == "$actual0" ]]; then
      log "○ reusing cached bundle $(basename "$bundle")"
    else
      log "○ cached bundle stale; re-downloading"
      download "${RELEASE_BASE}/${BUNDLE_NAME}" "$bundle"
    fi
  fi

  log "── Verifying SHA256"
  local expected actual
  expected="$(awk -v f="$BUNDLE_NAME" '$2 == f {print $1; exit}' "$sums")"
  [[ -n "$expected" ]] || die "SHA256SUMS has no entry for ${BUNDLE_NAME}"
  actual="$(sha256_file "$bundle")"
  [[ "$expected" == "$actual" ]] || die "checksum mismatch for ${BUNDLE_NAME} (expected ${expected}, got ${actual})"
  log "✓ checksum ok"

  local extract="$INSTALL_DIR/cache/extract-$$"
  rm -rf "$extract"
  mkdir -p "$extract"
  tar -xzf "$bundle" -C "$extract"
  local root="$extract"
  if [[ ! -f "$root/images.tar" ]]; then
    root="$(find "$extract" -mindepth 1 -maxdepth 1 -type d | head -1)"
  fi
  [[ -f "$root/images.tar" ]] || die "bundle missing images.tar"
  [[ -f "$root/docker-compose.yml" ]] || die "bundle missing docker-compose.yml"

  log "── Loading Docker images"
  d load -i "$root/images.tar"
  cp "$root/docker-compose.yml" "$INSTALL_DIR/docker-compose.yml"
  printf '%s\n' "$VERSION" > "$INSTALL_DIR/VERSION"
  printf 'MODELS_HOST_PATH=%s\n' "$INSTALL_DIR/models" > "$INSTALL_DIR/.env"

  if [[ "$NO_MODELS" -eq 0 ]]; then
    local model_path="$INSTALL_DIR/models/${DEFAULT_GGUF_NAME}"
    if [[ -f "$model_path" ]]; then
      log "○ default model already present: ${DEFAULT_GGUF_NAME}"
    else
      log "── Downloading default GGUF (${DEFAULT_GGUF_NAME})"
      download "$DEFAULT_GGUF_URL" "$model_path"
      log "✓ model saved to ${model_path}"
    fi
  else
    log "○ skipped model download (--no-models)"
  fi

  log "── Starting stack (profile: backend)"
  (cd "$INSTALL_DIR" && compose_run --env-file "$INSTALL_DIR/.env" --profile backend up -d)

  log "── Waiting for services"
  wait_http "$UI_URL" "dashboard UI" 90
  wait_http "$LLM_PROPS_URL" "llama-server" 120

  rm -rf "$extract"
  log ""
  log "=== Agent Smith is up ==="
  log "  Dashboard: ${UI_URL}"
  log "  LLM:       ${LLM_PROPS_URL}"
  log "  Data:      ${INSTALL_DIR}"
  log ""
  log "Re-run this installer anytime to repair. Uninstall:"
  log "  curl -fsSL https://keepdevops.github.io/Agent-Smith/install.sh | bash -s -- --uninstall"
  log ""
}

if [[ "$DO_UNINSTALL" -eq 1 ]]; then
  do_uninstall
  exit 0
fi

install_main
