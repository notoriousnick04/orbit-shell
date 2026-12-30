#!/usr/bin/env python3
"""Keep power-profiles-daemon aligned with AC and battery state.

performance  while external power is connected
balanced     on battery at 20% or above
power-saver  on battery below 20%

Started from Hyprland's autostart. --once applies a single pass and exits.
"""
from __future__ import annotations

import argparse
import fcntl
import os
import signal
import subprocess
import sys
import threading
from pathlib import Path

LOW_BATTERY_PERCENT = 20
POLL_SECONDS = 5
DEFAULT_SYSFS = Path("/sys/class/power_supply")
LINE_POWER_TYPES = {"Mains", "USB", "USB_C", "USB_PD", "Wireless"}
CHARGING_STATES = {"Charging", "Full"}
PROFILE_FOR_AC = "performance"
PROFILE_FOR_BATTERY = "balanced"
PROFILE_FOR_LOW_BATTERY = "power-saver"


def read_text(path: Path) -> str | None:
    try:
        return path.read_text(encoding="ascii", errors="ignore").strip()
    except OSError:
        return None


def read_int(path: Path) -> int | None:
    text = read_text(path)
    if text is None:
        return None
    try:
        return int(text)
    except ValueError:
        return None


def battery_entries(sysfs: Path) -> list[Path]:
    try:
        entries = sorted(sysfs.iterdir())
    except OSError:
        return []
    return [entry for entry in entries if read_text(entry / "type") == "Battery"]


def battery_capacity(battery: Path) -> float | None:
    capacity = read_int(battery / "capacity")
    if capacity is not None:
        return float(capacity)
    for now_name, full_name in (("energy_now", "energy_full"), ("charge_now", "charge_full")):
        now = read_int(battery / now_name)
        full = read_int(battery / full_name)
        if now is not None and full and full > 0:
            return now * 100.0 / full
    return None


def read_battery(sysfs: Path) -> tuple[float | None, set[str]]:
    capacities: list[tuple[float, float]] = []
    statuses: set[str] = set()
    for battery in battery_entries(sysfs):
        status = read_text(battery / "status")
        if status:
            statuses.add(status)
        capacity = battery_capacity(battery)
        if capacity is None:
            continue
        weight = 1.0
        for name in ("energy_full", "charge_full"):
            value = read_int(battery / name)
            if value and value > 0:
                weight = float(value)
                break
        capacities.append((capacity, weight))
    if not capacities:
        return None, statuses
    total_weight = sum(weight for _, weight in capacities)
    percentage = sum(cap * weight for cap, weight in capacities) / total_weight
    return percentage, statuses


def read_line_power(sysfs: Path) -> bool | None:
    found = False
    online = False
    try:
        entries = sorted(sysfs.iterdir())
    except OSError:
        return None
    for entry in entries:
        if read_text(entry / "type") not in LINE_POWER_TYPES:
            continue
        value = read_int(entry / "online")
        if value is None:
            continue
        found = True
        if value == 1:
            online = True
    return online if found else None


def choose_profile(sysfs: Path) -> str | None:
    capacity, statuses = read_battery(sysfs)
    if capacity is None:
        return None
    line_online = read_line_power(sysfs)
    external_power = bool(statuses & CHARGING_STATES) if line_online is None else line_online
    if external_power:
        return PROFILE_FOR_AC
    if capacity < LOW_BATTERY_PERCENT:
        return PROFILE_FOR_LOW_BATTERY
    return PROFILE_FOR_BATTERY


def run_ppd(*args: str) -> tuple[str | None, str | None]:
    try:
        result = subprocess.run(
            ["powerprofilesctl", *args],
            capture_output=True,
            text=True,
            timeout=5,
            check=False,
        )
    except FileNotFoundError:
        return None, "powerprofilesctl not found"
    except subprocess.TimeoutExpired:
        return None, "powerprofilesctl timed out"
    if result.returncode != 0:
        message = (result.stderr or result.stdout).strip()
        return None, message or f"powerprofilesctl exited {result.returncode}"
    return result.stdout.strip(), None


def get_profile() -> tuple[str | None, str | None]:
    return run_ppd("get")


def set_profile(profile: str) -> str | None:
    _, error = run_ppd("set", profile)
    return error


def apply_once(sysfs: Path, dry_run: bool) -> int:
    target = choose_profile(sysfs)
    if target is None:
        return 0
    if dry_run:
        print(target)
        return 0
    current, error = get_profile()
    if error is not None:
        print(f"power-autoswitch: {error}", file=sys.stderr)
        return 1
    if current == target:
        print(target)
        return 0
    error = set_profile(target)
    if error is not None:
        print(f"power-autoswitch: {error}", file=sys.stderr)
        return 1
    print(target)
    return 0


def run_daemon(sysfs: Path, lock_path: Path) -> int:
    lock_path.parent.mkdir(parents=True, exist_ok=True)
    lock_file = open(lock_path, "w")
    try:
        fcntl.flock(lock_file, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        lock_file.close()
        return 0
    lock_file.write(str(os.getpid()))
    lock_file.flush()

    stop = threading.Event()

    def request_stop(signum: int, frame: object) -> None:
        stop.set()

    signal.signal(signal.SIGTERM, request_stop)
    signal.signal(signal.SIGINT, request_stop)

    last_error: str | None = None
    while not stop.is_set():
        target = choose_profile(sysfs)
        if target is not None:
            current, error = get_profile()
            if error is not None:
                if error != last_error:
                    print(f"power-autoswitch: {error}", file=sys.stderr, flush=True)
                    last_error = error
            elif current != target:
                error = set_profile(target)
                if error is not None:
                    if error != last_error:
                        print(f"power-autoswitch: {error}", file=sys.stderr, flush=True)
                        last_error = error
                else:
                    print(f"power-autoswitch: {current} -> {target}", flush=True)
                    last_error = None
            else:
                last_error = None
        stop.wait(POLL_SECONDS)

    lock_file.close()
    return 0


def parse_args(argv: list[str] | None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Sync power-profiles-daemon with AC and battery state.")
    parser.add_argument("--once", action="store_true", help="apply the rule once and exit")
    parser.add_argument("--dry-run", action="store_true", help="with --once, print the target without applying it")
    parser.add_argument("--sysfs", type=Path, default=DEFAULT_SYSFS, help="power supply sysfs directory (default: /sys/class/power_supply)")
    parser.add_argument("--lock-file", type=Path, default=None, help=argparse.SUPPRESS)
    args = parser.parse_args(argv)
    if args.dry_run and not args.once:
        parser.error("--dry-run requires --once")
    return args


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    if not args.sysfs.is_dir():
        print(f"power-autoswitch: missing sysfs directory: {args.sysfs}", file=sys.stderr)
        return 2
    if args.once:
        return apply_once(args.sysfs, args.dry_run)
    runtime_dir = os.environ.get("XDG_RUNTIME_DIR") or f"/tmp/orbit-power-autoswitch-{os.getuid()}"
    lock_path = args.lock_file or Path(runtime_dir) / "orbit-power-autoswitch.lock"
    return run_daemon(args.sysfs, lock_path)


if __name__ == "__main__":
    sys.exit(main())
