#!/usr/bin/env python3
"""Cliphist adapter, persistent pins, and pause-aware Wayland collection."""
from collections import OrderedDict
from contextlib import contextmanager
import fcntl
import hashlib
import json
import os
from pathlib import Path
import queue
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import threading
import time

CACHE_BYTES = 32 * 1024 * 1024


def command(args, data=None):
    result = subprocess.run(args, input=data, capture_output=True, timeout=15)
    if result.returncode:
        # Tool errors can contain clipboard data; report only the failed operation.
        raise RuntimeError(f'{Path(args[0]).name} {args[1] if len(args) > 1 else ""} failed.')
    return result.stdout


class Store:
    def __init__(self, directory=None):
        self.root = directory or Path(os.environ.get('XDG_STATE_HOME', str(Path.home() / '.local/state'))) / 'quickshell/clipboard'
        self.root.mkdir(parents=True, exist_ok=True, mode=0o700)
        self.payloads = self.root / 'pins'
        self.payloads.mkdir(exist_ok=True, mode=0o700)

    @contextmanager
    def locked(self):
        with os.fdopen(os.open(self.root / 'lock', os.O_CREAT | os.O_RDWR, 0o600), 'a') as handle:
            fcntl.flock(handle, fcntl.LOCK_EX)
            yield

    def read(self):
        path = self.root / 'state.json'
        if not path.exists():
            return dict(paused=False, pins=[])
        try:
            state = json.loads(path.read_text())
            if not isinstance(state['paused'], bool) or not isinstance(state['pins'], list):
                raise ValueError()
            if any(not isinstance(pin, str) or len(pin) != 64 or any(c not in '0123456789abcdef' for c in pin) for pin in state['pins']):
                raise ValueError()
            return state
        except (ValueError, KeyError, TypeError):
            raise RuntimeError('Could not read clipboard settings. Collection remains paused.') from None

    def write(self, state):
        self.atomic(self.root / 'state.json', json.dumps(state).encode())

    @staticmethod
    def atomic(path, data):
        fd, temporary = tempfile.mkstemp(dir=path.parent, prefix='.pending-')
        try:
            with os.fdopen(fd, 'wb') as handle:
                handle.write(data)
                handle.flush()
                os.fsync(handle.fileno())
            os.replace(temporary, path)
        finally:
            Path(temporary).unlink(missing_ok=True)

    def collect(self, stream):
        # Drain the pipe even while paused; never stage paused payloads on disk.
        data = stream.read(5_000_001)
        while stream.read(65536):
            pass
        with self.locked():
            if self.read()['paused'] or os.environ.get('CLIPBOARD_STATE') in ('sensitive', 'nil'):
                return
            if len(data) <= 5_000_000:
                command(['cliphist', 'store'], data)


