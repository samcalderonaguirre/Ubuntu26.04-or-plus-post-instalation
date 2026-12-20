#!/usr/bin/env bash
# ==============================================================================
# Script: 20-firefox-devedition-deb-ubuntu.sh
# Objetivo: Configurar el repositorio oficial DEB822 de Mozilla APT con
#           verificación de huella GPG, fijar prioridad APT (pinning) para
#           evitar que vuelva el Snap de Firefox, eliminar firefox snap e
#           instalar Firefox Developer Edition + paquete de idioma es-ES en
#           Ubuntu 26.04+ de forma idempotente.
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

for cmd in apt-get awk gpg sudo wget; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    log_error "No se encontró '$cmd'. Este script está pensado para Ubuntu."
    exit 1
  fi
done

sudo -v
export DEBIAN_FRONTEND=noninteractive

KEYRING_DIR="/etc/apt/keyrings"
KEY_FILE="${KEYRING_DIR}/packages.mozilla.org.asc"
EXPECTED_FINGERPRINT="35BAA0B33E9EB396F59CA838C0BA5CE6DC6315A3"
SOURCES_FILE="/etc/apt/sources.list.d/mozilla.sources"
PREFS_FILE="/etc/apt/preferences.d/mozilla"

log_info "1/5 Descargando y verificando la clave GPG de Mozilla APT..."
sudo install -d -m 0755 "$KEYRING_DIR"
wget -q https://packages.mozilla.org/apt/repo-signing-key.gpg -O- | sudo tee "$KEY_FILE" >/dev/null
sudo chmod 0644 "$KEY_FILE"

ACTUAL_FINGERPRINT="$(gpg -n -q --import --import-options import-show "$KEY_FILE" | awk '/pub/{getline; gsub(/^ +| +$/,""); print $0; exit}')"
if [[ "$ACTUAL_FINGERPRINT" != "$EXPECTED_FINGERPRINT" ]]; then
  log_error "La huella GPG no coincide (esperada: ${EXPECTED_FINGERPRINT}, obtenida: ${ACTUAL_FINGERPRINT:-vacía})."
  exit 1
fi
log_info "Huella GPG verificada correctamente (${ACTUAL_FINGERPRINT})."

log_info "2/5 Escribiendo fuente DEB822 y reglas de prioridad APT (sin duplicados)..."
sudo tee "$SOURCES_FILE" >/dev/null <<EOF
Types: deb
URIs: https://packages.mozilla.org/apt
Suites: mozilla
Components: main
Signed-By: ${KEY_FILE}
EOF

sudo tee "$PREFS_FILE" >/dev/null <<EOF
Package: *
Pin: origin packages.mozilla.org
Pin-Priority: 1000

Package: firefox
Pin: release o=Ubuntu
Pin-Priority: -1
EOF

log_info "3/5 Eliminando el paquete Snap de Firefox (si está instalado)..."
if command -v snap >/dev/null 2>&1 && snap list firefox >/dev/null 2>&1; then
  sudo snap remove firefox || log_warn "No se pudo eliminar el snap de firefox; revísalo si hay procesos abiertos."
else
  log_info "El snap de Firefox no está instalado; se omite."
fi

log_info "4/5 Actualizando índices APT e instalando Firefox Developer Edition..."
sudo apt-get update

PKGS_TO_INSTALL=()
for pkg in firefox-devedition firefox-devedition-l10n-es-es; do
  if apt-cache show "$pkg" >/dev/null 2>&1; then
    PKGS_TO_INSTALL+=("$pkg")
  else
    log_warn "Paquete no disponible en el repo de Mozilla: $pkg"
  fi
done

if [[ "${#PKGS_TO_INSTALL[@]}" -gt 0 ]]; then
  sudo apt-get install -y "${PKGS_TO_INSTALL[@]}"
else
  log_error "No se encontraron paquetes de Firefox Developer Edition para instalar."
  exit 1
fi

log_info "5/5 Verificando instalación y políticas APT..."
apt-cache policy firefox-devedition | head -n 12 || true
dpkg -l | grep -E "firefox-devedition" || true

log_info "Script 20 completado."
