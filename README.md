# Aexus-Game

macOS 原生怀旧游戏容器（`Old Games.app` / `old-games` CLI）与全部独立游戏仓库集合。

每个游戏均由独立的 Git 仓库管理，并以 Git Submodule 挂载于本容器根目录；容器本身（[`old-games-hub/`](./old-games-hub/) 与 [`OLD_GAMES_SPEC.md`](./OLD_GAMES_SPEC.md)）实时自动发现、构建、启动并统计所有独立游戏。

## 目录结构

- [`OLD_GAMES_SPEC.md`](./OLD_GAMES_SPEC.md) — 游戏即插即用容器协议（Tier A 零配置发现 + Tier B `old-game.json` 清单）
- [`old-games-hub/`](./old-games-hub/) — 原生 macOS 游戏启动台容器源码（Swift 6 + AppKit / SwiftUI + FSEvents + SQLite3 WAL + GameController）
- 17 个独立游戏 Git Submodule：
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
# 克隆容器与全部独立游戏子模块
git clone --recursive https://github.com/Daijunfan/Aexus-Game.git
cd Aexus-Game

# 或在已克隆容器后拉取子模块
git submodule update --init --recursive

# 编译安装游戏容器 App (/Applications/Old Games.app + ~/.local/bin/old-games)
cd old-games-hub
./scripts/package_app.sh
```

## 单独开发某个游戏

每个游戏子目录都是完整的独立 Git 仓库，可直接进入目录独立提交与推送：

```zsh
cd super-mario
git status
# ... 开发、提交并推送到该游戏自己的远端仓库 ...

# 回到容器根目录更新子模块指针
cd ..
git add super-mario
git commit -m "chore: bump super-mario submodule"
git push
```
