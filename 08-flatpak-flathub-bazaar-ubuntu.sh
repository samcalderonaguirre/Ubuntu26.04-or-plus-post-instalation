#!/usr/bin/env bash
# ==============================================================================
# Script: 08-flatpak-flathub-bazaar-ubuntu.sh
# Objetivo: Instalar Flatpak, habilitar Flathub, instalar Bazaar vía Flatpak,
#           configurar GNOME Software con plugins de Flatpak y Snap en
#           Ubuntu 26.04+ y solicitar confirmación antes de reiniciar.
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

log_info "1/4 Instalando Flatpak y actualizando índices APT..."
sudo apt-get update
sudo apt-get install -y flatpak

if ! command -v flatpak >/dev/null 2>&1; then
  log_error "No se encontró 'flatpak' tras la instalación."
  exit 1
fi

log_info "2/4 Registrando el repositorio Flathub (si no existe)..."
flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo

log_info "3/4 Instalando Bazaar (io.github.kolunmi.Bazaar) desde Flathub..."
flatpak install -y --noninteractive --or-update flathub io.github.kolunmi.Bazaar

log_info "4/4 Instalando GNOME Software y plugins disponibles (Flatpak / Snap)..."
SOFTWARE_PKGS=(
  gnome-software
  gnome-software-plugin-flatpak
  gnome-software-plugin-snap
)

AVAILABLE_PKGS=()
MISSING_PKGS=()

for pkg in "${SOFTWARE_PKGS[@]}"; do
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
  sudo apt-get install -y "${AVAILABLE_PKGS[@]}"
fi

log_info "Verificando Flatpak, remotos y aplicaciones instaladas..."
flatpak remotes --columns=name,title,options || true
flatpak list --app --columns=application,name,origin || true
dpkg -l | grep -E "flatpak|gnome-software" || true

log_warn "Es recomendable reiniciar para que la sesión reconozca los nuevos lanzadores y integraciones de escritorio."
read -r -p "¿Deseas reiniciar ahora mismo? [s/N]: " respuesta
case "${respuesta,,}" in
  s|si|sí|y|yes)
    log_info "Reiniciando el sistema..."
    sudo reboot
    ;;
  *)
    log_info "Reinicio pospuesto. Puedes abrir Bazaar desde el menú o con 'flatpak run io.github.kolunmi.Bazaar'."
    ;;
esac
