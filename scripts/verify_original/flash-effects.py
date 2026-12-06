"""Headless Flash effect regression. Test callbacks exist only in temporary movies."""
import argparse
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
PLAYER = HERE.parents[1] / "OriginalPlayer"
LIVE = HERE.parent / "swf/live"
spec = importlib.util.spec_from_file_location("tank_swf", LIVE / "build.py")
builder = importlib.util.module_from_spec(spec)
spec.loader.exec_module(builder)

# Each test enters the original timeline before exercising its damage or resources.
CASES = {
    "ballistics-power-tank": (6, """
        var life = _root.lives; var dmg = _root.damage; var funds = _root.numberOfUpgrades;
        if (life != 5 || dmg != 20 || funds != 0) return "game variables unavailable";
        tc.configure(7); _root.lives--; _root.numberOfUpgrades--;
        if (_root.lives != life || _root.numberOfUpgrades != 9999 || _root.damage != 99999)
            return "on "+[_root.lives,_root.numberOfUpgrades,_root.damage];
        tc.configure(0); _root.lives--;
        if (_root.lives != life-1 || _root.numberOfUpgrades != funds || _root.damage != dmg)
            return "off "+[_root.lives,_root.numberOfUpgrades,_root.damage];"""),
    "bubble-tanks-1": (15, """
        var game=_root.game;
        if (typeof(game.AvatarHit) != "function") return "missing avatar";
        game.avatarLife=20; tc.configure(1); game.AvatarHit(1);
        if (game.avatarLife != 20) return "on "+game.avatarLife;
        tc.configure(0); game.AvatarHit(1);
        if (game.avatarLife != 17) return "off "+game.avatarLife;"""),
    "bubble-tanks-2": (15, """
        if (_root.game == undefined) _root.GameSetup();
        var life=_root.game.avatarLife;
        if (typeof(life.Get) != "function") return "missing avatar";
        life.Set(20); tc.configure(1); life.Set(10);
        if (life.Get() != 20) return "on "+life.Get();
        tc.configure(0); life.Set(10);
        if (life.Get() != 10) return "off "+life.Get();"""),
    "tank-trouble": (41, """
        if (typeof(_root.destroyTank) != "function") return "missing destroyTank";
        _root.aliveCount=3; tc.configure(1); _root.destroyTank(0);
        if (_root.aliveCount != 3) return "player1 "+_root.aliveCount;
        _root.destroyTank(1);
        if (_root.aliveCount != 2) return "player2 "+_root.aliveCount;
        tc.configure(0); _root.destroyTank(0);
        if (_root.aliveCount != 1) return "off "+_root.aliveCount;"""),
    "maze-super-tank": (71, """
        if (typeof(_root.hurt) != "function" || typeof(_root.player) != "movieclip") return "missing player";
        _root.player._alpha=100; tc.configure(1); _root.hurt(1);
        if (_root.player._alpha < 99) return "on "+_root.player._alpha;
        tc.configure(0); _root.hurt(1);
        if (_root.player._alpha != 25) return "off "+_root.player._alpha;"""),
    "indestructotank-1": (9, """
        var tank=_root.barry;
        if (typeof(tank.fuel)!="number" || typeof(tank.totalEXP)!="number") return "missing fuel";
        var fuel=tank.fuel; var exp=tank.totalEXP;
        tc.configure(3); tank.fuel-=2; tank.totalEXP-=10;
        if (tank.fuel!=fuel || tank.totalEXP!=99999) return "on "+[tank.fuel,tank.totalEXP];
        tc.configure(0); tank.fuel-=2;
        if (tank.fuel!=fuel-2 || tank.totalEXP!=exp) return "off "+[tank.fuel,tank.totalEXP];"""),
    "maze-wii-tanks": (1, """
        if (typeof(_root.addPlayer) != "function") return "missing player constructor";
        if (_root.tank_container.player == undefined) _root.addPlayer(200,200);
        var p=_root.tank_container.player;
        if (typeof(p.isDestroyed) != "number") return "missing player";
        tc.configure(1); p.isDestroyed=1;
        if (p.isDestroyed!=0) return "on "+p.isDestroyed;
        tc.configure(0); p.isDestroyed=1;
        if (p.isDestroyed!=1) return "off "+p.isDestroyed;"""),
    "indestructotank-2": (19, """
        var tank=_root.GAME.barry;
        if (typeof(tank.fuel)!="number" || typeof(tank.totalEXP)!="number") return "missing fuel";
        var fuel=tank.fuel; var exp=tank.totalEXP;
        tc.configure(3); tank.fuel-=2; tank.totalEXP-=10;
        if (tank.fuel!=fuel || tank.totalEXP!=99999) return "on "+[tank.fuel,tank.totalEXP];
        tc.configure(0); tank.fuel-=2;
        if (tank.fuel!=fuel-2 || tank.totalEXP!=exp) return "off "+[tank.fuel,tank.totalEXP];"""),
    "tank-2010": (17, """
        var p=_root.eng.tank0;
        if (typeof(p.armor)!="number") return "missing armor at "+_root._currentframe;
        var armor=p.armor; var charges=p.charges;
        tc.configure(3); p.armor-=5; p.charges--;
        if (p.armor!=armor || p.charges!=99) return "on "+[p.armor,p.charges];
        tc.configure(0); p.armor-=5;
        if (p.armor!=armor-5 || p.charges!=charges) return "off "+[p.armor,p.charges];"""),
}

