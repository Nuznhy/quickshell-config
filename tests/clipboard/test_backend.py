import base64
import importlib.util
import io
import json
import os
from pathlib import Path
import subprocess
import tempfile
import threading
import time
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location('clipboard', ROOT / 'scripts/clipboard/clipboard.py')
clipboard = importlib.util.module_from_spec(spec)
spec.loader.exec_module(clipboard)
PNG = base64.b64decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AAAAMBAQDJ/pLvAAAAAElFTkSuQmCC')


class ClipboardTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.base = Path(self.temp.name)
        self.environment = patch.dict(os.environ, {'XDG_CACHE_HOME': str(self.base / 'cache'),
            'XDG_CONFIG_HOME': str(self.base / 'config'), 'XDG_STATE_HOME': str(self.base / 'state'),
            'CLIPHIST_DB_PATH': str(self.base / 'db'), 'CLIPBOARD_STATE': 'data'})
        self.environment.start()
        self.store = clipboard.Store()
        self.backend = clipboard.Backend(self.store)

    def tearDown(self):
        self.backend.close()
        self.environment.stop()
        self.temp.cleanup()

    def add(self, data):
        self.store.collect(io.BytesIO(data))
        return self.backend.history()[0]

    def test_text_and_image_roundtrip_and_full_search(self):
        text = ('  Привіт\n' + 'x' * 250 + '\nneedle-after-preview\t\n').encode()
        row = self.add(text)
        self.assertEqual(self.backend.payload(row['key']), text)
        metadata, searchable = self.backend.inspect(row)
        self.assertIn('needle-after-preview', searchable)
        self.assertNotIn('needle-after-preview', metadata['preview'])
        image = self.add(PNG)
        meta, _ = self.backend.inspect(image)
        self.assertEqual(meta['kind'], 'image')
        url = self.backend.thumbnail(image['key'])
        self.assertTrue(url.startswith('file:'))
        self.assertEqual(self.backend.payload(image['key']), PNG)
        self.assertIn('1×1', meta['preview'])
        # Copy uses stdin, preserving bytes including trailing whitespace.
        original = clipboard.command
        captured = []
        def command(args, data=None):
            if args[0] == 'wl-copy':
                captured.append((args, data))
                return b''
            return original(args, data)
        with patch.object(clipboard, 'command', side_effect=command):
            self.backend.act(dict(action='copy', key=row['key']))
            self.backend.act(dict(action='copy', key=image['key']))
        self.assertEqual(captured[0][1], text)
        self.assertEqual(captured[1][1], PNG)
        self.assertEqual(captured[1][0][-1], 'image/png')

    def test_pins_survive_eviction_clear_and_restart(self):
        row = self.add(b'persistent pin')
        self.backend.act(dict(action='pin', key=row['key']))
        pin = self.store.read()['pins'][0]
        self.backend.act(dict(action='clear'))
        self.assertEqual(self.backend.history(), [])
        self.backend.close()
        self.backend = clipboard.Backend()
        self.assertEqual(self.backend.payload('pin:' + pin), b'persistent pin')
        self.backend.act(dict(action='unpin', key='pin:' + pin))
        self.assertEqual(self.store.read()['pins'], [])
        self.assertEqual(self.backend.payload(self.backend.history()[0]['key']), b'persistent pin')

    def test_delete_pin_removes_matching_recent_content(self):
        row = self.add(b'remove me')
        self.backend.act(dict(action='pin', key=row['key']))
        pin = self.store.read()['pins'][0]
        self.backend.act(dict(action='delete', key='pin:' + pin))
        self.assertEqual(self.backend.history(), [])
        self.assertEqual(self.store.read()['pins'], [])
        self.assertFalse((self.store.payloads / pin).exists())

    def test_pause_persists_and_resumes_without_replay(self):
        self.add(b'before pause')
        self.backend.act(dict(action='pause', paused=True))
        self.store.collect(io.BytesIO(b'not retained'))
        restarted = clipboard.Store()
        self.assertTrue(restarted.read()['paused'])
        self.assertEqual(len(self.backend.history()), 1)
        self.backend.act(dict(action='pause', paused=False))
        self.assertEqual(len(self.backend.history()), 1)
        self.add(b'after resume')
        self.assertEqual(len(self.backend.history()), 2)

    def test_sensitive_and_invalid_state_fail_closed(self):
        with patch.dict(os.environ, CLIPBOARD_STATE='sensitive'):
            self.store.collect(io.BytesIO(b'secret'))
        self.assertEqual(self.backend.history(), [])
        (self.store.root / 'state.json').write_text('bad settings')
        with self.assertRaises(RuntimeError):
            self.store.collect(io.BytesIO(b'never store'))
        self.assertEqual(self.backend.history(), [])

    def test_evicted_entry_and_private_files(self):
        row = self.add(b'entry')
        self.backend.act(dict(action='delete', key=row['key']))
        with self.assertRaises(RuntimeError):
            self.backend.payload(row['key'])
        self.backend.act(dict(action='pause', paused=True))
        self.assertEqual((self.store.root / 'state.json').stat().st_mode & 0o777, 0o600)

    def test_bounded_index(self):
        with patch.object(clipboard, 'CACHE_BYTES', 40):
            for i in range(5):
                self.backend.inspect(self.add(('sample text ' + str(i)).encode()))
            self.assertLessEqual(self.backend.cache_size, 40)


    def test_pause_waits_for_inflight_store_and_blocks_later_copies(self):
        entered, release, paused = threading.Event(), threading.Event(), threading.Event()
        original = clipboard.command
        def slow_store(args, data=None):
            if args == ['cliphist', 'store']:
                entered.set()
                self.assertTrue(release.wait(3))
            return original(args, data)
        def pause():
            self.backend.act(dict(action='pause', paused=True))
            paused.set()
        with patch.object(clipboard, 'command', side_effect=slow_store):
            collector = threading.Thread(target=self.store.collect, args=(io.BytesIO(b'inflight'),))
            collector.start()
            self.assertTrue(entered.wait(3))
            pauser = threading.Thread(target=pause)
            pauser.start()
            self.assertFalse(paused.wait(.05))
            release.set()
            collector.join(3)
            pauser.join(3)
        self.assertTrue(paused.is_set())
        self.store.collect(io.BytesIO(b'after acknowledgement'))
        self.assertEqual(len(self.backend.history()), 1)


if __name__ == '__main__':
    unittest.main()
