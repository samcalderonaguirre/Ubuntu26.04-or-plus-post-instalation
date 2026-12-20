#!/usr/bin/env bash
# ==============================================================================
# Script: 24-appimage-support-ubuntu.sh
# Objetivo: Configurar compatibilidad para AppImage en Ubuntu 26.04+ (y futuras
#           releases): librería FUSE 2 (libfuse2t64 con respaldo a libfuse2),
#           utilidades de lanzadores, directorio ~/Applications y verificación
#           de Gear Lever / restricciones AppArmor de user namespaces.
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

for cmd in apt-get sudo; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    log_error "No se encontró '$cmd'. Este script está pensado para Ubuntu."
    exit 1
  fi
done

sudo -v
export DEBIAN_FRONTEND=noninteractive

log_info "1/4 Actualizando índices APT e instalando soporte FUSE 2 para AppImage..."
sudo apt-get update

FUSE_PKG=""
if apt-cache show libfuse2t64 >/dev/null 2>&1; then
  FUSE_PKG="libfuse2t64"
elif apt-cache show libfuse2 >/dev/null 2>&1; then
  FUSE_PKG="libfuse2"
fi

HELPER_PKGS=(file desktop-file-utils curl)
AVAILABLE_HELPERS=()
for pkg in "${HELPER_PKGS[@]}"; do
  if apt-cache show "$pkg" >/dev/null 2>&1; then
    AVAILABLE_HELPERS+=("$pkg")
  else
    log_warn "Paquete auxiliar no disponible en APT: $pkg"
  fi
done

if [[ -n "$FUSE_PKG" ]]; then
  sudo apt-get install -y "$FUSE_PKG" "${AVAILABLE_HELPERS[@]}"
else
  log_warn "No se encontró ni libfuse2t64 ni libfuse2 en APT; algunos AppImage requerirán --appimage-extract."
  if [[ "${#AVAILABLE_HELPERS[@]}" -gt 0 ]]; then
    sudo apt-get install -y "${AVAILABLE_HELPERS[@]}"
  fi
fi

log_info "2/4 Preparando directorio ~/Applications y base de datos de lanzadores..."
APPS_DIR="${HOME}/Applications"
DESKTOP_DIR="${HOME}/.local/share/applications"
mkdir -p "$APPS_DIR" "$DESKTOP_DIR"

if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database "$DESKTOP_DIR" || true
fi

log_info "3/4 Verificando Gear Lever (gestor de AppImage en Flathub)..."
if command -v flatpak >/dev/null 2>&1; then
  if flatpak info it.mijorus.gearlever >/dev/null 2>&1; then
    log_info "Gear Lever ya está instalado en Flatpak."
  else
    log_warn "Gear Lever no está instalado aún; puedes añadirlo con: flatpak install -y flathub it.mijorus.gearlever"
  fi
else
  log_warn "Flatpak no detectado; se omite comprobación de Gear Lever."
fi

log_info "4/4 Comprobando librerías FUSE y restricciones de AppArmor..."
ldconfig -p 2>/dev/null | grep -E "libfuse\.so\.2|libfuse3\.so\.3" || true

USERNS_RESTRICT="$(sysctl -n kernel.apparmor_restrict_unprivileged_userns 2>/dev/null || echo 'no-disponible')"
log_info "kernel.apparmor_restrict_unprivileged_userns = ${USERNS_RESTRICT}"
if [[ "$USERNS_RESTRICT" == "1" ]]; then
  log_warn "AppArmor restringe user namespaces sin privilegios; algunos AppImage basados en Electron pueden requerir perfil AppArmor o --no-sandbox en pruebas."
fi

log_info "Script 24 completado."
