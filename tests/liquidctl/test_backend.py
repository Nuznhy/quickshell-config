"""Hardware-free checks for liquidctl selection, reads, and writes."""
import importlib.util
import json
from pathlib import Path
import subprocess
import unittest
from unittest.mock import patch

SPEC = importlib.util.spec_from_file_location('cooler', Path(__file__).resolve().parents[2] / 'scripts/liquidctl/cooler.py')
cooler = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(cooler)
KRAKEN = dict(vendor_id=0x1E71, product_id=0x300E, serial_number='cooler-1',
              description='NZXT Kraken 2023', bus='hid', address='/dev/hidraw11')
AURA = dict(vendor_id=0xB05, product_id=0x1939, serial_number='leds',
            description='ASUS Aura', bus='hid', address='/dev/hidraw4')
STATUS = [dict(key='Liquid temperature', value=36.5, unit='°C'),
          dict(key='Pump duty', value=72.94, unit='%')]


class BackendTests(unittest.TestCase):
    @patch.object(cooler, 'command')
    def test_status_skips_discovery(self, command):
        command.return_value = [dict(status=STATUS)]
        result = cooler.status(cooler.identity(KRAKEN))
        self.assertEqual(result['readings'], STATUS)
        self.assertEqual(result['error'], '')
        self.assertEqual(command.call_count, 1)
        self.assertEqual(command.call_args.args[0][-2:], ['status', '--json'])

    @patch.object(cooler, 'command')
    def test_status_rejects_invalid_identity(self, command):
        for identity in ['{}', '[1]', 'null', '[1,2,"serial",null]', '[1,2,"address","hid",""]', 'invalid']:
            with self.subTest(identity=identity):
                self.assertTrue(cooler.status(identity)['error'])
        command.assert_not_called()

    @patch.object(cooler, 'command')
    def test_default_selects_cooler_and_retains_generic_devices(self, command):
        command.side_effect = [[AURA, KRAKEN], [dict(status=STATUS)]]
        result = cooler.snapshot('')
        self.assertEqual(result['selectedId'], cooler.identity(KRAKEN))
        self.assertEqual(result['readings'], STATUS)
        self.assertEqual(len(result['devices']), 2)
        self.assertEqual(result['devices'][0]['channels'], [])
        self.assertEqual(command.call_args.args[0], ['--vendor', '0x1e71', '--product', '0x300e', '--serial', 'cooler-1', 'status', '--json'])

    @patch.object(cooler, 'command')
    def test_disconnect_does_not_select_replacement(self, command):
        command.return_value = [dict(KRAKEN, serial_number='replacement')]
        result = cooler.snapshot(cooler.identity(KRAKEN))
        self.assertIn('disconnected', result['error'])
        self.assertEqual(result['readings'], [])
        self.assertEqual(result['selectedId'], cooler.identity(KRAKEN))
        self.assertEqual(command.call_count, 1)

    @patch.object(cooler, 'command')
    def test_empty_discovery(self, command):
        command.return_value = []
        self.assertEqual(cooler.snapshot(''), dict(devices=[], selectedId='', readings=[], error=''))

    @patch.object(cooler, 'command')
    def test_write_resolves_serial_not_index(self, command):
        command.side_effect = [[AURA, dict(KRAKEN, address='/dev/hidraw99')], None]
        cooler.set_speed(cooler.identity(KRAKEN), 'pump', 65)
        self.assertEqual(command.call_args.args[0], ['--vendor', '0x1e71', '--product', '0x300e', '--serial', 'cooler-1', 'set', 'pump', 'speed', '65'])
        self.assertFalse(command.call_args.kwargs['structured'])

    @patch.object(cooler, 'command')
    def test_write_validation(self, command):
        command.return_value = [KRAKEN]
        for channel, duty in [('pump', 0), ('pump', 101), ('fan', -1), ('pump', 50.5), ('pump', True), ('lights', 60)]:
            with self.subTest(channel=channel, duty=duty), self.assertRaises(ValueError):
                cooler.set_speed(cooler.identity(KRAKEN), channel, duty)
        self.assertTrue(all(call.args[0] == ['list', '--json'] for call in command.call_args_list))
        command.return_value = [AURA]
        with self.assertRaisesRegex(ValueError, 'not supported'):
            cooler.set_speed(cooler.identity(AURA), 'fan', 60)

    @patch.object(cooler, 'command')
    def test_ambiguous_and_disconnected_writes(self, command):
        for devices, error in [([KRAKEN, KRAKEN], 'ambiguous'), ([], 'disconnected')]:
            command.return_value = devices
            with self.assertRaisesRegex(ValueError, error):
                cooler.set_speed(cooler.identity(KRAKEN), 'pump', 70)
        self.assertEqual(command.call_count, 2)

    def test_capabilities_and_bus_fallback(self):
        device = dict(KRAKEN, serial_number=None)
        self.assertEqual(cooler.selector(device)[-4:], ['--bus', 'hid', '--address', '/dev/hidraw11'])
        self.assertNotEqual(cooler.identity(device), cooler.identity(dict(device, address='/dev/hidraw12')))
        self.assertEqual([c['id'] for c in cooler.channels(dict(KRAKEN, product_id=0x2007))], ['pump'])
        self.assertEqual(cooler.channels(dict(KRAKEN, product_id=0x300C)), [])
        with self.assertRaisesRegex(ValueError, 'no unique'):
            cooler.selector(dict(device, address=None))

    @patch.object(cooler, 'command')
    def test_partial_discovery_and_status_errors(self, command):
        command.side_effect = [[KRAKEN], ValueError('Device access denied')]
        result = cooler.snapshot('')
        self.assertEqual(len(result['devices']), 1)
        self.assertEqual(result['readings'], [])
        self.assertIn('access denied', result['error'])

    @patch.object(cooler.subprocess, 'run')
    def test_command_failures(self, run):
        for output in ['not json', '{}', '[null]']:
            run.return_value = subprocess.CompletedProcess([], 0, output, '')
            with self.assertRaisesRegex(ValueError, 'Invalid JSON'):
                cooler.command(['list', '--json'])
        run.return_value = subprocess.CompletedProcess([], 1, '', 'insufficient permissions')
        with self.assertRaisesRegex(ValueError, 'udev'):
            cooler.command(['status'])
        run.side_effect = subprocess.TimeoutExpired('liquidctl', 8)
        with self.assertRaisesRegex(ValueError, 'timed out'):
            cooler.command(['status'])
        run.side_effect = FileNotFoundError('liquidctl')
        with self.assertRaisesRegex(ValueError, 'Could not run'):
            cooler.command(['status'])

    @patch.object(cooler, 'command')
    def test_invalid_sensors(self, command):
        for response in [[], [{}, {}], [dict(status=[dict(key='Temp', unit='°C', value=float('nan'))])]]:
            command.return_value = response
            with self.assertRaises(ValueError):
                cooler.readings(KRAKEN)

    @patch.object(cooler.shutil, 'which', return_value=None)
    @patch('builtins.print')
    @patch('sys.argv', ['cooler.py', 'probe'])
    def test_missing_installation(self, output, which):
        cooler.main()
        result = json.loads(output.call_args.args[0])
        self.assertFalse(result['installed'])
        self.assertIn('Install liquidctl', result['error'])

    @patch.object(cooler, 'command')
    def test_failed_write_propagates(self, command):
        command.side_effect = [[KRAKEN], ValueError('Write failed')]
        with self.assertRaisesRegex(ValueError, 'Write failed'):
            cooler.set_speed(cooler.identity(KRAKEN), 'fan', 50)


if __name__ == '__main__':
    unittest.main()
