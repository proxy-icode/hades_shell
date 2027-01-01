"""Run with python -m unittest discover -s tests. Never touch the live clipboard."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

HELPER = Path(__file__).resolve().parents[1] / "quickshell/helpers/clipboard.py"


class ClipboardTests(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        self.env = {"HOME": folder.name, "PATH": folder.name}
        # Keep real clipboard programs outside PATH while allowing the preview limiter.
        (self.root / "head").symlink_to(shutil.which("head"))
        self.copied = self.root / "result"

    def stub(self, name, script):
        file = self.root / name
        file.write_text("#!/bin/sh\n" + script)
        file.chmod(0o700)

    def call(self, *args):
        return subprocess.run([sys.executable, HELPER, *args], env=self.env,
                              capture_output=True, timeout=10)

    def test_missing_disabled_empty_and_database_failure(self):
        self.assertEqual(self.call("list").returncode, 11)
        self.env["HADES_CLIPBOARD_HISTORY"] = "0"
        self.assertEqual(self.call("list").returncode, 10)
        self.env["HADES_CLIPBOARD_HISTORY"] = "1"
        self.stub("cliphist", 'echo "opening db: please store something first" >&2; exit 1')
        self.assertEqual(self.call("list").returncode, 0)
        self.stub("cliphist", "echo confidential >&2; exit 1")
        result = self.call("list")
        self.assertEqual(result.returncode, 12)
        self.assertEqual(result.stderr, b"")

    def test_preview_limit(self):
        self.stub("cliphist", 'i=1; while [ "$i" -le 80 ]; do echo "$i\tpreview"; i=$((i+1)); done')
        result = self.call("list")
        self.assertEqual(result.returncode, 0)
        self.assertEqual(result.stdout.splitlines(), [f"{i}\tpreview".encode() for i in range(1, 41)])

    def test_delete_and_confirmation(self):
        self.stub("cliphist", """case "$1" in
        delete) read id; echo "$id" > "$HOME/result";;
        wipe) echo cleared > "$HOME/result";;
        list) echo "2    remaining";;
        esac""")
        self.assertNotEqual(self.call("wipe").returncode, 0)
        self.assertNotEqual(self.call("delete", "-1").returncode, 0)
        self.assertFalse(self.copied.exists())
        self.assertEqual(self.call("delete", "42").returncode, 0)
        self.assertEqual(self.copied.read_text().strip(), "42")
        self.assertEqual(self.call("wipe", "confirmed").returncode, 0)
        self.assertEqual(self.copied.read_text().strip(), "cleared")

    def test_copy_requires_complete_decode(self):
        self.stub("wl-copy", '/usr/bin/cat > "$HOME/result"')
        self.stub("cliphist", "echo incomplete; exit 1")
        self.assertEqual(self.call("copy", "7").returncode, 13)
        self.assertFalse(self.copied.exists())
        self.stub("cliphist", r"""printf 'a\000b\n'""")
        self.assertEqual(self.call("copy", "7").returncode, 0)
        self.assertEqual(self.copied.read_bytes(), b"a\x00b\n")
        self.stub("wl-copy", "exit 1")
        self.assertEqual(self.call("copy", "7").returncode, 14)


if __name__ == "__main__":
    unittest.main()
