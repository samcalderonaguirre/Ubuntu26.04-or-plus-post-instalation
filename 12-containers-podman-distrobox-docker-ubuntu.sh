#!/usr/bin/env bash
# ==============================================================================
# Script: 12-containers-podman-distrobox-docker-ubuntu.sh
# Objetivo: Instalar Podman, Distrobox y Docker Engine en Ubuntu 26.04+
#           (con detección del codename actual y respaldo dinámico a 26.04 LTS
#           si la release aún no está publicada en Docker) de forma idempotente.
# ==============================================================================

set -euo pipefail

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

log_info()  { echo -e "${GREEN}[INFO]${NC} $*"; }
log_warn()  { echo -e "${YELLOW}[WARN]${NC} $*"; }
log_error() { echo -e "${RED}[ERROR]${NC} $*" >&2; }

if [[ "$EUID" -eq 0 ]]; then
  log_error "Ejecuta este script como usuario normal (usará sudo cuando corresponda)."
  exit 1
fi

for cmd in apt-get dpkg curl sudo systemctl; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    log_error "No se encontró '$cmd'. Este script está pensado para Ubuntu."
    exit 1
  fi
done

sudo -v
export DEBIAN_FRONTEND=noninteractive

log_info "1/5 Instalando Podman y Distrobox..."
sudo apt-get update
sudo apt-get install -y podman distrobox
podman --version || true
distrobox --version || true

log_info "2/5 Limpiando paquetes conflictivos previos de Docker/containerd (si existen)..."
CONFLICT_CANDIDATES=(
  docker.io
  docker-compose
  docker-compose-v2
  docker-doc
  docker-buildx
  containerd
  runc
)
INSTALLED_CONFLICTS=()
for pkg in "${CONFLICT_CANDIDATES[@]}"; do
  if dpkg -s "$pkg" >/dev/null 2>&1; then
    INSTALLED_CONFLICTS+=("$pkg")
  fi
done

if [[ "${#INSTALLED_CONFLICTS[@]}" -gt 0 ]]; then
  log_warn "Removiendo paquetes en conflicto: ${INSTALLED_CONFLICTS[*]}"
  sudo apt-get remove -y "${INSTALLED_CONFLICTS[@]}"
else
  log_info "No se encontraron paquetes conflictivos instalados."
fi

log_info "3/5 Configurando clave GPG y repositorio DEB822 de Docker..."
sudo apt-get install -y ca-certificates curl
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc

# shellcheck disable=SC1091
CODENAME="$(. /etc/os-release && echo "${UBUNTU_CODENAME:-${VERSION_CODENAME:-}}")"
ARCH="$(dpkg --print-architecture)"
DOCKER_BASE_URL="https://download.docker.com/linux/ubuntu"

suite_exists() {
  local suite="$1"
  curl -fsSI "${DOCKER_BASE_URL}/dists/${suite}/Release" >/dev/null 2>&1
}

LTS_2604_CODENAME=""
if command -v ubuntu-distro-info >/dev/null 2>&1; then
  LTS_2604_CODENAME="$(ubuntu-distro-info --series=26.04 --codename 2>/dev/null || true)"
fi

SELECTED_SUITE=""
if [[ -n "$CODENAME" ]] && suite_exists "$CODENAME"; then
  SELECTED_SUITE="$CODENAME"
  log_info "Suite oficial detectada en Docker: '${SELECTED_SUITE}'."
elif [[ -n "$LTS_2604_CODENAME" ]] && suite_exists "$LTS_2604_CODENAME"; then
  SELECTED_SUITE="$LTS_2604_CODENAME"
  log_warn "El repo de Docker aún no publica suite para '${CODENAME}'; usando respaldo de Ubuntu 26.04 LTS ('${SELECTED_SUITE}')."
fi

DOCKER_SOURCES="/etc/apt/sources.list.d/docker.sources"
DOCKER_INSTALLED_REPO=0

if [[ -n "$SELECTED_SUITE" ]]; then
  sudo tee "$DOCKER_SOURCES" >/dev/null <<EOF
Types: deb
URIs: ${DOCKER_BASE_URL}
Suites: ${SELECTED_SUITE}
Components: stable
Architectures: ${ARCH}
Signed-By: /etc/apt/keyrings/docker.asc
EOF
  DOCKER_INSTALLED_REPO=1
else
  log_warn "No se pudo verificar una suite compatible (actual: '${CODENAME}', 26.04 LTS: '${LTS_2604_CODENAME:-no disponible}') en ${DOCKER_BASE_URL}; se omite Docker Engine sin romper el script."
fi

log_info "4/5 Instalando Docker Engine..."
sudo apt-get update

DOCKER_PKGS=(
  docker-ce
  docker-ce-cli
  containerd.io
  docker-buildx-plugin
  docker-compose-plugin
)

if [[ "$DOCKER_INSTALLED_REPO" -eq 1 ]]; then
  MISSING_DOCKER=0
  for pkg in "${DOCKER_PKGS[@]}"; do
    if ! apt-cache show "$pkg" >/dev/null 2>&1; then
      log_warn "Paquete de Docker no disponible para suite '${SELECTED_SUITE}': $pkg"
      MISSING_DOCKER=1
    fi
  done

  if [[ "$MISSING_DOCKER" -eq 0 ]]; then
    sudo apt-get install -y "${DOCKER_PKGS[@]}"
    sudo systemctl enable --now docker
  else
    log_warn "Se omite la instalación de Docker Engine por paquetes incompletos en '${SELECTED_SUITE}'."
  fi
fi

log_info "5/5 Verificando servicios y prueba hello-world..."
if systemctl is-active --quiet docker 2>/dev/null; then
  systemctl status docker --no-pager | head -n 12 || true
  sudo docker run --rm hello-world || log_warn "La prueba hello-world falló; revisa red o daemon de Docker."
else
  log_warn "Docker no está activo (puede haberse omitido por falta de suite en el repo)."
fi

log_info "Script 12 completado."
