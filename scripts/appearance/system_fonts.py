#!/usr/bin/env python3
"""Apply user desktop and monospace fonts, sharing app-theme recovery and locking."""
import argparse
import ast
import fcntl
import importlib.util
import json
import re
import subprocess
import sys
from pathlib import Path
from xml.sax.saxutils import escape

spec = importlib.util.spec_from_file_location('app_themes', Path(__file__).with_name('app-themes.py'))
themes = importlib.util.module_from_spec(spec)
spec.loader.exec_module(themes)


def validate(request):
    result = {}
    for kind in ('system', 'monospace'):
        value = request.get(kind, {})
        family, size = value.get('family', ''), value.get('size', 11)
        if (not isinstance(family, str) or len(family) > 200 or re.search(r'[,\x00-\x1f\x7f]', family)
                or type(size) is not int or not 8 <= size <= 24):
            raise ValueError('Choose a font family and a whole-number size between 8 and 24 pt.')
        result[kind] = (family.strip(), size)
    return result


def fontconfig(family, generic):
    return ('<?xml version="1.0"?>\n<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">\n'
            '<fontconfig>\n  <alias binding="strong">\n'
            f'    <family>{generic}</family>\n    <prefer><family>{escape(family)}</family></prefer>\n'
            '  </alias>\n</fontconfig>\n')


class SystemFonts(themes.Themes):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        run = self.run

        def normalized_run(command):
            result = run(command)
            if command[:2] == ['gsettings', 'get']:
                # gsettings canonicalizes quotes. Store one representation so a
                # second apply/reset recognizes its own writes, including apostrophes.
                result = json.dumps(ast.literal_eval(result), ensure_ascii=False)
            return result

        self.run = normalized_run

    def desktop_setting(self, key, value):
        if not self.which('gsettings'):
            return
        keys = self.run(['gsettings', 'list-keys', 'org.gnome.desktop.interface']).splitlines()
        if key in keys:
            self.setting(key, json.dumps(value, ensure_ascii=False))

    def qt_font(self, family, size, fixed=False):
        font = f'{family},{size},-1,5,50,0,0,0,0,0'
        # KDE's KConfig stores comma-separated QFont values without INI quotes.
        kde_font = font.replace('\\', '\\\\')
        keys = ('fixed',) if fixed else ('font', 'menuFont', 'toolBarFont', 'smallestReadableFont', 'taskbarFont')
        for key in keys:
            self.field(self.config / 'kdeglobals', key, kde_font, 'General')
        if not fixed:
            self.field(self.config / 'kdeglobals', 'activeFont', kde_font, 'WM')
        for backend in ('qt5ct', 'qt6ct'):
            path = self.config / backend / (backend + '.conf')
            if path.exists() or self.which(backend):
                # QSettings otherwise interprets the commas as a string list.
                self.field(path, 'fixed' if fixed else 'general', json.dumps(font, ensure_ascii=False), 'Fonts')

    def apply_font(self, kind, family, size):
        generic = 'monospace' if kind == 'monospace' else 'sans-serif'
        self.generated(self.config / f'fontconfig/conf.d/99-quickshell-{kind}-font.conf', fontconfig(family, generic))
        if kind == 'system':
            for version in ('3.0', '4.0'):
                self.field(self.config / f'gtk-{version}/settings.ini', 'gtk-font-name',
                           f'{family} {size}'.replace('\\', '\\\\'), 'Settings')
            self.qt_font(family, size)
            self.desktop_setting('font-name', f'{family} {size}')
        else:
            self.qt_font(family, size, fixed=True)
            for name in ('config', 'config.ghostty'):
                path = self.config / 'ghostty' / name
                if path.exists():
                    self.field(path, 'font-family', json.dumps(family, ensure_ascii=False))
                    self.field(path, 'font-size', size)
            path = self.config / 'foot/foot.ini'
            if path.exists():
                pattern = re.sub(r'([\\,:=\-])', r'\\\1', family)
                self.field(path, 'font', f'{pattern}:size={size}', 'main')
            self.desktop_setting('monospace-font-name', f'{family} {size}')

    def handle(self, request):
        fonts = validate(request)
        results = []
        for kind, (family, size) in fonts.items():
            self.current = 'font-' + kind
            active = bool(self.state['journals'].get(self.current))
            result = {'id': kind, 'state': 'off', 'message': ''}
            if not family and not active:
                results.append(result)
                continue
            try:
                if family:
                    self.apply_font(kind, family, size)
                else:
                    self.restore(self.current)
                self.save()
                result.update(state='applied' if family else 'off', message='Reopen apps if their font has not updated.')
            except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as error:
                result.update(state='error', message=str(error))
            results.append(result)
        # Toolkit settings and Fontconfig are picked up by new processes. Avoid
        # reloading terminals on each shell start and interrupting an open editor.
        return {'fonts': results}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--state', type=Path, required=True)
    args = parser.parse_args()
    try:
        request = json.load(sys.stdin)
        validate(request)
        args.state.mkdir(parents=True, exist_ok=True, mode=0o700)
        # Both workers edit GTK, KDE and terminal configs. Use the SAME lock and
        # journal as palette sync so read/modify/write operations cannot overlap.
        with (args.state / 'lock').open('a') as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            result = SystemFonts(args.state).handle(request)
        print(json.dumps(result))
    except (OSError, ValueError, KeyError, TypeError, AttributeError, RuntimeError) as error:
        print(json.dumps({'error': str(error)}))
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
