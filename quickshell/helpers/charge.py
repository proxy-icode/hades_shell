#!/usr/bin/python3 -I
"""Install a root-owned copy for pkexec. Never accept paths from callers."""
import json
import os
from pathlib import Path
import sys

SYS = Path('/sys')


def detect(mode):
    if mode in ('auto', 'lenovo'):
        for path in sorted(SYS.glob('bus/platform/drivers/ideapad_acpi/*/conservation_mode')):
            return 'lenovo', path
    if mode in ('auto', 'threshold'):
        paths = sorted(SYS.glob('class/power_supply/BAT*/charge_control_end_threshold'))
        if len(paths) == 1:
            return 'threshold', paths[0]
    return 'none', None


def update(mode, expected, value):
    kind, path = detect(mode)
    if not path or kind != mode or value not in (range(50, 101) if kind == 'threshold' else (0, 1)):
        raise ValueError()
    if int(path.read_text()) != expected:
        raise ValueError()
    path.write_text(str(value) + '\n')
    if int(path.read_text()) != value:
        raise ValueError()


def telemetry():
    packs = {}
    for bat in sorted(SYS.glob("class/power_supply/BAT*")):
        def number(name):
            try:
                value = int((bat / name).read_text())
                return value if value >= 0 else None
            except (ValueError, OSError):
                return None

        full, design = number("energy_full"), number("energy_full_design")
        if not full or not design:
            full, design = number("charge_full"), number("charge_full_design")
        power = number("power_now")
        if power is None:
            voltage, current = number("voltage_now"), number("current_now")
            if voltage and current is not None:
                power = voltage * current / 1e6
        packs[bat.name] = dict(cycles=number("cycle_count"),
                               health=100 * full / design if full and design else None,
                               watts=power / 1e6 if power is not None else None)
    return packs


if __name__ == '__main__':
    try:
        if len(sys.argv) == 2:
            kind, path = detect(sys.argv[1])
            helper = Path("/usr/local/libexec/hades-charge")
            installed = helper.is_file() and helper.stat().st_uid == 0 and os.access(helper, os.X_OK)
            print(json.dumps(dict(kind=kind, installed=installed, value=int(path.read_text()) if path else -1,
                                  packs=telemetry())))
        elif len(sys.argv) == 4:
            update(sys.argv[1], int(sys.argv[2]), int(sys.argv[3]))
        else:
            sys.exit(2)
    except (ValueError, OSError):
        sys.exit(1)