def avm2_probe(guards):
    # A companion ABC runs scalar guards read from the shipping game's damage / shop methods.
    # Public names are resolved across ABCs by Ruffle, as they are in the game.
    u=builder.u30
    values=list(dict.fromkeys(value for _,op,value in guards if op=="pushint"))
    pool=u(len(values)+1)+b"".join(u(n) for n in values)+b"\1\1"
    strings=[b"tankClassicLiveBits",b"flash.external",b"ExternalInterface",b"addCallback",b"tankEffectProbe"]
    pool+=u(6)+b"".join(u(len(s))+s for s in strings)+bytes.fromhex("03 16 00 16 02 01 04 07 01 01 07 02 03 07 01 04")
    methods=bytes.fromhex("02 00 00 00 00 01 00 00 00 00")
    script=bytes.fromhex("00 00 01 00 00")
    init=bytes.fromhex("d0 30 60 02 2c 05 40 01 4f 03 02 47")
    code=bytearray.fromhex("d0 30")
    for index,(bit,op,value) in enumerate(guards):
        effect={"pushbyte":lambda:b"\x29\x24"+bytes([value]),"pushint":lambda:b"\x29\x2d"+u(1+values.index(value)),"increment":lambda:b"\x91"}[op]()
        block=bytes((0x24,13,0x60,1,0x24,bit,0xa8,0x12))+len(effect).to_bytes(3,"little")+effect+b"\x48"
        code+=bytes((0xd1,0x24,index,0x14))+len(block).to_bytes(3,"little")+block
    code+=bytes.fromhex("24 00 48")
    def body(i,locals_,scope,raw):
        return bytes((i,4,locals_,scope,scope+1))+u(len(raw))+raw+b"\0\0"
    return b"\0\0\0\0TankProbe\0"+bytes.fromhex("10002e00")+pool+methods+script+b"\2"+body(0,1,0,init)+body(1,2,1,code)


def main():
    args=argparse.ArgumentParser(description=__doc__)
    args.add_argument("--ffdec",required=True,type=Path)
    opts=args.parse_args()
    catalog=json.loads((PLAYER/"catalog.json").read_text())
    with tempfile.TemporaryDirectory(prefix="tank-classics-effects-") as directory:
        tmp=Path(directory)
        for item in PLAYER.iterdir():
            if item.name!="editions": (tmp/item.name).symlink_to(item)
        cp=str(opts.ffdec.resolve()/"lib/*")+os.pathsep+str(tmp)
        subprocess.run(["javac","-cp",cp,"-d",str(tmp),str(LIVE/"CompileActions.java"),str(HERE/"ReadLiveGuards.java")],check=True)
        jobs={}
        for g in catalog["games"]:
            if g["runtime"] != "swf": continue
            if g["id"] not in CASES:
                live=PLAYER/g["godFile"]
                raw=subprocess.check_output(["java","-Djava.awt.headless=true","-cp",cp,"ReadLiveGuards",str(live)],text=True)
                guards=[(int(bit),op,int(value)) for bit,op,value in (line.split() for line in raw.splitlines())]
                if not guards: raise ValueError("Missing scalar game guards: "+g["id"])
                movie=tmp/g["godFile"]; movie.parent.mkdir(parents=True,exist_ok=True)
                movie.write_bytes(builder.movie(live.read_bytes(),avm2_probe(guards),tmp,True))
                jobs[g["id"]]=[{"option":{1:"life",2:"funds",4:"hit"}[bit],"on":14 if op=="increment" else val} for bit,op,val in guards]
                continue
            frame,body=CASES[g["id"]]
            src=tmp/"probe.as"
            setup = '_root.gameMode="Classic";_root.fuelMax=2100;' if g["id"]=="indestructotank-2" else ""
            src.write_text('var probe={}; probe.run=function(frame){ if(frame>0){'+setup+'_root.gotoAndStop(frame);return "entered";} var tc=_global.tankClassicTrainer;'+body+'return "pass";};flash.external.ExternalInterface.addCallback("tankEffectProbe",probe,probe.run);')
            action=tmp/"probe.action"
            subprocess.run(["java","-Djava.awt.headless=true","-cp",cp,"CompileActions",str(src),str(action)],check=True)
            movie=tmp/g["godFile"]
            movie.parent.mkdir(parents=True,exist_ok=True)
            movie.write_bytes(builder.movie((PLAYER/g["godFile"]).read_bytes(),action.read_bytes(),tmp,False))
            jobs[g["id"]]=frame
        subprocess.run(["node",str(HERE/"flash-effects.cjs"),str(tmp),json.dumps(jobs)],check=True)

if __name__=="__main__": main()
