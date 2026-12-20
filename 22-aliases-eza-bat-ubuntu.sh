#!/usr/bin/env bash
# ==============================================================================
# Script: 22-aliases-eza-bat-ubuntu.sh
# Objetivo: Verificar/instalar eza y bat en Ubuntu 26.04+, crear ~/.bash_aliases
#           con los alias adaptados a APT (update, install, remove, purge,
#           search), eza, bat/batcat, cls, update-grub y clima, y configurar
#           su carga automática en ~/.bashrc y ~/.zshrc.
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

ALIASES_FILE="$HOME/.bash_aliases"
SOURCE_SNIPPET='if [ -f ~/.bash_aliases ]; then . ~/.bash_aliases; fi'

log_info "1/3 Actualizando índices APT e instalando eza y bat (si faltan)..."
sudo apt-get update

PKG_CANDIDATES=(eza bat)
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

BAT_CMD="bat"
if command -v bat >/dev/null 2>&1; then
  BAT_CMD="bat"
elif command -v batcat >/dev/null 2>&1; then
  BAT_CMD="batcat"
fi

log_info "2/3 Creando/actualizando $ALIASES_FILE..."
cat <<EOF > "$ALIASES_FILE"
# Alias para gestión de paquetes (APT)
alias update='sudo apt update && sudo apt upgrade'
alias install='sudo apt install'
alias remove='sudo apt remove'
alias purge='sudo apt purge'
alias search='apt-cache search'

# Alias para visualización de archivos y directorios
alias lha='eza -lha --icons'
alias ver='${BAT_CMD}'

# Limpieza
alias cls='clear'

# Actualizar GRUB
alias update-grub='sudo update-grub'

# Clima
alias clima='curl wttr.in/machala'
EOF

log_info "3/3 Configurando carga de ~/.bash_aliases en ~/.bashrc y ~/.zshrc..."
touch "$HOME/.bashrc" "$HOME/.zshrc"

if ! grep -Fq ".bash_aliases" "$HOME/.bashrc"; then
  printf '\n# Cargar alias personalizados\n%s\n' "$SOURCE_SNIPPET" >> "$HOME/.bashrc"
else
  log_warn "~/.bash_aliases ya está referenciado en ~/.bashrc; se omite duplicado."
fi

if ! grep -Fq ".bash_aliases" "$HOME/.zshrc"; then
  printf '\n# Cargar alias personalizados\n%s\n' "$SOURCE_SNIPPET" >> "$HOME/.zshrc"
else
  log_warn "~/.bash_aliases ya está referenciado en ~/.zshrc; se omite duplicado."
fi

log_info "Verificando binarios eza y bat..."
command -v eza >/dev/null 2>&1 && eza --version | head -n 2 || log_warn "No se encontró 'eza' en el PATH."
if command -v bat >/dev/null 2>&1; then
  bat --version || true
elif command -v batcat >/dev/null 2>&1; then
  batcat --version || true
else
  log_warn "No se encontró 'bat' ni 'batcat' en el PATH."
fi

log_info "Configuración de ~/.bash_aliases completada. Abre una nueva terminal o ejecuta '. ~/.bash_aliases'."
