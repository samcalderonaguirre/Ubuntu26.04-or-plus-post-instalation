#!/usr/bin/env bash
# ==============================================================================
# Script: 13-nvidia-cuda-container-toolkit-ubuntu.sh
# Objetivo: Instalar CUDA Toolkit (si está disponible sin pisar el driver),
#           configurar el repositorio y NVIDIA Container Toolkit, generar CDI
#           para Podman/Docker y configurar el runtime de Docker en Ubuntu 26.04+.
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

for cmd in apt-get curl gpg sudo; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    log_error "No se encontró '$cmd'. Este script está pensado para Ubuntu."
    exit 1
  fi
done

sudo -v
export DEBIAN_FRONTEND=noninteractive

log_info "1/6 Actualizando índices APT y comprobando cuda-toolkit..."
sudo apt-get update

if apt-cache show cuda-toolkit >/dev/null 2>&1; then
  log_info "Instalando cuda-toolkit..."
  sudo apt-get install -y --no-install-recommends cuda-toolkit || \
    log_warn "cuda-toolkit devolvió un aviso; revisa si intenta sobrescribir el driver NVIDIA existente."
else
  log_warn "El paquete 'cuda-toolkit' no está en los repositorios APT actuales (se omite; usa el repo oficial de CUDA si lo requieres)."
fi

log_info "2/6 Configurando repositorio oficial de NVIDIA Container Toolkit..."
sudo apt-get install -y --no-install-recommends ca-certificates curl gnupg2

KEYRING_FILE="/usr/share/keyrings/nvidia-container-toolkit-keyring.gpg"
LIST_FILE="/etc/apt/sources.list.d/nvidia-container-toolkit.list"

curl -fsSL https://nvidia.github.io/libnvidia-container/gpgkey | sudo gpg --dearmor --yes -o "$KEYRING_FILE"
sudo chmod 0644 "$KEYRING_FILE"

curl -fsSL https://nvidia.github.io/libnvidia-container/stable/deb/nvidia-container-toolkit.list | \
  sed "s#deb https://#deb [signed-by=${KEYRING_FILE}] https://#g" | \
  sudo tee "$LIST_FILE" >/dev/null

log_info "3/6 Instalando nvidia-container-toolkit..."
sudo apt-get update
sudo apt-get install -y nvidia-container-toolkit

log_info "4/6 Configurando variables de entorno de CUDA (sin duplicados)..."
CUDA_PATH_LINE='export PATH=/usr/local/cuda/bin:$PATH'
CUDA_LIB_LINE='export LD_LIBRARY_PATH=/usr/local/cuda/lib64:${LD_LIBRARY_PATH:-}'

for rc_file in "$HOME/.bashrc" "$HOME/.zshrc"; do
  if [[ -f "$rc_file" || "$rc_file" == "$HOME/.bashrc" ]]; then
    touch "$rc_file"
    if ! grep -Fqx "$CUDA_PATH_LINE" "$rc_file"; then
      { echo ""; echo "$CUDA_PATH_LINE"; } >> "$rc_file"
    fi
    if ! grep -Fq '/usr/local/cuda/lib64' "$rc_file"; then
      echo "$CUDA_LIB_LINE" >> "$rc_file"
    fi
  fi
done

export PATH="/usr/local/cuda/bin:${PATH}"
export LD_LIBRARY_PATH="/usr/local/cuda/lib64:${LD_LIBRARY_PATH:-}"

log_info "5/6 Configurando CDI (Podman / Docker) y runtime de Docker..."
if command -v nvidia-ctk >/dev/null 2>&1; then
  sudo mkdir -p /etc/cdi
  if nvidia-smi >/dev/null 2>&1; then
    sudo nvidia-ctk cdi generate --output=/etc/cdi/nvidia.yaml || \
      log_warn "No se pudo generar /etc/cdi/nvidia.yaml (revisa si el driver NVIDIA está cargado)."
    nvidia-ctk cdi list || true
  else
    log_warn "nvidia-smi no respondió; se omite la generación de CDI hasta tener driver NVIDIA activo."
  fi

  if systemctl list-unit-files | grep -q '^docker\.service'; then
    sudo nvidia-ctk runtime configure --runtime=docker
    sudo systemctl restart docker || log_warn "No se pudo reiniciar docker.service."
  else
    log_warn "docker.service no está instalado; se omite la configuración del runtime de Docker."
  fi
else
  log_warn "nvidia-ctk no está disponible tras la instalación."
fi

log_info "6/6 Pruebas de GPU en contenedores (si hay driver y runtime activos)..."
if command -v nvidia-smi >/dev/null 2>&1 && nvidia-smi -L >/dev/null 2>&1; then
  if command -v podman >/dev/null 2>&1; then
    podman run --rm --device nvidia.com/gpu=all fedora:latest nvidia-smi || \
      log_warn "Prueba Podman CDI falló (verifica /etc/cdi/nvidia.yaml)."
  fi
  if systemctl is-active --quiet docker 2>/dev/null; then
    sudo docker run --rm --device nvidia.com/gpu=all fedora:latest nvidia-smi || \
      log_warn "Prueba Docker CDI falló."
    sudo docker run --rm --gpus all fedora:latest nvidia-smi || \
      log_warn "Prueba Docker --gpus all falló."
  fi
else
  log_warn "Se omiten las pruebas de contenedor porque nvidia-smi no detectó GPU activa en el host."
fi

log_info "Script 13 completado."
