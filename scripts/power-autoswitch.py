#!/usr/bin/env python3
"""Keep power-profiles-daemon aligned with AC and battery state.

performance  while external power is connected
balanced     on battery at 20% or above
power-saver  on battery below 20%

Started from Hyprland's autostart. --once applies a single pass and exits.
--cycle steps the profile manually and holds it until the next plug/unplug.
--status prints the live profile, override, AC state, charge and draw as JSON.
"""
from __future__ import annotations

import argparse
import fcntl
import json
import os
import signal
import subprocess
import sys
import threading
import time
from pathlib import Path

LOW_BATTERY_PERCENT = 20
POLL_SECONDS = 5
DEFAULT_SYSFS = Path("/sys/class/power_supply")
LINE_POWER_TYPES = {"Mains", "USB", "USB_C", "USB_PD", "Wireless"}
CHARGING_STATES = {"Charging", "Full"}
PROFILE_FOR_AC = "performance"
PROFILE_FOR_BATTERY = "balanced"
PROFILE_FOR_LOW_BATTERY = "power-saver"
PROFILE_CYCLE = ("power-saver", "balanced", "performance")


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


def external_power(sysfs: Path) -> bool:
    line_online = read_line_power(sysfs)
    if line_online is not None:
        return line_online
    _, statuses = read_battery(sysfs)
    return bool(statuses & CHARGING_STATES)


def power_watts(sysfs: Path) -> float | None:
    """Current battery draw or charge in watts, summed across batteries."""
    total_uw = 0
    found = False
    for battery in battery_entries(sysfs):
        power_now = read_int(battery / "power_now")
        if power_now is None:
            current_now = read_int(battery / "current_now")
            voltage_now = read_int(battery / "voltage_now")
            if current_now is not None and voltage_now is not None:
                power_now = current_now * voltage_now // 1000000
        if power_now is None:
            continue
        found = True
        total_uw += power_now
    if not found:
        return None
    return round(total_uw / 1_000_000.0, 1)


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


def default_state_dir() -> Path:
    runtime_dir = os.environ.get("XDG_RUNTIME_DIR") or f"/tmp/orbit-power-autoswitch-{os.getuid()}"
    return Path(runtime_dir)


def override_path(state_dir: Path) -> Path:
    return state_dir / "orbit-power-override.json"


def status_path(state_dir: Path) -> Path:
    return state_dir / "orbit-power-status.json"


def write_json_atomic(path: Path, data: object) -> None:
    try:
        path.parent.mkdir(parents=True, exist_ok=True)
        tmp = path.with_name(path.name + f".{os.getpid()}.tmp")
        tmp.write_text(json.dumps(data, separators=(",", ":")) + "\n", encoding="ascii")
        tmp.replace(path)
    except OSError:
        pass


def read_json(path: Path) -> dict | None:
    try:
        data = json.loads(path.read_text(encoding="ascii"))
    except (OSError, ValueError):
        return None
    return data if isinstance(data, dict) else None


def read_override(state_dir: Path) -> dict | None:
    data = read_json(override_path(state_dir))
    if not data or data.get("profile") not in PROFILE_CYCLE:
        return None
    if not isinstance(data.get("ac"), bool):
        return None
    return data


def write_override(state_dir: Path, profile: str, ac: bool) -> None:
    write_json_atomic(override_path(state_dir), {"profile": profile, "ac": ac})


def clear_override(state_dir: Path) -> None:
    try:
        override_path(state_dir).unlink()
    except OSError:
        pass


def build_status(sysfs: Path, state_dir: Path, override: dict | None, profile: str | None) -> dict:
    capacity, statuses = read_battery(sysfs)
    return {
        "profile": profile,
        "override": override["profile"] if override else None,
        "ac": external_power(sysfs),
        "capacity": None if capacity is None else int(round(capacity)),
        "watts": power_watts(sysfs),
        "charging": bool(statuses & CHARGING_STATES),
        "updated": int(time.time()),
    }


