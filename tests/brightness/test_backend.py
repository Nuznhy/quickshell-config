import contextlib
import io
import json
import importlib.util
from pathlib import Path
import tempfile
import unittest
from unittest.mock import call, patch

spec = importlib.util.spec_from_file_location('brightness', Path(__file__).resolve().parents[2] / 'scripts/brightness/brightness.py')
brightness = importlib.util.module_from_spec(spec)
spec.loader.exec_module(brightness)


class BrightnessTests(unittest.TestCase):
    def test_discovers_arbitrary_buses_and_unsupported_monitors(self):
        result = brightness.parse_displays('''Display 1
   I2C bus: /dev/i2c-24
   DRM connector: card2-DP-3
   Monitor: ABC:Portable:123
Invalid display
   I2C bus: /dev/i2c-31
   Monitor: XYZ:TV:
''')
        self.assertEqual([item['id'] for item in result], ['ddc:24', 'ddc:31'])
        self.assertEqual(result[0]['connection'], 'DP-3')
        self.assertFalse(result[1]['supported'])

    def test_scaled_ddc_write_and_unsupported_value(self):
        with patch.object(brightness, 'command', side_effect=['VCP 10 C 80 250', '']) as command:
            brightness.set_level('ddc:24', 60)
            self.assertEqual(command.call_args.args[0], ['ddcutil', '--bus', '24', 'setvcp', '10', '150'])
        with self.assertRaises(RuntimeError):
            brightness.parse_level('VCP 10 ERR')
        with self.assertRaises(ValueError):
            brightness.set_level('ddc:24', 101)

    def test_builtin_discovery_missing_ddc_and_minimum(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            device = root / 'vendor_panel'
            device.mkdir()
            (device / 'max_brightness').write_text('200')
            (device / 'brightness').write_text('50')
            with patch.object(brightness, 'BACKLIGHT', root), patch.object(brightness.shutil, 'which', side_effect=lambda name: '/bin/brightnessctl' if name == 'brightnessctl' else None):
                result = brightness.discover()
                self.assertEqual(result['displays'][0]['value'], 25)
                self.assertEqual(result['displays'][0]['id'], 'backlight:vendor_panel')
                self.assertIn('ddcutil', result['error'])
                with patch.object(brightness, 'command') as command:
                    brightness.set_level('backlight:vendor_panel', 0)
                    self.assertEqual(command.call_args.args[0][-1], '1')
                with self.assertRaises(ValueError):
                    brightness.set_level('backlight:../outside', 50)

    def test_verification_failure_accepts_settled_or_rounded_value_without_rewriting(self):
        for message in ('Verification failed for feature 10', 'try errors: DDCRC_VERIFY'):
            for current in (149, 150, 151):
                with self.subTest(message=message, current=current):
                    with patch.object(brightness, 'ddc_level', side_effect=[(80, 250), (current, 250)]) as read:
                        with patch.object(brightness, 'command', side_effect=RuntimeError(message)) as command:
                            with patch.object(brightness.time, 'sleep') as sleep:
                                brightness.set_level('ddc:24', 60)
                    command.assert_called_once_with(['ddcutil', '--bus', '24', 'setvcp', '10', '150'])
                    self.assertEqual(read.call_args_list, [call('24'), call('24', timeout=3)])
                    sleep.assert_called_once_with(.3)

    def test_verification_failure_reports_monitor_refusing_or_clamping_brightness(self):
        for previous, current, maximum in ((40, 40, 100), (40, 55, 100), (59, 59, 100), (80, 150, 200)):
            with self.subTest(previous=previous, current=current, maximum=maximum):
                with patch.object(brightness, 'ddc_level', side_effect=[(previous, 100), (current, maximum)]):
                    with patch.object(brightness, 'command', side_effect=RuntimeError('DDCRC_VERIFY')) as command:
                        with patch.object(brightness.time, 'sleep'):
                            with self.assertRaisesRegex(RuntimeError, f'requested 60%, reported {round(current * 100 / maximum)}%'):
                                brightness.set_level('ddc:24', 60)
                command.assert_called_once()

    def test_verification_failure_with_unavailable_readback_stays_failed(self):
        with patch.object(brightness, 'ddc_level', side_effect=[(40, 100), RuntimeError('Monitor disconnected')]):
            with patch.object(brightness, 'command', side_effect=RuntimeError('DDCRC_VERIFY')):
                with patch.object(brightness.time, 'sleep'):
                    with self.assertRaisesRegex(RuntimeError, 'readback unavailable: Monitor disconnected'):
                        brightness.set_level('ddc:24', 60)

    def test_other_write_failures_are_not_retried(self):
        with patch.object(brightness, 'ddc_level', return_value=(40, 100)) as read:
            with patch.object(brightness, 'command', side_effect=RuntimeError('Permission denied')):
                with patch.object(brightness.time, 'sleep') as sleep:
                    with self.assertRaisesRegex(RuntimeError, 'Permission denied'):
                        brightness.set_level('ddc:24', 60)
        read.assert_called_once_with('24')
        sleep.assert_not_called()

    def test_value_checks_do_not_discover_or_change_capabilities(self):
        with patch.object(brightness, 'ddc_level', return_value=(75, 150)), patch.object(brightness, 'discover') as discover:
            result = brightness.read_levels(['ddc:24'])
            self.assertEqual(result, {'levels': [{'id': 'ddc:24', 'value': 50}]})
            discover.assert_not_called()
        with patch.object(brightness, 'ddc_level', side_effect=RuntimeError('temporarily busy')):
            result = brightness.read_levels(['ddc:24'])
            self.assertEqual(result, {'levels': [{'id': 'ddc:24', 'error': 'temporarily busy'}]})
        result = brightness.read_levels(['backlight:../outside'])
        self.assertIn('error', result['levels'][0])

    def test_one_monitor_failure_does_not_hide_other_controls(self):
        display = dict(id='ddc:44', supported=True, value=0)
        with patch.object(brightness, 'ddc_level', side_effect=RuntimeError('Disconnected')):
            result = brightness.read_display(display)
        self.assertFalse(result['supported'])
        self.assertEqual(result['error'], 'Disconnected')


    def test_background_reads_have_short_timeout(self):
        with patch.object(brightness, 'command', return_value='VCP 10 C 30 100') as command:
            self.assertEqual(brightness.read_levels(['ddc:2'], timeout=3)['levels'][0]['value'], 30)
            self.assertEqual(command.call_args.kwargs['timeout'], 3)

    def test_watcher_emits_initial_changes_and_removal_only(self):
        first = dict(id='backlight:test', value=20)
        second = dict(id='backlight:test', value=30)
        states = [dict(displays=[first]), dict(displays=[first]), dict(displays=[second]), dict(displays=[])]
        output = io.StringIO()
        with patch.object(brightness, 'backlights', side_effect=states), patch.object(brightness.time, 'sleep') as sleep:
            with contextlib.redirect_stdout(output):
                brightness.watch_backlights()
        self.assertEqual([json.loads(line)['backlights'] for line in output.getvalue().splitlines()],
                         [[first], [second], []])
        self.assertEqual(sleep.call_count, 3)
        sleep.assert_called_with(.25)


    def test_watcher_survives_temporary_read_failure(self):
        states = [dict(displays=[], error='temporary read failure'), dict(displays=[])]
        output = io.StringIO()
        with patch.object(brightness, 'backlights', side_effect=states), patch.object(brightness.time, 'sleep') as sleep:
            with contextlib.redirect_stdout(output):
                brightness.watch_backlights()
        self.assertEqual(len(output.getvalue().splitlines()), 2)
        sleep.assert_called_once_with(.25)


if __name__ == '__main__':
    unittest.main()
