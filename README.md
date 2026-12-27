# orbit-shell

A dark, minimal Hyprland + Quickshell rice focused on performance and a dynamic-island workflow.

## What's included

- **Hyprland** (`.config/hypr/hyprland.lua`) — keybinds, layout, animations, autostart
- **Quickshell island** (`.config/quickshell/island/shell.qml`) — dynamic island (clock, media, battery/volume/brightness rings, launcher, wallpaper picker, settings, notifications popup, OSD, polkit prompt)
- **Passwordless sudo toggle** (`scripts/toggle-sudo.sh`) — enable/disable the `99-nopasswd-<user>` sudoers drop-in; uses the in-shell polkit prompt for the password
- **Quickshell wallpaper layer** (`.config/quickshell/wallpaper/shell.qml`) — wallpaper background fallback/config
- **Kitty** (`.config/kitty/kitty.conf`) — dark theme + cursor trail
- **Fastfetch** (`.config/fastfetch/`) — minimal config + custom logo

## Features

- Dynamic island (no bar): compact clock + media/charging indicators, hover expansion
- App launcher (island morph)
- Wallpaper picker (from `~/Pictures/Wallpapers`)
- Settings panel (Wi‑Fi, Bluetooth, Sound, Display, Appearance — Appearance has an accent color selector with 9 presets, cycle with ←/→ and apply with Enter/Space)
- Notification popups (top-right; pruned after ~5 s)
- Media controls (MPRIS)
- Volume/brightness OSD
- Polkit authentication prompt (Quickshell polkit agent)

## Dependencies (Arch)

- `hyprland` (Lua config support required for `hyprland.lua`)
- `quickshell`
- `kitty`
- `fastfetch`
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
- **Install** — optionally install dependencies (Arch/pacman), backup existing configs, and symlink configs into `~/.config/`
- **Update** — pull latest changes and re-apply symlinks
- **Uninstall** — remove Halo Shell symlinks (restores backups when found)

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

- Left/Right cycle the accent selection (Green, Mauve, Pink, Blue, Red, Yellow, Orange, Teal, Lavender)
- Enter/Space applies the selected color to `shellRoot.accentColor`
- The "Accent color" row shows the current selection as a swatch + hex

## Passwordless sudo (Settings → System → Passwordless sudo)

- Toggling runs `scripts/toggle-sudo.sh`
- Enabling uses `pkexec`, so the in-shell PolkitPrompt asks for your password
- Disabling removes `/etc/sudoers.d/99-nopasswd-<user>`
