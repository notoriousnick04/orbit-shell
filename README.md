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
- **Deck dashboard** (`.config/quickshell/island/DeckPanel.qml`) — bottom dashboard overlay (clock, power profile + live watts + fan/CPU temp band, island-style arc-ring CPU/MEM/BAT gauges + top processes + per-core capsule graph, network rates + mirrored rx/tx capsule history); lazy-loaded, unloaded when closed
- **Passwordless sudo toggle** (`scripts/toggle-sudo.sh`) — enable/disable the `99-nopasswd-<user>` sudoers drop-in; uses the in-shell polkit prompt for the password, shows a shield indicator on the compact island and expanded power ring while active
- **Automatic power profiles** (`scripts/power-autoswitch.py`) — follows AC and battery state via `power-profiles-daemon`; `Super + P` cycles with a manual override cleared on the next power-source change
- **Battery care** (`scripts/battery-care.py`) — 60/80/100 charge limit, health and cycle readout in Settings → System; re-applied at Hyprland start
- **Idle, lid and lock** — Quickshell `WlSessionLock` + PAM lock screen (`Super + L`), AC/battery idle chain dim → DPMS off → lock → suspend, paused while media plays; lid locks and suspends on battery, stays locked/awake on AC
- **Caffeine mode** (`Super + C`, Settings → System) — blocks idle dim/DPMS/lock/suspend and lid-close suspend while active; cup badge on the island and expanded power ring; persists across Quickshell reloads, restarts and reboot
- **Touchpad** (`scripts/touchpad.py`) — `Super + T` toggle with island OSD; Settings → System rows for tap-to-click, natural scroll, and auto-disable while a mouse is connected
- **Night light** (`scripts/night-light.py`) — scheduled 21:00–07:00 warm shader, toggle in Settings → Appearance, state restored on reload
- **Thermals** — CPU package temperature + ASUS fan RPM in Deck and Settings → System, island notification on sustained ≥90 °C
- **Kitty** (`.config/kitty/kitty.conf`) — glass-dark theme matching the island: translucent blurred background, slanted accent tabs, cursor trail, Catppuccin ANSI palette
- **Fastfetch** (`.config/fastfetch/`) — minimal config + orbit logo (white SVG tinted to the active accent)
- **SDDM login theme** (`sddm/themes/orbit/`) — Orbit 2.0 Qt 6 greeter: live blurred wallpaper, accent-tinted orbit mark and halo, glass sign-in card, session picker, power actions

## Features

- Notch dynamic island (no bar): flush to the top screen edge with square top corners and rounded bottom corners; compact clock + media/charging indicators, hover expansion and panels overlay without reflowing the work area
- Bottom Deck dashboard (`Super + Space`): clock, power profile + live watts + fan/CPU temperature band, island-style arc-ring CPU/MEM/BAT gauges with top processes and per-core capsule graph, network throughput with mirrored 20-sample rx/tx capsule history — slides up from the bottom edge with fade reveal, `Esc` or backdrop click to close, samples only while open
- Shared accent-derived glass theme across the island and every panel: layered translucent surfaces, accent borders/glow, unified spacing and OutCubic motion; follows the active accent live
- App launcher (island morph)
- Wallpaper picker (from `~/Pictures/Wallpapers`)
- Settings panel (Wi‑Fi, Bluetooth, Appearance, Default Apps, System) — Appearance has 9 accent presets, a custom hex field and the night-light toggle; System has battery limit/health, power profile + watts, touchpad controls, thermals, idle/lid summary and passwordless sudo
- Shared slim scrollbar (`OrbitScrollBar.qml`) on overflowing island surfaces — launcher results, wallpaper grids, keybinds, and Settings Wi‑Fi/Bluetooth lists; thumb is draggable and Up/Down arrows scroll or navigate the list when focused
- Notification popups (flush top-right corner; pruned after ~5 s)
- Media controls (MPRIS)
- Automatic power modes: performance while charging, balanced on battery, power-saver below 20%; expanded-island power ring and Deck band show the active profile, manual override and live draw
- Battery charge limit (60/80/100%), health, cycle count and re-apply on startup
- Idle chain with separate AC/battery timings, media pause, lid policy, dim scrim, Quickshell PAM lock screen and `Super + L`
- Touchpad toggle/OSD and controls (tap-to-click, natural scroll, auto-disable with mouse)
- Scheduled night-light shader with Settings → Appearance toggle
- CPU/fan thermals and sustained high-temperature island warning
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
- `glslang` (optional, validates `night-light.glsl` with `glslangValidator`)
- PAM (`login` service used by the Quickshell lock screen)

> Notes: package names may vary depending on your repos/AUR setup (especially `quickshell` and `hyprland` builds).

## Setup

```bash
git clone <your-repo-url> ~/orbit-shell
cd ~/orbit-shell
./setup.sh
```

