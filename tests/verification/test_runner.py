"""Check suite selection, failure reporting, and stopping behavior."""
import contextlib
import importlib.util
import io
from pathlib import Path
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location('verification', ROOT / 'tests/runners/run-tests.py')
runner = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(runner)


class RunnerTests(unittest.TestCase):
    def run_main(self, args, results):
        with patch.object(runner, 'run_command', side_effect=results) as execute:
            with contextlib.redirect_stdout(io.StringIO()) as output:
                code = runner.main(args)
            return code, execute.call_args_list, output.getvalue()

    def test_runs_checks_once_and_deduplicates_selection(self):
        code, calls, output = self.run_main(['settings', 'settings', 'audio'], [0, 0, 0])
        self.assertEqual(code, 0)
        self.assertEqual(len(calls), 3)
        self.assertIn('scripts/check.sh', calls[0].args[0][1])
        self.assertIn('PASS  settings', output)

    def test_failure_is_reported_and_other_suites_continue(self):
        code, calls, output = self.run_main(['audio', 'settings'], [0, 1, 0])
        self.assertEqual(code, 1)
        self.assertEqual(len(calls), 3)
        self.assertIn('FAIL  audio', output)
        self.assertIn('PASS  settings', output)

    def test_failed_checks_stop_before_features(self):
        code, calls, _ = self.run_main(['settings'], [1])
        self.assertEqual(code, 1)
        self.assertEqual(len(calls), 1)

    def test_default_excludes_live_suite(self):
        with patch.object(runner, 'suites', return_value={'audio': [['audio']], 'workspace-preview': [['live']]}):
            code, calls, _ = self.run_main([], [0, 0])
        self.assertEqual(code, 0)
        self.assertEqual(calls[1].args[0], ['audio'])

    def test_listing_does_not_execute(self):
        code, calls, output = self.run_main(['--list'], [])
        self.assertEqual(code, 0)
        self.assertFalse(calls)
        self.assertIn('display', output)
        self.assertIn('live Hyprland session', output)

    def test_unknown_suite_fails_before_execution(self):
        with patch.object(runner, 'run_command') as execute:
            with contextlib.redirect_stderr(io.StringIO()), self.assertRaises(SystemExit) as caught:
                runner.main(['missing-suite'])
        self.assertEqual(caught.exception.code, 2)
        execute.assert_not_called()


if __name__ == '__main__':
    unittest.main()
