import OldGamesArcadeCore

public enum Pack02Games {
    public static let all: [Cartridge] = First.games + Second.games + Third.games + [
        Cartridge("pack02-13","虚拟战士2","Virtua Fighter 2","对战格斗",
                  "方向控距，攻击出拳。前＋攻击掌底，下＋攻击扫腿。副键防御，防御＋攻击背负投。逼对手跌出擂台或击倒，先下两局者胜。二方任意操作加入。",
                  make: { VirtuaBout($0) }, demo: { tick in
            var i = InputFrame()
            if tick < 32 || (64..<83).contains(tick) { i.held.insert(.right) }
            if [21,51,78,109].contains(tick) { i.pressed.insert(.action) }
            if (45..<60).contains(tick) { i.held.insert(.down) }
            if (95..<112).contains(tick) { i.held.insert(.alt) }
            return i
        }),
        Cartridge("pack02-14","任天堂明星大乱斗","Super Smash Bros.","对战格斗",
                  "上跳，空中再按上二段跳；方向＋攻击重击，副键举盾，上＋副键喷射回场。攻击累积对手百分比，击飞或迫其坠落三次。二方任意操作加入。",
                  make: { StarStocks($0) }, demo: { tick in
            var i = InputFrame()
            if tick < 37 || (66..<90).contains(tick) { i.held.insert(.right) }
            if [18,64,105].contains(tick) { i.pressed.insert(.action) }
            if [48,86].contains(tick) { i.pressed.insert(.up) }
            if tick >= 85 && tick < 90 { i.held.insert(.alt) }
            return i
        }),
        Cartridge("pack02-15","武士道之刃","Bushido Blade","对战格斗",
                  "上、下选剑势，点副键归中段，按住架剑。后＋副键撤步。攻击挥刀，腕伤缩短剑程，足伤影响步法。乘破绽取一本。二方任意操作加入。",
                  make: { BambooDuel($0) }, demo: { tick in
            var i = InputFrame()
            // A two-player exchange: meet at sword distance, parry high,
            // then let the first fighter change levels before both disengage.
            if tick < 20 { i.held.insert(.right); i.held.insert(.p2Left) }
            if tick == 1 { i.pressed.formUnion([.up, .p2Up]) }
            if (20..<59).contains(tick) { i.held.insert(.p2Alt) }
            if tick == 24 { i.pressed.insert(.action) }
            if (67..<90).contains(tick) { i.held.insert(.down) }
            if tick == 72 { i.pressed.insert(.action) }
            if (95..<118).contains(tick) { i.held.formUnion([.left, .p2Right]) }
            if tick == 96 { i.pressed.insert(.p2Alt) }
            return i
        })
    ]
}
