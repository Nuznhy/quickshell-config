#!/usr/bin/env python3
"""Run repository checks and selected feature suites, or all isolated suites."""
import argparse
import math
import os
from pathlib import Path
import signal
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
LIVE_SUITES = {'workspace-preview'}
BACKEND_SUITES = {
    'battery': ('battery',),
    'calendar': ('calendar',),
    'display': ('display_mode', 'desktop_tv', 'display'),
    'keyboard': ('keyboard',),
    'system-info': ('system_info',),
    'verification': ('verification',),
}


def suites():
    result = {
        path.stem.removeprefix('test-'): [[sys.executable, str(path)]]
        for path in sorted((ROOT / 'tests/runners').glob('test-*.py'))
    }
    for name, directories in BACKEND_SUITES.items():
        result[name] = [[sys.executable, '-m', 'unittest', 'discover', '-s',
                         str(ROOT / 'tests' / directory), '-v'] for directory in directories]
    return result


def stop(process):
    try:
        os.killpg(process.pid, signal.SIGTERM)
        process.wait(timeout=5)
    except subprocess.TimeoutExpired:
        os.killpg(process.pid, signal.SIGKILL)
        process.wait()
    except ProcessLookupError:
        process.wait()


def run_command(command, timeout):
    process = subprocess.Popen(command, cwd=ROOT, start_new_session=True)
    try:
        return process.wait(timeout=timeout)
    except subprocess.TimeoutExpired:
        print(f'Timed out after {timeout:g}s', flush=True)
        stop(process)
        return 124
    except KeyboardInterrupt:
        stop(process)
        raise


def main(argv=None):
    available = suites()
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('suites', nargs='*', help='Suite names from --list; defaults to all isolated suites')
    parser.add_argument('--list', action='store_true', help='List suites without running checks')
    parser.add_argument('--all', action='store_true', help='Run all isolated suites')
    parser.add_argument('--fail-fast', action='store_true', help='Stop after the first failed suite')
    parser.add_argument('--timeout', type=float, default=600, help='Timeout per command in seconds (default: 600)')
    args = parser.parse_args(argv)
    if not math.isfinite(args.timeout) or args.timeout <= 0:
        parser.error('--timeout must be positive')
    unknown = sorted(set(args.suites) - available.keys())
    if unknown:
        parser.error('Unknown suites: ' + ', '.join(unknown) + '. Use --list.')
    if args.all and args.suites:
        parser.error('Choose --all or specific suites')
    if args.list:
        for name in sorted(available):
            print(name + (' (live Hyprland session; select explicitly)' if name in LIVE_SUITES else ''))
        return 0
    selected = list(dict.fromkeys(args.suites)) if args.suites else sorted(available.keys() - LIVE_SUITES)
    jobs = [('checks', [['bash', str(ROOT / 'scripts/check.sh')]])]
    jobs.extend((name, available[name]) for name in selected)
    results = []
    try:
        for name, commands in jobs:
            print(f'\nRunning {name}', flush=True)
            started = time.monotonic()
            code = 0
            for command in commands:
                try:
                    code = run_command(command, args.timeout)
                except OSError as error:
                    print(f'Could not start suite: {error}', flush=True)
                    code = 127
                if code:
                    break
            results.append((name, code, time.monotonic() - started))
            if code and (args.fail_fast or name == 'checks'):
                break
    except KeyboardInterrupt:
        print('\nVerification interrupted.', flush=True)
        return 130
    print('\nVerification results:', flush=True)
    for name, code, elapsed in results:
        print(f'{"PASS" if code == 0 else "FAIL"}  {name} ({elapsed:.1f}s)')
    return int(any(code for _, code, _ in results))


if __name__ == '__main__':
    sys.exit(main())
