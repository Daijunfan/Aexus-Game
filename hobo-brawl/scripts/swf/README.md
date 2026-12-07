# Hobo SWF sources and health variants

Each original movie was fetched directly from the Armor Games publisher CDN. The Hobo 1 movie is the original already present in commit b253419. All seven are Flash 6 AVM1 movies with a 600 × 450 stage, a 25 fps frame rate and 13 root frames.

| Edition | Publisher SWF | Original SHA-256 | God mode SHA-256 | Damage scripts |
| --- | --- | --- | --- | ---: |
| Hobo | [hobo-2529.swf](https://cache.armorgames.com/files/games/hobo-2529.swf) | `bac2ce02a078dad91d91144a576bacdfb4e872fd2d6ef2b053eb472df84cba35` | `ff7f7f930e78d6847718d2dfa3452ce45e4be0f3f42e833514ee11190f5e11bc` | 2 |
| Hobo Prison Brawl | [hobo-prison-brawl-4953.swf](https://cache.armorgames.com/files/games/hobo-prison-brawl-4953.swf) | `9a59e49481c35a9a9f8475300eb6683afb8ab247b629eca143a34a518286116a` | `46439f392b9231c82337765caa5400497f9509224de532518507c362be83ce59` | 4 |
| Hobo 3: Wanted | [hobo3-wanted-5673.swf](https://cache.armorgames.com/files/games/hobo3-wanted-5673.swf) | `27fd29d4fc1bc7b5cb66f5787921f57e6c166362afc5e049bbf7ba4d5c617457` | `d06a839ce546e3ddbb700a47e887323466f5430c1ba0b1fc16e3c235f25cdc34` | 8 |
| Hobo 4: Total War | [hobo-4-total-war-7491.swf](https://cache.armorgames.com/files/games/hobo-4-total-war-7491.swf) | `fb42eb259601a52bf07d6f65cb6e7eaf80b47256dc6e1077ba8c32c2d361771a` | `50b38d6f1ac59d19d6cba9096c09b45dc604470604f4d0d32589f6a6ef7b8d55` | 12 |
| Hobo 5: Space Brawls | [hobo-5-space-brawls--11410.swf](https://cache.armorgames.com/files/games/hobo-5-space-brawls--11410.swf) | `50be7ec0857ac26e8b65bdb3c995b84c50b88fe74d5b3bc19580fff77e6abc6c` | `a93b7673194bd39d1b0c495002a1ceb3f8f1f1a8469036600b33a7af10d1f93e` | 66 |
| Hobo 6: Hell | [hobo-6-hell-13640.swf](https://cache.armorgames.com/files/games/hobo-6-hell-13640.swf) | `032c63a45a39961d7ec1d7345fa36cd2b5692c36778baca61734f2de92843aec` | `36a9b5a03baa1342794e6ae61b648ef55ae7c280c67d65f05cb9d6849f66a34f` | 12 |
| Hobo 7: Heaven | [hobo-7-heaven-14404.swf](https://cache.armorgames.com/files/games/hobo-7-heaven-14404.swf) | `4cf8c3be580c7e14baa4281c4b99d3ebe263ffa7261249389d5a91d04e86d42f` | `e8ce446be252cdf935a6a420bd27742fd98d1da97b47cdea5fd1f4e5292981d7` | 12 |

## Rebuilding

From the repository root, run `python3 scripts/swf/godmode.py` to recreate the seven packaged variants from their local originals. Pass an edition such as `hobo4` to regenerate one. The generator first validates the publisher SHA-256 and then walks the original DefineSprite timelines and DoAction tags. It rejects unexpected damage code or a mismatch in the expected number of scripts.

## Player health

All seven games initialize `_root.hobohealth` to 30. The authored hit animations test `_root.difficulty` and subtract 1, 1 or 2 for difficulty values 0, −1 or 1 respectively. Each damage script has three AVM1 ActionPush(integer) instructions for those amounts. The variant changes just the low byte of each operand to zero and executes the original subtraction/store. During static comparison after decompression, exactly 6, 12, 24, 36, 198, 36 and 36 bytes differed across editions 1 through 7. Health initialization, hit reactions, character animations, enemy damage, HUD and death conditions, scripting and branching retain their original instruction bytes.

For a diagnostic copy, call `instrument_hits(movie, edition)` from `godmode.py` before adding any other observation code. It checks the complete decompressed movie against its original and derived forms. It adds a trace directly after each damage store, relocates the original relative branches and updates the sprite/tag lengths. Each message records the authored attempted damage, the actual post-hit HP, and the source animation sprite and frame. Released SWFs have no trace instrumentation.

### Death and boss/hazard coverage

The static audit decoded all DoAction, PlaceObject2 clip-event and DefineButton2 action lists, recursively through all sprites. The seven movies contained 5,368, 8,988, 11,289, 12,967, 14,179, 14,538 and 15,168 action lists respectively. Every edition has exactly four direct assignments of 30 HP on root frames 10–13. Every other write to player HP subtracts one or two in one of the damage scripts counted above. These writes all use a literal member name.

Each edition has one direct branch to the Game Over scene (root frame 5). Its sprite appears only in Hobo’s death animation. The player’s death poses (frames 57/58) have 2, 4, 8, 12, 66, 12 and 12 explicit incoming calls respectively. At every call site the conditional branch skips the death path while player HP is greater than numeric zero. The preceding root/player timelines stop before these frames. No separate immediate-death route from a boss or hazard was identified.

This is a bytecode audit of all seven shipped movies. The accompanying combat verifier samples actual attacks, player HP and enemy defeats during gameplay. Boss-by-boss coverage and individual campaign endings depend on which encounters are exercised during a recorded run.

## Series history

Armor Games published Heaven on December 19, 2012. SeethingSwarm subsequently uploaded it to Newgrounds in 2013. The developer’s later commercial anthology The SeethingSwarm Collection lists Hobo 1–7 as the complete series. This repository uses the independently published Armor Games movies. [Publisher page](https://armorgames.com/play/14404/hobo-7-heaven) · [Author catalogue](https://seethingswarm.newgrounds.com/games) · [Developer anthology](https://store.steampowered.com/app/4105670/The_SeethingSwarm_Collection/)
