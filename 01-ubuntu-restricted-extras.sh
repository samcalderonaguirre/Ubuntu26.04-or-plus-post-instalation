#!/usr/bin/env bash
# ==============================================================================
# Script: 01-ubuntu-restricted-extras.sh
# Objetivo: Instalar ubuntu-restricted-extras, herramientas de compilación
#           (build-essential), cabeceras del kernel (linux-headers) y utilidades
#           de repositorios en Ubuntu 26.04+.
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

for cmd in apt sudo uname; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    log_error "No se encontró '$cmd'. Este script está pensado para Ubuntu."
    exit 1
  fi
done

sudo -v

export DEBIAN_FRONTEND=noninteractive
KERNEL_RELEASE="$(uname -r)"
HEADERS_PKG="linux-headers-${KERNEL_RELEASE}"

log_info "1/2 Actualizando índices APT..."
sudo apt update

log_info "2/2 Instalando ubuntu-restricted-extras, build-essential y utilidades de repositorios..."
# Preacepta el EULA de ttf-mscorefonts-installer si forma parte de ubuntu-restricted-extras
echo "ttf-mscorefonts-installer msttcorefonts/accepted-mscorefonts-eula select true" | sudo debconf-set-selections

sudo apt install -y \
  ubuntu-restricted-extras \
  build-essential \
  software-properties-gtk \
  software-properties-common

if apt-cache show "$HEADERS_PKG" >/dev/null 2>&1; then
  log_info "Instalando cabeceras exactas del kernel: $HEADERS_PKG"
  sudo apt install -y "$HEADERS_PKG"
else
  log_warn "No se encontró '$HEADERS_PKG' en APT; instalando 'linux-headers-generic' como respaldo."
  sudo apt install -y linux-headers-generic
fi

log_info "Verificando paquetes clave..."
dpkg -l | grep -E "ubuntu-restricted-extras|build-essential|linux-headers|software-properties-common" || true

log_info "Script 01 completado."
