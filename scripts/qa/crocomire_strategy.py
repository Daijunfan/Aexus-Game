#!/usr/bin/env python3
"""Play Crocomire through the authored menu and keyboard, sampling its AVM1 state."""
import argparse
import json
import math
import time
from pathlib import Path

from scenarios import Driver, ROOT


LEFT = "ArrowLeft"
RIGHT = "ArrowRight"
JUMP = "s"
RUN = "a"
DEFAULT_MOVIE = ROOT / "Discussion/snapshots/mario-remix-boss-invincible-observed.swf"


class Fight:
    def __init__(self, driver, directory, starting_state, realtime=False):
        self.driver = driver
        self.directory = directory
        self.state = starting_state
        self.realtime = realtime
        self.held = None
        self.ticks = 0
        self.attempt = 0
        self.best_hp = float(starting_state["enemyHP"])
        self.initial_clears = int(starting_state["bossesDefeated"])
        self.did_hit = False
        self.history = []
        self.last_tick = None

    def victory(self):
        return (self.did_hit and self.state.get("scene") == 206
                and isinstance(self.state.get("bossesDefeated"), (float, int))
                and self.state["bossesDefeated"] > self.initial_clears)

    def sample(self, result):
        self.state = result["last"]
        self.last_tick = result["tick"]
        hp = self.state.get("enemyHP")
        if isinstance(hp, (float, int)) and hp < self.best_hp:
            self.best_hp = hp
            first = not self.did_hit
            self.did_hit = True
            self.mark("boss-hit")
            if first:
                self.snapshot("first-stomp")
        return self.state

    def move(self, keys=(), frames=1):
        keys = tuple(keys)
        if self.held != keys:
            self.sample(self.driver.q("keys", keys=list(keys), frames=1))
            self.held = keys
            self.ticks += 1
            frames -= 1
        if frames > 0:
            result = self.driver.rt(frames) if self.realtime else self.driver.step(frames)
            self.ticks += frames
            self.sample(result)
        return self.state

    def mark(self, event):
        fields = ("scene","active","hp","enemyHP","enemyState","x","y","xSpeed","ySpeed",
                  "jumping","falling","bossesDefeated","coins")
        entry = {"event":event, "attempt":self.attempt, "tick":self.last_tick}
        entry.update({k:self.state.get(k) for k in fields})
        self.history.append(entry)
        if event in ("boss-hit","victory","deadline"):
            print(json.dumps(entry), flush=True)

    def snapshot(self, name):
        self.driver.q("save", path=str(self.directory / (name + ".json")))
        self.driver.q("snapshot", path=str(self.directory / (name + ".png")))

    def drive_to(self, target, jump=False, fast=False):
        x = self.state["x"]
        speed = self.state["xSpeed"]
        # Friction reduces speed by three after the current movement tick.
        magnitude = abs(speed)
        coasting = sum(max(0, magnitude-3*i) for i in range(math.ceil(magnitude/3)))
        stop_x = x + math.copysign(coasting, speed) if speed else x
        delta = target-stop_x
        keys = []
        if abs(delta) > 5:
            keys.append(RIGHT if delta > 0 else LEFT)
            if fast and abs(delta)>36:
                keys.append(RUN)
        if jump:
            keys.append(JUMP)
        return keys

    def resting(self):
        return (not self.state.get("jumping") and not self.state.get("falling")
                and abs(self.state.get("ySpeed",0)) < 1)

    def on_ledge(self):
        return (self.resting() and 290 < self.state["y"] < 343
                and 268 < self.state["x"] < 464)

    def acquire_ledge(self):
        # The central ledge top occupies x280..446. Its floor collider accepts
        # ascending through it, so a vertical jump under x370 reaches the top.
        if self.on_ledge():
            return True
        for unused in range(120):
            if self.victory() or self.best_hp<=0:
                return False
            x = self.state["x"]
            if abs(x-368) < 12 and abs(self.state["xSpeed"]) < 3 and self.resting():
                break
            self.move(self.drive_to(368, fast=True), 2)
            if self.on_ledge():
                return True
        self.move((),2)
        self.move((JUMP,),4)
        for unused in range(80):
            if self.on_ledge():
                return True
            active = self.state.get("jumping") and self.state["y"] > 268
            self.move(self.drive_to(368, jump=active),2)
        return False

    def stomp(self, staging, launch, head_offset, wait_frames):
        # Begin the run *on* the ledge. Enter the jump at sprint speed near its
        # right edge, rather than accelerating horizontally after leaving it.
        for unused in range(75):
            if not self.on_ledge():
                return False
            if abs(self.state["x"]-staging)<7 and abs(self.state["xSpeed"])<3:
                break
            self.move(self.drive_to(staging),1)
        self.move((), max(2, wait_frames))
        for unused in range(20):
            if self.state["x"] >= launch or not self.on_ledge():
                break
            self.move((RIGHT,RUN),1)
        self.mark("takeoff")
        self.move((RIGHT,RUN,JUMP),1)
        previous_hp = self.best_hp
        for flight in range(95):
            if self.best_hp < previous_hp or self.victory():
                return True
            # Crocomire's three head rectangles start x539/y282; x572/y263;
            # x607/y245. Aim for the lowest step to reduce vertical demand.
            target = self.state.get("enemyX",613.15) + head_offset
            keep_jump = self.state.get("ySpeed",0)>0 or flight<4
            keys = self.drive_to(target,jump=keep_jump,fast=True)
            self.move(keys,1 if flight<28 else 2)
            if flight>6 and self.resting() and self.state["y"]>410:
                break
        self.mark("landing")
        return False

    def fight(self, max_attempts):
        # Vary launch position/target and attack phase without altering game state.
        trajectories = [(372,425,-57),(370,434,-46),(365,418,-35),(376,438,-62),
                        (358,429,-24),(383,438,-58),(367,408,-53),(365,421,-67)]
        for self.attempt in range(1,max_attempts+1):
            if self.victory() or self.best_hp<=0:
                break
            if not self.acquire_ledge():
                self.mark("ledge-retry")
                continue
            # Give the retracted or injured boss time to show its normal head.
            # A moving window also handles attacks that start during flight.
            delay = [0,7,14,23,30,4,12,18][(self.attempt-1)%8]
            geometry = trajectories[(self.attempt-1)%len(trajectories)]
            self.stomp(*geometry,delay)
        self.move((),1)
        if self.best_hp<=0:
            for unused in range(25):
                if self.victory():
                    break
                self.move((),8)
        self.mark("victory" if self.victory() else "deadline")
        self.snapshot("victory" if self.victory() else "last-attempt")
        return self.victory()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port",type=int,default=19382)
    parser.add_argument("--movie",type=Path,default=DEFAULT_MOVIE)
    parser.add_argument("--attempts",type=int,default=72)
    parser.add_argument("--realtime",action="store_true")
    args=parser.parse_args()
    if not 1<=args.attempts<=180:
        parser.error("choose 1–180 attempts")
    output=ROOT/"docs/verification"/("crocomire-run-"+time.strftime("%Y%m%d-%H%M%S"))
    output.mkdir(parents=True,exist_ok=False)
    driver=Driver(args.port)
    start=driver.enter("mario-remix-boss","invincible",args.movie.resolve())
    if start.get("scene") not in (270,271) or start.get("enemyHP")!=13:
        raise RuntimeError("Crocomire menu route did not reach a fresh 13-HP boss: "+str(start))
    fight=Fight(driver,output,start,args.realtime)
    try:
        won=fight.fight(args.attempts)
    finally:
        driver.keys()
        (output/"decisions.json").write_text(json.dumps(fight.history,indent=2)+"\n")
    print(json.dumps({"firstHit":fight.did_hit,"won":won,"lowestBossHP":fight.best_hp,
                      "attempts":fight.attempt,"directory":str(output)}),flush=True)
    return 0 if won else 2


if __name__=="__main__":
    raise SystemExit(main())
