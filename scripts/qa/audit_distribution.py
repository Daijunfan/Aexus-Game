#!/usr/bin/env python3
"""Audit the distribution and saved silent gameplay evidence with Python's standard library.

Run from any directory: python3 scripts/qa/audit_distribution.py [--root CHECKOUT]
Print one JSON object to stdout. A failure in any section produces exit status 1.
No app or browser is launched. Each invincible movie is independently regenerated
from the catalog original and the patch scripts inside a private temporary tree.

File index relative to the checkout:
  OriginalPlayer/catalog.json                 Movie paths, frame paths, hashes, FPS and size
  OriginalPlayer/games/<id>/{metadata,patch}.json  Per-title source and patch manifests
  old-game.json                               Library art, screenshot and packaging paths
  docs/verification/<id>-<mode>-canonical.json    Shipping-byte gameplay records
  docs/verification/<prefix>-<mode>-observed.json Gameplay traces (prefixes in TRACKS)
  docs/verification/ssf-invincible-cpu-observed.json   CPU damage control
  docs/verification/gangster-original-enemy-observed.json Enemy damage baseline
  docs/verification/screenshots/<id>-invincible.png    2x invincible frames
  OriginalPlayer/frames/<id>.png; assets/screenshots/<id>.png   2x original frames
"""
import argparse
import hashlib
import json
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import zlib
from pathlib import Path, PurePosixPath

# Catalog id -> observer filename prefix and pinned patch generator.
TRACKS = {
    "mario-combat": ("combat", "mario-combat-patches"),
    "mario-combat-deluxe": ("deluxe", "mario-combat-patches"),
    "super-smash-flash": ("ssf", "super-smash-flash"),
    "mario-remix-boss": ("remix", "mario-remix-boss"),
    "super-mario-rampage": ("rampage", "super-mario-rampage"),
    "gangster-bros": ("gangster", "gangster-bros"),
}
MODES = ("original", "invincible")
OBSERVATION_MARKERS = (
    b"MARIO_OBS_V1", b"MARIO_ATTEMPT_V1", b"MARIO_DAMAGE_V1", b"MARIO_PIT_V1",
    b"QA_STATE source=", b"QA_HIT game=", b"QA_PIT game=", b"REMIX_CONTACT ", b"SSF_CONTACT ",
)


def require(condition, message):
    if not condition:
        raise ValueError(message)


def document(path):
    return json.loads(path.read_text(encoding="utf-8"))


def digest(data):
    return hashlib.sha256(data).hexdigest()


def resource(root, relative):
    parts = relative.split("/")
    require(all(part not in ("", ".", "..") for part in parts), f"unsafe path {relative!r}")
    path = (root / relative).resolve(strict=True)
    require(path.is_relative_to(root.resolve()) and path.is_file(), f"file outside resource root: {relative}")
    return path


def png_dimensions(path):
    with path.open("rb") as handle:
        header = handle.read(24)
    require(header[:16] == b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR" and len(header) == 24,
            f"invalid PNG header: {path.name}")
    return struct.unpack(">II", header[16:24])


def verify_png(path, expected):
    actual = png_dimensions(path)
    require(actual == expected, f"{path.name}: expected {expected}, found {actual}")


def report(checkout, game, mode, filename, observed):
    data = document(checkout / "docs/verification" / filename)
    binding = data["binding"]
    movie = game[mode]
    expected = game[mode + "SHA256"]
    served = data["sourceBinding"]
    require(data["observer"] is observed, f"{filename}: wrong observer flag")
    require(data["edition"] == binding["edition"] == game["id"] and data["mode"] == binding["mode"] == mode,
            f"{filename}: route identity mismatch")
    require(PurePosixPath(binding["source"]) == PurePosixPath(movie), f"{filename}: wrong bound movie path")
    require(data["canonicalSha256"] == expected and data["sha256"] == served["sha256"]
            and re.fullmatch("[0-9a-f]{64}", served["sha256"]) and served["bytes"] > 0,
            f"{filename}: invalid served or canonical fingerprint")
    require((data["sha256"] != expected) == observed, f"{filename}: served bytes do not match evidence type")
    if not observed:
        require(served["bytes"] == resource(checkout / "OriginalPlayer", movie).stat().st_size,
                f"{filename}: captured byte count mismatch")
    meta = binding["metadata"]
    require((meta["width"], meta["height"], meta["frameRate"], binding["fps"]) ==
            (game["width"], game["height"], game["fps"], game["fps"]), f"{filename}: dimensions/FPS mismatch")
    require(binding["volume"] == 0 and data["tick"] > 0 and data["inputs"], f"{filename}: no silent input run")
    return data


