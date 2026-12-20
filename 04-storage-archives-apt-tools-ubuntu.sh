#!/usr/bin/env bash
# ==============================================================================
# Script: 04-storage-archives-apt-tools-ubuntu.sh
# Objetivo: Configurar soporte de almacenamiento (MTP, NTFS, exFAT), utilidades
#           de compresión/descompresión, gestores APT complementarios y códecs
#           GStreamer/AV1 adicionales en Ubuntu 26.04+.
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

log_info "1/4 Actualizando índices APT..."
sudo apt-get update

STORAGE_PKGS=(
  # Soporte Android (MTP)
  mtp-tools
  gvfs-backends
  gvfs-fuse

  # Soporte Microsoft (NTFS)
  ntfs-3g

  # Soporte tarjetas MicroSD (exFAT)
  exfat-fuse
  exfatprogs
)

ARCHIVE_PKGS=(
  rar
  unace
  p7zip-full
  p7zip
  7zip-rar
  sharutils
  mpack
  arj
  unrar
  zip
  uudeview
  cabextract
  file-roller
  lzip
  lhasa
  lzma
  lzop
  bzip2
  lbzip2
  cpio
  unzip
  gzip
  jlha-utils
)

APT_TOOLS_PKGS=(
  synaptic
  aptitude
  gdebi
)

MEDIA_EXTRA_PKGS=(
  gstreamer1.0-libav
  gstreamer1.0-plugins-good
  gstreamer1.0-plugins-bad
  gstreamer1.0-plugins-ugly
  webp-pixbuf-loader
  dav1d
)

ALL_PKGS=(
  "${STORAGE_PKGS[@]}"
  "${ARCHIVE_PKGS[@]}"
  "${APT_TOOLS_PKGS[@]}"
  "${MEDIA_EXTRA_PKGS[@]}"
)

AVAILABLE_PKGS=()
MISSING_PKGS=()

log_info "2/4 Verificando disponibilidad de paquetes en APT..."
for pkg in "${ALL_PKGS[@]}"; do
  if apt-cache show "$pkg" >/dev/null 2>&1; then
    AVAILABLE_PKGS+=("$pkg")
  else
    MISSING_PKGS+=("$pkg")
  fi
done

if [[ "${#MISSING_PKGS[@]}" -gt 0 ]]; then
  log_warn "Paquetes no encontrados en APT (se omiten): ${MISSING_PKGS[*]}"
fi

log_info "3/4 Instalando ${#AVAILABLE_PKGS[@]} paquetes disponibles..."
if [[ "${#AVAILABLE_PKGS[@]}" -gt 0 ]]; then
  sudo apt-get install -y "${AVAILABLE_PKGS[@]}"
else
  log_warn "No había paquetes disponibles para instalar en este bloque."
fi

log_info "4/4 Verificando herramientas clave..."
mtp-detect --version 2>/dev/null || true
command -v 7z >/dev/null 2>&1 && 7z | head -n 2 || true
dpkg -l | grep -E "mtp-tools|ntfs-3g|exfatprogs|file-roller|dav1d|synaptic|aptitude" || true

log_info "Script 04 completado."
