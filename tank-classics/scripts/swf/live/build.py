"""Build the single playable movie for each Flash edition from its archived original.

FFDEC_HOME points to an extracted JPEXS 26.6 distribution. Java is a build-time
dependency only. This generator keeps the original tag stream intact except for
the bridge and the specifically instrumented ABC blocks.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import struct
import subprocess
import tempfile
import zlib

HERE = Path(__file__).resolve().parent
PLAYER = HERE.parents[2] / "OriginalPlayer"

def tag(kind, data):
    return struct.pack("<HI", kind << 6 | 63, len(data)) + data

def u30(n):
    return bytes([n]) if n < 128 else bytes([(n & 127) | 128]) + u30(n >> 7)

def bootstrap():
    # Public package slot 1 holds the mask. tankConfigure(-1) reads it.
    strings = [b"tankClassicLiveBits",b"flash.external",b"ExternalInterface",b"addCallback",b"tankConfigure"]
    pool = b"\1\1\1" + u30(6) + b"".join(u30(len(s))+s for s in strings)
    pool += bytes.fromhex("03 16 00 16 02 01 04 07 01 01 07 02 03 07 01 04")
    methods = bytes.fromhex("02 00 00 00 00 01 00 00 00 00")
    scripts = bytes.fromhex("00 00 01 00 01 01 00 01 00 00")
    init = bytes.fromhex("d0 30 60 02 2c 05 40 01 4f 03 02 47")
    setter = bytes.fromhex("d0 30 d1 24 00 15 04 00 00 64 d1 6d 01 64 6c 01 48")
    def body(idx,stack,locals_,scope,code):
        return bytes((idx,stack,locals_,scope,scope+1))+u30(len(code))+code+b"\0\0"
    return b"\0\0\0\0TankClassics\0"+bytes.fromhex("10002e00")+pool+methods+scripts+b"\2"+body(0,3,1,0,init)+body(1,2,2,1,setter)

def movie(original, bridge, abc_dir, as3):
    data = zlib.decompress(original[8:]) if original[:3]==b"CWS" else original[8:]
    start = (5 + 4*(data[0]>>3) + 7)//8 + 4
    dest = bytearray(data[:start])
    pos, idx, inserted = start, 0, False
    while pos < len(data):
        begin=pos
        h,=struct.unpack_from("<H",data,pos);pos+=2
        kind,size=h>>6,h&63
        if size==63:
            size,=struct.unpack_from("<I",data,pos);pos+=4
        content=data[pos:pos+size];pos+=size
        if not inserted and kind in (1,12,59,82):
            dest.extend(tag(82 if as3 else 12,bridge))
            inserted=True
        if kind==82:
            replacement=abc_dir / f"{idx}.abc";idx+=1
            if replacement.exists():
                dest.extend(tag(kind,content[:content.index(0,4)+1]+replacement.read_bytes()))
                continue
        dest.extend(data[begin:pos])
    assert inserted
    return b"CWS"+bytes([max(8,original[3])])+struct.pack("<I",len(dest)+8)+zlib.compress(dest,9)

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ffdec",default=os.environ.get("FFDEC_HOME"),required="FFDEC_HOME" not in os.environ)
    args=parser.parse_args()
    cat_path=PLAYER/"catalog.json"; cat=json.loads(cat_path.read_text())
    avm1=json.loads((HERE/"avm1.json").read_text())
    template=(HERE/"bridge.as").read_text()
    with tempfile.TemporaryDirectory(prefix="tank-classics-bytecode-") as tmp:
        work=Path(tmp)
        cp=str(Path(args.ffdec).resolve()/"lib/*")+os.pathsep+str(work)
        subprocess.run(["javac","-cp",cp,"-d",str(work),*map(str,HERE.glob("*.java"))],check=True)
        for game in cat["games"]:
            if game["runtime"]!="swf":continue
            gid=game["id"]; orig=PLAYER/game["originalFile"]
            content=orig.read_bytes()
            assert hashlib.sha256(content).hexdigest()==game["originalSHA256"]
            out=work/gid;out.mkdir()
            java=["java","-Djava.awt.headless=true","-cp",cp]
            if gid in avm1:
                source=out/"main.as";source.write_text(template.replace("GAME_LOGIC","\n".join(avm1[gid])))
                subprocess.run(java+["CompileActions",str(source),str(out/"action")],check=True)
                bridge=(out/"action").read_bytes()
                mask={"tank-trouble":1,"maze-wii-tanks":1,"maze-super-tank":5}.get(gid,7)
            else:
                mask=int(subprocess.check_output(java+["LiveABC",gid,str(orig),str(out)],text=True).strip().splitlines()[-1])
                assert mask== (3 if gid=="indestructotank-ae" else 7),(gid,mask)
                bridge=bootstrap()
            live=orig.with_name("live.swf")
            live.write_bytes(movie(content,bridge,out,gid not in avm1))
            game["godFile"]=str(live.relative_to(PLAYER));game["godSHA256"]=hashlib.sha256(live.read_bytes()).hexdigest()
            titles=["无限生命 / 护甲","无限升级资源","一击必杀"]
            if gid.startswith("indestructotank"):titles[:2]=["无限燃料","无限升级经验"]
            if gid=="tank-2010":titles[1]="无限炮弹 / 地雷"
            if gid=="tank-trouble":titles[0]="1P 免疫摧毁"
            if gid=="ballistics-big-battle-tanks":titles[0]="人类玩家免伤"
            if gid.startswith("bubble-tanks"):titles[1]="无限进化泡泡" if gid!="bubble-tanks-arenas" else "无限组装点数"
            game["liveOptions"]=[{"id":key,"title":titles[i],"bit":1<<i} for i,key in enumerate(("life","funds","hit")) if mask & (1<<i)]
            game["godModeDescription"]=" · ".join(o["title"] for o in game["liveOptions"])
            print(gid,mask,flush=True)
    cat["version"]="2.0.0"
    cat_path.write_text(json.dumps(cat,ensure_ascii=False,indent=2)+"\n")
if __name__=="__main__":main()
