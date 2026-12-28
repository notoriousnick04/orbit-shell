#!/usr/bin/env bash
# Orbit SDDM asset sync.
# Blurs the active wallpaper, tints the orbit mark + halo to the active accent,
# and publishes them to /var/tmp where the Orbit greeter theme reads them live.
set -euo pipefail
umask 022

SCRIPT_PATH="$(readlink -f -- "$0" 2>/dev/null || printf '%s' "$0")"
SCRIPT_DIR="$(cd -- "$(dirname -- "$SCRIPT_PATH")" && pwd)"
if [ -d "$SCRIPT_DIR/themes/orbit" ]; then
  THEME_DIR="$SCRIPT_DIR/themes/orbit"
elif [ -f "$SCRIPT_DIR/logo.svg" ]; then
  THEME_DIR="$SCRIPT_DIR"
else
  THEME_DIR="$SCRIPT_DIR/themes/orbit"
fi

CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"
WALLPAPER_FILE="$CONFIG_DIR/quickshell/wallpaper.txt"
ACCENT_FILE="$CONFIG_DIR/quickshell/accent.txt"

# Order matches accentOptions in .config/quickshell/island/shell.qml.
PRESETS=("#a6e3a1" "#cba6f7" "#f5c2e7" "#89b4fa" "#f38ba8" "#f9e2af" "#fab387" "#94e0e4" "#b4befe")
DEFAULT_ACCENT="#a6e3a1"

RUNTIME_DIR="/var/tmp"
BG_LIVE="$RUNTIME_DIR/orbit-sddm-background.jpg"
ACCENT_LIVE="$RUNTIME_DIR/orbit-sddm.accent"
ACCENT_QML_LIVE="$RUNTIME_DIR/orbit-sddm-accent.qml"
LOGO_LIVE="$RUNTIME_DIR/orbit-sddm-logo.png"
GLOW_LIVE="$RUNTIME_DIR/orbit-sddm-glow.png"

warn() { printf 'orbit-sddm: %s\n' "$*" >&2; }

resolve_accent() {
  local raw
  raw="$(tr -d '[:space:]' < "$ACCENT_FILE" 2>/dev/null || true)"
  if [[ "$raw" =~ ^#[0-9a-fA-F]{6}$ ]]; then
    printf '%s' "$raw" | tr 'A-F' 'a-f'
  elif [[ "$raw" =~ ^[0-8]$ ]]; then
    printf '%s' "${PRESETS[$raw]}"
  else
    printf '%s' "$DEFAULT_ACCENT"
  fi
}

# Live-only on purpose: the repo/installed theme keeps its green fallback assets,
# while /var/tmp carries the user's current accent and wallpaper.
publish() {
  install -m 0644 "$1" "$2"
}

ACCENT="$(resolve_accent)"
printf '%s\n' "$ACCENT" > "$ACCENT_LIVE"
cat > "$ACCENT_QML_LIVE" <<EOF
import QtQuick 2.15
QtObject {
    property string hex: "$ACCENT"
}
EOF
chmod 0644 "$ACCENT_LIVE" "$ACCENT_QML_LIVE" 2>/dev/null || true

# Tinted orbit mark (same SVG template as the fastfetch logo).
if [ -f "$THEME_DIR/logo.svg" ] && command -v rsvg-convert >/dev/null 2>&1; then
  logo_tmp="$(mktemp "$RUNTIME_DIR/orbit-sddm-logo.XXXXXX.png")"
  if sed "s/__ACCENT__/$ACCENT/g" "$THEME_DIR/logo.svg" | rsvg-convert -w 512 -h 512 -o "$logo_tmp"; then
    publish "$logo_tmp" "$LOGO_LIVE"
  else
    warn "failed to render logo"
  fi
  rm -f "$logo_tmp"
else
  warn "rsvg-convert or $THEME_DIR/logo.svg missing; logo not refreshed"
fi

# Accent halo behind the login card.
if command -v rsvg-convert >/dev/null 2>&1; then
  glow_tmp="$(mktemp "$RUNTIME_DIR/orbit-sddm-glow.XXXXXX.png")"
  rsvg-convert -w 1024 -h 1024 -o "$glow_tmp" <<SVG
<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">
  <defs>
    <radialGradient id="g" cx="50%" cy="50%" r="50%">
      <stop offset="0" stop-color="$ACCENT" stop-opacity="0.34"/>
      <stop offset="0.42" stop-color="$ACCENT" stop-opacity="0.12"/>
      <stop offset="0.74" stop-color="$ACCENT" stop-opacity="0.03"/>
      <stop offset="1" stop-color="$ACCENT" stop-opacity="0"/>
    </radialGradient>
  </defs>
  <rect width="1024" height="1024" fill="url(#g)"/>
</svg>
SVG
  publish "$glow_tmp" "$GLOW_LIVE"
  rm -f "$glow_tmp"
fi

# Blurred, dimmed wallpaper.
if [ -n "${1:-}" ]; then
  WALL="$1"
elif [ -f "$WALLPAPER_FILE" ]; then
  WALL="$(cat "$WALLPAPER_FILE")"
else
  WALL=""
fi

if [ -n "$WALL" ] && [ -f "$WALL" ]; then
  if command -v ffmpeg >/dev/null 2>&1; then
    bg_tmp="$(mktemp "$RUNTIME_DIR/orbit-sddm-bg.XXXXXX.jpg")"
    if ffmpeg -y -i "$WALL" -vf "scale=1920:1080:force_original_aspect_ratio=increase,crop=1920:1080,gblur=sigma=44:steps=2,eq=brightness=-0.22:saturation=0.8" -frames:v 1 -update 1 -q:v 3 "$bg_tmp" >/dev/null 2>&1; then
      publish "$bg_tmp" "$BG_LIVE"
    else
      warn "ffmpeg failed for $WALL"
    fi
    rm -f "$bg_tmp"
  else
    warn "ffmpeg not found; background not refreshed"
  fi
else
  warn "no wallpaper found; background kept"
fi

echo "Orbit SDDM synced: accent $ACCENT -> $RUNTIME_DIR"
