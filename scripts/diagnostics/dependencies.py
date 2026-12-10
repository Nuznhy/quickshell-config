#!/usr/bin/env python3
"""Report installed optional dependencies without starting tools or services."""
import importlib.util
import json
import shutil


COMMANDS = (
    ('hyprctl', 'Displays'),
    ('pactl', 'Audio'),
    ('jq', 'Audio'),
    ('nmcli', 'Network'),
    ('nm-connection-editor', 'Advanced network settings'),
    ('cliphist', 'Clipboard'),
    ('wl-copy', 'Clipboard'),
    ('wl-paste', 'Clipboard'),
    ('file', 'Clipboard previews'),
    ('brightnessctl', 'Built-in brightness'),
    ('ddcutil', 'External monitor brightness'),
    ('hyprsunset', 'Night Shift'),
    ('hyprlock', 'Lock screen'),
    ('hypridle', 'Lock and sleep'),
    ('loginctl', 'Power actions'),
    ('pkexec', 'Battery settings'),
    ('upower', 'Instant battery updates'),
    ('lspci', 'System information'),
    ('checkupdates', 'Repository updates'),
    ('liquidctl', 'Water cooler'),
    ('btop', 'Monitoring terminal'),
    ('nvidia-smi', 'NVIDIA monitoring'),
    ('magick', 'Wallpaper colors'),
)
MODULES = (
    ('gi', 'Network, Bluetooth and calendar'),
    ('icalendar', 'Calendar feed'),
    ('recurring_ical_events', 'Calendar feed'),
)


def snapshot():
    entries = [dict(name=name, feature=feature, available=shutil.which(name) is not None,
                    kind='Command') for name, feature in COMMANDS]
    for name, feature in MODULES:
        try:
            available = importlib.util.find_spec(name) is not None
        except (ImportError, ValueError):
            available = False
        entries.append(dict(name=name, feature=feature, available=available, kind='Python module'))
    return dict(dependencies=entries)


def main():
    print(json.dumps(snapshot()))


if __name__ == '__main__':
    main()
