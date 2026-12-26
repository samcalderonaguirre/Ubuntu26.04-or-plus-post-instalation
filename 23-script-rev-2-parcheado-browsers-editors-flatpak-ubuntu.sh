#!/usr/bin/env bash
# ==============================================================================
# Script: 23-browsers-editors-flatpak-ubuntu.sh
# Objetivo: Configurar repositorios oficiales APT y/o instalar Google Chrome,
#           Brave, Microsoft Edge, Visual Studio Code y VSCodium en Ubuntu
#           26.04+, además de Spotify y Telegram desde Flathub (Flatpak).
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

for cmd in apt-get curl dpkg gpg sudo; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    log_error "No se encontró '$cmd'. Este script está pensado para Ubuntu."
    exit 1
  fi
done

ARCH="$(dpkg --print-architecture)"
if [[ "$ARCH" != "amd64" ]]; then
  log_warn "Arquitectura detectada '${ARCH}'; los repositorios oficiales de Chrome, Edge, VS Code y Brave suelen requerir amd64."
fi

sudo -v
export DEBIAN_FRONTEND=noninteractive

KEYRING_DIR="/etc/apt/keyrings"
SOURCES_DIR="/etc/apt/sources.list.d"
sudo install -d -m 0755 "$KEYRING_DIR" "$SOURCES_DIR"

install_gpg_key() {
  local url="$1"
  local dest="$2"
  local tmp_raw tmp_bin
  tmp_raw="$(mktemp)"
  tmp_bin="$(mktemp)"

  if ! curl -fsSL "$url" -o "$tmp_raw"; then
    rm -f "$tmp_raw" "$tmp_bin"
    [[ -s "$dest" ]] && return 0
    return 1
  fi

  if grep -q -- "-----BEGIN PGP PUBLIC KEY BLOCK-----" "$tmp_raw"; then
    if gpg --batch --yes --dearmor -o "$tmp_bin" "$tmp_raw" 2>/dev/null && gpg --show-keys --keyring "$tmp_bin" >/dev/null 2>&1; then
      sudo install -m 0644 "$tmp_bin" "$dest"
    else
      sudo install -m 0644 "$tmp_raw" "$dest"
    fi
  else
    if gpg --show-keys --keyring "$tmp_raw" >/dev/null 2>&1; then
      sudo install -m 0644 "$tmp_raw" "$dest"
    elif gpg --batch --yes --dearmor -o "$tmp_bin" "$tmp_raw" 2>/dev/null && gpg --show-keys --keyring "$tmp_bin" >/dev/null 2>&1; then
      sudo install -m 0644 "$tmp_bin" "$dest"
    else
      rm -f "$tmp_raw" "$tmp_bin"
      return 1
    fi
  fi

  rm -f "$tmp_raw" "$tmp_bin"
  return 0
}

write_deb822_source() {
  local file="$1"
  local uri="$2"
  local suites="$3"
  local components="$4"
  local keyring="$5"

  sudo tee "$file" >/dev/null <<EOF
Types: deb
URIs: ${uri}
Suites: ${suites}
Components: ${components}
Architectures: ${ARCH}
Signed-By: ${keyring}
EOF
}

log_info "1/5 Instalando dependencias base (ca-certificates, curl, gnupg)..."
sudo apt-get update
sudo apt-get install -y --no-install-recommends ca-certificates curl gnupg

log_info "2/5 Configurando repositorios oficiales (Google, Brave, Microsoft, VSCodium)..."

# Google Chrome
GOOGLE_KEY="${KEYRING_DIR}/google-chrome.gpg"
sudo rm -f "$GOOGLE_KEY"
if install_gpg_key "https://dl-ssl.google.com/linux/linux_signing_key.pub" "$GOOGLE_KEY"; then
  write_deb822_source \
    "${SOURCES_DIR}/google-chrome.sources" \
    "https://dl.google.com/linux/chrome/deb/" \
    "stable" \
    "main" \
    "$GOOGLE_KEY"
else
  log_warn "No se pudo obtener la clave GPG de Google Chrome."
fi