class Backend:
    def __init__(self, store=None):
        self.store = store or Store()
        self.cache = OrderedDict()
        self.cache_size = 0
        self.metadata = {}
        self.signature = None
        self.recent = []
        self.preview_dir = tempfile.TemporaryDirectory(prefix='quickshell-clipboard-')
        missing = [name for name in ('cliphist', 'wl-copy', 'file') if not shutil.which(name)]
        if missing:
            raise RuntimeError('Install required clipboard tools: ' + ', '.join(missing))
        version = subprocess.run(['cliphist', 'version'], capture_output=True, text=True, timeout=5)
        fields = dict(line.split('\t', 1) for line in (version.stdout + version.stderr).splitlines() if '\t' in line)
        self.db = Path(fields.get('db-path', str(Path.home() / '.cache/cliphist/db')))

    def close(self):
        self.preview_dir.cleanup()

    def stamp(self):
        paths = [self.db, self.store.root / 'state.json']
        return tuple((p.stat().st_mtime_ns, p.stat().st_size, p.stat().st_ino) if p.exists() else None for p in paths)

    def history(self):
        if not self.db.exists():
            return []
        output = command(['cliphist', 'list']).decode('utf-8', errors='replace')
        rows = []
        for line in output.splitlines():
            identifier, separator, preview = line.partition('\t')
            if not separator or not identifier.isdecimal():
                continue
            rows.append(dict(key='history:' + identifier, preview=preview, pinned=False))
        return rows

    def load(self):
        with self.store.locked():
            stamp = self.stamp()
            if self.signature and self.signature[0] and stamp[0] and self.signature[0][2] != stamp[0][2]:
                self.metadata.clear()
                self.cache.clear()
                self.cache_size = 0
                for path in Path(self.preview_dir.name).iterdir():
                    path.unlink()
            self.recent = self.history()
            for row in self.recent:
                cached = self.metadata.get(row['key'])
                if cached and cached.get('sourcePreview') != row['preview']:
                    self.metadata.pop(row['key'])
                    self.cache_size -= len(self.cache.pop(row['key'], '').encode('utf-8'))
            state = self.store.read()
            self.signature = self.stamp()
        rows = [dict(key='pin:' + pin, preview='', pinned=True) for pin in state['pins']] + self.recent
        keys = {row['key'] for row in rows}
        for key in list(self.metadata):
            if key not in keys:
                metadata = self.metadata.pop(key)
                self.cache_size -= len(self.cache.pop(key, '').encode('utf-8'))
                if metadata.get('thumbnail') and not any(item.get('thumbnail') == metadata['thumbnail'] for item in self.metadata.values()):
                    Path(metadata['thumbnail']).unlink(missing_ok=True)
        return rows, state

    def payload(self, key):
        kind, _, identifier = key.partition(':')
        if kind == 'pin' and identifier in self.store.read()['pins']:
            return (self.store.payloads / identifier).read_bytes()
        if kind == 'history' and identifier.isdecimal():
            return command(['cliphist', 'decode'], identifier.encode())
        raise RuntimeError('Clipboard entry is no longer available.')

    def inspect(self, row):
        key = row['key']
        if key in self.cache:
            self.cache.move_to_end(key)
            return self.metadata[key], self.cache[key]
        data = self.payload(key)
        mime = command(['file', '--brief', '--mime-type', '-'], data).decode().strip()
        try:
            text = data.decode('utf-8') if b'\0' not in data else ''
        except UnicodeDecodeError:
            text = ''
        kind = 'image' if mime.startswith('image/') else 'text' if text else 'binary'
        digest = hashlib.sha256(data).hexdigest()
        metadata = dict(row, sourcePreview=row['preview'], digest=digest, kind=kind, mime=mime, thumbnail='', size=len(data))
        if kind == 'text':
            metadata['preview'] = ' '.join(text.split())[:200]
        elif kind == 'image':
            description = command(['file', '--brief', '-'], data).decode(errors='replace')
            dimensions = re.search(r'(\d+)\s*x\s*(\d+)', description)
            metadata['preview'] = mime + (' · ' + dimensions[1] + '×' + dimensions[2] if dimensions else '') + ' · ' + str(len(data)) + ' bytes'
        elif not metadata['preview']:
            metadata['preview'] = mime + ' · ' + str(len(data)) + ' bytes'
        normalized = text.casefold() if kind == 'text' else metadata['preview'].casefold() + ' ' + mime
        self.metadata[key] = metadata
        size = len(normalized.encode('utf-8'))
        while self.cache and self.cache_size + size > CACHE_BYTES:
            _, old = self.cache.popitem(last=False)
            self.cache_size -= len(old.encode('utf-8'))
        if size <= CACHE_BYTES:
            self.cache[key] = normalized
            self.cache_size += size
        return metadata, normalized

    def thumbnail(self, key):
        row = self.metadata.get(key)
        if not row or row['kind'] != 'image':
            return ''
        if not row['thumbnail'] or not Path(row['thumbnail']).exists():
            path = Path(self.preview_dir.name) / row['digest']
            Store.atomic(path, self.payload(key))
            row['thumbnail'] = str(path)
        return Path(row['thumbnail']).as_uri()

    def act(self, request):
        action = request['action']
        key = request.get('key', '')
        with self.store.locked():
            state = self.store.read()
            if action == 'pause':
                state['paused'] = bool(request['paused'])
                self.store.write(state)
            elif action == 'clear':
                if self.db.exists():
                    command(['cliphist', 'wipe'])
                self.metadata.clear()
                self.cache.clear()
                self.cache_size = 0
                for path in Path(self.preview_dir.name).iterdir():
                    path.unlink()
            elif action == 'copy':
                data = self.payload(key)
                mime = command(['file', '--brief', '--mime-type', '-'], data).decode().strip()
                # wl-copy serves the exact byte sequence in its own background process.
                command(['wl-copy', '--type', mime if mime.startswith('image/') else 'text/plain;charset=utf-8'], data)
            elif action == 'pin':
                data = self.payload(key)
                digest = hashlib.sha256(data).hexdigest()
                Store.atomic(self.store.payloads / digest, data)
                state['pins'] = [digest] + [pin for pin in state['pins'] if pin != digest]
                self.store.write(state)
            elif action == 'unpin':
                data = self.payload(key)
                digest = hashlib.sha256(data).hexdigest()
                # Publish a recent copy before dropping the durable pin.
                command(['cliphist', 'store'], data)
                state['pins'] = [pin for pin in state['pins'] if pin != digest]
                self.store.write(state)
                (self.store.payloads / digest).unlink(missing_ok=True)
            elif action == 'delete':
                if key.startswith('pin:'):
                    digest = key[4:]
                    if digest not in state['pins']:
                        raise RuntimeError('Pinned entry no longer exists.')
                    ids = []
                    for row in self.history():
                        if hashlib.sha256(self.payload(row['key'])).hexdigest() == digest:
                            ids.append(row['key'].split(':')[1])
                    if ids:
                        command(['cliphist', 'delete'], '\n'.join(ids).encode())
                    state['pins'].remove(digest)
                    self.store.write(state)
                    (self.store.payloads / digest).unlink(missing_ok=True)
                elif key.startswith('history:') and key[8:].isdecimal():
                    command(['cliphist', 'delete'], key[8:].encode())
                else:
                    raise RuntimeError('Invalid clipboard entry.')
            else:
                raise RuntimeError('Unknown clipboard operation.')


