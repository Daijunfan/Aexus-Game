import OldGamesArcadeCore

private func click(_ x: Double,_ y: Double,_ down: Bool) -> InputFrame {
    InputFrame(held:[.click],pressed:down ? [.click]:[],x:x,y:y)
}
private func press(_ b: Button) -> InputFrame { InputFrame(held:[b],pressed:[b]) }

public enum Pack09Games {
    public static let all: [Cartridge] = [
        Cartridge("pack09-01","愤怒的小鸟","Angry Birds","物理机关","从弹弓向左下拖动并松开，击塌木架、清除小猪。左右调力度、上下调角度，空格发射。",
            make:{ Slingshot($0) },demo:{ t in if t<13{return click(91,364,t==0)};return InputFrame() }),
        Cartridge("pack09-02","割绳子","Cut the Rope","物理机关","划过绳索切断，让糖果摆入绿色怪兽嘴中。点击气泡可戳破；空格依次剪绳。",
            make:{ Candy($0) },demo:{ t in return t==2 ? press(.action):InputFrame() }),
        Cartridge("pack09-03","黄金矿工","Gold Miner","物理机关","观察钳爪角度，按空格或点击放钩。黄金越重卷扬越慢，限时达到矿值目标。",
            make:{ Miner($0) },demo:{ t in return t==9 ? press(.action):InputFrame() }),
        Cartridge("pack09-04","掘地求升","Getting Over It","物理机关","移动鼠标或左右键转动锤柄，让锤头抵住岩台，再旋转支撑身体前进。副键松锤。",
            make:{ Climber($0) },demo:{ t in return InputFrame(held:[.right]) }),
        Cartridge("pack09-05","小鳄鱼爱洗澡","Where's My Water?","物理机关","按住鼠标挖土，将左上方的水引入底部绿色集水口。箭头可移动光标、空格挖土。",
            make:{ Aqueduct($0) },demo:{ t in let u=Double(t)/119;return click(170+490*u,153+323*u,t==0) }),
        Cartridge("pack09-06","黏黏世界","World of Goo","物理机关","点击两个已有黏球附近搭建三角支架；让桥头靠近管道并留出三个可撤离黏球。",
            make:{ GooBridge($0) },demo:{ t in return t==3 ? click(341,354,true):InputFrame() }),
        Cartridge("pack09-07","粉碎城堡","Crush the Castle","物理机关","空格或点击开始抛臂，再按一次释放石弹。摧毁石墙让守军坠落，或直接命中守军。",
            make:{ Siege($0) },demo:{ t in return (t==1 || t==62) ? press(.action):InputFrame() }),
        Cartridge("pack09-08","四键跑步","QWOP","物理机关","左右键分别前摆两条大腿，上下键分别弯曲两侧小腿。交替迈步，保持平衡过线。",
            make:{ Sprinter($0) },demo:{ t in return InputFrame(held:t<65 ? [.left,.down]:[.right,.up]) }),
        Cartridge("pack09-09","重力自行车","Gravity Defied","物理机关","上键或空格加油，下键刹车，左右键控制车身前后倾角。双轮着陆抵达终点。",
            make:{ TrialBike($0) },demo:{ t in return InputFrame(held:[.up]) }),
        Cartridge("pack09-10","疯狂机器","The Incredible Machine","物理机关","从底栏选部件，再点击图纸安装。水平槽装传送带，竖槽装滑轮，最后装风扇；点击 RUN 或按空格试机。",
            make:{ Machine($0) },demo:{ t in if t==2{return click(260,365,true)};if t==9{return click(507,365,true)};if t==16{return click(620,193,true)};return t==22 ? press(.action):InputFrame() }),
        Cartridge("pack09-11","蜡笔物理学","Crayon Physics Deluxe","物理机关","按住鼠标画刚体木条，将两侧坡道相接。空格开始，落下的木条和球遵循重力，送球碰星。",
            make:{ Crayons($0) },demo:{ t in if t<50 {return click(225+Double(t)*8.2,306+Double(t)*2.1,t==0)};return t==55 ? press(.action):InputFrame() }),
        Cartridge("pack09-12","睡着的盒子","Wake Up the Box","物理机关","沿木梁移动鼠标并点击添加砝码，利用转矩倾覆盒子。键盘可用左右键和空格。",
            make:{ Sleeper($0) },demo:{ t in return t==2 ? click(605,279,true):InputFrame() }),
        Cartridge("pack09-13","平衡球","Neverball","物理机关","方向键或按住鼠标倾斜台面。绕过孔洞、收齐金币，再进入 OUT。",
            make:{ Marble($0) },demo:{ t in return InputFrame(held:[.up,.right]) }),
        Cartridge("pack09-14","幻幻球","Peggle","物理机关","鼠标或左右键瞄准，点击或空格发射。清除橙钉过关，接球篮可返还弹珠。",
            make:{ Pegboard($0) },demo:{ t in return t==2 ? click(387,282,true):InputFrame() }),
        Cartridge("pack09-15","画线骑士","Line Rider","物理机关","按住鼠标绘制多段雪道，松开抬笔，按空格开始滑行。用平滑坡度引导骑手触碰旗门。",
            make:{ Sled($0) },demo:{ t in if t<60{return click(218+Double(t)*8,201+Double(t)*2.7,t==0)};return t==64 ? press(.action):InputFrame() })
    ]
}