def events(run, tag):
    prefix = tag + " "
    return [dict(field.split("=", 1) for field in row["line"][len(prefix):].split() if "=" in field)
            for row in run["trace"] if row["line"].startswith(prefix)]


def combat(original, god, deluxe):
    baseline = events(original, "MARIO_DAMAGE_V1")
    protected = events(god, "MARIO_DAMAGE_V1")
    for run, damages in ((original, baseline), (god, protected)):
        attempts = events(run, "MARIO_ATTEMPT_V1")
        require(attempts and len(attempts) == len(damages) and
                all(float(a["amount"]) > 0 and a["site"] == d["site"] for a, d in zip(attempts, damages)),
                "positive damage attempts and post-assignment results do not pair")
    require(any(float(hit["hp"]) < 10 for hit in baseline) and
            all(float(hit["hp"]) == 10 for hit in protected) and god["last"]["hp"] == 10,
            "missing original HP reduction or protected HP retention")
    require({h["site"] for h in baseline} & {h["site"] for h in protected}, "no common enemy damage site")
    summary = {"originalHits": len(baseline), "invincibleHits": len(protected), "protectedHP": god["last"]["hp"]}
    if deluxe:
        pits = events(god, "MARIO_PIT_V1")
        require(pits and all(float(pit["hp"]) == 10 for pit in pits) and god["last"]["scene"] == 278,
                "Deluxe lacks protected first-stage pit recovery")
        summary["protectedPits"] = len(pits)
    return summary


def smash(original, god, cpu):
    hits = events(original, "SSF_CONTACT")
    protected = events(god, "SSF_CONTACT")
    require(any(h["control"] == "human" and float(h["attempted"]) > 0 for h in hits)
            and original["last"]["p1hp"] > 0, "original human contact did not damage P1")
    require({h["player"] for h in protected if h["control"] == "human" and float(h["attempted"]) > 0}
            == {"1", "2"} and all(float(h["hp"]) == 0 for h in protected if h["control"] == "human"),
            "two-human contact protection missing")
    require(all(god["last"][f"p{n}hp"] == 0 and god["last"][f"p{n}lives"] == 3 for n in (1, 2)),
            "human damage or lost stock in protected VS match")
    cpu_hits = events(cpu, "SSF_CONTACT")
    require(any(h["control"] == "cpu" and float(h["attempted"]) > 0 for h in cpu_hits)
            and cpu["last"]["p2Control"] == "cpu" and cpu["last"]["p2hp"] > 0 and cpu["last"]["p1hp"] == 0,
            "CPU damage control missing")
    return {"originalP1Percent": original["last"]["p1hp"], "twoHumanContacts": len(protected),
            "cpuPercent": cpu["last"]["p2hp"]}


def remix(original, god):
    baseline = events(original, "REMIX_CONTACT")
    protected = events(god, "REMIX_CONTACT")
    require(any(h["hp"] == "deathMario" for h in baseline) and original["last"]["active"] is False,
            "missing original boss-contact death")
    require(protected and all(h["hp"] == "smallMario" for h in protected)
            and god["last"]["active"] is True and god["last"]["scene"] == 271, "missing protected boss contact")
    return {"originalContacts": len(baseline), "protectedBossContacts": len(protected)}


def rampage(original, god):
    baseline = events(original, "QA_HIT")
    protected = events(god, "QA_HIT")
    shared = {h["site"] for h in baseline if h["collision"] == "true"} & {
        h["site"] for h in protected if h["collision"] == "true"}
    require(shared and original["last"]["scene"] == 4 and god["last"]["scene"] == 3
            and god["last"]["playerFrame"] == 1 and god["last"]["killed"] > 0 and god["last"]["points"] > 0,
            "lethal collision, protected survival or continued scoring missing")
    return {"originalCollisions": len(baseline), "protectedCollisions": len(protected), "kills": god["last"]["killed"]}


