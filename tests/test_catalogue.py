import json
from pathlib import Path
import unittest


class EmojiCatalogue(unittest.TestCase):
    def test_all_fully_qualified_sequences(self):
        path = Path(__file__).resolve().parents[1] / "quickshell/data/emoji.json"
        data = json.loads(path.read_text())
        self.assertEqual(data["version"], "18.0")
        self.assertEqual(len(data["items"]), 3963)
        glyphs = {row[0] for row in data["items"]}
        self.assertEqual(len(glyphs), len(data["items"]))
        self.assertTrue({"🏳️‍🌈", "🧑🏽‍💻", "🇬🇧", "👨‍👩‍👧‍👦", "1️⃣"} <= glyphs)
        self.assertEqual({row[2] for row in data["items"]}, set(range(9)))
