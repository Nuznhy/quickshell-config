"""Read-only lock cards: escaping and player choice."""
import importlib.util
from pathlib import Path
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location('lock_status', Path(__file__).resolve().parents[2] / 'scripts/power/hyprlock-status.py')
status = importlib.util.module_from_spec(spec)
spec.loader.exec_module(status)


class LockStatusTests(unittest.TestCase):
    def test_media_priority_and_markup(self):
        paused = {'PlaybackStatus': 'Paused', 'Metadata': {'xesam:title': 'Old'}}
        playing = {'PlaybackStatus': 'Playing', 'Metadata': {
            'xesam:title': '<b>Track</b>\nnext', 'xesam:artist': ['A & B']}}
        label = status.media_label([paused, playing])
        self.assertIn('NOW PLAYING', label)
        self.assertIn('&lt;b&gt;Track&lt;/b&gt; next', label)
        self.assertIn('A &amp; B', label)
        self.assertEqual(len(label.splitlines()), 3)
        self.assertIn('PAUSED', status.media_label([paused]))
        self.assertIn('Nothing playing', status.media_label([{'PlaybackStatus': 'Stopped'}]))

    def test_disappearing_player(self):
        with patch.object(status, 'bus_call', side_effect=[
                ['org.mpris.MediaPlayer2.a', 'org.mpris.MediaPlayer2.b'], OSError(),
                {'PlaybackStatus': {'type': 's', 'data': 'Playing'},
                 'Metadata': {'type': 'a{sv}', 'data': {'xesam:title': {'type': 's', 'data': 'Live'}}}}]):
            self.assertIn('Live', status.media_status())

    def test_long_and_control_text(self):
        self.assertEqual(status.safe_text('x' * 100), 'x' * 31 + '…')
        self.assertEqual(status.safe_text('界' * 100), '界' * 15 + '…')
        self.assertEqual(status.safe_text('A\u202eB\x00C'), 'ABC')