def gangster(original, god, enemy):
    original_pits = events(original, "QA_PIT")
    protected_pits = events(god, "QA_PIT")
    baseline = events(enemy, "QA_HIT")
    protected = events(god, "QA_HIT")
    require(any(h["dead"] == "true" and float(h["hp"]) == 0 for h in original_pits)
            and original["last"]["lives"] < 5, "original pit death/stock loss missing")
    require(any(float(h["attempted"]) > 0 for h in baseline) and enemy["last"]["hp"] < 10, "missing enemy baseline")
    require(protected and protected_pits and all(float(h["attempted"]) > 0 for h in protected)
            and all(float(h["hp"]) == 10 and float(h["lives"]) == 5 for h in protected + protected_pits)
            and god["last"]["hp"] == 10 and god["last"]["lives"] == 5, "missing protected enemy/pit survival")
    return {"originalEnemyHits": len(baseline), "originalPitLives": original["last"]["lives"],
            "protectedEnemyHits": len(protected), "protectedPits": len(protected_pits)}


def differential(checkout, game):
    game_id = game["id"]
    prefix = TRACKS[game_id][0]
    original, god = (report(checkout, game, m, f"{prefix}-{m}-observed.json", True) for m in MODES)
    if prefix in ("combat", "deluxe"):
        return combat(original, god, prefix == "deluxe")
    if prefix == "ssf":
        cpu = report(checkout, game, "invincible", "ssf-invincible-cpu-observed.json", True)
        return smash(original, god, cpu)
    if prefix == "remix":
        return remix(original, god)
    if prefix == "rampage":
        return rampage(original, god)
    enemy = report(checkout, game, "original", "gangster-original-enemy-observed.json", True)
    return gangster(original, god, enemy)


def canonical(checkout, game, mode):
    game_id = game["id"]
    movie = resource(checkout / "OriginalPlayer", game[mode])
    raw = movie.read_bytes()
    sha = digest(raw)
    require(sha == game[mode + "SHA256"], f"{game_id} {mode}: catalog SHA mismatch")
    require(raw[:3] in (b"CWS", b"FWS") and len(raw) >= 8, "invalid CWS/FWS header")
    body = zlib.decompress(raw[8:]) if raw[:3] == b"CWS" else raw[8:]
    require(len(body) + 8 == struct.unpack_from("<I", raw, 4)[0], "SWF uncompressed length mismatch")
    require(not any(marker in body for marker in OBSERVATION_MARKERS), "diagnostic bytecode in shipped movie")
    saved = report(checkout, game, mode, f"{game_id}-{mode}-canonical.json", False)
    expected = (game["width"] * 2, game["height"] * 2)
    if mode == "original":
        verify_png(resource(checkout / "OriginalPlayer", game["cover"]), expected)
        verify_png(resource(checkout, f"assets/screenshots/{game_id}.png"), expected)
    else:
        verify_png(resource(checkout, f"docs/verification/screenshots/{game_id}-invincible.png"), expected)
    return {"sha256": sha, "ticks": saved["tick"], "pixels": expected}


def regenerate(checkout, game):
    game_id = game["id"]
    script = TRACKS[game_id][1]
    runtime = checkout / "OriginalPlayer"
    with tempfile.TemporaryDirectory(prefix="mario-combat-patch-") as temporary:
        replica = Path(temporary)
        scripts = replica / "scripts/swf"
        scripts.mkdir(parents=True)
        for name in {generator for _, generator in TRACKS.values()}:
            shutil.copyfile(resource(checkout, f"scripts/swf/{name}.py"), scripts / (name + ".py"))
        game_dir = replica / "OriginalPlayer/games" / game_id
        game_dir.mkdir(parents=True)
        shutil.copyfile(resource(runtime, game["original"]), game_dir / "original.swf")
        command = [sys.executable, "-I", "-B", str(scripts / (script + ".py"))]
        if script == "mario-combat-patches":
            command.extend(["--game", game_id])
        result = subprocess.run(command, cwd=replica, capture_output=True, text=True, timeout=180)
        require(result.returncode == 0, f"generator exited {result.returncode}: {result.stderr[-500:]}")
        rebuilt = (game_dir / "invincible.swf").read_bytes()
        require(rebuilt == resource(runtime, game["invincible"]).read_bytes(), "rebuilt SWF differs from release")
        return digest(rebuilt)


