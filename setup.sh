#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"
BACKUP_ROOT="$CONFIG_DIR/orbit-shell-backups"
BACKUP_DIR="$BACKUP_ROOT/$(date +%Y%m%d-%H%M%S)"

DEPS=(
  hyprland
  quickshell
  kitty
  fastfetch
  librsvg
  ffmpeg
  sddm
  pipewire
  wireplumber
  networkmanager
  bluez
  bluez-utils
  brightnessctl
  playerctl
  polkit
  power-profiles-daemon
  ttf-jetbrains-mono-nerd
)

LINKS=(
  "$REPO_DIR/.config/hypr:$CONFIG_DIR/hypr"
  "$REPO_DIR/.config/kitty:$CONFIG_DIR/kitty"
  "$REPO_DIR/.config/fastfetch:$CONFIG_DIR/fastfetch"
  "$REPO_DIR/.config/quickshell/island:$CONFIG_DIR/quickshell/island"
)

info() { printf '\033[1;34m[info]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[warn]\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m[ok]\033[0m %s\n' "$*"; }
err()  { printf '\033[1;31m[err]\033[0m %s\n' "$*"; }

link_helper() {
  local script="$1"
  local link="$2"

  if [ ! -f "$script" ]; then
    warn "Missing helper script: $script"
    return
  fi

  mkdir -p "$(dirname "$link")"
  if [ -L "$link" ] && [ "$(readlink -f "$link")" = "$(readlink -f "$script")" ]; then
    chmod +x "$script"
    return
  fi
  if [ -e "$link" ] && [ ! -L "$link" ]; then
    warn "Skipping $link (a real file already exists there)"
    return
  fi

  ln -sfn "$script" "$link"
  chmod +x "$script"
  ok "Linked $link -> $script"
}

install_toggle_sudo() {
  link_helper "$REPO_DIR/scripts/toggle-sudo.sh" "$CONFIG_DIR/quickshell/toggle-sudo.sh"
}

install_sddm_sync() {
  link_helper "$REPO_DIR/sddm/update-background.sh" "$CONFIG_DIR/quickshell/update-background.sh"
}

install_theme_sync() {
  link_helper "$REPO_DIR/scripts/theme-sync.sh" "$CONFIG_DIR/quickshell/theme-sync.sh"
}

install_power_autoswitch() {
  link_helper "$REPO_DIR/scripts/power-autoswitch.py" "$CONFIG_DIR/quickshell/power-autoswitch.py"
}

install_battery_care() {
  link_helper "$REPO_DIR/scripts/battery-care.py" "$CONFIG_DIR/quickshell/battery-care.py"
}

install_touchpad() {
  link_helper "$REPO_DIR/scripts/touchpad.py" "$CONFIG_DIR/quickshell/touchpad.py"
}

install_night_light() {
  link_helper "$REPO_DIR/scripts/night-light.py" "$CONFIG_DIR/quickshell/night-light.py"
  link_helper "$REPO_DIR/scripts/night-light.glsl" "$CONFIG_DIR/quickshell/night-light.glsl"
}

install_sddm_theme() {
  local script="$REPO_DIR/sddm/install.sh"

  if [ ! -f "$script" ]; then
    warn "Missing SDDM installer: $script"
    return
  fi
  if [ ! -d /usr/share/sddm ]; then
    info "SDDM is not installed; skipping login theme."
    return
  fi

  printf "Install the Orbit SDDM login theme to /usr/share/sddm/themes/orbit? [y/N] "
  read -r ans
  if [[ ! "$ans" =~ ^[Yy]$ ]]; then
    warn "Skipping SDDM theme install. Run later: sudo $script"
    return
  fi

  if sudo bash "$script"; then
    ok "Orbit SDDM theme installed"
  else
    warn "SDDM theme install failed; rerun: sudo $script"
  fi
}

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

do_install() {
  info "orbit-shell install"
  info "Repo: $REPO_DIR"
  install_deps
  mkdir -p "$CONFIG_DIR/quickshell" "$HOME/Pictures/Wallpapers"

  for pair in "${LINKS[@]}"; do
    local src="${pair%%:*}"
    local dst="${pair##*:}"
    backup_and_link "$src" "$dst"
  done
  install_toggle_sudo
  install_sddm_sync
  install_theme_sync
  install_power_autoswitch
  install_battery_care
  install_touchpad
  install_night_light
  install_sddm_theme

  ok "Install complete."
  echo
  info "Next steps:"
  echo "  1. Put wallpapers in ~/Pictures/Wallpapers"
  echo "  2. Start/reload Hyprland"
  echo "  3. Quickshell island autostarts from hyprland.lua (quickshell -c island)"
}

