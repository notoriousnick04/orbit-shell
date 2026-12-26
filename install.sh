#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"
BACKUP_DIR="$CONFIG_DIR/halo-shell-backups/$(date +%Y%m%d-%H%M%S)"

DEPS=(
  hyprland
  quickshell
  kitty
  fastfetch
  pipewire
  wireplumber
  networkmanager
  bluez
  bluez-utils
  brightnessctl
  playerctl
  polkit
  ttf-jetbrains-mono-nerd
)

info() { printf '\033[1;34m[info]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[warn]\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m[ok]\033[0m %s\n' "$*"; }

backup_and_link() {
  local src="$1"
  local dst="$2"

  mkdir -p "$(dirname "$dst")"

  if [ -L "$dst" ]; then
    local current
    current="$(readlink -f "$dst")"
    if [ "$current" = "$(readlink -f "$src")" ]; then
      ok "Already linked: $dst"
      return
    fi
  fi

  if [ -e "$dst" ] || [ -L "$dst" ]; then
    mkdir -p "$BACKUP_DIR"
    mv "$dst" "$BACKUP_DIR/"
    info "Backed up $(basename "$dst") -> $BACKUP_DIR/"
  fi

  ln -s "$src" "$dst"
  ok "Linked $dst -> $src"
}

install_deps() {
  if ! command -v pacman >/dev/null 2>&1; then
    warn "pacman not found. Skipping dependency install (install dependencies manually)."
    return
  fi

  info "Dependency packages (Arch): ${DEPS[*]}"
  printf "Install missing dependencies with pacman now? [y/N] "
  read -r ans
  if [[ ! "$ans" =~ ^[Yy]$ ]]; then
    warn "Skipping dependency installation."
    return
  fi

  info "Running: sudo pacman -S --needed ${DEPS[*]}"
  sudo pacman -S --needed "${DEPS[@]}" || warn "Some packages failed to install. Check package names/AUR packages (e.g. quickshell/hyprland build) and install manually."
}

main() {
  info "Halo Shell installer"
  info "Repo: $REPO_DIR"

  install_deps

  mkdir -p "$CONFIG_DIR/quickshell" "$HOME/Pictures/Wallpapers"

  backup_and_link "$REPO_DIR/.config/hypr" "$CONFIG_DIR/hypr"
  backup_and_link "$REPO_DIR/.config/kitty" "$CONFIG_DIR/kitty"
  backup_and_link "$REPO_DIR/.config/fastfetch" "$CONFIG_DIR/fastfetch"
  backup_and_link "$REPO_DIR/.config/quickshell/island" "$CONFIG_DIR/quickshell/island"
  backup_and_link "$REPO_DIR/.config/quickshell/wallpaper" "$CONFIG_DIR/quickshell/wallpaper"

  ok "Done."
  echo
  info "Next steps:"
  echo "  1. Put wallpapers in ~/Pictures/Wallpapers"
  echo "  2. Start/reload Hyprland"
  echo "  3. Quickshell island autostarts from hyprland.lua (quickshell -c island)"
}

main "$@"
