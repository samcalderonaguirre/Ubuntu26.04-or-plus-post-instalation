#!/usr/bin/env bash
# ==============================================================================
# Script: 18-audio-apps-k3b-ubuntu.sh
# Objetivo: Instalar aplicaciones de audio desde Flathub (Carla, Hydrogen,
#           LMMS) y herramientas nativas de grabación óptica vía APT (K3b,
#           cdrdao, dvd+rw-tools) en Ubuntu 26.04+ de forma idempotente.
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

FLATPAK_APPS=(
  studio.kx.carla
  org.hydrogenmusic.Hydrogen
  io.lmms.LMMS
)

log_info "1/3 Verificando Flatpak y remoto Flathub..."
if command -v flatpak >/dev/null 2>&1; then
  flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
  log_info "Instalando o actualizando aplicaciones de audio desde Flathub..."
  flatpak install -y --noninteractive --or-update flathub "${FLATPAK_APPS[@]}" || \
    log_warn "Alguna aplicación Flatpak devolvió un aviso; revisa 'flatpak list --app'."
else
  log_warn "Flatpak no está instalado; se omiten Carla, Hydrogen y LMMS (ejecuta el script 08 primero)."
fi

log_info "2/3 Actualizando índices APT y comprobando paquetes de K3b..."
sudo apt-get update

K3B_PKGS=(
  k3b
  cdrdao
  dvd+rw-tools
)

AVAILABLE_PKGS=()
MISSING_PKGS=()

for pkg in "${K3B_PKGS[@]}"; do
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
  log_info "Instalando ${#AVAILABLE_PKGS[@]} paquetes nativos..."
  sudo apt-get install -y "${AVAILABLE_PKGS[@]}"
fi

log_info "3/3 Verificando instalaciones..."
if command -v flatpak >/dev/null 2>&1; then
  flatpak list --app --columns=application,name,origin | grep -iE "carla|hydrogen|lmms" || true
fi
dpkg -l | grep -E "k3b|cdrdao|dvd\+rw-tools" || true

log_info "Script 18 completado."