def write_status(sysfs: Path, state_dir: Path, override: dict | None, profile: str | None) -> None:
    write_json_atomic(status_path(state_dir), build_status(sysfs, state_dir, override, profile))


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


def cycle_profile(sysfs: Path, state_dir: Path) -> int:
    current, error = get_profile()
    if error is not None:
        print(f"power-autoswitch: {error}", file=sys.stderr)
        return 1
    ac = external_power(sysfs)
    override = read_override(state_dir)
    base = current
    if override and override["ac"] == ac:
        base = override["profile"]
    try:
        index = PROFILE_CYCLE.index(base)
    except ValueError:
        index = -1
    target = PROFILE_CYCLE[(index + 1) % len(PROFILE_CYCLE)]
    previous = read_json(override_path(state_dir))
    write_override(state_dir, target, ac)
    error = set_profile(target)
    if error is not None:
        if previous is not None:
            write_json_atomic(override_path(state_dir), previous)
        else:
            clear_override(state_dir)
        print(f"power-autoswitch: {error}", file=sys.stderr)
        return 1
    write_status(sysfs, state_dir, {"profile": target, "ac": ac}, target)
    print(target)
    return 0


def status_command(sysfs: Path, state_dir: Path) -> int:
    profile, error = get_profile()
    if error is not None:
        print(f"power-autoswitch: {error}", file=sys.stderr)
    override = read_override(state_dir)
    payload = build_status(sysfs, state_dir, override, profile)
    print(json.dumps(payload, separators=(",", ":")))
    return 0 if error is None else 1


def run_daemon(sysfs: Path, state_dir: Path) -> int:
    state_dir.mkdir(parents=True, exist_ok=True)
    lock_file = open(state_dir / "orbit-power-autoswitch.lock", "w")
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
    last_profile: str | None = None
    while not stop.is_set():
        ac = external_power(sysfs)
        override = read_override(state_dir)
        if override is not None and override["ac"] != ac:
            clear_override(state_dir)
            override = None
            print("power-autoswitch: manual override cleared (power source changed)", flush=True)
        target = override["profile"] if override else choose_profile(sysfs)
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
                    current = target
                    last_error = None
            else:
                last_error = None
            if current is not None:
                last_profile = current
        write_status(sysfs, state_dir, override, last_profile)
        stop.wait(POLL_SECONDS)

    try:
        status_path(state_dir).unlink()
    except OSError:
        pass
    lock_file.close()
    return 0


def parse_args(argv: list[str] | None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Sync power-profiles-daemon with AC and battery state.")
    parser.add_argument("--once", action="store_true", help="apply the rule once and exit")
    parser.add_argument("--dry-run", action="store_true", help="with --once, print the target without applying it")
    parser.add_argument("--cycle", action="store_true", help="cycle profile and hold it until the power source changes")
    parser.add_argument("--status", action="store_true", help="print live profile, override, AC, charge and draw as JSON")
    parser.add_argument("--sysfs", type=Path, default=DEFAULT_SYSFS, help="power supply sysfs directory (default: /sys/class/power_supply)")
    parser.add_argument("--state-dir", type=Path, default=default_state_dir(), help="directory for override and status files")
    parser.add_argument("--lock-file", type=Path, default=None, help=argparse.SUPPRESS)
    args = parser.parse_args(argv)
    if args.dry_run and not args.once:
        parser.error("--dry-run requires --once")
    if sum((bool(args.once), bool(args.cycle), bool(args.status))) > 1:
        parser.error("--once, --cycle and --status are mutually exclusive")
    return args


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    if not args.sysfs.is_dir():
        print(f"power-autoswitch: missing sysfs directory: {args.sysfs}", file=sys.stderr)
        return 2
    state_dir = args.state_dir
    if args.once:
        return apply_once(args.sysfs, args.dry_run)
    if args.cycle:
        return cycle_profile(args.sysfs, state_dir)
    if args.status:
        return status_command(args.sysfs, state_dir)
    if args.lock_file is not None:
        state_dir = args.lock_file.parent
    return run_daemon(args.sysfs, state_dir)


if __name__ == "__main__":
    sys.exit(main())
