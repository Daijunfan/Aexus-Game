#!/usr/bin/env python3
"""Derive BurstFilms' 2003 Rampage invincible variant from pinned original bytes.

Seven contact gates used to send _root.mario to its death animation. Replacing
Not+If with Pop+Jump consumes the hitTest Boolean and skips exactly that lethal
block. Shot collision, enemy death, scrolling, score, music and menus remain
byte-for-byte untouched. --observe creates temporary QA-only copies.
"""
import argparse
import hashlib
import json
import struct
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GAME = ROOT / "OriginalPlayer/games/super-mario-rampage"
ORIGINAL_SHA256 = "4342bcbdebac45b81d120194dde314bfb242a7949e23ebe60aa319552fd63df3"
GATE = bytes.fromhex("129d02001b000996020008021c96020008034e208c05006465616400068b010000")
EXPECTED_GATES = 7

def patch(movie):
    if hashlib.sha256(movie).hexdigest() != ORIGINAL_SHA256:
        raise ValueError("unexpected Super Mario Rampage publisher/archival bytes")
    if movie[:4] != b"FWS\x05":
        raise ValueError("expected Flash 5 uncompressed original")
    offsets, cursor = [], 0
    while (cursor := movie.find(GATE, cursor)) >= 0:
        offsets.append(cursor)
        cursor += len(GATE)
    if len(offsets) != EXPECTED_GATES:
        raise ValueError(f"expected seven contact gates, found {len(offsets)}")
    out = bytearray(movie)
    for offset in offsets:
        out[offset] = 0x17 # Pop the Boolean left by hitTest.
        out[offset+1] = 0x99 # Same-width unconditional jump, same destination.
    return bytes(out), offsets

def push_string(s):
    b=b"\0"+s.encode("ascii")+b"\0"
    return b"\x96"+struct.pack("<H",len(b))+b

def true_collision_trace(mode,context):
    out=push_string("QA_HIT game=super-mario-rampage mode="+mode+" collision=true site="+context)
    for label,path in (("playerFrame","mario._currentframe"),("x","mario._x"),("y","mario._y"),("rootFrame","_currentframe"),("kills","killed")):
        out+=push_string(" "+label+"=")+b"\x21"+push_string("_root")+b"\x1c"
        for member in path.split("."):out+=push_string(member)+b"\x4e"
        out+=b"\x21"
    out+=b"\x26"
    # Preserve the original hitTest Boolean. Only true contact emits a line.
    return b"\x4c\x12\x9d\x02\x00"+struct.pack("<h",len(out))+out

def insert_actions(data,insertions):
    out=bytearray(data);pos=0;boundaries={0,len(data)}
    while pos<len(data):
        op=data[pos];end=pos+1
        if op>=0x80:end+=2+struct.unpack_from("<H",data,pos+1)[0]
        if end>len(data):raise ValueError("bad AVM1 action")
        boundaries.add(pos);boundaries.add(end)
        if op in (0x99,0x9d):
            target=end+struct.unpack_from("<h",data,pos+3)[0]
            new_source_end=end+sum(len(v) for k,v in insertions.items() if k<=pos)
            new_target=target+sum(len(v) for k,v in insertions.items() if k<target)
            struct.pack_into("<h",out,pos+3,new_target-new_source_end)
        pos=end
    if not set(insertions).issubset(boundaries):raise ValueError("insertion splits action")
    for pos,value in sorted(insertions.items(),reverse=True):out[pos:pos]=value
    return bytes(out)

