"""Optional dependencies are reported without running or importing their code."""
import importlib.util
from pathlib import Path
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location('dependencies', ROOT / 'scripts/diagnostics/dependencies.py')
dependencies = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(dependencies)


class DependencyTests(unittest.TestCase):
    def test_missing_tools_are_individual_results(self):
        with patch.object(dependencies.shutil, 'which', side_effect=lambda name: '/bin/nmcli' if name == 'nmcli' else None):
            with patch.object(dependencies.importlib.util, 'find_spec', return_value=None):
                rows = {row['name']: row for row in dependencies.snapshot()['dependencies']}
        self.assertTrue(rows['nmcli']['available'])
        self.assertFalse(rows['hyprsunset']['available'])
        self.assertFalse(rows['icalendar']['available'])
        self.assertEqual(rows['nmcli']['feature'], 'Network')

    def test_module_lookup_failure_keeps_other_results(self):
        with patch.object(dependencies.shutil, 'which', return_value=None):
            with patch.object(dependencies.importlib.util, 'find_spec', side_effect=ImportError('missing')):
                rows = dependencies.snapshot()['dependencies']
        self.assertEqual(len(rows), len(dependencies.COMMANDS) + len(dependencies.MODULES))
        self.assertTrue(all(not row['available'] for row in rows))


if __name__ == '__main__':
    unittest.main()
