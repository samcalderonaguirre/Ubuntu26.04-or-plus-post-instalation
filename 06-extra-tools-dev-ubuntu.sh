#!/usr/bin/env bash
# ==============================================================================
# Script: 06-extra-tools-dev-ubuntu.sh
# Objetivo: Instalar reproductores de audio (Audacious / DeaDBeeF), entorno de
#           desarrollo y empaquetado .deb, librerías *-dev, gdb, UFW/GUFW y
#           utilidades de controladores en Ubuntu 26.04+.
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

for cmd in apt-get sudo uname; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    log_error "No se encontró '$cmd'. Este script está pensado para Ubuntu."
    exit 1
  fi
done

sudo -v

export DEBIAN_FRONTEND=noninteractive
KERNEL_RELEASE="$(uname -r)"
HEADERS_PKG="linux-headers-${KERNEL_RELEASE}"

log_info "1/4 Actualizando índices APT..."
sudo apt-get update

DEV_AND_TOOLS_PKGS=(
  # Reproductores y controladores
  audacious
  software-properties-gtk

  # Entorno básico de compilación
  build-essential
  cmake
  autoconf
  automake
  libtool
  pkg-config
  git
  gdb

  # Empaquetado .deb
  checkinstall
  devscripts
  dh-make

  # Librerías de desarrollo comunes
  libssl-dev
  libffi-dev
  zlib1g-dev
  libreadline-dev
  libsqlite3-dev

  # Firewall
  ufw
  gufw
)

AVAILABLE_PKGS=()
MISSING_PKGS=()

log_info "2/4 Comprobando disponibilidad de paquetes en APT..."
for pkg in "${DEV_AND_TOOLS_PKGS[@]}"; do
  if apt-cache show "$pkg" >/dev/null 2>&1; then
    AVAILABLE_PKGS+=("$pkg")
  else
    MISSING_PKGS+=("$pkg")
  fi
done

if [[ "${#MISSING_PKGS[@]}" -gt 0 ]]; then
  log_warn "Paquetes no disponibles en APT (se omiten): ${MISSING_PKGS[*]}"
fi

if [[ "${#AVAILABLE_PKGS[@]}" -gt 0 ]]; then
  log_info "Instalando ${#AVAILABLE_PKGS[@]} paquetes disponibles..."
  sudo apt-get install -y "${AVAILABLE_PKGS[@]}"
fi

if apt-cache show "$HEADERS_PKG" >/dev/null 2>&1; then
  log_info "Instalando cabeceras exactas del kernel: $HEADERS_PKG"
  sudo apt-get install -y "$HEADERS_PKG"
elif apt-cache show linux-headers-generic >/dev/null 2>&1; then
  log_warn "No se encontró '$HEADERS_PKG'; instalando 'linux-headers-generic' como respaldo."
  sudo apt-get install -y linux-headers-generic
else
  log_warn "No se encontraron cabeceras de kernel en APT."
fi

log_info "3/4 Instalando deadbeef-vs vía Snap (si snapd está disponible)..."
if command -v snap >/dev/null 2>&1; then
  if snap list deadbeef-vs >/dev/null 2>&1; then
    log_warn "El snap 'deadbeef-vs' ya está instalado; refrescando..."
    sudo snap refresh deadbeef-vs || true
  else
    sudo snap install deadbeef-vs || log_warn "No se pudo instalar 'deadbeef-vs' desde Snap; revísalo manualmente."
  fi
else
  log_warn "snap no está disponible; se omite deadbeef-vs."
fi

log_info "4/4 Verificando herramientas clave..."
audacious --version 2>/dev/null | head -n 1 || true
gcc --version | head -n 1 || true
gdb --version | head -n 1 || true
ufw status || true

log_info "Script 06 completado."
