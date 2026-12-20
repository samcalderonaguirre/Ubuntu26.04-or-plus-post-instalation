#!/usr/bin/env bash
# ==============================================================================
# Script: 02-multimedia-codecs-ubuntu.sh
# Objetivo: Instalar reproductores, FFmpeg, fuentes, plugins GStreamer y soporte
#           DVD/UDF en Ubuntu 26.04+ evitando bloqueos por licencias/debconf.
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

for cmd in apt-get dpkg debconf-set-selections sudo; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    log_error "No se encontró '$cmd'. Este script está pensado para Ubuntu."
    exit 1
  fi
done

sudo -v

export DEBIAN_FRONTEND=noninteractive

log_info "1/4 Preconfigurando licencias y compilación automática (debconf)..."
echo "ttf-mscorefonts-installer msttcorefonts/accepted-mscorefonts-eula select true" | sudo debconf-set-selections
echo "libdvd-pkg libdvd-pkg/build boolean true" | sudo debconf-set-selections
echo "libdvd-pkg libdvd-pkg/post-invoke_hook_invoke boolean true" | sudo debconf-set-selections

log_info "2/4 Actualizando índices APT e instalando paquetes multimedia y fuentes..."
sudo apt-get update

BASE_MEDIA_PKGS=(
  vlc
  ffmpeg
  gstreamer1.0-libav
  gstreamer1.0-plugins-good
  gstreamer1.0-plugins-bad
  gstreamer1.0-plugins-ugly
  libavcodec-extra
  libdvdnav4
  libdvd-pkg
  ttf-mscorefonts-installer
  fonts-liberation
)

GSTREAMER_PKGS=(
  libgstreamer1.0-dev
  libgstreamer-plugins-base1.0-dev
  libgstreamer-plugins-bad1.0-dev
  gstreamer1.0-plugins-base
  gstreamer1.0-plugins-good
  gstreamer1.0-plugins-bad
  gstreamer1.0-plugins-ugly
  gstreamer1.0-libav
  gstreamer1.0-tools
  gstreamer1.0-x
  gstreamer1.0-alsa
  gstreamer1.0-gl
  gstreamer1.0-gtk3
  gstreamer1.0-qt6
  gstreamer1.0-pulseaudio
)

AVAILABLE_PKGS=()
for pkg in "${BASE_MEDIA_PKGS[@]}" "${GSTREAMER_PKGS[@]}"; do
  if apt-cache show "$pkg" >/dev/null 2>&1; then
    AVAILABLE_PKGS+=("$pkg")
  else
    log_warn "Paquete no disponible en los repositorios APT actuales: $pkg (se omite)."
  fi
done

if [[ "${#AVAILABLE_PKGS[@]}" -gt 0 ]]; then
  sudo apt-get install -y "${AVAILABLE_PKGS[@]}"
fi

log_info "3/4 Comprobando soporte libdvdcss2 / compilación de libdvd-pkg..."
if apt-cache show libdvdcss2 >/dev/null 2>&1; then
  sudo apt-get install -y libdvdcss2
elif dpkg -s libdvd-pkg >/dev/null 2>&1; then
  log_warn "libdvdcss2 no está en APT; ejecutando disparador de compilación de libdvd-pkg..."
  sudo dpkg-reconfigure -f noninteractive libdvd-pkg || log_warn "Revisa si hay conexión o dependencias de compilación para libdvd-pkg."
fi

log_info "4/4 Verificando herramientas multimedia clave..."
ffmpeg -version | head -n 1 || true
vlc --version | head -n 1 || true
dpkg -l | grep -E "libdvd-pkg|libdvdcss|gstreamer1\.0-plugins-good|libavcodec-extra" || true

log_info "Script 02 completado."