def emit(message):
    print(json.dumps(message), flush=True)


def worker():
    def terminate(signum, frame):
        raise SystemExit(0)
    signal.signal(signal.SIGTERM, terminate)
    requests = queue.Queue()

    def read_requests():
        for line in sys.stdin:
            try:
                requests.put(json.loads(line))
            except ValueError:
                emit(dict(type='error', error='Invalid clipboard request.'))
        requests.put(None)

    threading.Thread(target=read_requests, daemon=True).start()
    backend = Backend()
    search = None
    rows, matches, pinned_hashes = [], [], set()
    position = 0
    last_publish = 0

    def publish():
        visible = [row for row in matches if row['pinned'] or row.get('digest') not in pinned_hashes]
        emit(dict(type='results', id=search['id'], entries=visible, indexed=position, total=len(rows), complete=position >= len(rows)))

    try:
        emit(dict(type='ready', paused=backend.store.read()['paused']))
        while True:
            try:
                request = requests.get(timeout=0 if search and position < len(rows) else .1)
            except queue.Empty:
                if search and position < len(rows):
                    row = rows[position]
                    try:
                        metadata, text = backend.inspect(row)
                        if row['pinned']:
                            pinned_hashes.add(metadata['digest'])
                        selected = search.get('filter', 'all')
                        if (selected == 'all' or selected == metadata['kind'] or selected == 'pinned' and row['pinned']) and search.get('query', '').casefold() in text:
                            matches.append(metadata.copy())
                    except (OSError, RuntimeError, subprocess.SubprocessError):
                        # An external collector can evict an entry between list and decode.
                        pass
                    position += 1
                    if position == len(rows) or time.monotonic() - last_publish > .15:
                        publish()
                        last_publish = time.monotonic()
                continue
            if request is None:
                break
            try:
                action = request['action']
                if action == 'idle':
                    search = None
                    rows, matches = [], []
                    for path in Path(backend.preview_dir.name).iterdir():
                        path.unlink()
                    for metadata in backend.metadata.values():
                        metadata['thumbnail'] = ''
                elif action in ('search', 'check'):
                    if action == 'check' and backend.signature == backend.stamp():
                        continue
                    rows, state = backend.load()
                    emit(dict(type='state', paused=state['paused']))
                    search, matches, pinned_hashes, position = request, [], set(), 0
                    publish()
                elif action == 'thumbnail':
                    emit(dict(type='thumbnail', key=request['key'], url=backend.thumbnail(request['key'])))
                else:
                    backend.act(request)
                    emit(dict(type='state', paused=backend.store.read()['paused']))
                    emit(dict(type='done', action=action, id=request['id']))
            except (OSError, ValueError, KeyError, RuntimeError, subprocess.SubprocessError):
                emit(dict(type='error', id=request.get('id'), action=request.get('action'), error='Clipboard operation failed. Check installed tools and local storage, then retry.'))
    finally:
        backend.close()


def main():
    try:
        if sys.argv[1:] == ['collect']:
            Store().collect(sys.stdin.buffer)
        elif sys.argv[1:] == ['worker']:
            worker()
        else:
            raise RuntimeError('Usage: clipboard.py collect|worker')
    except (OSError, RuntimeError, subprocess.SubprocessError) as error:
        emit(dict(type='error', error=str(error)))
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
