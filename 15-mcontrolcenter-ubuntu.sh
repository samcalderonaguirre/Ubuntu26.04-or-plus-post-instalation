#!/usr/bin/env bash
# ==============================================================================
# Script: 15-mcontrolcenter-ubuntu.sh
# Objetivo: Instalar MControlCenter (controlador GUI para msi-ec) en Ubuntu
#           26.04+ verificando dependencias Qt6, resolviendo la release más
#           reciente con respaldo a 0.5.1 y evitando duplicados en descargas.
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

for cmd in apt-get curl sudo wget; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    log_error "No se encontró '$cmd'. Este script está pensado para Ubuntu."
    exit 1
  fi
done

sudo -v
export DEBIAN_FRONTEND=noninteractive

# Detectar carpeta de descargas (español/inglés)
if [[ -d "${HOME}/Descargas" ]]; then
  DL_DIR="${HOME}/Descargas"
elif [[ -d "${HOME}/Downloads" ]]; then
  DL_DIR="${HOME}/Downloads"
else
  DL_DIR="${HOME}/Descargas"
  mkdir -p "$DL_DIR"
fi

FALLBACK_URL="https://github.com/MControlSuite/MControlCenter/releases/download/0.5.1/MControlCenter-0.5.1-Ubuntu_25.04.deb"
FALLBACK_FILE="${DL_DIR}/MControlCenter-0.5.1-Ubuntu_25.04.deb"

log_info "1/4 Actualizando índices APT e instalando libqt6widgets6..."
sudo apt-get update
if apt-cache show libqt6widgets6 >/dev/null 2>&1; then
  sudo apt-get install -y libqt6widgets6
else
  log_warn "No se encontró 'libqt6widgets6' en APT; se intentará resolver dependencias durante la instalación del .deb."
fi

log_info "2/4 Resolviendo paquete .deb de MControlCenter en ${DL_DIR}..."
DEB_URL=""
DEB_NAME=""

if API_JSON="$(curl -fsSL --max-time 15 https://api.github.com/repos/MControlSuite/MControlCenter/releases/latest 2>/dev/null)"; then
  # Prioriza assets de Ubuntu/Debian .deb si existen
  DEB_URL="$(printf '%s' "$API_JSON" | grep -Eo 'https://[^"]*MControlCenter[^"]*\.deb' | grep -iE 'ubuntu|debian' | head -n 1 || true)"
  if [[ -z "$DEB_URL" ]]; then
    DEB_URL="$(printf '%s' "$API_JSON" | grep -Eo 'https://[^"]*MControlCenter[^"]*\.deb' | head -n 1 || true)"
  fi
fi

if [[ -n "$DEB_URL" ]]; then
  DEB_NAME="$(basename "$DEB_URL")"
  TARGET_DEB="${DL_DIR}/${DEB_NAME}"
  log_info "Release detectada: ${DEB_NAME}"
else
  log_warn "No se pudo resolver un .deb reciente por API; usando respaldo 0.5.1 (Ubuntu 25.04)."
  DEB_URL="$FALLBACK_URL"
  TARGET_DEB="$FALLBACK_FILE"
fi

if [[ ! -f "$TARGET_DEB" ]]; then
  log_info "Descargando $(basename "$TARGET_DEB")..."
  wget -q --show-progress -O "${TARGET_DEB}.part" "$DEB_URL" || {
    rm -f "${TARGET_DEB}.part"
    log_error "Falló la descarga de MControlCenter desde ${DEB_URL}."
    exit 1
  }
  mv "${TARGET_DEB}.part" "$TARGET_DEB"
else
  log_warn "El archivo $(basename "$TARGET_DEB") ya existe en ${DL_DIR}; se reutiliza."
fi

log_info "3/4 Instalando MControlCenter..."
sudo apt-get install -y "$TARGET_DEB"

log_info "4/4 Verificando instalación y módulo msi_ec..."
dpkg -l | grep -i mcontrolcenter || true
command -v mcontrolcenter >/dev/null 2>&1 && mcontrolcenter --version 2>/dev/null || true

if [[ ! -d /sys/devices/platform/msi-ec ]] && ! lsmod | grep -q '^msi_ec'; then
  log_warn "El módulo msi_ec no parece activo todavía; asegúrate de haber completado el script 14 y reiniciado."
fi

log_info "Script 15 completado."
