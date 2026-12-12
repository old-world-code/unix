"""Each named source anchor belongs in both ports and in the listing."""
from pathlib import Path
import re


def sources(directory, extension):
    return {path.stem: path for path in Path(directory).glob(f"*.{extension}")}


def anchors(path):
    return set(re.findall(r"\b([a-z][a-z0-9]*\.s):\s*(\.?[a-z][a-z0-9_]*)\b", path.read_text()))


c = sources("unix-in-c", "c")
x86 = sources("unix-in-x86", "S")
if c.keys() != x86.keys():
    raise SystemExit(f"Unpaired source files: {sorted(c.keys() ^ x86.keys())}")

original = {}
for stem in sorted(c):
    c_labels = anchors(c[stem])
    x86_labels = anchors(x86[stem])
    if c_labels != x86_labels:
        raise SystemExit(f"Unpaired labels in {stem}: {sorted(c_labels ^ x86_labels)}")
    for file, label in sorted(c_labels):
        if file not in original:
            original[file] = Path("pdp7", file).read_text()
        definition = rf"^[ \t]*(?:[.a-zA-Z0-9_]+:[ \t]*)*{re.escape(label)}:"
        if not re.search(definition, original[file], re.MULTILINE):
            raise SystemExit(f"PDP-7 definition missing: {file}:{label}")

print(f"PDP-7 source anchors match across {len(c)} pairs")
