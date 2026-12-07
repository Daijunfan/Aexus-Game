#!/usr/bin/env python3
"""Recreate the collection's twelve read-only diagnostic SWFs from pinned games.

Run with Python 3.9+ under the repository root. The per-game generators and
frame observer are shipped in scripts/. No browser or game is launched. The
default QA workspace is Discussion/. Custom temporary directories must reside
under Discussion/ or the system /tmp directory.
"""
import argparse
import hashlib
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
PLAYER = ROOT / "OriginalPlayer"
QA = ROOT / "scripts/qa"
SWF = ROOT / "scripts/swf"
MODES = ("original", "invincible")
COMBAT = {"mario-combat": "combat", "mario-combat-deluxe": "deluxe"}
ARMED = {"super-mario-rampage", "gangster-bros"}
ARENA = {"super-smash-flash", "mario-remix-boss"}

# Digests of the diagnostic bytes used by the collection's gameplay reports.
# A generator or field-set change requires new evidence for the new movie.
REFERENCE = {
    "mario-combat": (
        "afeb12a09177b831611104d11ebe896b80c1b728a0dd08a5e93fa44529c03204",
        "28e0b799a9b15352ef47b423d92026e9a55ab89e5f631834dbc650a6296e792c"),
    "mario-combat-deluxe": (
        "4e7017e648bcf0ec6ca5bd2fdb8216d65957ff4c0a5819f6b517b67005a01267",
        "85c7a89c3a21240548272e6c5730b5a20f9e6614a92f38576edcc78712ab7e9c"),
    "super-smash-flash": (
        "1bbfcee30528ff68cb26be0984e72038e4cae45bd9a16ccc07f26f6e12497611",
        "3bb6529fd9fdcb4a226bd99099adbf84e7ae0ee28bc043777a3835a6fa3ef1c2"),
    "mario-remix-boss": (
        "a2bfcaaffd95202af9f941b7391920d3c42209a535df064ae731ca99d9507dd4",
        "42195d83e107e41e15e52d85c09d805c803351bd93172b3987e1bc9643431078"),
    "super-mario-rampage": (
        "f6c5b1c23959900e1a4552479ecce862ad83accbb3f98f26f9ff41b62cdf6000",
        "aa259a995759f6a2ca497c6a7548dff32e9525c269fd0ae36f70ca48a450cf97"),
    "gangster-bros": (
        "3a15de8debff0694cad3c1e3121eb7868a98e6635c00b133883f2247db292725",
        "5e03755aa67ddc2c086164820d4ee6b1deff58771f840817fd6ba2483ae406f4"),
}


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def derive(script, arguments, output):
    output.parent.mkdir(parents=True, exist_ok=True)
    command = [sys.executable, "-B", str(script), *map(str, arguments), "--out", str(output)]
    subprocess.run(command, cwd=ROOT, check=True, stdout=sys.stderr)
    return {"generator": str(script.relative_to(ROOT)), "generatorSHA256": digest(script)}


def node(stage, path, directory):
    return {"stage": stage, "path": str(path.relative_to(directory)), "sha256": digest(path)}


def prepare(game, mode, stage):
    slug = game["id"]
    source = PLAYER / game[mode]
    original = PLAYER / game["original"]
    source_hash = digest(source)
    if source_hash != game[mode + "SHA256"] or digest(original) != game["originalSHA256"]:
        raise ValueError(f"{slug}/{mode}: shipped movie differs from the catalog")
    chain = [node("canonical", source, ROOT)]
    output_files = []

    if slug in COMBAT:
        final = stage / ".seats/M4" / f"{COMBAT[slug]}-observed-{mode}.swf"
        generator = derive(SWF / "mario-combat-patches.py",
                           ["--game", slug, "--mode", mode, "--observe"], final)
        chain.append({**node("contact-and-frame", final, stage), **generator,
                      "inputOriginalSHA256": digest(original), "mode": mode})
        output_files.append(final)
    else:
        if slug in ARMED:
            contact = stage / ".seats/M8" / f"{slug}-{mode}-observed.swf"
            flags = ["--observe", mode]
        elif slug in ARENA:
            contact = stage / ".seats/M6/contact-observers" / f"{slug}-{mode}.swf"
            flags = ["--source", source, "--observe-contact"]
        else:
            raise ValueError(f"No contact observer for {slug}")
        generator = derive(SWF / f"{slug}.py", flags, contact)
        chain.append({**node("contact", contact, stage), **generator,
                      "inputOriginalSHA256": digest(original), "mode": mode})
        output_files.append(contact)
        final = stage / "snapshots" / f"{slug}-{mode}-observed.swf"
        fields = QA / "fields" / f"{slug}.json"
        generator = derive(QA / "frame_observer.py", ["--source", contact, "--fields", fields], final)
        chain.append({**node("frame", final, stage), **generator,
                      "inputSHA256": digest(contact), "fields": str(fields.relative_to(ROOT)),
                      "fieldsSHA256": digest(fields)})
        output_files.append(final)

    expected = REFERENCE[slug][MODES.index(mode)]
    if digest(final) != expected:
        raise ValueError(f"{slug}/{mode}: generated {digest(final)}, expected {expected}")
    return {"edition": slug, "mode": mode, "canonicalSHA256": source_hash,
            "observerSHA256": expected, "movie": str(final.relative_to(stage)),
            "chain": chain}, output_files


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--workspace", type=Path, default=ROOT / "Discussion")
    args = parser.parse_args()
    workspace = args.workspace.expanduser().resolve()
    discussion = (ROOT / "Discussion").absolute()
    temp_root = Path("/tmp").resolve()
    if not (workspace == discussion or workspace.is_relative_to(discussion)
            or (workspace != temp_root and workspace.is_relative_to(temp_root))):
        parser.error("--workspace must be Discussion, a child of Discussion, or a child of /tmp")
    if workspace.is_relative_to(PLAYER.resolve()):
        parser.error("QA output must be outside shipping resources")
    catalog_path = PLAYER / "catalog.json"
    games = json.loads(catalog_path.read_text())["games"]
    if len(games) != len(REFERENCE) or {game["id"] for game in games} != set(REFERENCE):
        raise ValueError("Expected one entry per collection game")

    workspace.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=".prepare-observers-", dir=workspace) as temporary:
        stage = Path(temporary)
        bindings, generated = [], []
        for game in games:
            for mode in MODES:
                binding, paths = prepare(game, mode, stage)
                bindings.append(binding)
                generated.extend(paths)
        manifest = {"schemaVersion": 1, "catalogSHA256": digest(catalog_path),
                    "workspace": str(workspace), "bindings": bindings}
        report = stage / "observer-bindings.json"
        report.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n")
        generated.append(report)
        # Only verified fixtures enter the workspace; publish the manifest last.
        targets = [(path, workspace / path.relative_to(stage)) for path in generated]
        for _, target in targets:
            if not target.resolve().is_relative_to(workspace):
                raise ValueError(f"Destination escapes QA workspace: {target}")
        for path, target in targets:
            target.parent.mkdir(parents=True, exist_ok=True)
            os.replace(path, target)
    print(json.dumps(manifest, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
