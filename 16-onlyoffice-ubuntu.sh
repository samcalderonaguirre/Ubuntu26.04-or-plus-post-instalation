#!/usr/bin/env bash
# ==============================================================================
# Script: 16-onlyoffice-ubuntu.sh
# Objetivo: Configurar el repositorio oficial de ONLYOFFICE Desktop Editors,
#           importar su clave GPG de forma idempotente e instalar
#           onlyoffice-desktopeditors en Ubuntu 26.04+.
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

for cmd in apt-get gpg sudo; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    log_error "No se encontró '$cmd'. Este script está pensado para Ubuntu."
    exit 1
  fi
done

sudo -v
export DEBIAN_FRONTEND=noninteractive

KEYRING_TMP="/tmp/onlyoffice.gpg"
KEYRING_DEST="/usr/share/keyrings/onlyoffice.gpg"
REPO_FILE="/etc/apt/sources.list.d/onlyoffice.list"
REPO_LINE="deb [signed-by=${KEYRING_DEST}] https://download.onlyoffice.com/repo/debian squeeze main"

log_info "1/4 Preparando directorio ~/.gnupg e importando clave GPG (CB2DE8E5)..."
mkdir -p -m 700 "${HOME}/.gnupg"
rm -f "$KEYRING_TMP"

if gpg --batch --yes --no-default-keyring \
     --keyring "gnupg-ring:${KEYRING_TMP}" \
     --keyserver hkp://keyserver.ubuntu.com:80 \
     --recv-keys CB2DE8E5; then
  chmod 0644 "$KEYRING_TMP"
  sudo chown root:root "$KEYRING_TMP"
  sudo mv -f "$KEYRING_TMP" "$KEYRING_DEST"
  sudo chmod 0644 "$KEYRING_DEST"
elif [[ -f "$KEYRING_DEST" ]]; then
  log_warn "No se pudo contactar al keyserver; se reutiliza el keyring existente en ${KEYRING_DEST}."
else
  log_error "No se pudo importar la clave GPG de ONLYOFFICE."
  exit 1
fi

log_info "2/4 Configurando repositorio APT de ONLYOFFICE (sin duplicados)..."
printf '%s\n' "$REPO_LINE" | sudo tee "$REPO_FILE" >/dev/null

log_info "3/4 Actualizando índices APT e instalando onlyoffice-desktopeditors..."
sudo apt-get update
if apt-cache show onlyoffice-desktopeditors >/dev/null 2>&1; then
  sudo apt-get install -y onlyoffice-desktopeditors
else
  log_warn "No se encontró 'onlyoffice-desktopeditors' en los índices actuales; revisa compatibilidad de dependencias en tu versión de Ubuntu."
fi

log_info "4/4 Verificando instalación..."
dpkg -l | grep -i onlyoffice || true
command -v onlyoffice-desktopeditors >/dev/null 2>&1 && onlyoffice-desktopeditors --version 2>/dev/null | head -n 1 || true

log_info "Script 16 completado."
