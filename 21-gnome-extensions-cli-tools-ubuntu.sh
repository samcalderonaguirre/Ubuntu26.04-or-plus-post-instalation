#!/usr/bin/env bash
# ==============================================================================
# Script: 21-gnome-extensions-cli-tools-ubuntu.sh
# Objetivo: Instalar GNOME Extension Manager, GNOME Tweaks, extensiones de
#           GNOME Shell disponibles y utilidades CLI modernas (eza, bat) en
#           Ubuntu 26.04+ de forma idempotente.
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

PKGS_RAW=(
  gnome-shell-extension-manager
  gnome-tweaks
  gnome-shell-extension-apps-menu
  gnome-shell-extension-drive-menu
  gnome-shell-extension-gpaste
  gnome-shell-extension-launch-new-instance
  gnome-shell-extension-places-menu
  gnome-shell-extension-gsconnect
  gnome-shell-extension-gsconnect-browsers
  eza
  bat
)

mapfile -t PKGS < <(printf '%s\n' "${PKGS_RAW[@]}" | awk '!seen[$0]++')

log_info "1/3 Actualizando índices APT y comprobando disponibilidad de paquetes..."
sudo apt-get update

AVAILABLE_PKGS=()
MISSING_PKGS=()

for pkg in "${PKGS[@]}"; do
  if apt-cache show "$pkg" >/dev/null 2>&1; then
    AVAILABLE_PKGS+=("$pkg")
  else
    MISSING_PKGS+=("$pkg")
  fi
done

if [[ "${#MISSING_PKGS[@]}" -gt 0 ]]; then
  log_warn "Paquetes no disponibles en APT (se omiten): ${MISSING_PKGS[*]}"
fi

log_info "2/3 Instalando ${#AVAILABLE_PKGS[@]} paquetes..."
if [[ "${#AVAILABLE_PKGS[@]}" -gt 0 ]]; then
  sudo apt-get install -y "${AVAILABLE_PKGS[@]}"
fi

log_info "3/3 Verificando extensiones y herramientas CLI..."
dpkg -l | grep -E "gnome-shell-extension|gnome-tweaks|eza|bat" || true
command -v eza >/dev/null 2>&1 && eza --version | head -n 2 || true
if command -v bat >/dev/null 2>&1; then
  bat --version | head -n 1 || true
elif command -v batcat >/dev/null 2>&1; then
  log_warn "En este sistema el binario se llama 'batcat'; revisa si necesitas un enlace o alias a 'bat'."
  batcat --version | head -n 1 || true
fi

log_info "Script 21 completado."