def collection(checkout, catalog):
    games = catalog["games"]
    ids = [g["id"] for g in games]
    require(catalog["schemaVersion"] == 1 and len(ids) == len(TRACKS) and set(ids) == set(TRACKS),
            "catalog must contain exactly the six unique audited titles")
    library = document(resource(checkout, "old-game.json"))
    require(sorted(row["id"] for row in library["editions"]) == sorted(ids), "library edition index differs")
    for item in (library["packageScript"], library["coverImage"], library["heroImage"], *library["screenshots"]):
        resource(checkout, item)
    expected_screens = {"assets/screenshots/lobby.png"} | {f"assets/screenshots/{game_id}.png" for game_id in ids}
    require(expected_screens <= set(library["screenshots"]), "library is missing a gallery frame")
    verify_png(resource(checkout, "assets/screenshots/lobby.png"), (2480, 1720))
    verify_png(resource(checkout, "assets/AppIcon-1024.png"), (1024, 1024))
    resource(checkout, "assets/AppIcon.icns")
    runtime = checkout / "OriginalPlayer"
    for game_id in ids:
        for name in ("patch.json", "metadata.json"):
            document(resource(runtime, f"games/{game_id}/{name}"))
    expected_movies = {game[mode] for game in games for mode in MODES}
    require(len(expected_movies) == 12, "duplicate release movie routes")
    actual_movies = set()
    forbidden = re.compile(r"(?:^|[./_\s-])(analysis|observed|observer|diagnostics?|tmp|temp|decompile[d]?|__pycache__)(?:$|[./_\s-])", re.I)
    for path in runtime.rglob("*"):
        rel = path.relative_to(runtime).as_posix()
        require(not path.is_symlink(), f"runtime contains a symlink: {rel}")
        require(not forbidden.search(rel) and path.suffix.lower() not in {".bak", ".pyc", ".tmp"}
                and not path.name.endswith("~"), f"temporary/observer content in runtime: {rel}")
        if path.is_file() and path.suffix.lower() == ".swf":
            actual_movies.add(rel)
    require(actual_movies == expected_movies, f"uncataloged or absent SWFs: {sorted(actual_movies ^ expected_movies)}")
    return {"games": len(games), "movies": len(actual_movies), "galleryImages": len(library["screenshots"])}


def audit(checkout):
    results = {}
    errors = {}

    def run(label, operation, *args):
        try:
            results[label] = operation(*args)
        except (OSError, ValueError, KeyError, IndexError, TypeError, struct.error,
                subprocess.SubprocessError, zlib.error) as exc:
            errors[label] = f"{type(exc).__name__}: {exc}"

    try:
        catalog = document(resource(checkout, "OriginalPlayer/catalog.json"))
        run("collection", collection, checkout, catalog)
        for game in catalog["games"]:
            game_id = game["id"]
            require(game_id in TRACKS, f"unknown game id {game_id!r}")
            for mode in MODES:
                run(f"{game_id}/{mode}", canonical, checkout, game, mode)
            run(f"{game_id}/differential", differential, checkout, game)
            run(f"{game_id}/regenerated", regenerate, checkout, game)
    except (OSError, ValueError, KeyError, TypeError) as exc:
        errors["catalog"] = str(exc)
    return {"ok": not errors, "checksPassed": len(results), "results": results, "errors": errors}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Audit offline Mario Combat release evidence")
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[2])
    result = audit(parser.parse_args().root.resolve())
    print(json.dumps(result, ensure_ascii=False, separators=(",", ":")))
    sys.exit(0 if result["ok"] else 1)
