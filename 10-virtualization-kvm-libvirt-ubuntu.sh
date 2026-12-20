#!/usr/bin/env bash
# ==============================================================================
# Script: 10-virtualization-kvm-libvirt-ubuntu.sh
# Objetivo: Verificar soporte de virtualización por hardware, instalar QEMU,
#           KVM, Libvirt, Virt-Manager, OVMF y GNOME Boxes en Ubuntu 26.04+,
#           habilitar libvirtd y asignar grupos libvirt/kvm al usuario.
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

for cmd in apt-get sudo systemctl usermod; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    log_error "No se encontró '$cmd'. Este script está pensado para Ubuntu."
    exit 1
  fi
done

sudo -v

export DEBIAN_FRONTEND=noninteractive

log_info "1/5 Verificando soporte de virtualización por hardware (Intel VT-x / AMD-V)..."
if grep -qE '(vmx|svm)' /proc/cpuinfo; then
  grep -E --color=auto '(vmx|svm)' /proc/cpuinfo | head -n 4 || true
else
  log_warn "No se detectaron flags vmx/svm en /proc/cpuinfo; revisa si la virtualización está activa en BIOS/UEFI."
fi

if [[ ! -e /dev/kvm ]]; then
  log_warn "No existe /dev/kvm todavía (puede requerir activar VT-x/SVM en BIOS/UEFI o cargar módulos KVM)."
fi

log_info "2/5 Actualizando índices APT y comprobando disponibilidad de paquetes..."
sudo apt-get update

VIRT_PKGS=(
  qemu-system-x86
  qemu-utils
  libvirt-daemon-system
  libvirt-clients
  bridge-utils
  virtinst
  virt-manager
  ovmf
  gnome-boxes
  util-linux-extra
)

AVAILABLE_PKGS=()
MISSING_PKGS=()

for pkg in "${VIRT_PKGS[@]}"; do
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
  log_info "3/5 Instalando ${#AVAILABLE_PKGS[@]} paquetes de virtualización..."
  sudo apt-get install -y "${AVAILABLE_PKGS[@]}"
fi

log_info "4/5 Habilitando e iniciando el servicio libvirtd..."
if systemctl list-unit-files | grep -q '^libvirtd\.service'; then
  sudo systemctl enable --now libvirtd
else
  log_warn "No se encontró libvirtd.service; verifica el estado de los servicios de libvirt."
fi

log_info "5/5 Agregando a '$USER' a los grupos 'libvirt' y 'kvm'..."
for grp in libvirt kvm; do
  if getent group "$grp" >/dev/null 2>&1; then
    sudo usermod -aG "$grp" "$USER"
  else
    log_warn "El grupo '$grp' no existe todavía."
  fi
done

log_info "Verificando estado del servicio y red predeterminada..."
systemctl is-active libvirtd 2>/dev/null || true
virsh -c qemu:///system list --all 2>/dev/null || log_warn "Si virsh pide permisos, cierra y vuelve a abrir sesión para aplicar los grupos."

log_warn "Cierra sesión o reinicia para que los grupos 'libvirt' y 'kvm' apliquen en todo el escritorio."
log_info "Después podrás abrir Virt-Manager con: virt-manager"
