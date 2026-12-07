# Aexus-Game

macOS 原生怀旧游戏容器（`Old Games.app` / `old-games` CLI）与全部 17 款原生复刻游戏的统一单仓（Monorepo）。

容器本体（[`old-games-hub/`](./old-games-hub/) 与 [`OLD_GAMES_SPEC.md`](./OLD_GAMES_SPEC.md)）实时自动发现、构建、启动并统计同级目录下的全部原生游戏，所有游戏源码与历史提交已统一收敛于本仓库中管理。

## 目录结构

- [`OLD_GAMES_SPEC.md`](./OLD_GAMES_SPEC.md) — 游戏即插即用容器协议（Tier A 零配置发现 + Tier B `old-game.json` 清单）
- [`old-games-hub/`](./old-games-hub/) — 原生 macOS 游戏启动台容器源码（Swift 6 + AppKit / SwiftUI + FSEvents + SQLite3 WAL + GameController）
- 17 款原生游戏目录：
  - `dad-n-me`
  - `double-edged-game`
  - `duo-zombie-heroes`
  - `fireboy-watergirl`
  - `flash-brawlers`
  - `hammer-of-thor`
  - `hobo-brawl`
  - `mario-combat`
  - `mini-warriors`
  - `pirate-legion-treasure`
  - `plants-vs-zombies`
  - `pvz-2`
  - `pvz-fusion`
  - `pvz-hybrid`
  - `run-and-gun-classics`
  - `super-mario`
  - `tank-classics`

## 克隆与使用

```zsh
# 一键克隆容器与全部 17 款游戏源码
git clone https://github.com/Daijunfan/Aexus-Game.git
cd Aexus-Game

# 编译安装游戏容器 App (/Applications/Old Games.app + ~/.local/bin/old-games)
cd old-games-hub
./scripts/package_app.sh
```
