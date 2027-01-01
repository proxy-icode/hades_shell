import runpy
import unittest
from pathlib import Path
from unittest.mock import patch

helper = runpy.run_path(str(Path(__file__).resolve().parents[1] / "quickshell/helpers/brightness.py"))


class BrightnessTests(unittest.TestCase):
    def test_steps_stay_in_range(self):
        target = helper["target"]
        for current in range(2, 401):
            self.assertTrue(2 <= target("down", current, 400) <= current)
            self.assertTrue(current <= target("up", current, 400) <= 400)
        self.assertEqual(target("50", 400, 400), 200)

    def test_invalid_requests_never_run_commands(self):
        with patch("subprocess.run") as run:
            for value in ("", "0", "101", "-5", "other"):
                with self.assertRaises(SystemExit):
                    helper["main"](value)
            run.assert_not_called()
