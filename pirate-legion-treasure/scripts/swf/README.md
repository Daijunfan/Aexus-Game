# Nitrome《Mutiny》(2008) 单一可控 SWF 与 JS <-> AVM1 实时双向桥说明

## 1. 原始影片与确定性产物校验和
- **作品**：Nitrome《Mutiny》（2008，4399《海盗军团抢宝藏》），Flash 8（AVM1 / ActionScript 2），舞台 `550 × 400 px`，`25 fps`，内嵌单人 15 关剧情（`1..15`）、双人 18 关同屏竞技场（`16..33`）、全 15 种武器、像素美术与 Dave Cowen 原作配乐。
- **离线零外链架构**：
  - `OriginalPlayer/original.swf` 保持 100% 未改动原始归档字节；
  - `OriginalPlayer/live.swf` 由 `scripts/swf/mutiny_patcher.py` 确定性生成，默认关闭所有作弊（100% 原汁原味原版体验），仅在收到 `ExternalInterface` 指令时热切换状态；
  - `OriginalPlayer/host.js` 配置 `spoofSwfUrl: "http://www.nitrome.com/games/mutiny/mutiny.swf"`、`openUrlMode: "deny"`、前端 `fetch`/`XHR` 同源白名单守卫，以及 WebKit `connect-src mutiny-local: blob: data:` 严格离线 CSP，确保 0 外部网络请求。

| 文件 | 大小 | SHA-256 |
| --- | ---: | --- |
| `OriginalPlayer/original.swf` | 1,088,333 B | `85e108e8bd5b14edc46963fc733f4f8f6175c9f9bd9ee70bd28dfc74fd8b3ba1` |
| `OriginalPlayer/live.swf` | 1,088,033 B | `ab83f6f7460d514e8f81bef82f9b66de73863979ffa1d258e524ed2cef996a51` |

## 2. 零重载 JS <-> AVM1 `ExternalInterface` 双向桥原理
`scripts/swf/mutiny_patcher.py` 内置符号化 `AVM1Builder` 汇编器，在 Frame 0 `DoAction` 注册 `ExternalInterface.addCallback("mutinyBridge", null, _global.__mutinyDispatch)` 与 `__mutinyOnAVM1State` 状态推送，并在 `Character`（`cid = 2035`）挂载非侵入钩子：

1. **实时无限生命（`setInfHP`）**：
   - 在 `Character.prototype.subtractHealth(amount)` 入口判断 `_global.__mutinyInfHP && this.team.number == 1`，开启时拦截炸弹、大炮、朗姆酒地面火焰（`SweepingFlame`）、巨石、船锚、地雷与海啸（`TidalWave`）扣血；关闭后下一帧立即恢复原版伤害结算。
2. **实时全 15 种武器无限弹药（`setInfAmmo`）**：
   - 开启时在人类控制队伍海盗实例上快照原始 `_savedHas` / `_savedInf`，并注入按 `Sprite 1858` 5×3 顺序排列的全部 15 种原版武器与 `weaponIsInfinite -> true`（敌方 AI `aiControlled == true` 始终保持原版关卡配装）；关闭时原位还原快照并清理未发射的非原生手持武器。
3. **全 33 关解锁与任意关卡直达（`setAllLevels` / `jump`）**：
   - 读写 `SharedObject.getLocal("so_mutiny1")` 与 `_root.ng.setLevelUnlocked(1..33)`，并重刷宝藏地图 `_root.ls_1..ls_15` 按钮状态与色彩矩阵，支持零重载跳入 `1..33` 任意关卡。

## 3. 复现与无头实测命令
```sh
python3 scripts/swf/mutiny_patcher.py
python3 scripts/swf/mutiny_patcher.py --verify-only
node scripts/verify_original/verify_mutiny.mjs
```