The setup script provides 3 options:
- **Install** — optionally install dependencies (Arch/pacman), backup existing configs, symlink configs into `~/.config/`, link the helper scripts (`toggle-sudo.sh`, `update-background.sh`, `theme-sync.sh`, `power-autoswitch.py`, `battery-care.py`, `touchpad.py`, `night-light.py`, `night-light.glsl`) into `~/.config/quickshell/`, and optionally install the Orbit SDDM theme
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
- `Super + P` — cycle power profile (Balanced → Performance → Power Saver)
- `Super + Shift + P` — toggle pseudo-tiling
- `Super + T` — toggle touchpad with island OSD
- `Super + L` — lock session
- `Super + C` — toggle caffeine mode (blocks idle dim/lock/suspend and lid suspend; persistent state)
- `Super + H` — toggle keybinds panel (shows 9 rows at a time; the full list scrolls with the shared slim scrollbar and Up/Down/PageUp/PageDown/Home/End keys)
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

- Notch geometry: `notchGap` (0) and `notchReservedHeight` (`pillCompactPlayingHeight`, 26 px) are the shared tokens. The compact pill is 26 px tall in both idle and media states; idle is 116 px wide (140 px charging) and playing media keeps that height while widening horizontally to 272 px (288 px while charging) with the equalizer, title, clock and bottom progress capsule in one row. Hover-expanded media keeps the original full 520 × 208 px now-playing card unchanged. Morph motion uses shared tokens (`morphDuration: 300`, `morphEase: Easing.OutQuint`, `morphFadeDuration: 180`): pill size, corner radius, status row and glyph row move together, media content eases in with a slight scale/translate, and hover opens after a 140 ms dwell. The Super+Space Deck panel attaches flush to the bottom screen edge the same way the notch attaches to the top: square bottom corners, rounded top corners, no bottom border (outline shifted past the edge and clipped), and `bottomMargin: 0`. It rises out of the bottom border using the same reveal curve (`morphDuration` / `morphEase`) with a slight bottom-anchored scale settle and staggered content fade, and stays mounted until the close animation finishes. The island `PanelWindow` is anchored at `margins.top: notchGap` and sets `exclusiveZone: notchReservedHeight`, so Hyprland reserves only the stable compact notch strip (`hyprctl monitors -j` shows `reserved [0, 26, 0, 0]`) and tiled/maximized windows start below it. `general:gaps_out` uses `{ top = 4, right = 8, bottom = 8, left = 8 }` so tiled windows sit just below the notch without touching its border (window top at y=30 logical). Compact workspace glyphs are lifted so they clear the rounded bottom border, and the playing progress capsule is inset 3 px from the bottom. Compact, OSD and expanded/panel states all share the same per-corner radii (top 0, bottom · height/2 or `pillRadiusExpanded`); the pointer `Region` mask follows the same shape. Opening panels is overlay-only and never reflows the work area.
- Notifications attach flush to the top-right corner (`margins` from `notchGap`); only the newest/top card squares its top-right corner so the stack sits against the edge.
- Quickshell is started by Hyprland as `quickshell -c island`.
- Power modes are managed by `power-autoswitch.py` in the background (started with Hyprland): performance while charging, balanced on battery, power-saver below 20%; state is reconciled every 5 seconds. `Super + P` or the expanded-island power ring cycles the profile and holds a manual override until the next AC/battery change.
- `battery-care.py` writes the charge limit to the battery's `charge_control_end_threshold` (via `sudo -n` or `pkexec` when sysfs is not directly writable) and persists it in `~/.config/quickshell/battery-limit.txt`; `--apply` is run on Hyprland start.
- `touchpad.py` runs a daemon that applies `tap-to-click`, `natural-scroll` and auto-disable-with-mouse to the detected touchpad and regenerates `~/.config/quickshell/touchpad.lua`; the live status is written to `$XDG_RUNTIME_DIR/orbit-touchpad-status.json`.
- `night-light.py` runs a daemon that enables `~/.config/quickshell/night-light.glsl` as Hyprland's `decoration:screen_shader` between 21:00 and 07:00, persists the toggle in `~/.config/quickshell/night-light.txt` and regenerates `night-light.lua` so reloads keep the last shader state. `--at HH:MM` simulates the schedule for testing.
- Idle/lock: `IdleMonitor` timings are AC 150/300/600/1800 s and battery 60/120/180/300 s (dim/DPMS/lock/suspend); media playback pauses all four. The lock screen uses `WlSessionLock` with PAM via `ORBIT_LOCK_PAM_CONFIG`/`ORBIT_LOCK_PAM_DIR` overrides for isolated testing (defaults to the `login` service in `/etc/pam.d`).
- Caffeine mode is persistent: state is stored in `~/.config/quickshell/caffeine.txt` (`on`/`off`), so it survives Quickshell reloads, restarts and reboot. While active it disables all four `IdleMonitor`s, cancels pending lid-close suspend, wakes the display, and blocks idle dim/DPMS/lock/suspend; `Super + L` still locks manually, and battery-critical suspend remains untouched. Turning it off re-arms the idle timers from zero.
- Thermals read `coretemp` (`temp1_input`) and the ASUS `hwmon` fan (`fan1_input`), rescanned every 30 s until both paths exist; the island pushes one notification after ~30 s at ≥90 °C and re-arms below 80 °C.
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
