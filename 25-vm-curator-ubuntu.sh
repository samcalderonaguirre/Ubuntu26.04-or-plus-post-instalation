#!/usr/bin/env bash
# ==============================================================================
# Script: 25-vm-curator-ubuntu.sh
# Objetivo: Instalar dependencias QEMU/KVM para vm-curator en Ubuntu 26.04+ y
#           desplegar vm-curator desde GitHub Releases (.deb amd64), con
#           respaldo a AppImage en ~/Applications o compilación vía Cargo.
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

for cmd in apt-get curl dpkg sudo; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    log_error "No se encontró '$cmd'. Este script está pensado para Ubuntu."
    exit 1
  fi
done

sudo -v
export DEBIAN_FRONTEND=noninteractive

ARCH="$(dpkg --print-architecture)"
DL_DIR="${HOME}/Descargas"
[[ -d "$DL_DIR" ]] || DL_DIR="${HOME}/Downloads"
mkdir -p "$DL_DIR" "${HOME}/Applications" "${HOME}/vm-space"

log_info "1/4 Instalando dependencias QEMU/KVM y utilidades recomendadas..."
sudo apt-get update

DEPS_RAW=(
  qemu-system-x86
  qemu-system-gui
  qemu-utils
  ovmf
  swtpm
  virt-viewer
  libudev-dev
  pciutils
)
DEPS_OK=()
for pkg in "${DEPS_RAW[@]}"; do
  if apt-cache show "$pkg" >/dev/null 2>&1; then
    DEPS_OK+=("$pkg")
  else
    log_warn "Paquete no disponible en APT (se omite): $pkg"
  fi
done

if [[ "${#DEPS_OK[@]}" -gt 0 ]]; then
  sudo apt-get install -y "${DEPS_OK[@]}"
fi

log_info "2/4 Consultando última release de mroboff/vm-curator..."
API_URL="https://api.github.com/repos/mroboff/vm-curator/releases/latest"
RELEASE_JSON="$(curl -fsSL --max-time 20 "$API_URL" || true)"

DEB_URL=""
APPIMAGE_URL=""
if [[ -n "$RELEASE_JSON" ]]; then
  if [[ "$ARCH" == "amd64" ]]; then
    DEB_URL="$(printf '%s' "$RELEASE_JSON" | grep -Eo 'https://[^"]*vm-curator[^"]*amd64\.deb' | head -n 1 || true)"
    APPIMAGE_URL="$(printf '%s' "$RELEASE_JSON" | grep -Eo 'https://[^"]*x86_64\.AppImage' | head -n 1 || true)"
  fi
fi

INSTALLED_METHOD="ninguno"

if [[ -n "$DEB_URL" ]]; then
  DEB_FILE="${DL_DIR}/$(basename "$DEB_URL")"
  log_info "Descargando $(basename "$DEB_URL")..."
  curl -fSL --progress-bar -o "${DEB_FILE}.part" "$DEB_URL"
  mv "${DEB_FILE}.part" "$DEB_FILE"
  sudo apt-get install -y "$DEB_FILE"
  INSTALLED_METHOD="deb"
elif [[ -n "$APPIMAGE_URL" ]]; then
  APPIMAGE_FILE="${HOME}/Applications/$(basename "$APPIMAGE_URL")"
  log_warn "No se encontró .deb para '${ARCH}'; descargando AppImage en ${APPIMAGE_FILE}..."
  curl -fSL --progress-bar -o "${APPIMAGE_FILE}.part" "$APPIMAGE_URL"
  mv "${APPIMAGE_FILE}.part" "$APPIMAGE_FILE"
  chmod +x "$APPIMAGE_FILE"
  INSTALLED_METHOD="appimage"
elif command -v cargo >/dev/null 2>&1; then
  log_warn "Sin binarios precompilados en GitHub Releases; compilando con cargo install vm-curator..."
  cargo install --locked vm-curator || cargo install vm-curator
  INSTALLED_METHOD="cargo"
else
  log_error "No se pudo obtener .deb ni AppImage, y 'cargo' no está instalado para compilar desde fuente."
  exit 1
fi

log_info "3/4 Verificando grupos KVM para acceso acelerado..."
if getent group kvm >/dev/null 2>&1; then
  sudo usermod -aG kvm "$USER" || true
fi

log_info "4/4 Verificando instalación (${INSTALLED_METHOD})..."
if command -v vm-curator >/dev/null 2>&1; then
  vm-curator --version 2>/dev/null || true
  vm-curator list 2>/dev/null || true
elif [[ "$INSTALLED_METHOD" == "appimage" ]]; then
  ls -lh "${HOME}/Applications/"*vm-curator*.AppImage 2>/dev/null || true
fi

log_info "Script 25 completado."