do_update() {
  info "orbit-shell update"
  info "Repo: $REPO_DIR"

  if command -v git >/dev/null 2>&1 && [ -d "$REPO_DIR/.git" ]; then
    info "Pulling latest changes..."
    git -C "$REPO_DIR" pull --ff-only || warn "git pull failed (you may have local changes). Resolve manually, then rerun update."
  else
    warn "Not a git repo; skipping git pull."
  fi

  mkdir -p "$CONFIG_DIR/quickshell" "$HOME/Pictures/Wallpapers"
  for pair in "${LINKS[@]}"; do
    local src="${pair%%:*}"
    local dst="${pair##*:}"
    backup_and_link "$src" "$dst"
  done
  install_toggle_sudo
  install_sddm_sync
  install_theme_sync
  install_power_autoswitch
  install_battery_care
  install_touchpad
  install_night_light
  install_sddm_theme

  ok "Update complete."
  info "Reload Hyprland and restart Quickshell if needed:"
  echo "  hyprctl reload"
  echo "  pkill -f 'quickshell -c island'; quickshell -c island &"
}

restore_backup_if_available() {
  local dst="$1"
  local name
  name="$(basename "$dst")"

  if [ ! -d "$BACKUP_ROOT" ]; then
    return 1
  fi

  local latest
  latest="$(find "$BACKUP_ROOT" -mindepth 2 -maxdepth 2 -name "$name" -print0 2>/dev/null | xargs -0 ls -td 2>/dev/null | head -n1 || true)"
  if [ -n "$latest" ] && [ -e "$latest" ]; then
    mv "$latest" "$dst"
    ok "Restored backup for $name from $latest"
    return 0
  fi
  return 1
}

do_uninstall() {
  info "orbit-shell uninstall"
  info "Repo: $REPO_DIR"
  printf "This will remove orbit-shell symlinks from ~/.config. Continue? [y/N] "
  read -r ans
  if [[ ! "$ans" =~ ^[Yy]$ ]]; then
    warn "Uninstall cancelled."
    return
  fi

  for pair in "${LINKS[@]}"; do
    local src="${pair%%:*}"
    local dst="${pair##*:}"

    if [ -L "$dst" ]; then
      local current
      current="$(readlink -f "$dst")"
      if [ "$current" = "$(readlink -f "$src")" ]; then
        rm "$dst"
        ok "Removed symlink: $dst"
        if restore_backup_if_available "$dst"; then
          :
        else
          warn "No backup found to restore for $dst"
        fi
      else
        warn "Skipping $dst (symlink points somewhere else)"
      fi
    elif [ -e "$dst" ]; then
      warn "Skipping $dst (not a symlink)"
    else
      info "Not present: $dst"
    fi
  done

  local sudo_link="$CONFIG_DIR/quickshell/toggle-sudo.sh"
  if [ -L "$sudo_link" ] && [ "$(readlink -f "$sudo_link")" = "$(readlink -f "$REPO_DIR/scripts/toggle-sudo.sh")" ]; then
    rm "$sudo_link"
    ok "Removed symlink: $sudo_link"
  fi

  local sddm_link="$CONFIG_DIR/quickshell/update-background.sh"
  if [ -L "$sddm_link" ] && [ "$(readlink -f "$sddm_link")" = "$(readlink -f "$REPO_DIR/sddm/update-background.sh")" ]; then
    rm "$sddm_link"
    ok "Removed symlink: $sddm_link"
  fi

  local theme_link="$CONFIG_DIR/quickshell/theme-sync.sh"
  if [ -L "$theme_link" ] && [ "$(readlink -f "$theme_link")" = "$(readlink -f "$REPO_DIR/scripts/theme-sync.sh")" ]; then
    rm "$theme_link"
    ok "Removed symlink: $theme_link"
  fi

  local helper
  for helper in power-autoswitch.py battery-care.py touchpad.py night-light.py night-light.glsl; do
    local helper_link="$CONFIG_DIR/quickshell/$helper"
    if [ -L "$helper_link" ] && [ "$(readlink -f "$helper_link")" = "$(readlink -f "$REPO_DIR/scripts/$helper")" ]; then
      rm "$helper_link"
      ok "Removed symlink: $helper_link"
    fi
  done

  ok "Uninstall complete."
  if [ -d /usr/share/sddm/themes/orbit ]; then
    info "Installed SDDM theme left in /usr/share/sddm/themes/orbit (remove with: sudo rm -rf /usr/share/sddm/themes/orbit /etc/sddm.conf.d/orbit.conf)"
  fi
  warn "If orbit-shell is running, restart/reload Hyprland or stop Quickshell manually."
}

show_menu() {
  echo "orbit-shell setup"
  echo "1) Install"
  echo "2) Update"
  echo "3) Uninstall"
  echo "4) Exit"
  printf "Choose an option [1-4]: "
  read -r choice
  case "$choice" in
    1) do_install ;;
    2) do_update ;;
    3) do_uninstall ;;
    4) exit 0 ;;
    *) err "Invalid option"; exit 1 ;;
  esac
}

usage() {
  cat <<EOF
Usage: ./setup.sh [install|update|uninstall]

Options:
  install     Install dependencies (optional) and symlink configs
  update      Pull latest changes and re-apply symlinks
  uninstall   Remove orbit-shell symlinks (restores backups when found)
EOF
}

main() {
  local cmd="${1:-}"
  case "$cmd" in
    install) do_install ;;
    update) do_update ;;
    uninstall) do_uninstall ;;
    -h|--help|help) usage ;;
    "") show_menu ;;
    *) err "Unknown command: $cmd"; usage; exit 1 ;;
  esac
}

main "$@"
