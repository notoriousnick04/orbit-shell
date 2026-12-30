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
- **Quickshell island** (`.config/quickshell/island/shell.qml`) — dynamic island (clock, media, battery/volume/brightness rings, launcher, wallpaper picker, settings, notifications popup, OSD, polkit prompt); arc rings come from the shared `Ring.qml`
- **Deck dashboard** (`.config/quickshell/island/DeckPanel.qml`) — bottom dashboard overlay (clock, island-style arc-ring CPU/MEM/BAT gauges + top processes + per-core capsule graph, network rates + mirrored rx/tx capsule history); lazy-loaded, unloaded when closed
- **Passwordless sudo toggle** (`scripts/toggle-sudo.sh`) — enable/disable the `99-nopasswd-<user>` sudoers drop-in; uses the in-shell polkit prompt for the password
- **Automatic power profiles** (`scripts/power-autoswitch.py`) — follows AC and battery state via `power-profiles-daemon`
- **Kitty** (`.config/kitty/kitty.conf`) — glass-dark theme matching the island: translucent blurred background, slanted accent tabs, cursor trail, Catppuccin ANSI palette
- **Fastfetch** (`.config/fastfetch/`) — minimal config + orbit logo (white SVG tinted to the active accent)
- **SDDM login theme** (`sddm/themes/orbit/`) — Orbit 2.0 Qt 6 greeter: live blurred wallpaper, accent-tinted orbit mark and halo, glass sign-in card, session picker, power actions

## Features

- Dynamic island (no bar): compact clock + media/charging indicators, hover expansion
- Bottom Deck dashboard (`Super + Space`): clock, island-style arc-ring CPU/MEM/BAT gauges with top processes and per-core capsule graph, network throughput with mirrored 20-sample rx/tx capsule history — slide/fade reveal, `Esc` or backdrop click to close, samples only while open
- Shared accent-derived glass theme across the island and every panel: layered translucent surfaces, accent borders/glow, unified spacing and OutCubic motion; follows the active accent live
- App launcher (island morph)
- Wallpaper picker (from `~/Pictures/Wallpapers`)
- Settings panel (Wi‑Fi, Bluetooth, Appearance, Default Apps, System) — Appearance has 9 accent presets plus a custom hex field
- Notification popups (top-right; pruned after ~5 s)
- Media controls (MPRIS)
- Automatic power modes: performance while charging, balanced on battery, power-saver below 20%
- Volume/brightness OSD
- Polkit authentication prompt (Quickshell polkit agent)
- Orbit SDDM login theme that follows the desktop accent + wallpaper automatically

<p align="center">
  <img src="assets/sddm-preview.jpg" alt="Orbit SDDM login theme" width="820">
</p>

## Dependencies (Arch)

- `hyprland` (Lua config support required for `hyprland.lua`)
- `quickshell`
- `kitty`
- `fastfetch`
- `librsvg` (`rsvg-convert`, tints the fastfetch + SDDM logo to the active accent)
- `ffmpeg` (blurs the active wallpaper for the SDDM login background)
- `sddm` (login manager; needed only for the login theme)
- `pipewire` + `wireplumber` (`wpctl`)
- `networkmanager` (`nmcli`)
- `bluez` / `bluez-utils` (`bluetoothctl`)
- `brightnessctl`
- `playerctl`
- `polkit`
- `power-profiles-daemon`
- `ttf-jetbrains-mono-nerd`

> Notes: package names may vary depending on your repos/AUR setup (especially `quickshell` and `hyprland` builds).

## Setup

```bash
git clone <your-repo-url> ~/orbit-shell
cd ~/orbit-shell
./setup.sh
```

