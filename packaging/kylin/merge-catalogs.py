#!/usr/bin/env python3
"""Apply this edition's translation rows to a checkout of the pinned catalogs."""

from pathlib import Path
import sys


def entries(text):
    return {tuple(line.split("\t", 2)[:2]) for line in text.splitlines()
            if line and not line.startswith("#") and line.count("\t") == 2}


catalog_dir = Path(sys.argv[1]).resolve() / "locales"
for overlay in sorted(Path(__file__).with_name("locales").glob("*.tsv")):
    catalog = catalog_dir / overlay.stem / "pdfcraft.tsv"
    existing = catalog.read_text(encoding="utf-8")
    seen = entries(existing)
    missing = [line for line in overlay.read_text(encoding="utf-8").splitlines()
               if line and not line.startswith("#") and tuple(line.split("\t", 2)[:2]) not in seen]
    if missing:
        addition = "\n# Additional Kylin translations\n" + "\n".join(missing) + "\n"
        catalog.write_text(existing.rstrip("\n") + "\n" + addition, encoding="utf-8")
