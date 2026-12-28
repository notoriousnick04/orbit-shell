#!/usr/bin/env bash
# Orbit SDDM theme installer.
# Run with sudo: copies the theme to /usr/share/sddm/themes/orbit, sets it as the
# active SDDM theme, and refreshes the live /var/tmp assets from the invoking
# user's accent + wallpaper. Re-runnable; safe to call after git pull.
set -euo pipefail

THEME_NAME="orbit"
SRC_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
THEME_SRC="$SRC_DIR/themes/$THEME_NAME"
DEST_DIR="/usr/share/sddm/themes/$THEME_NAME"
CONF_DIR="/etc/sddm.conf.d"
CONF_FILE="$CONF_DIR/$THEME_NAME.conf"

info() { printf '\033[1;34m[info]\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m[ok]\033[0m %s\n' "$*"; }
err()  { printf '\033[1;31m[err]\033[0m %s\n' "$*" >&2; }

if [ "$(id -u)" -ne 0 ]; then
  err "Run with sudo: sudo $0"
  exit 1
fi

if [ ! -f "$THEME_SRC/Main.qml" ] || [ ! -f "$THEME_SRC/metadata.desktop" ]; then
  err "Theme source not found at $THEME_SRC"
  exit 1
fi

# Remember the desktop user so live assets stay writable by the greeter session.
TARGET_USER="${SUDO_USER:-$(id -un)}"
TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6 || true)"
if [ -z "$TARGET_HOME" ] || [ "$TARGET_HOME" = "/" ]; then
  TARGET_HOME="/home/$TARGET_USER"
fi

info "Installing Orbit SDDM theme -> $DEST_DIR"
mkdir -p "$DEST_DIR"
rm -rf "${DEST_DIR:?}/"*
cp -a "$THEME_SRC/." "$DEST_DIR/"
chown -R root:root "$DEST_DIR"
find "$DEST_DIR" -type d -exec chmod 0755 {} +
find "$DEST_DIR" -type f -exec chmod 0644 {} +
ok "Theme files installed"

# Seed the greeter fallback from the user's current accent + wallpaper so the
# first login screen already matches the desktop; the live /var/tmp copies
# take over at runtime and are refreshed by the island on every change.
if [ -n "$TARGET_USER" ] && [ "$TARGET_USER" != "root" ] && command -v runuser >/dev/null 2>&1; then
  info "Syncing live accent/wallpaper assets for $TARGET_USER"
  if runuser -u "$TARGET_USER" -- env "HOME=$TARGET_HOME" \
      "XDG_CONFIG_HOME=$TARGET_HOME/.config" \
      bash "$SRC_DIR/update-background.sh"; then
    ok "Live assets ready in /var/tmp"
  else
    err "Asset sync failed; theme will use its bundled green fallback"
  fi
else
  info "No desktop user to sync assets for; bundled fallback stays active"
fi

mkdir -p "$CONF_DIR"
if [ -f "$CONF_FILE" ] && grep -q '^Current=orbit$' "$CONF_FILE"; then
  ok "SDDM theme already set to $THEME_NAME"
else
  cat > "$CONF_FILE" <<EOF
[Theme]
Current=$THEME_NAME
EOF
  chmod 0644 "$CONF_FILE"
  ok "Enabled SDDM theme in $CONF_FILE"
fi

ok "Orbit SDDM theme installed. Log out or reboot to see it."
echo "  Test without logging out: sudo sddm-greeter-qt6 --test-mode --theme $DEST_DIR"
