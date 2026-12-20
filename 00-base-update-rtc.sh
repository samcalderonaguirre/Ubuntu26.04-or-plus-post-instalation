#!/usr/bin/env bash
# ==============================================================================
# Script: 00-base-update-rtc.sh
# Objetivo: Actualizar paquetes APT y Snaps en Ubuntu 26.04+, configurar la
#           zona horaria America/Guayaquil y ajustar RTC en hora local para
#           convivir con Windows 11 en dual boot.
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

for cmd in apt sudo timedatectl; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    log_error "No se encontró '$cmd'. Este script está pensado para Ubuntu."
    exit 1
  fi
done

sudo -v

log_info "1/3 Actualizando índices y paquetes del sistema (APT)..."
export DEBIAN_FRONTEND=noninteractive
sudo apt update
sudo apt upgrade -y

log_info "2/3 Refrescando paquetes Snap (si snapd está disponible)..."
if command -v snap >/dev/null 2>&1; then
  sudo snap refresh || log_warn "snap refresh reportó un aviso o no tenía cambios aplicables."
else
  log_warn "snap no está instalado; se omite snap refresh."
fi

log_info "3/3 Configurando zona horaria America/Guayaquil y RTC local para Windows 11..."
sudo timedatectl set-timezone America/Guayaquil
sudo timedatectl set-local-rtc 1 --adjust-system-clock

log_info "Estado actual de fecha, hora y RTC:"
timedatectl

log_info "Script 00 completado."