class Bits:
    def __init__(self,data,pos):self.data,self.p=data,pos*8
    def read(self,n):
        v=0
        for _ in range(n):v=(v<<1)|((self.data[self.p//8]>>(7-self.p%8))&1);self.p+=1
        return v
    def align(self):return (self.p+7)//8

def matrix_end(data,pos):
    b=Bits(data,pos)
    if b.read(1):b.read(b.read(5)*2)
    if b.read(1):b.read(b.read(5)*2)
    b.read(b.read(5)*2)
    return b.align()

def color_end(data,pos):
    b=Bits(data,pos);add,mul,n=b.read(1),b.read(1),b.read(4);b.read((add+mul)*4*n);return b.align()

def tag(code,data):
    return (struct.pack("<H",code*64+len(data)) if len(data)<63 else struct.pack("<HI",code*64+63,len(data)))+data

def observed(original,mode):
    variant,_=patch(original)
    movie=original if mode=="original" else variant
    data=movie[8:];count=0
    gate=GATE if mode=="original" else b"\x17\x99"+GATE[2:]
    def actions(buf,context):
        nonlocal count
        if gate not in buf:return buf
        pos=buf.index(gate)
        if buf.find(gate,pos+1)>=0:raise ValueError("multiple gates in one enemy")
        count+=1
        return insert_actions(buf,{pos:true_collision_trace(mode,context)})
    def place(buf,context):
        flags=buf[0]
        if not flags&128:return buf
        pos=3
        if flags&2:pos+=2
        if flags&4:pos=matrix_end(buf,pos)
        if flags&8:pos=color_end(buf,pos)
        if flags&16:pos+=2
        name=""
        if flags&32:end=buf.index(0,pos);name=buf[pos:end].decode("latin1");pos=end+1
        if flags&64:pos+=2
        pos+=4 # Reserved UI16 + AllEventFlags UI16 in SWF5.
        out=bytearray(buf[:pos])
        while True:
            event=struct.unpack_from("<H",buf,pos)[0];pos+=2
            if not event:out+=b"\0\0";break
            size=struct.unpack_from("<I",buf,pos)[0];pos+=4
            changed=actions(buf[pos:pos+size],context+"/"+name)
            out+=struct.pack("<HI",event,len(changed))+changed;pos+=size
        if pos!=len(buf):raise ValueError("clip trailing data")
        return bytes(out)
    def timeline(buf,sprite=None):
        pos=0;out=bytearray();frame=1
        while pos<len(buf):
            start=pos;h=struct.unpack_from("<H",buf,pos)[0];pos+=2;code,size=h>>6,h&63
            if size==63:size=struct.unpack_from("<I",buf,pos)[0];pos+=4
            p=buf[pos:pos+size];context=f"s{sprite or 0}f{frame}"
            if code==39:q=p[:4]+timeline(p[4:],struct.unpack_from("<H",p)[0])
            elif code==26:q=place(p,context)
            else:q=p
            out+=buf[start:pos+size] if q==p else tag(code,q)
            pos+=size
            if code==1:frame+=1
        return bytes(out)
    first=(5+4*(data[0]>>3)+7)//8+4
    body=data[:first]+timeline(data[first:])
    if count!=EXPECTED_GATES:raise ValueError(f"observed only {count} collision sites")
    return b"FWS\x05"+struct.pack("<I",len(body)+8)+body

def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--out",type=Path)
    ap.add_argument("--observe",choices=["original","invincible"],help="Create QA-only true-contact traces; never writes shipped resources.")
    args=ap.parse_args()
    source=(GAME/"original.swf").read_bytes()
    if args.observe:
        dest=args.out or ROOT/f"Discussion/.seats/M8/super-mario-rampage-{args.observe}-observed.swf"
        if not dest.resolve().is_relative_to((ROOT/"Discussion").resolve()) and not str(dest.resolve()).startswith(("/private/tmp/","/tmp/")):
            raise ValueError("diagnostic copies must be under Discussion or /tmp")
        variant=observed(source,args.observe)
        dest.parent.mkdir(parents=True,exist_ok=True);dest.write_bytes(variant)
        print(json.dumps({"output":str(dest),"sha256":hashlib.sha256(variant).hexdigest(),"mode":args.observe,"diagnostic":True,"collisionSites":7}))
        return
    variant,offsets=patch(source)
    dest=args.out or GAME/"invincible.swf"
    dest.parent.mkdir(parents=True,exist_ok=True);dest.write_bytes(variant)
    report={
        "game":"super-mario-rampage","originalSHA256":ORIGINAL_SHA256,
        "invincibleSHA256":hashlib.sha256(variant).hexdigest(),
        "method":"Seven player-contact Not+If gates become stack-balanced Pop+Jump; lethal branch bypassed.",
        "changedBytes":14,"originalFileOffsets":offsets,"before":"12 9d","after":"17 99",
        "doesNotChange":["enemy shot collisions","enemy death","movement","scrolling","score","sound","menus"],
        "observer":{"fields":["_currentframe","mario._currentframe","mario._x","mario._y","killed","points","coins"],
                    "damageGate":"Immediately before each listed offset, the stack contains the real hitTest(_root.mario.hit) Boolean.",
                    "battleRootFrame":3,"aliveMarioFrame":1,
                    "death":"mario moves beyond frame 1 through a death animation; root later reaches frame 4.",
                    "diagnosticCommand":"python3 scripts/swf/super-mario-rampage.py --observe original|invincible --out Discussion/.seats/M8/<name>.swf"},
        "verification":"Static bytecode derivation complete; runtime validation is Manager-only."
    }
    (GAME/"patch.json").write_text(json.dumps(report,ensure_ascii=False,indent=2)+"\n")
    print(json.dumps({"output":str(dest),"sha256":report["invincibleSHA256"],"gates":len(offsets)}))

if __name__=="__main__":main()
