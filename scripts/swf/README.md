# Nitrome《Mutiny》(2008) SWF 校验与无敌版字节码补丁说明

## 1. 原始影片与校验和
- **作品**：Nitrome《Mutiny》（2008，4399 译名《海盗军团抢宝藏》），Flash 8（AVM1 / ActionScript 2），舞台 `550 × 400 px`，`25 fps`，内嵌完整单人 15 关剧情、双人 18 关同屏对战、全 15 种武器、像素美术与 Dave Cowen 原作配乐。
- **离线运行策略**：
  - `OriginalPlayer/original.swf` 保持 100% 未改动原始字节；
  - `OriginalPlayer/host.js` 配置 Ruffle `spoofSwfUrl: "http://www.nitrome.com/games/mutiny/mutiny.swf"` 通过 `NitromeGame.getNitrome()` 域名检测，同时通过 `allowNetworking: "none"`、`openUrlMode: "deny"`、前端 `fetch`/`XHR` 非本地源拦截及 WebKit 严格离线 CSP（`connect-src mutiny-local: blob: data:`）彻底阻断高分榜外链请求（`retrieve_scores.php` / `submit_score.php`），实现纯离线零外链秒开。

| 文件 | 大小 | SHA-256 |
| --- | ---: | --- |
| `OriginalPlayer/original.swf` | 1,088,333 B | `85e108e8bd5b14edc46963fc733f4f8f6175c9f9bd9ee70bd28dfc74fd8b3ba1` |
| `OriginalPlayer/god.swf` | 1,085,892 B | `c2da90fff761f7b4f75a32cdc03f502bbe743b91bf65bd3b9bc9e2a942d8d70b` |

## 2. 无敌爽玩版（`god.swf`）AVM1 字节码原理
`scripts/swf/mutiny_patcher.py` 仅修改 `DoInitAction`（`cid = 2035`，即 `__Packages.com.nitrome.throwgame.Character`）中的三处方法，并自动重定位所有 `ActionJump` / `ActionIf` 偏移与 `DefineFunction2` 函数体长度：

1. **`Character.prototype.subtractHealth(amount)`**：
   - 在函数入口注入 `if (this.team.number == 1) return;`。
   - 1P 红衣海盗军团（`team.number == 1`）承受樱桃炸弹、炸药、巨石、朗姆酒火焰、船锚、地雷、大炮、海啸等所有攻击时生命值完全不扣减；敌方 AI（`team.number == 2`）正常扣血与死亡，保证回合结算、关卡推进与结局剧情 100% 正常。
2. **`Character.prototype.weaponIsInfinite(weapon)`**：
   - 在函数入口注入 `if (this.team.number == 1) return true;`。
   - 1P 军团使用任何武器均显示 `∞` 且永不消耗。
3. **`Character.prototype.setWeapons(weaponsAttributes)`**：
   - 当角色类型为 `redPirate` 或 `redPirateCaptain` 时，自动向 `this.hasWeapons` 与 `this.infiniteWeapons` 注入全部 15 种原版武器（`cherryBomb`、`dynamite`、`boulder`、`piecesOfEight`、`rumBottle`、`banana`、`parachuteBomb`、`woodenCrate`、`gunpowderBarrel`、`seagull`、`mine`、`cannon`、`anchor`、`voodooDoll`、`tidalWave`），敌方仍保持原版关卡配置。

## 3. 复现与校验命令
```sh
python3 scripts/swf/mutiny_patcher.py
python3 scripts/swf/mutiny_patcher.py --verify-only
```
