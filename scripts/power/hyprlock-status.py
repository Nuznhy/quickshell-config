#!/usr/bin/env python3
"""Read-only labels for Hyprlock. Never reads keypresses or passwords."""
import base64
import json
import subprocess
import html
import sys
import unicodedata
from datetime import datetime


def caps_status(devices):
    keyboards = devices.get('keyboards', [])
    keyboard = next((kb for kb in keyboards if kb.get('main')), None)
    if keyboard is None or not isinstance(keyboard.get('capsLock'), bool):
        return 'Caps Lock: unknown'
    return '<b>Caps Lock: ON</b>' if keyboard['capsLock'] else 'Caps Lock: off'


def safe_text(value, limit=32):
    # Pango markup, line breaks and bidi/control characters cannot alter the card.
    value = ' '.join(str(value).split())
    value = ''.join(c for c in value if not unicodedata.category(c).startswith('C'))
    width = sum(2 if unicodedata.east_asian_width(c) in ('W', 'F') else 1 for c in value)
    if width > limit:
        clipped, width = '', 0
        for char in value:
            width += 2 if unicodedata.east_asian_width(char) in ('W', 'F') else 1
            if width > limit - 1:
                break
            clipped += char
        value = clipped + '…'
    return html.escape(value)


def bus_call(*args):
    result = subprocess.run(['busctl', '--user', '--timeout=1', '--json=short',
                             'call', *args], capture_output=True, text=True,
                            timeout=2, check=True)
    return json.loads(result.stdout)['data'][0]


def unwrap(value):
    if isinstance(value, dict):
        if set(value) == {'type', 'data'}:
            return unwrap(value['data'])
        return {k: unwrap(v) for k, v in value.items()}
    if isinstance(value, list):
        return [unwrap(v) for v in value]
    return value


def media_label(players):
    player = next((p for p in players if p.get('PlaybackStatus') == 'Playing'), None)
    if player is None:
        player = next((p for p in players if p.get('PlaybackStatus') == 'Paused'
                       and p.get('Metadata', {}).get('xesam:title')), None)
    if player is None:
        return '<b>MEDIA</b>\nNothing playing'
    metadata = player.get('Metadata', {})
    title = safe_text(metadata.get('xesam:title') or 'Unknown track')
    artists = metadata.get('xesam:artist') or []
    artist = safe_text(' · '.join(artists) if isinstance(artists, list) else artists)
    heading = 'NOW PLAYING' if player['PlaybackStatus'] == 'Playing' else 'PAUSED'
    return f'<b>{heading}</b>\n{title}\n{artist or "Unknown artist"}'


def media_status():
    names = bus_call('org.freedesktop.DBus', '/org/freedesktop/DBus',
                     'org.freedesktop.DBus', 'ListNames')
    players = []
    for name in sorted(n for n in names if n.startswith('org.mpris.MediaPlayer2.'))[:8]:
        try:
            players.append(unwrap(bus_call(name, '/org/mpris/MediaPlayer2',
                                          'org.freedesktop.DBus.Properties', 'GetAll',
                                          's', 'org.mpris.MediaPlayer2.Player')))
        except (OSError, ValueError, KeyError, subprocess.SubprocessError):
            continue  # A disappearing player must not hide another active player.
    return media_label(players)


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else 'caps'
    if mode != 'caps':
        try:
            if mode == 'ascii':
                art = base64.b64decode(sys.argv[2], validate=True).decode('utf-8')
                # Keep whitespace inside markup so trimming command output cannot
                # remove the first line's indentation (or trailing blank cells).
                print('<span>' + html.escape(art) + '</span>')
            elif mode == 'media':
                print(media_status())
            elif mode == 'date':
                print(safe_text(datetime.now().strftime('%A, %d %B')))
        except (OSError, ValueError, TypeError, AttributeError, KeyError,
                subprocess.SubprocessError):
            print('<b>' + mode.upper() + '</b>\nStatus unavailable')
        return

    try:
        result = subprocess.run(['hyprctl', 'devices', '-j'], capture_output=True,
                                text=True, timeout=1, check=True)
        print(caps_status(json.loads(result.stdout)))
    except (OSError, ValueError, TypeError, AttributeError, subprocess.SubprocessError):
        print('Caps Lock: unknown')


if __name__ == '__main__':
    main()
