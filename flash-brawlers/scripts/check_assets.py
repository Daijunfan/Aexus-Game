#!/usr/bin/env python3
"""Verify local resource digests and the fixed acquisition hashes."""
import argparse
import hashlib
import json
from pathlib import Path

root = Path(__file__).resolve().parents[1] / "OriginalPlayer"
manifest = root / "SHA256SUMS"

def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def run():
    parser = argparse.ArgumentParser()
    parser.add_argument("--write", action="store_true")
    options = parser.parse_args()
    for entry in json.loads((root / "catalog.json").read_text()):
        movie = root / "movies" / entry["id"]
        source = json.loads((movie / "source.json").read_text())
        data = movie / "original.swf"
        if data.stat().st_size != source["bytes"] or digest(data) != source["sha256"]:
            raise SystemExit(f"Original movie differs: {entry['id']}")
    files = sorted(p for p in root.rglob("*") if p.is_file() and p != manifest and p.name != ".DS_Store")
    lines = "".join(f"{digest(p)}  {p.relative_to(root).as_posix()}\n" for p in files)
    if options.write:
        manifest.write_text(lines)
    elif lines != manifest.read_text():
        raise SystemExit("Resource inventory or digest differs")
    print(f"{len(files)} verified resources")

if __name__ == "__main__":
    run()
