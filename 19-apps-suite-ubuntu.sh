#!/usr/bin/env bash
# ==============================================================================
# Script: 19-apps-suite-ubuntu.sh
# Objetivo: Instalar en lote (de forma deduplicada e idempotente) el suite de
#           aplicaciones de escritorio vía Flatpak (Flathub) y paquetes nativos
#           vía APT en Ubuntu 26.04+.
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

APT_PKGS_RAW=(
  qtractor
  audacity
  mpv
  gnome-music
  simple-scan
  eog
  torbrowser-launcher
  gcdmaster
  totem
  vlc
  yoshimi
  gnome-calendar
  libreoffice
  alacritty
  thunar
  btop
  htop
  gnome-disk-utility
  cpu-x
  kdiskmark
  kitty
  gnome-system-monitor
  nvtop
  ranger
  gnome-software
  ptyxis
  gnome-calculator
  gnome-characters
  gnome-text-editor
  gnome-font-viewer
  gnome-maps
)

FLATPAK_APPS_RAW=(
  org.darktable.Darktable
  org.kde.digikam
  org.kde.krita
  org.kde.okular
  net.scribus.Scribus
  org.qbittorrent.qBittorrent
  com.github.tchx84.Flatseal
  org.kde.kate
  org.geany.Geany
  org.gimp.GIMP
  org.inkscape.Inkscape
  com.github.unrud.VideoDownloader
  app.drey.Warp
  app.zen_browser.zen
  be.alexandervanhee.gradia
  br.eng.silas.qpdftools
  chat.simplex.simplex
  com.belmoussaoui.Authenticator
  com.belmoussaoui.Decoder
  com.boxy_svg.BoxySVG
  com.github.Matoking.protontricks
  com.github.huluti.Curtail
  com.github.ryonakano.reco
  com.github.tenderowl.frog
  com.jeffser.Alpaca
  com.logseq.Logseq
  com.protonvpn.www
  com.rafaelmardojai.Blanket
  com.ranfdev.DistroShelf
  com.rustdesk.RustDesk
  com.sidevesh.Luminance
  com.spotify.Client
  com.stremio.Stremio
  com.usebottles.bottles
  com.warlordsoftwares.formatlab
  de.haeckerfelix.AudioSharing
  dev.geopjr.Collision
  eu.betterbird.Betterbird
  eu.fortysixandtwo.chessclock
  im.riot.Riot
  io.bassi.Amberol
  io.freetubeapp.FreeTube
  io.github.cudatext.CudaText-Qt
  io.github.fizzyizzy05.binary
  io.github.flattool.Warehouse
  io.github.giantpinkrobots.flatsweep
  io.github.kolunmi.Bazaar
  io.github.mrvladus.List
  io.github.peazip.PeaZip
  io.github.seadve.Kooha
  io.github.seadve.Mousai
  io.github.shiftey.Desktop
  io.github.vmkspv.lenspect
  io.github.zingytomato.netpeek
  io.gitlab.adhami3310.Converter
  io.gitlab.adhami3310.Impression
  io.gitlab.librewolf-community
  io.gitlab.liferooter.TextPieces
  io.gitlab.theevilskeleton.Upscaler
  io.missioncenter.MissionCenter
  io.podman_desktop.PodmanDesktop
  it.mijorus.gearlever
  md.obsidian.Obsidian
  net.cozic.joplin_desktop
  net.davidotek.pupgui2
  nl.hjdskes.gcolor3
  org.blender.Blender
  org.cutwire.Drift
  org.gnome.World.Citations
  org.gnome.World.PikaBackup
  org.gnome.World.Secrets
  org.gnome.design.Lorem
  org.gnome.gitlab.YaLTeR.VideoTrimmer
  org.gnome.gitlab.somas.Apostrophe
  org.onionshare.OnionShare
  org.signal.Signal
  org.torproject.torbrowser-launcher
  org.upscayl.Upscayl
  page.codeberg.JakobDev.jdPixelUpscaler
  page.kramo.Sly
  org.keepassxc.KeePassXC
)

# Deduplicar manteniendo orden
mapfile -t APT_PKGS < <(printf '%s\n' "${APT_PKGS_RAW[@]}" | awk '!seen[$0]++')
mapfile -t FLATPAK_APPS < <(printf '%s\n' "${FLATPAK_APPS_RAW[@]}" | awk '!seen[$0]++')

log_info "1/3 Actualizando índices APT e instalando paquetes nativos disponibles..."
sudo apt-get update

AVAILABLE_APT=()
MISSING_APT=()

for pkg in "${APT_PKGS[@]}"; do
  if apt-cache show "$pkg" >/dev/null 2>&1; then
    AVAILABLE_APT+=("$pkg")
  else
    MISSING_APT+=("$pkg")
  fi
done

if [[ "${#MISSING_APT[@]}" -gt 0 ]]; then
  log_warn "Paquetes APT no encontrados (se omiten): ${MISSING_APT[*]}"
fi

if [[ "${#AVAILABLE_APT[@]}" -gt 0 ]]; then
  sudo apt-get install -y "${AVAILABLE_APT[@]}" || \
    log_warn "APT devolvió un aviso en el lote; revisa 'apt --fix-broken install' si hace falta."
fi

log_info "2/3 Instalando aplicaciones Flathub (${#FLATPAK_APPS[@]} únicas)..."
FAILED_FLATPAKS=()

if command -v flatpak >/dev/null 2>&1; then
  flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo

  for app_id in "${FLATPAK_APPS[@]}"; do
    log_info "Procesando Flatpak: $app_id"
    if ! flatpak install -y --noninteractive --or-update flathub "$app_id"; then
      log_warn "No se pudo instalar/actualizar '$app_id' desde Flathub."
      FAILED_FLATPAKS+=("$app_id")
    fi
  done
else
  log_warn "Flatpak no está instalado; se omite toda la tanda de Flathub (ejecuta el script 08 primero)."
fi

log_info "3/3 Resumen de verificación..."
if command -v flatpak >/dev/null 2>&1; then
  log_info "Total de apps Flatpak instaladas: $(flatpak list --app 2>/dev/null | wc -l || echo 0)"
fi

if [[ "${#MISSING_APT[@]}" -gt 0 ]]; then
  log_warn "Omitidos en APT: ${MISSING_APT[*]}"
fi

if [[ "${#FAILED_FLATPAKS[@]}" -gt 0 ]]; then
  log_warn "Fallidos en Flathub (${#FAILED_FLATPAKS[@]}): ${FAILED_FLATPAKS[*]}"
fi

log_info "Script 19 completado."
