<p align="center">
  <picture>
    <source media="(prefers-color-scheme: light)" srcset="assets/logo-dark.png">
    <img src="assets/logo.png" alt="orbit-shell logo" width="140">
  </picture>
</p>

# orbit-shell

A dark, minimal Hyprland + Quickshell rice focused on performance and a dynamic-island workflow.

## What's included

- **Hyprland** (`.config/hypr/hyprland.lua`) — keybinds, layout, animations, autostart
- **Quickshell island** (`.config/quickshell/island/shell.qml`) — dynamic island (clock, media, battery/volume/brightness rings, launcher, wallpaper picker, settings, notifications popup, OSD, polkit prompt)
- **Passwordless sudo toggle** (`scripts/toggle-sudo.sh`) — enable/disable the `99-nopasswd-<user>` sudoers drop-in; uses the in-shell polkit prompt for the password
- **Quickshell wallpaper layer** (`.config/quickshell/wallpaper/shell.qml`) — wallpaper background fallback/config
- **Kitty** (`.config/kitty/kitty.conf`) — dark theme + cursor trail
- **Fastfetch** (`.config/fastfetch/`) — minimal config + orbit logo (white SVG tinted to the active accent)

## Features

- Dynamic island (no bar): compact clock + media/charging indicators, hover expansion
- App launcher (island morph)
- Wallpaper picker (from `~/Pictures/Wallpapers`)
- Settings panel (Wi‑Fi, Bluetooth, Appearance, Default Apps, System) — Appearance has 9 accent presets plus a custom hex field
- Notification popups (top-right; pruned after ~5 s)
- Media controls (MPRIS)
- Volume/brightness OSD
- Polkit authentication prompt (Quickshell polkit agent)

## Dependencies (Arch)

- `hyprland` (Lua config support required for `hyprland.lua`)
- `quickshell`
- `kitty`
- `fastfetch`
- `librsvg` (`rsvg-convert`, tints the fastfetch logo to the active accent)
- `pipewire` + `wireplumber` (`wpctl`)
- `networkmanager` (`nmcli`)
- `bluez` / `bluez-utils` (`bluetoothctl`)
- `brightnessctl`
- `playerctl`
- `polkit`
- `ttf-jetbrains-mono-nerd`

> Notes: package names may vary depending on your repos/AUR setup (especially `quickshell` and `hyprland` builds).

## Setup

```bash
git clone <your-repo-url> ~/orbit-shell
cd ~/orbit-shell
./setup.sh
```

The setup script provides 3 options:
- **Install** — optionally install dependencies (Arch/pacman), backup existing configs, symlink configs into `~/.config/`, and link the sudo toggle helper to `~/.config/quickshell/toggle-sudo.sh`
- **Update** — pull latest changes and re-apply symlinks
- **Uninstall** — remove orbit-shell symlinks (restores backups when found)

You can also run commands directly:

```bash
./setup.sh install
./setup.sh update
./setup.sh uninstall
```

## Keybinds (main)

- `Super + Enter` — terminal (kitty)
- `Super + Shift + Enter` — browser (default)
- `Super + Super_L` (double-tap Super) — toggle launcher
- `Super + Shift + W` — toggle wallpaper picker
- `Super + Shift + S` — toggle settings
- `Super + Space` — hide/show the island
- `Super + H` — toggle keybinds panel
- `Super + W` — close window
- `Super + F` — fullscreen
- `Super + M` — exit/shutdown menu command
- `Super + Arrow Keys` — focus windows
- `Super + 1..0` — workspaces

## Wallpapers

Put wallpapers in:

```bash
~/Pictures/Wallpapers
```

The picker reads from this folder.

## Notes

- Quickshell is started by Hyprland as `quickshell -c island`.
- If you update Qt/packages and Quickshell starts behaving oddly, rebuild/restart Quickshell.

## Accent color (Settings → Appearance)

- Presets: Green, Mauve, Pink, Blue, Red, Yellow, Orange, Teal, Lavender
- Click the accent row or a swatch to pick a preset; right-click the row cycles backwards
- Custom hex: type any `#rrggbb` (with or without `#`) into the "Custom hex" field; it applies as soon as the value is a full 6-digit hex
- Keyboard: ←/→ move the selection, Enter/Space re-applies it
- The choice is persisted in `~/.config/quickshell/accent.txt` (preset index or `#rrggbb` for custom)
- Applying an accent updates:
  - the Quickshell island (`accentColor`)
  - kitty (`~/.config/kitty/accent.conf`: cursor, active border, URL, selection, active tab) and reloads running kitty instances
  - fastfetch (`~/.config/fastfetch/config.jsonc`: title, module labels, separator dash line)
  - the fastfetch logo: `.config/fastfetch/logo.svg` is white with an `__ACCENT__` token; `applyAccent()` renders a tinted 512×512 PNG to `~/.cache/orbit-shell/logo.png`, which fastfetch shows via the kitty graphics protocol (`kitty-direct`, no ImageMagick needed)
  - README/branding assets live in `assets/` (`logo.svg`, white / accent / dark PNGs)

## Passwordless sudo (Settings → System → Passwordless sudo)

- Toggling runs `~/.config/quickshell/toggle-sudo.sh` (symlinked to `scripts/toggle-sudo.sh` by `setup.sh`)
- Enabling uses `pkexec`, so the in-shell PolkitPrompt asks for your password
- Disabling removes `/etc/sudoers.d/99-nopasswd-<user>`
