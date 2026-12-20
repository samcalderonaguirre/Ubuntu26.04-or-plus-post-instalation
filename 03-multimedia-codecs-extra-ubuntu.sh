#!/usr/bin/env bash
# ==============================================================================
# Script: 03-multimedia-codecs-extra-ubuntu.sh
# Objetivo: Instalar paquetes complementarios de FFmpeg, códecs de audio/video
#           (AV1, x264, x265, Opus, FLAC, LAME, Frei0r), soporte RAW/WebP,
#           Blu-ray y Video4Linux en Ubuntu 26.04+ de forma segura.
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

log_info "1/3 Actualizando índices APT..."
sudo apt-get update

EXTRA_CODEC_PKGS=(
  # FFmpeg y miniaturas
  ffmpeg
  ffmpegthumbnailer

  # LibavCodec y contenedores
  libavl1
  libavcodec-extra

  # Soporte heredado tipo QuickTime / audio
  vorbis-tools
  libfaac0
  libtwolame0
  libquicktime2
  quicktime-utils

  # Codificador de video
  mencoder

  # H.264 / H.265
  x264
  x265

  # Ogg, Opus y FLAC
  opus-tools
  flac
  libopus0
  libopusenc0

  # AV1
  svt-av1
  libaom3
  aom-tools

  # RAW y WebP
  eog-plugins
  libopenraw7t64

  # MP3 / MP2
  lame
  twolame

  # Efectos y Xvid
  frei0r-plugins
  libxvidcore4

  # Backend multimedia Qt6 / Blu-ray / V4L
  phonon4qt6
  libbluray-bin
  libbluray-bdj
  v4l-utils
)

AVAILABLE_PKGS=()
MISSING_PKGS=()

log_info "2/3 Comprobando disponibilidad de paquetes en APT..."
for pkg in "${EXTRA_CODEC_PKGS[@]}"; do
  if apt-cache show "$pkg" >/dev/null 2>&1; then
    AVAILABLE_PKGS+=("$pkg")
  else
    MISSING_PKGS+=("$pkg")
  fi
done

if [[ "${#MISSING_PKGS[@]}" -gt 0 ]]; then
  log_warn "Paquetes no encontrados en los repositorios actuales (se omiten): ${MISSING_PKGS[*]}"
fi

if [[ "${#AVAILABLE_PKGS[@]}" -gt 0 ]]; then
  log_info "Instalando ${#AVAILABLE_PKGS[@]} paquetes disponibles..."
  sudo apt-get install -y "${AVAILABLE_PKGS[@]}"
else
  log_warn "No había paquetes disponibles para instalar en este bloque."
fi

log_info "3/3 Verificando herramientas clave..."
ffmpeg -version | head -n 1 || true
v4l2-ctl --version 2>/dev/null || true
dpkg -l | grep -E "ffmpegthumbnailer|svt-av1|frei0r-plugins|libbluray-bin|v4l-utils" || true

log_info "Script 03 completado."
