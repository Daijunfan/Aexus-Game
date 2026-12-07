# Flash 实时补丁

每个作品保留原始 original.swf。两种启动模式都加载同一个 live.swf。宿主通过 Flash ExternalInterface 调用 tankConfigure，更改或读取本局掩码。目录中的 godFile 和 godSHA256 是兼容既有 CLI 的字段名。

运行 python3 scripts/swf/live/build.py --ffdec /path/to/ffdec 重新构建。生成器首先核对原始 SWF 的 SHA-256。9 款 AVM1 游戏由 live/bridge.as 与 live/avm1.json 注入逐作变量和方法钩子。其余 5 款 AVM2 游戏由 live/LiveABC.java 在相应的伤害、燃料和升级逻辑中插入条件，并重定位分支与异常处理表。生成器更新目录中可用开关及文件哈希。

同目录的旧静态补丁脚本记录历史版本。当前发行流程打包 live.swf。

实测命令为 python3 -B scripts/verify_original/flash-effects.py --ffdec /path/to/ffdec。9 款 AVM1 在原作战斗帧调用受击、销毁或资源逻辑；5 款 AVM2 从发行文件的实际方法提取标量条件段，在同一 Ruffle 虚拟机执行开、关、恢复三次运算。探针只进入临时测试电影。
