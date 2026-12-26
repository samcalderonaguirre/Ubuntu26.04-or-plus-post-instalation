#!/usr/bin/env bash
# ==============================================================================
# Script: 23-browsers-editors-flatpak-ubuntu.sh
# Objetivo: Instalar únicamente Spotify y Telegram Desktop desde Flathub
#           (Flatpak) en Ubuntu 26.04+ de forma idempotente.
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
  log_error "Ejecuta este script como usuario normal (Flatpak se instala a nivel de usuario o sistema sin root)."
  exit 1
fi

if ! command -v flatpak >/dev/null 2>&1; then
  log_error "No se encontró 'flatpak'. Instálalo antes de ejecutar este script."
  exit 1
fi

FLATPAK_APPS=(
  com.spotify.Client
  org.telegram.desktop
)

log_info "1/2 Configurando remoto Flathub..."
flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo

log_info "2/2 Instalando/actualizando Spotify y Telegram Desktop..."
for app_id in "${FLATPAK_APPS[@]}"; do
  log_info "Procesando Flatpak: ${app_id}"
  flatpak install -y --noninteractive --or-update flathub "$app_id" || \
    log_warn "No se pudo instalar/actualizar '${app_id}' desde Flathub."
done

log_info "Verificando instalaciones..."
flatpak list --app --columns=application,name,origin | grep -iE "spotify|telegram" || true

log_info "Script 23 completado (solo Spotify y Telegram)."
