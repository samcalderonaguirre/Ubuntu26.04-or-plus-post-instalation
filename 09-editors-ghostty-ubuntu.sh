#!/usr/bin/env bash
# ==============================================================================
# Script: 09-editors-ghostty-ubuntu.sh
# Objetivo: Configurar el repositorio oficial de Sublime Text, instalar
#           Sublime Text, Ghostty (si está disponible en APT/Snap) y Nextpad
#           en Ubuntu 26.04+ de forma idempotente.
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

for cmd in apt-get sudo wget; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    log_error "No se encontró '$cmd'. Este script está pensado para Ubuntu."
    exit 1
  fi
done

sudo -v

export DEBIAN_FRONTEND=noninteractive

KEYRING_DIR="/etc/apt/keyrings"
SUBLIME_KEY="${KEYRING_DIR}/sublimehq-pub.asc"
SUBLIME_SOURCES="/etc/apt/sources.list.d/sublime-text.sources"

log_info "1/4 Configurando repositorio oficial de Sublime Text..."
sudo install -d -m 0755 "$KEYRING_DIR"
wget -qO - https://download.sublimetext.com/sublimehq-pub.gpg | sudo tee "$SUBLIME_KEY" >/dev/null
sudo chmod 0644 "$SUBLIME_KEY"

cat <<EOF | sudo tee "$SUBLIME_SOURCES" >/dev/null
Types: deb
URIs: https://download.sublimetext.com/
Suites: apt/stable/
Signed-By: ${SUBLIME_KEY}
EOF

log_info "2/4 Actualizando índices APT e instalando Sublime Text..."
sudo apt-get update
sudo apt-get install -y sublime-text

log_info "3/4 Instalando Ghostty..."
if apt-cache show ghostty >/dev/null 2>&1; then
  sudo apt-get install -y ghostty
elif command -v snap >/dev/null 2>&1 && snap info ghostty >/dev/null 2>&1; then
  log_warn "'ghostty' no está en APT; instalando desde Snap..."
  sudo snap install ghostty
else
  log_warn "'ghostty' no está disponible en los repositorios APT actuales ni en Snap; instálalo vía PPA/Flatpak o compílalo si lo necesitas."
fi

log_info "4/4 Instalando Nextpad vía Snap..."
if command -v snap >/dev/null 2>&1; then
  if snap list nextpad >/dev/null 2>&1; then
    log_warn "El snap 'nextpad' ya está instalado; refrescando..."
    sudo snap refresh nextpad || true
  else
    sudo snap install nextpad || log_warn "No se pudo instalar 'nextpad' desde Snap; revísalo manualmente."
  fi
else
  log_warn "snap no está disponible; se omite nextpad."
fi

log_info "Verificando herramientas instaladas..."
subl --version 2>/dev/null || true
command -v ghostty >/dev/null 2>&1 && ghostty --version | head -n 1 || true
snap list 2>/dev/null | grep -E "nextpad|ghostty" || true

log_info "Script 09 completado."
