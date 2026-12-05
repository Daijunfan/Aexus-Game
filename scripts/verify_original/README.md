# 原版实机输入验收

在仓库根目录执行以下命令。需 Python 3.9 或更高版本、Node.js 22.12 或更高版本，以及本机 Google Chrome。浏览器自动化依赖固定为 `puppeteer-core@26.0.0`，仅安装在本目录，App 打包不使用它。

```sh
npm --prefix scripts/verify_original install
node scripts/verify_original/verify.cjs --out /tmp/hobo-campaign-01
```

省略 `--out` 会新建系统临时目录并打印绝对路径。指定的目录须为空，以便每次证据仅对应一次验收。`--chrome PATH` 或 `CHROME_PATH` 指定 Chrome 可执行文件。默认时限 60 分钟，可用 `--minutes 90` 调整。浏览器以无头、静音模式启动，舞台为 600×450，按 2× 比例得到 1200×900 截图。

`observer.py` 从仓库的 `OriginalPlayer/original.swf` 读取发行字节，校验 SHA-256 为 `bac2ce02a078dad91d91144a576bacdfb4e872fd2d6ef2b053eb472df84cba35`，在证据目录生成带只读 trace 的派生影片。只向原时间轴追加场景及变量观测。验收入口在临时回环地址提供项目自带的页面、播放器和该副本。对局从无密码 Easy 开始，通过鼠标操作菜单和键盘控制角色，`fighter.cjs` 根据所见位置、血量和动作决定下一组键。每次运行固定使用启动时的策略版本。

成功须在同一次存活的对局中依次观察到战斗根帧 10、11、12、13，期间三次经过检查点根帧 7。每一章都要读到玩家坐标与关卡变量；最终战最后观测到的 level 须为 20.4，紧接着进入根帧 8 并读到有效结局子帧。Game Over 会清空本次的路线证据。八次死亡、超时、观测中断或不符合顺序均以非零状态结束。

证据目录包含 `events.jsonl` 的场景、战斗观测和输入记录，`result.json` 的结果，以及对应的 `ending.png` 或可取得的 `incomplete.png`。死亡时另存当轮截图。结果记录策略修订号，失败文件保留错误原因。开发验收只用此目录及工作树 `OriginalPlayer`，安装包与玩家存档独立于本工具。

## 按原版帧步进

同一入口加 `--stepped` 即可加速完整对局，例如 `node scripts/verify_original/verify.cjs --stepped --out /tmp/hobo-stepped-01`。Chrome 仍接收真实按键和鼠标事件。每步推进宿主动画时钟 40 毫秒，每两步更新一次战斗按键，菜单的鼠标按下维持一帧。原片元数据须为 25 fps；每连续 100 个有效战斗步检查观测帧数落在 96–104。事件记录包括步号与采样结果，通关判据和策略文件与原速模式相同。`--minutes` 始终表示实际经过的分钟。两种模式均从无密码开局开始。

## 七代合集的双模式验收

从仓库根执行 `npm ci --prefix scripts/verify_original`，再执行下方命令。默认验收七部作品的两种模式。可通过 `--edition hobo7`、`--mode god` 缩小范围，`--player` 可指向已安装 App 的 OriginalPlayer 目录。每次使用新的空输出目录。

```sh
node scripts/verify_original/collection.cjs --difficulty easy --hits 3 --out /tmp/hobo-easy
node scripts/verify_original/collection.cjs --difficulty normal --hits 6 --out /tmp/hobo-normal
node scripts/verify_original/collection.cjs --difficulty hard --hits 10 --out /tmp/hobo-hard
```

每个组合都加载实际发布的 HTML、JavaScript 与 WASM。第一次运行从该模式 SWF 生成只读观察副本。验收从预载画面经主菜单、难度选择和开场进入真实战斗，逐帧读取实际难度、玩家 HP、位置、攻击动作和敌人状态。每次执行原作扣血指令时，探针记录原始伤害量与写入后的真实 HP。原版必须实际受伤，无限生命版每次受击后和每个采样帧均须保持 30 HP。两种模式均需能移动、攻击并击败敌人。

第二次运行用该模式的完整发行字节重放菜单及开场输入，校验实际请求的文件与 SHA-256，导出 1200×900 标题、战斗画面，与观察副本的对应帧比对。验收要求静音、无外部请求、无新窗口及无控制台错误。每次输出包含逐击事件、逐段输入、截图和 JSON，`--capture-only` 的输出只代表采图。正式发行验收摘要在同目录的 `collection-results.json`。

可加 `--last-checkpoint` 通过原作文本输入框和 Go 按钮提交该代第三个续关码。该模式要求战斗从根帧 13（第四章）开始，再执行同样的受击、移动、攻击、击倒及发行字节回放检查。