# Brave Browser
BRAVE_KEY="${KEYRING_DIR}/brave-browser-archive-keyring.gpg"
sudo rm -f "$BRAVE_KEY"
if install_gpg_key "https://brave-browser-apt-release.s3.brave.com/brave-browser-archive-keyring.gpg" "$BRAVE_KEY"; then
  write_deb822_source \
    "${SOURCES_DIR}/brave-browser.sources" \
    "https://brave-browser-apt-release.s3.brave.com/" \
    "stable" \
    "main" \
    "$BRAVE_KEY"
else
  log_warn "No se pudo obtener la clave GPG de Brave."
fi

# Microsoft (Edge y VS Code comparten clave oficial de Microsoft)
MSFT_KEY="${KEYRING_DIR}/microsoft.gpg"
sudo rm -f "$MSFT_KEY"
if install_gpg_key "https://packages.microsoft.com/keys/microsoft.asc" "$MSFT_KEY"; then
  write_deb822_source \
    "${SOURCES_DIR}/microsoft-edge.sources" \
    "https://packages.microsoft.com/repos/edge" \
    "stable" \
    "main" \
    "$MSFT_KEY"

  write_deb822_source \
    "${SOURCES_DIR}/vscode.sources" \
    "https://packages.microsoft.com/repos/code" \
    "stable" \
    "main" \
    "$MSFT_KEY"
else
  log_warn "No se pudo obtener la clave GPG de Microsoft (Edge / VS Code)."
fi

# VSCodium
VSCODIUM_KEY="${KEYRING_DIR}/vscodium-archive-keyring.gpg"
sudo rm -f "$VSCODIUM_KEY"
if install_gpg_key "https://gitlab.com/paulcarroty/vscodium-deb-rpm-repo/raw/master/pub.gpg" "$VSCODIUM_KEY"; then
  write_deb822_source \
    "${SOURCES_DIR}/vscodium.sources" \
    "https://download.vscodium.com/debs" \
    "vscodium" \
    "main" \
    "$VSCODIUM_KEY"
else
  log_warn "No se pudo obtener la clave GPG de VSCodium."
fi

log_info "3/5 Actualizando índices APT e instalando navegadores y editores..."
sudo apt-get update

APT_TARGETS=(
  google-chrome-stable
  brave-browser
  microsoft-edge-stable
  code
  codium
)

AVAILABLE_APT=()
MISSING_APT=()

for pkg in "${APT_TARGETS[@]}"; do
  if apt-cache show "$pkg" >/dev/null 2>&1; then
    AVAILABLE_APT+=("$pkg")
  else
    MISSING_APT+=("$pkg")
  fi
done

if [[ "${#MISSING_APT[@]}" -gt 0 ]]; then
  log_warn "Paquetes APT no disponibles en esta pasada (se omiten): ${MISSING_APT[*]}"
fi

if [[ "${#AVAILABLE_APT[@]}" -gt 0 ]]; then
  sudo apt-get install -y "${AVAILABLE_APT[@]}" || \
    log_warn "APT devolvió un aviso al instalar navegadores/editores; revisa 'apt --fix-broken install'."
fi

log_info "4/5 Instalando Spotify y Telegram desde Flathub..."
FLATPAK_APPS=(
  com.spotify.Client
  org.telegram.desktop
)

if command -v flatpak >/dev/null 2>&1; then
  flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
  for app_id in "${FLATPAK_APPS[@]}"; do
    log_info "Procesando Flatpak: ${app_id}"
    flatpak install -y --noninteractive --or-update flathub "$app_id" || \
      log_warn "No se pudo instalar/actualizar '${app_id}' desde Flathub."
  done
else
  log_warn "Flatpak no está instalado; se omiten Spotify y Telegram."
fi

log_info "5/5 Verificando instalaciones..."
dpkg -l | grep -E "google-chrome-stable|brave-browser|microsoft-edge-stable|(^| )code |(^| )codium " || true
if command -v flatpak >/dev/null 2>&1; then
  flatpak list --app --columns=application,name,origin | grep -iE "spotify|telegram" || true
fi

log_info "Script 23 completado."
