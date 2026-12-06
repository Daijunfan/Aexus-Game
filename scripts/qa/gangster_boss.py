#!/usr/bin/env python3
"""Replay the Gangster Bros. boss password and capture a real fireball collision.

Use the Manager's running headless session and a diagnostic movie containing
both the per-frame observer and the QA_HIT observer. Input goes through the
same mouse and keyboard events as a player. All observed state is read-only.
"""
import argparse
import json
import os
from pathlib import Path
import tempfile

from scenarios import Driver, ROOT


BOSS_SCENE = 539
FIREBALL_SITE = "1849041"
WINDOWS = ((122, 208), (360, 208), (599, 208))


def fields(line):
    return dict(token.split("=", 1) for token in line.split() if "=" in token)


def last_state(driver):
    return driver.q("state", limit=1)["last"]


def await_scene(driver, expected, limit):
    for _ in range(limit // 10 + 1):
        state = last_state(driver)
        if state.get("scene") == expected:
            return state
        driver.step(10)
    raise RuntimeError(f"Expected authored scene {expected}, last state {last_state(driver)}")


def enter_boss(driver):
    driver.rt(560)
    await_scene(driver, 513, 180)
    driver.click(360, 240)
    await_scene(driver, 514, 60)
    driver.click(224, 423)
    driver.step(6)
    # End + ten Backspaces clears the authored default text "Enter Text"
    # even on headless browser configurations with no macOS menu shortcuts.
    driver.click(360, 223)
    driver.q("tap", key="End", frames=1)
    for _ in range(10):
        driver.q("tap", key="Backspace", frames=1)
    driver.q("type", text="boss")
    driver.click(360, 298)
    await_scene(driver, BOSS_SCENE, 120)
    for _ in range(8):
        state = last_state(driver)
        if (state.get("currentLevel") or state.get("level")) == 9 and state.get("hp") == 10 and state.get("ammo") == 25:
            return state
        driver.step(2)
    raise RuntimeError(f"Boss player did not initialize: {last_state(driver)}")


def recent_fireball(driver, mode):
    state = driver.q("state", limit=400)
    for item in state["traces"]:
        line = item["line"]
        if not line.startswith("QA_HIT "):
            continue
        values = fields(line)
        if (values.get("game") == "gangster-bros"
                and values.get("mode") == mode
                and values.get("level") == "9"
                and values.get("site") == FIREBALL_SITE
                and values.get("attempted") == "2"):
            return item
    return None


def engage(driver, mode, start):
    # The first 240 arena frames stage the original boss introduction.
    # Move into the arena before the randomized fireballs begin falling.
    driver.keys("ArrowRight")
    driver.step(62)
    driver.keys()
    driver.step(182)
    first_hit = recent_fireball(driver, mode)
    min_ammo = start["ammo"]
    # These are the three authored window centers. The boss selects a window
    # at random, and each legal shot consumes the player's own ammunition.
    for index in range(18):
        driver.click(*WINDOWS[index % len(WINDOWS)])
        driver.step(30)
        current = last_state(driver)
        min_ammo = min(min_ammo, current.get("ammo", min_ammo))
        first_hit = first_hit or recent_fireball(driver, mode)
        if first_hit and min_ammo < start["ammo"]:
            break
    if min_ammo >= start["ammo"]:
        raise RuntimeError("Mouse clicks did not spend ammunition in the final arena")

    # Each fireball chooses an X coordinate between 30 and 659. Wait in the
    # arena in bounded chunks, leaving the player exposed rather than moving
    # a projectile or changing its random target.
    for _ in range(160):
        if first_hit:
            break
        driver.step(60)
        first_hit = recent_fireball(driver, mode)
        if last_state(driver).get("scene") != BOSS_SCENE:
            raise RuntimeError(f"Left the boss arena before a confirmed fireball: {last_state(driver)}")
    if not first_hit:
        raise RuntimeError("No real boss fireball hit within the frame budget")
    info = fields(first_hit["line"])
    pre_hp = int(info["hp"])
    pre_lives = int(info["lives"])
    driver.step(2)
    after = last_state(driver)
    if mode == "invincible":
        if (after.get("scene") != BOSS_SCENE or after.get("hp") != start["hp"]
                or after.get("lives") != start["lives"] or after.get("dead") is True):
            raise RuntimeError(f"Invincible player failed the actual boss hit: {after}")
    elif not (after.get("hp", pre_hp) <= pre_hp - 2 or after.get("lives", pre_lives) < pre_lives):
        raise RuntimeError(f"Original player did not lose the expected fireball damage: {after}")
    return {
        "entry": start,
        "actualEnemyAttack": first_hit,
        "stateAfterAttack": after,
        "minAmmoAfterAimedShots": min_ammo,
        "targetWindows": WINDOWS,
    }


def save(driver, destination, result, failure):
    # Write this scenario's complete trace atomically; keep failed attempts
    # under their own name so an earlier successful run remains reviewable.
    destination.parent.mkdir(parents=True, exist_ok=True)
    if failure:
        destination = destination.with_name(destination.stem + "-failed.json")
    with tempfile.NamedTemporaryFile(dir=destination.parent, suffix=".json", delete=False) as holder:
        temp_path = Path(holder.name)
    try:
        driver.q("save", path=str(temp_path))
        report = json.loads(temp_path.read_text())
        report["scenario"] = "Authored boss password, live player shots and final-arena fireball"
        report["scenarioResult"] = result
        report["scenarioError"] = failure
        temp_path.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n")
        os.replace(temp_path, destination)
    finally:
        temp_path.unlink(missing_ok=True)
    return destination


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port", type=int, default=19382)
    parser.add_argument("--mode", choices=("original", "invincible"), required=True)
    parser.add_argument("--movie", type=Path, required=True,
                        help="Combined frame observer and M8 damage observer SWF")
    args = parser.parse_args()
    driver = Driver(args.port)
    movie = args.movie.expanduser().resolve(strict=True)
    output = ROOT / "docs/verification" / f"gangster-boss-{args.mode}-observed.json"
    driver.q("load", edition="gangster-bros", mode=args.mode, movie=str(movie))
    result = {}
    try:
        start = enter_boss(driver)
        result["entry"] = start
        result.update(engage(driver, args.mode, start))
    except Exception as exc:
        path = save(driver, output, result, str(exc))
        raise SystemExit(f"Boss scenario failed: {exc}. Evidence: {path}") from exc
    path = save(driver, output, result, None)
    print(json.dumps({"report": str(path), **result}, ensure_ascii=False))


if __name__ == "__main__":
    main()