The setup script provides 3 options:
- **Install** — optionally install dependencies (Arch/pacman), backup existing configs, symlink configs into `~/.config/`, link the sudo toggle helper to `~/.config/quickshell/toggle-sudo.sh`, the SDDM sync helper to `~/.config/quickshell/update-background.sh` and the power-mode helper to `~/.config/quickshell/power-autoswitch.py`, and optionally install the Orbit SDDM theme
- **Update** — pull latest changes and re-apply symlinks / helpers (re-prompts for the SDDM theme)
- **Uninstall** — remove orbit-shell symlinks (restores backups when found); leaves the installed SDDM theme in place and prints the removal command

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
- `Super + Space` — toggle the bottom deck dashboard
- `Super + Shift + Space` — hide/show the island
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
- Power modes are managed by `power-autoswitch.py` in the background (started with Hyprland): performance while charging, balanced on battery, power-saver below 20%; state is reconciled every 5 seconds.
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
  - Hyprland's active window border gradient (`~/.config/hypr/hyprland.lua`, applied live via `hyprctl eval`)
  - fastfetch (`~/.config/fastfetch/config.jsonc`: title, module labels, separator dash line)
  - the fastfetch logo: `.config/fastfetch/logo.svg` is white with an `__ACCENT__` token; renders to `~/.cache/orbit-shell/logo.png`, shown via the kitty graphics protocol (`kitty-direct`, no ImageMagick needed)
  - the SDDM login theme's live assets in `/var/tmp` (accent, orbit mark, halo, blurred wallpaper) via `~/.config/quickshell/update-background.sh`
- All of the above lives in one script: `theme-sync.sh <#rrggbb> [saved-index-or-hex]` (symlinked to `~/.config/quickshell/theme-sync.sh` by `setup.sh`), so the island and shell can stay in sync and the sync can be run by hand
- README/branding assets live in `assets/` (`logo.svg`, white / accent / dark PNGs)

## SDDM login theme

`setup.sh` offers to install it, or run the installer directly:

```bash
sudo ~/orbit-shell/sddm/install.sh
```

What the installer does:

- Copies `sddm/themes/orbit/` to `/usr/share/sddm/themes/orbit/`
- Writes `/etc/sddm.conf.d/orbit.conf` with `[Theme] Current=orbit`
- Runs `sddm/update-background.sh` as the invoking desktop user to seed the live assets

How the theme works:

- `Main.qml` is a self-contained Qt 6 QML theme on a fixed 1920×1080 stage scaled to fit any resolution; no `SddmComponents` controls or popup modules, custom overlays for the session dropdown, user switch, power pills, spinner, error and Caps Lock messages
- The greeter reads live assets from `/var/tmp` and falls back to the bundled green/default files in the theme directory:
  - `/var/tmp/orbit-sddm-background.jpg` — blurred + dimmed active wallpaper (ffmpeg)
  - `/var/tmp/orbit-sddm-logo.png` — orbit mark tinted to the active accent (`rsvg-convert` from `logo.svg`)
  - `/var/tmp/orbit-sddm-glow.png` — accent halo behind the card
  - `/var/tmp/orbit-sddm-accent.qml` — live accent hex (a tiny QML object loaded via `Loader`, because Qt 6 blocks local-file XHR by default); `/var/tmp/orbit-sddm.accent` carries the same hex as plain text
- The island calls `~/.config/quickshell/update-background.sh` in the background after every accent save and wallpaper save, so the login screen follows the desktop without root
- The repo/installed theme keeps a green `#a6e3a1` fallback (`theme.conf`, `logo.png`, `glow.png`, `background.jpg`); the legacy `sddm/sddm.conf` is kept for reference, the live setting lives in `/etc/sddm.conf.d/orbit.conf`
- Preview without logging out: `sudo sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/orbit`

Requirements: `sddm` (Qt 6 greeter), `librsvg`, `ffmpeg`, `ttf-jetbrains-mono-nerd` (icons are Nerd Font glyphs).

## Passwordless sudo (Settings → System → Passwordless sudo)

- Toggling runs `~/.config/quickshell/toggle-sudo.sh` (symlinked to `scripts/toggle-sudo.sh` by `setup.sh`)
- Enabling uses `pkexec`, so the in-shell PolkitPrompt asks for your password
- Disabling removes `/etc/sudoers.d/99-nopasswd-<user>`
