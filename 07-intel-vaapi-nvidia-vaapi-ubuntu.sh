#!/usr/bin/env bash
# ==============================================================================
# Script: 07-intel-vaapi-nvidia-vaapi-ubuntu.sh
# Objetivo: Configurar drivers VA-API / QSV / oneVPL de Intel, herramientas
#           de diagnóstico (vainfo, intel-gpu-tools) y el puente VA-API para
#           NVIDIA (nvidia-vaapi-driver) en Ubuntu 26.04+.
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

for cmd in apt-get sudo usermod; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    log_error "No se encontró '$cmd'. Este script está pensado para Ubuntu."
    exit 1
  fi
done

sudo -v

export DEBIAN_FRONTEND=noninteractive

log_info "1/4 Actualizando índices APT..."
sudo apt-get update

VAAPI_PKGS=(
  # Intel VA-API y diagnóstico
  intel-media-va-driver-non-free
  vainfo
  intel-gpu-tools

  # Codificación / transcodificación (oneVPL / QSV)
  libvpl2
  libvpl-tools
  libmfx-gen1.2

  # Puente VA-API para NVIDIA
  nvidia-vaapi-driver
)

AVAILABLE_PKGS=()
MISSING_PKGS=()

log_info "2/4 Comprobando disponibilidad de paquetes en APT..."
for pkg in "${VAAPI_PKGS[@]}"; do
  if apt-cache show "$pkg" >/dev/null 2>&1; then
    AVAILABLE_PKGS+=("$pkg")
  else
    MISSING_PKGS+=("$pkg")
  fi
done

if [[ "${#MISSING_PKGS[@]}" -gt 0 ]]; then
  log_warn "Paquetes no disponibles en los repositorios actuales (se omiten): ${MISSING_PKGS[*]}"
fi

if [[ "${#AVAILABLE_PKGS[@]}" -gt 0 ]]; then
  log_info "Instalando ${#AVAILABLE_PKGS[@]} paquetes disponibles..."
  sudo apt-get install -y "${AVAILABLE_PKGS[@]}"
else
  log_warn "No había paquetes disponibles para instalar en este bloque."
fi

log_info "3/4 Asegurando acceso a dispositivos DRI en grupos 'video' y 'render'..."
for grp in video render; do
  if getent group "$grp" >/dev/null 2>&1; then
    sudo usermod -aG "$grp" "$USER"
  else
    log_warn "El grupo '$grp' no existe en este sistema."
  fi
done

log_info "4/4 Verificando paquetes y diagnóstico VA-API..."
dpkg -l | grep -E "intel-media-va-driver|vainfo|intel-gpu-tools|libvpl|libmfx|nvidia-vaapi-driver" || true

if command -v vainfo >/dev/null 2>&1; then
  log_info "Probando vainfo (si hay GPU híbrida, revisa también LIBVA_DRIVER_NAME):"
  vainfo || log_warn "vainfo devolvió un aviso; verifica el nodo /dev/dri/renderD128 o el driver activo."
fi

log_info "Script 07 completado. Cierra sesión si se añadieron grupos nuevos."
