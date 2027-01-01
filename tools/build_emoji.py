"""Build offline catalogue from Unicode emoji-test.txt and CLDR English annotations."""
from pathlib import Path
import hashlib
import json
import re
import sys

root = Path(__file__).resolve().parents[1]
test, annotations = map(Path, sys.argv[1:])
names = json.loads(annotations.read_text())["annotations"]["annotations"]
aliases = json.loads((root / "tools/emoji-aliases.json").read_text())
source = test.read_text()
version = re.search(r"^# Version: (.+)$", source, re.M)[1]
groups = []
items = []
for line in source.splitlines():
    if line.startswith("# group: "):
        group = line[9:]
    elif line.startswith("# subgroup: "):
        subgroup = line[12:]
    elif "; fully-qualified" in line:
        points, desc = line.split(";", 1)
        glyph = "".join(chr(int(p, 16)) for p in points.split())
        name = desc.split("# ", 1)[1].split(" ", 2)[2]
        if group not in groups:
            groups.append(group)
        simple = re.sub("[\ufe0f\U0001f3fb-\U0001f3ff]", "", glyph)
        keywords = names.get(simple, {}).get("default", [])
        terms = " ".join([subgroup, *keywords, aliases.get(glyph, "")])
        items.append([glyph, name, groups.index(group), terms.lower()])

if len(items) != int(re.search(r"^# fully-qualified\s*:\s*(\d+)", source, re.M)[1]):
    raise ValueError("Incomplete emoji data")
catalog = dict(version=version, groups=groups, items=items,
               sha256=[hashlib.sha256(f.read_bytes()).hexdigest() for f in (test, annotations)])
(root / "quickshell/data/emoji.json").write_text(
    json.dumps(catalog, ensure_ascii=False, separators=(",", ":")) + "\n")
print(version, groups, len(items))
