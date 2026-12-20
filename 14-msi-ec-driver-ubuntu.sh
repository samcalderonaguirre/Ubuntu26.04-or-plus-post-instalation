#!/usr/bin/env bash
# ==============================================================================
# Script: 14-msi-ec-driver-ubuntu.sh
# Objetivo: Instalar y registrar el controlador del Embedded Controller (EC)
#           msi-ec mediante DKMS en Ubuntu 26.04+, cargar el módulo msi_ec,
#           verificar dkms status y solicitar confirmación para reiniciar.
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

for cmd in apt-get git make sudo uname; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    log_error "No se encontró '$cmd'. Este script está pensado para Ubuntu."
    exit 1
  fi
done

sudo -v
export DEBIAN_FRONTEND=noninteractive

KERNEL_RELEASE="$(uname -r)"
HEADERS_PKG="linux-headers-${KERNEL_RELEASE}"
SRC_DIR="${HOME}/src/msi-ec"
REPO_URL="https://github.com/MControlSuite/msi-ec.git"

log_info "1/5 Actualizando índices APT e instalando dependencias DKMS..."
sudo apt-get update
sudo apt-get install -y git dkms build-essential

if apt-cache show "$HEADERS_PKG" >/dev/null 2>&1; then
  sudo apt-get install -y "$HEADERS_PKG"
elif apt-cache show linux-headers-generic >/dev/null 2>&1; then
  log_warn "No se encontró '$HEADERS_PKG'; instalando 'linux-headers-generic' como respaldo."
  sudo apt-get install -y linux-headers-generic
else
  log_warn "No se encontraron cabeceras del kernel en APT; DKMS podría fallar al compilar."
fi

log_info "2/5 Clonando o actualizando repositorio msi-ec en ${SRC_DIR}..."
mkdir -p "$(dirname "$SRC_DIR")"
if [[ -d "$SRC_DIR/.git" ]]; then
  log_warn "El repositorio ya existe; actualizando..."
  git -C "$SRC_DIR" pull --ff-only || log_warn "No se pudo hacer pull limpio; se usa la copia local."
else
  git clone --depth=1 "$REPO_URL" "$SRC_DIR"
fi

log_info "3/5 Instalando módulo msi_ec vía DKMS..."
if ! (cd "$SRC_DIR" && sudo make dkms-install); then
  log_warn "make dkms-install devolvió un aviso o error; revisa si el módulo ya está registrado o si Secure Boot bloquea DKMS."
fi

log_info "4/5 Cargando módulo msi_ec y verificando estado DKMS..."
if sudo modprobe msi_ec 2>/dev/null; then
  log_info "Módulo msi_ec cargado correctamente."
else
  log_warn "No se pudo cargar msi_ec en caliente (puede requerir reinicio o desactivar/firmar módulos en Secure Boot)."
fi

dkms status || true
lsmod | grep -E "msi_ec|ec_sys" || true

log_info "5/5 Verificación de interfaz /sys/kernel/debug/ec o /sys/devices/platform..."
if [[ -d /sys/devices/platform/msi-ec ]]; then
  ls -la /sys/devices/platform/msi-ec || true
else
  log_warn "Aún no aparece /sys/devices/platform/msi-ec (comprueba tras reiniciar si tu modelo EC está soportado)."
fi

log_warn "Se recomienda reiniciar para que el módulo EC y los parámetros del kernel queden limpios."
read -r -p "¿Deseas reiniciar ahora mismo? [s/N]: " respuesta
case "${respuesta,,}" in
  s|si|sí|y|yes)
    log_info "Reiniciando el sistema..."
    sudo reboot
    ;;
  *)
    log_info "Reinicio pospuesto. Puedes verificar más tarde con 'dkms status' y 'sudo modprobe msi_ec'."
    ;;
esac
