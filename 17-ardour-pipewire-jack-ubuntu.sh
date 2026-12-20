#!/usr/bin/env bash
# ==============================================================================
# Script: 17-ardour-pipewire-jack-ubuntu.sh
# Objetivo: Instalar Ardour y la capa de compatibilidad PipeWire-JACK en
#           Ubuntu 26.04+ (y 26.10+), enlazar bibliotecas JACK de PipeWire,
#           añadir grupo audio, registrar el lanzador .desktop en GNOME y
#           actualizar la base de datos de aplicaciones.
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

log_info "1/5 Actualizando índices APT e instalando Ardour, PipeWire-JACK y qpwgraph..."
sudo apt-get update

ARD_PKGS=(
  ardour
  pipewire-jack
  qpwgraph
)

AVAILABLE_PKGS=()
MISSING_PKGS=()

for pkg in "${ARD_PKGS[@]}"; do
  if apt-cache show "$pkg" >/dev/null 2>&1; then
    AVAILABLE_PKGS+=("$pkg")
  else
    MISSING_PKGS+=("$pkg")
  fi
done

if [[ "${#MISSING_PKGS[@]}" -gt 0 ]]; then
  log_warn "Paquetes no encontrados en APT (se omiten): ${MISSING_PKGS[*]}"
fi

if [[ "${#AVAILABLE_PKGS[@]}" -gt 0 ]]; then
  sudo apt-get install -y "${AVAILABLE_PKGS[@]}"
fi

log_info "2/5 Enlazando configuración ld.so.conf.d de PipeWire-JACK (si existe)..."
PIPEWIRE_JACK_CONF_SRC="/usr/share/doc/pipewire/examples/ld.so.conf.d"
shopt -s nullglob
CONF_FILES=("${PIPEWIRE_JACK_CONF_SRC}"/pipewire-jack-*.conf)
shopt -u nullglob

if [[ "${#CONF_FILES[@]}" -gt 0 ]]; then
  sudo cp -f "${CONF_FILES[@]}" /etc/ld.so.conf.d/
  sudo ldconfig
  log_info "Enlazadas ${#CONF_FILES[@]} reglas de PipeWire-JACK y ejecutado ldconfig."
else
  log_warn "No se encontraron ejemplos de pipewire-jack-*.conf en ${PIPEWIRE_JACK_CONF_SRC}; se omite ldconfig extra."
fi

log_info "3/5 Añadiendo a '$USER' al grupo 'audio' para baja latencia..."
if getent group audio >/dev/null 2>&1; then
  sudo usermod -aG audio "$USER"
else
  log_warn "El grupo 'audio' no existe en este sistema."
fi

log_info "4/5 Creando lanzador ~/.local/share/applications/ardour.desktop..."
DESKTOP_DIR="${HOME}/.local/share/applications"
DESKTOP_FILE="${DESKTOP_DIR}/ardour.desktop"
mkdir -p "$DESKTOP_DIR"

cat << 'EOF' > "$DESKTOP_FILE"
[Desktop Entry]
Version=1.0
Type=Application
Name=Ardour 9
GenericName=Digital Audio Workstation
Comment=Graba, mezcla y masteriza audio con PipeWire-JACK
Exec=env PIPEWIRE_LATENCY=512/48000 pw-jack ardour %U
Icon=ardour
Terminal=false
MimeType=application/x-ardour;
Categories=AudioVideo;Audio;Recorder;Multitrack;Jack;AudioEditing;
StartupWMClass=Ardour
EOF

chmod 0644 "$DESKTOP_FILE"

log_info "5/5 Actualizando base de datos de lanzadores de GNOME..."
if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database "$DESKTOP_DIR" || log_warn "update-desktop-database devolvió un aviso."
else
  log_warn "update-desktop-database no está instalado; el .desktop ya quedó creado."
fi

log_info "Verificando instalación..."
dpkg -l | grep -E "ardour|pipewire-jack|qpwgraph" || true
ldconfig -p | grep -i jack | head -n 5 || true
ls -la "$DESKTOP_FILE" || true

log_warn "Cierra y vuelve a abrir sesión (o reinicia) para que el grupo 'audio' aplique en toda la sesión."
log_info "Script 17 completado."
