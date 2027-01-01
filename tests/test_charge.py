import importlib.util
from pathlib import Path
import tempfile
import unittest

spec = importlib.util.spec_from_file_location("charge", Path(__file__).resolve().parents[1] / "quickshell/helpers/charge.py")
charge = importlib.util.module_from_spec(spec)
spec.loader.exec_module(charge)


class ChargeTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        charge.SYS = Path(tmp.name)

    def mock(self, path, value):
        node = charge.SYS / path
        node.parent.mkdir(parents=True, exist_ok=True)
        node.write_text(str(value))
        return node

    def test_yoga(self):
        node = self.mock("bus/platform/drivers/ideapad_acpi/VPC2004:00/conservation_mode", 0)
        self.assertEqual(charge.detect("auto"), ("lenovo", node))
        charge.update("lenovo", 0, 1)
        self.assertEqual(int(node.read_text()), 1)
        for old, new in [(0, 0), (1, 80)]:
            with self.assertRaises(ValueError):
                charge.update("lenovo", old, new)
        self.assertEqual(charge.detect("disabled"), ("none", None))

    def test_threshold(self):
        self.assertEqual(charge.detect("auto"), ("none", None))
        node = self.mock("class/power_supply/BAT0/charge_control_end_threshold", 100)
        charge.update("threshold", 100, 80)
        self.assertEqual(int(node.read_text()), 80)
        with self.assertRaises(ValueError):
            charge.update("threshold", 80, 101)
        self.mock("class/power_supply/BAT1/charge_control_end_threshold", 100)
        self.assertEqual(charge.detect("auto"), ("none", None))

    def test_telemetry(self):
        for key, value in dict(energy_full=67690000, energy_full_design=71000000,
                               cycle_count=49, voltage_now=12000000, current_now=2000000).items():
            self.mock("class/power_supply/BAT0/" + key, value)
        pack = charge.telemetry()["BAT0"]
        self.assertAlmostEqual(pack["health"], 95.338, places=3)
        self.assertEqual(pack["watts"], 24)
        self.assertEqual(pack["cycles"], 49)
