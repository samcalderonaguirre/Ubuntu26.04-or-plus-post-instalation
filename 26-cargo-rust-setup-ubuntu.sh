#!/usr/bin/env bash
# ==============================================================================
# Script: 26-cargo-rust-setup-ubuntu.sh
# Objetivo: Instalar Cargo y Rust en Ubuntu 26.04+ (vía APT con respaldo o
#           modo opcional rustup), agregar $HOME/.cargo/bin al PATH en
#           ~/.bashrc y ~/.zshrc de forma idempotente, y verificar cargo/rustc.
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

USE_RUSTUP="${USE_RUSTUP:-0}"
CARGO_PATH_LINE='export PATH="$HOME/.cargo/bin:$PATH"'

log_info "1/3 Actualizando índices APT e instalando toolchain de Rust/Cargo..."
sudo apt-get update

if [[ "$USE_RUSTUP" == "1" ]]; then
  log_info "Modo rustup activado (USE_RUSTUP=1). Instalando dependencias de compilación..."
  sudo apt-get install -y --no-install-recommends build-essential curl ca-certificates

  if ! command -v rustup >/dev/null 2>&1; then
    curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --no-modify-path
  else
    rustup self update || true
  fi
else
  PKG_CANDIDATES=(cargo rustc build-essential)
  PKG_TO_INSTALL=()

  for pkg in "${PKG_CANDIDATES[@]}"; do
    if dpkg -s "$pkg" >/dev/null 2>&1; then
      log_info "El paquete '$pkg' ya está instalado."
    elif apt-cache show "$pkg" >/dev/null 2>&1; then
      PKG_TO_INSTALL+=("$pkg")
    else
      log_warn "El paquete '$pkg' no está disponible en los repositorios APT actuales."
    fi
  done

  if [[ "${#PKG_TO_INSTALL[@]}" -gt 0 ]]; then
    sudo apt-get install -y "${PKG_TO_INSTALL[@]}"
  fi
fi

log_info "2/3 Configurando \$HOME/.cargo/bin en ~/.bashrc y ~/.zshrc..."
mkdir -p "$HOME/.cargo/bin"
touch "$HOME/.bashrc" "$HOME/.zshrc"

if ! grep -Fq '$HOME/.cargo/bin' "$HOME/.bashrc"; then
  printf '\n# Rust / Cargo\n%s\n' "$CARGO_PATH_LINE" >> "$HOME/.bashrc"
else
  log_warn "La ruta de Cargo ya está configurada en ~/.bashrc; se omite duplicado."
fi

if ! grep -Fq '$HOME/.cargo/bin' "$HOME/.zshrc"; then
  printf '\n# Rust / Cargo\n%s\n' "$CARGO_PATH_LINE" >> "$HOME/.zshrc"
else
  log_warn "La ruta de Cargo ya está configurada en ~/.zshrc; se omite duplicado."
fi

export PATH="$HOME/.cargo/bin:$PATH"

log_info "3/3 Verificando versiones de cargo y rustc..."
if command -v cargo >/dev/null 2>&1; then
  cargo --version
else
  log_warn "No se encontró 'cargo' en el PATH."
fi

if command -v rustc >/dev/null 2>&1; then
  rustc --version
else
  log_warn "No se encontró 'rustc' en el PATH."
fi

log_info "Configuración de Cargo y Rust en Ubuntu completada."
