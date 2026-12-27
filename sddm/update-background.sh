#!/usr/bin/env bash
set -euo pipefail

WALLPAPER_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/wallpaper.txt"
THEME_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/themes/orbit"
OUT="$THEME_DIR/background.jpg"
OUT_TMP="/var/tmp/orbit-sddm-background.jpg"

if [ -n "${1:-}" ]; then
  WALL="$1"
else
  [ -f "$WALLPAPER_FILE" ] || { echo "No wallpaper file found at $WALLPAPER_FILE" >&2; exit 1; }
  WALL="$(cat "$WALLPAPER_FILE")"
fi

[ -f "$WALL" ] || { echo "Wallpaper not found: $WALL" >&2; exit 1; }

ffmpeg -y -i "$WALL" -vf "scale=1920:-1,gblur=sigma=30:steps=2,eq=brightness=-0.08" -frames:v 1 -update 1 "$OUT" >/dev/null 2>&1
cp "$OUT" "$OUT_TMP" 2>/dev/null || true
echo "Updated SDDM background: $OUT"
