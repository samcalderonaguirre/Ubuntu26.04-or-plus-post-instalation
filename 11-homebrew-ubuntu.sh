#!/usr/bin/env bash
# ==============================================================================
# Script: 11-homebrew-ubuntu.sh
# Objetivo: Instalar y configurar Homebrew en Ubuntu 26.04+ para Bash y Zsh,
#           verificar la instalación e instalar utilidades CLI (broot, joshuto,
#           lf, ncurses, tty-clock) de forma idempotente.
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

for cmd in apt-get sudo curl git; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    log_error "No se encontró '$cmd'. Este script está pensado para Ubuntu."
    exit 1
  fi
done

sudo -v

export DEBIAN_FRONTEND=noninteractive

log_info "1/5 Instalando dependencias base de Homebrew en Ubuntu..."
sudo apt-get update
sudo apt-get install -y build-essential procps curl file git

BREW_BIN="/home/linuxbrew/.linuxbrew/bin/brew"
BASH_LINE='eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv bash)"'
ZSH_LINE='eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv zsh)"'

log_info "2/5 Instalando Homebrew (si no está instalado)..."
if [[ ! -x "$BREW_BIN" ]]; then
  NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
else
  log_warn "Homebrew ya está instalado en $BREW_BIN; se omite reinstalación."
fi

if [[ ! -x "$BREW_BIN" ]]; then
  log_error "No se encontró el binario de Homebrew en $BREW_BIN tras la instalación."
  exit 1
fi

log_info "3/5 Configurando el entorno de Homebrew en Bash (~/.bashrc)..."
touch "$HOME/.bashrc"
if ! grep -Fqx "$BASH_LINE" "$HOME/.bashrc"; then
  {
    echo ""
    echo "$BASH_LINE"
  } >> "$HOME/.bashrc"
else
  log_warn "La configuración de brew ya existe en ~/.bashrc; se omite duplicado."
fi

log_info "4/5 Configurando el entorno de Homebrew en Zsh (~/.zshrc)..."
if [[ -f "$HOME/.zshrc" ]]; then
  if ! grep -Fqx "$ZSH_LINE" "$HOME/.zshrc"; then
    {
      echo ""
      echo "$ZSH_LINE"
    } >> "$HOME/.zshrc"
  else
    log_warn "La configuración de brew ya existe en ~/.zshrc; se omite duplicado."
  fi
else
  log_warn "~/.zshrc no existe todavía; se crea con la línea de brew para cuando uses Zsh."
  printf '%s\n' "$ZSH_LINE" > "$HOME/.zshrc"
fi

# Cargar brew en la subshell actual del script
eval "$("$BREW_BIN" shellenv bash)"

log_info "5/5 Verificando Homebrew e instalando fórmulas CLI..."
brew --version
brew doctor || log_warn "brew doctor reportó advertencias (revisa el detalle si necesitas ajustes)."

BREW_FORMULAS=(
  broot
  joshuto
  lf
  ncurses
  tty-clock
)

for formula in "${BREW_FORMULAS[@]}"; do
  if brew list --formula "$formula" >/dev/null 2>&1; then
    log_warn "Fórmula '$formula' ya está instalada; se omite."
  else
    log_info "Instalando fórmula '$formula'..."
    brew install "$formula" || log_warn "No se pudo instalar '$formula'; revísalo manualmente."
  fi
done

log_info "Fórmulas instaladas actualmente con Homebrew:"
brew list --formula || true

log_info "Script 11 completado."
