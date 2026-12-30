#!/usr/bin/env python3
"""Battery charge limit and health readout for the Orbit shell.

Persists the chosen charge limit in ~/.config/quickshell/battery-limit.txt and
writes it to the battery's charge_control_end_threshold sysfs node.

  --set 60|80|100   apply and persist a limit
  --apply           re-apply the persisted limit (autostart)
  --status          print JSON: limit, applied, health, cycles, capacity, status
"""
from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
from pathlib import Path

VALID_LIMITS = (60, 80, 100)
DEFAULT_LIMIT = 100
DEFAULT_BATTERY_DIR = Path("/sys/class/power_supply/BAT0")
THRESHOLD_NAME = "charge_control_end_threshold"


def default_config_path() -> Path:
    config_home = os.environ.get("XDG_CONFIG_HOME") or str(Path.home() / ".config")
    return Path(config_home) / "quickshell" / "battery-limit.txt"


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


def read_limit(config_path: Path) -> int:
    value = read_int(config_path)
    return value if value in VALID_LIMITS else DEFAULT_LIMIT


def write_config(config_path: Path, limit: int) -> None:
    config_path.parent.mkdir(parents=True, exist_ok=True)
    tmp = config_path.with_name(config_path.name + f".{os.getpid()}.tmp")
    tmp.write_text(f"{limit}\n", encoding="ascii")
    tmp.replace(config_path)


def write_threshold(threshold: Path, limit: int, allow_privileged: bool) -> str | None:
    payload = f"{limit}\n"
    errors: list[str] = []
    try:
        threshold.write_text(payload, encoding="ascii")
        return None
    except OSError as exc:
        errors.append(f"direct write: {exc}")
    if not allow_privileged:
        return "; ".join(errors)
    for command in (["sudo", "-n", "tee", str(threshold)], ["pkexec", "tee", str(threshold)]):
        try:
            result = subprocess.run(
                command,
                input=payload,
                capture_output=True,
                text=True,
                timeout=30,
                check=False,
            )
        except FileNotFoundError:
            errors.append(f"{command[0]}: not found")
            continue
        except subprocess.TimeoutExpired:
            errors.append(f"{command[0]}: timed out")
            continue
        if result.returncode == 0:
            return None
        message = (result.stderr or result.stdout).strip()
        errors.append(f"{command[0]}: {message or f'exited {result.returncode}'}")
    return "; ".join(errors)


def battery_health(battery_dir: Path) -> float | None:
    for full_name, design_name in (("energy_full", "energy_full_design"), ("charge_full", "charge_full_design")):
        full = read_int(battery_dir / full_name)
        design = read_int(battery_dir / design_name)
        if full is not None and design:
            return round(full * 100.0 / design, 1)
    return None


def collect_status(battery_dir: Path, config_path: Path) -> dict:
    return {
        "limit": read_limit(config_path),
        "applied": read_int(battery_dir / THRESHOLD_NAME),
        "health": battery_health(battery_dir),
        "cycles": read_int(battery_dir / "cycle_count"),
        "capacity": read_int(battery_dir / "capacity"),
        "status": read_text(battery_dir / "status"),
    }


def apply_limit(battery_dir: Path, config_path: Path, limit: int, allow_privileged: bool) -> int:
    if limit not in VALID_LIMITS:
        print(f"battery-care: invalid limit {limit}; expected one of 60, 80, 100", file=sys.stderr)
        return 2
    threshold = battery_dir / THRESHOLD_NAME
    if not threshold.exists():
        print(f"battery-care: missing {threshold}", file=sys.stderr)
        return 2
    error = write_threshold(threshold, limit, allow_privileged)
    if error is not None:
        print(f"battery-care: failed to write {threshold}: {error}", file=sys.stderr)
        return 1
    try:
        write_config(config_path, limit)
    except OSError as exc:
        print(f"battery-care: applied {limit} but failed to save {config_path}: {exc}", file=sys.stderr)
        return 1
    print(limit)
    return 0


def parse_args(argv: list[str] | None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Battery charge limit and health helper.")
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--set", type=int, metavar="PERCENT", help="apply and persist a charge limit (60, 80 or 100)")
    group.add_argument("--apply", action="store_true", help="re-apply the persisted charge limit")
    group.add_argument("--status", action="store_true", help="print battery limit and health as JSON")
    parser.add_argument("--battery-dir", type=Path, default=DEFAULT_BATTERY_DIR,
                        help="battery sysfs directory (default: /sys/class/power_supply/BAT0)")
    parser.add_argument("--config", type=Path, default=default_config_path(),
                        help="persisted limit file (default: ~/.config/quickshell/battery-limit.txt)")
    parser.add_argument("--no-privileged", action="store_true", help=argparse.SUPPRESS)
    args = parser.parse_args(argv)
    if not (args.set is not None or args.apply or args.status):
        parser.error("one of --set, --apply or --status is required")
    return args


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    if not args.battery_dir.is_dir():
        print(f"battery-care: missing battery directory: {args.battery_dir}", file=sys.stderr)
        return 2
    allow_privileged = not args.no_privileged
    if args.status:
        print(json.dumps(collect_status(args.battery_dir, args.config), separators=(",", ":")))
        return 0
    if args.apply:
        return apply_limit(args.battery_dir, args.config, read_limit(args.config), allow_privileged)
    return apply_limit(args.battery_dir, args.config, args.set, allow_privileged)


if __name__ == "__main__":
    sys.exit(main())
