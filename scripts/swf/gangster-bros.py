#!/usr/bin/env python3
"""Pinned Gangster Bros. 1.1 player-only invincibility derivation (AVM1).

All 281 authored player-health subtraction operands become zero. Ten
player death handlers (nine campaign stages and the playable editor) are
replaced with last-safe-platform recovery, in world coordinates. Enemy
health, bullets, level exits, boss scripts, scoring and ammo are unchanged.
"""
import argparse
import hashlib
import json
import struct
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GAME = ROOT / "OriginalPlayer/games/gangster-bros"
ORIGINAL_SHA256 = "d687709c95987afbb2d20a7eb2eae786b71cb9a6ef30dc8d27d964a5e616b454"
EXPECTED_DAMAGE = {1:233, 2:38, 3:10}
CAMPAIGN_POOL = ["","_root","bottom","hitTest","health","isDead","lives","this","damage","gotoAndStop","dead","gameOver","gameOverTimer","timer"]
EDITOR_POOL = ["_root","editor","","bottom","hitTest","health","grav","_y","isDead","this","damage","gotoAndStop","dead"]

class Bits:
    def __init__(self, data, offset): self.data, self.p = data, offset*8
    def read(self, n):
        x=0
        for _ in range(n):
            x=(x<<1)|((self.data[self.p//8]>>(7-self.p%8))&1); self.p+=1
        return x
    def align(self): return (self.p+7)//8

def matrix_end(data, offset):
    b=Bits(data,offset)
    if b.read(1): b.read(2*b.read(5))
    if b.read(1): b.read(2*b.read(5))
    b.read(2*b.read(5))
    return b.align()

def color_end(data, offset):
    b=Bits(data,offset); add,mul,n=b.read(1),b.read(1),b.read(4)
    b.read(4*n*(add+mul)); return b.align()

def pool(data):
    if not data or data[0]!=0x88: return None
    n=struct.unpack_from("<H",data,1)[0]
    count=struct.unpack_from("<H",data,3)[0]
    values=data[5:3+n].split(b"\0")[:-1]
    if len(values)!=count: raise ValueError("bad constant pool")
    return [v.decode("latin1") for v in values]

def action(code, data=b""):
    return bytes([code]) + (struct.pack("<H",len(data))+data if code>=0x80 else b"")

def make_push(cp,*values):
    out=bytearray()
    for v in values:
        if isinstance(v,str):
            i=cp.index(v)
            out += bytes((8,i)) if i<256 else b"\x09"+struct.pack("<H",i)
        elif v is None: out += b"\x03"
        elif isinstance(v,bool): out += bytes((5,int(v)))
        elif isinstance(v,int): out += b"\x07"+struct.pack("<i",v)
        else: raise TypeError(v)
    return action(0x96,out)

def push_string(value):
    payload=b"\0"+value.encode("ascii")+b"\0"
    return action(0x96,payload)

def qa_trace(kind,mode,extra=""):
    out=push_string(f"{kind} game=gangster-bros mode={mode}"+extra)
    for label,path in (("hp","health"),("lives","lives"),("level","currentLevel"),("x","player._x"),("y","player._y"),("dead","player.isDead")):
        out+=push_string(" "+label+"=")+b"\x21"+push_string("_root")+b"\x1c"
        for member in path.split("."):out+=push_string(member)+b"\x4e"
        out+=b"\x21"
    return out+b"\x26"

def insert_actions(data,insertions):
    out=bytearray(data);pos=0;boundaries={0,len(data)}
    while pos<len(data):
        op=data[pos];end=pos+1
        if op>=0x80:end+=2+struct.unpack_from("<H",data,pos+1)[0]
        if end>len(data):raise ValueError("bad AVM1 action")
        boundaries.add(pos);boundaries.add(end)
        if op in (0x99,0x9d):
            target=end+struct.unpack_from("<h",data,pos+3)[0]
            new_end=end+sum(len(v) for k,v in insertions.items() if k<=pos)
            new_target=target+sum(len(v) for k,v in insertions.items() if k<target)
            struct.pack_into("<h",out,pos+3,new_target-new_end)
        pos=end
    if not set(insertions).issubset(boundaries):raise ValueError("diagnostic insertion splits action")
    for pos,value in sorted(insertions.items(),reverse=True):out[pos:pos]=value
    return bytes(out)

def recovery_script(observe=False):
    cp=["_root","editor","_mcSafeX","_mcSafeY","isStanding","_x","_y","ground","bottom","hitTest","grav"]
    start=action(0x88,struct.pack("<H",len(cp))+b"".join(s.encode()+b"\0" for s in cp))
    p=lambda *v:make_push(cp,*v)
    var=lambda s:p(s)+b"\x1c"
    def member(*names):
        out=var("_root")
        for n in names: out+=p(n)+b"\x4e"
        return out
    save = (p("_mcSafeX")+var("_x")+member("ground","_x")+b"\x0b\x1d"
            + p("_mcSafeY")+var("_y")+member("ground","_y")+b"\x0b\x1d")
    # isStanding is computed before horizontal movement and accepts support
    # under EITHER foot. Reusing it alone can save a coordinate over a pit.
    # Confirm solid collision geometry on both sides and in the center at the
    # actual post-movement coordinates. A 26px inset avoids unstable ledges.
    def supported(dx):
        return (p(True)+var("_y")+p(3)+b"\x47"+var("_x")+p(dx)+b"\x47"
                +p(3)+member("ground")+p("hitTest")+b"\x52")
    stable=member("isStanding")+supported(-26)+b"\x10"+supported(0)+b"\x10"+supported(26)+b"\x10"
    save_condition=var("_mcSafeX")+p(None)+b"\x49"+stable+b"\x11"
    save_if=save_condition+b"\x12"+action(0x9d,struct.pack("<h",len(save)))+save
    restore=(p("_x")+var("_mcSafeX")+member("ground","_x")+b"\x47\x1d"
             +p("_y")+var("_mcSafeY")+member("ground","_y")+b"\x47"+p(6)+b"\x0b\x1d"
             +p("grav",0)+b"\x1d")
    if observe: restore=qa_trace("QA_PIT","invincible")+restore
    hit=p(True)+var("_y")+var("_x")+p(3)+member("bottom")+p("hitTest")+b"\x52"
    recover_if=hit+b"\x12"+action(0x9d,struct.pack("<h",len(restore)))+restore
    guarded=save_if+recover_if
    return start+member("editor")+p(False)+b"\x49\x12"+action(0x9d,struct.pack("<h",len(guarded)))+guarded+b"\0"

def tag(code,payload):
    return (struct.pack("<H",code*64+len(payload)) if len(payload)<63 else struct.pack("<HI",code*64+63,len(payload)))+payload

def derive(movie, mode="invincible", observe=False):
    if hashlib.sha256(movie).hexdigest()!=ORIGINAL_SHA256 or movie[:4]!=b"CWS\x06":
        raise ValueError("expected pinned Gangster Bros. 1.1 original")
    data=zlib.decompress(movie[8:])
    if len(data)+8 != struct.unpack_from("<I",movie,4)[0]: raise ValueError("SWF length mismatch")
    report={"damage":[], "recovery":[]}
    counts={1:0,2:0,3:0}

    def actions(buf,base,context):
        cp=pool(buf)
        if cp is None: return buf
        if cp in (CAMPAIGN_POOL,EDITOR_POOL):
            replacement=recovery_script(observe) if mode=="invincible" else buf
            if mode=="original" and observe:
                marker=b"\x52\x12\x9d\x02\x00"
                pit=buf.index(marker)+7
                replacement=insert_actions(buf,{pit:qa_trace("QA_PIT",mode)})
            report["recovery"].append({"sourceBodyOffset":base,"context":context,"originalBytes":len(buf),"replacementBytes":len(replacement),"originalSHA256":hashlib.sha256(buf).hexdigest()})
            return replacement
        if "_root" not in cp or "health" not in cp: return buf
        out=bytearray(buf)
        insertions={}
        prefix=(make_push(cp,"_root")+b"\x1c"+make_push(cp,"health","_root")+b"\x1c"
                +make_push(cp,"health")+b"\x4e")
        for amount in (1,2,3):
            needle=prefix+make_push(cp,amount)+b"\x0b\x4f"
            cursor=0
            while (cursor:=buf.find(needle,cursor))>=0:
                operand=cursor+len(needle)-6
                if mode=="invincible": out[operand:operand+4]=struct.pack("<i",0)
                if observe:
                    insertions[cursor]=qa_trace("QA_HIT",mode,f" attempted={amount} site={base+operand}")
                counts[amount]+=1
                report["damage"].append({"sourceBodyOffset":base+operand,"sourceActionBodyOffset":base,"localAmountOffset":operand,"originalAmount":amount,"context":context})
                cursor+=len(needle)
        return insert_actions(bytes(out),insertions) if insertions else bytes(out)

    def place(buf,base,context):
        flags=buf[0]
        if not flags&128:return buf
        pos=3
        if flags&2:pos+=2
        if flags&4:pos=matrix_end(buf,pos)
        if flags&8:pos=color_end(buf,pos)
        if flags&16:pos+=2
        name=""
        if flags&32:
            end=buf.index(0,pos);name=buf[pos:end].decode("latin1");pos=end+1
        if flags&64:pos+=2
        pos+=6 # reserved UI16 + AllEventFlags UI32 (SWF6)
        out=bytearray(buf[:pos])
        while True:
            flags=struct.unpack_from("<I",buf,pos)[0];pos+=4
            if not flags:
                out+=b"\0\0\0\0";break
            size=struct.unpack_from("<I",buf,pos)[0];pos+=4
            event=buf[pos:pos+size];skip=1 if flags&0x20000 else 0
            changed=event[:skip]+actions(event[skip:],base+pos+skip,context+f"/{name}/event={flags}")
            out+=struct.pack("<II",flags,len(changed))+changed
            pos+=size
        if pos!=len(buf):raise ValueError("clip action trailing data")
        return bytes(out)

    def timeline(buf,base,sprite=None):
        pos=0;out=bytearray();frame=1
        while pos<len(buf):
            old=pos;h=struct.unpack_from("<H",buf,pos)[0];pos+=2;code,size=h>>6,h&63
            if size==63:size=struct.unpack_from("<I",buf,pos)[0];pos+=4
            body=buf[pos:pos+size]
            if len(body)!=size:raise ValueError("truncated tag")
            context=f"sprite={sprite if sprite is not None else 'root'}/frame={frame}"
            if code==39:
                sid=struct.unpack_from("<H",body)[0]
                changed=body[:4]+timeline(body[4:],base+pos+4,sid)
            elif code==12:changed=actions(body,base+pos,context)
            elif code==59:changed=body[:2]+actions(body[2:],base+pos+2,context)
            elif code==26:changed=place(body,base+pos,context)
            else:changed=body
            out+=buf[old:pos+size] if changed==body else tag(code,changed)
            pos+=size
            if code==1:frame+=1
        return bytes(out)

    first=(5+4*(data[0]>>3)+7)//8+4
    result=data[:first]+timeline(data[first:],first)
    if counts!=EXPECTED_DAMAGE:raise ValueError(f"unexpected damage sites {counts}")
    if len(report["recovery"])!=10:raise ValueError(f"unexpected recovery sites {len(report['recovery'])}")
    variant=b"CWS\x06"+struct.pack("<I",len(result)+8)+zlib.compress(result,9)
    report.update({"game":"gangster-bros","originalSHA256":ORIGINAL_SHA256,
                   "invincibleSHA256":hashlib.sha256(variant).hexdigest(),
                   "damageOperandCounts":counts,"recoverySites":10,
                   "method":"Zero only player-health subtraction operands; replace player death handlers with safe-platform pit recovery.",
                   "recoveryCoordinates":"Player-local _mcSafeX/_mcSafeY record spawn or a stable grounded position with shape support at center and +/-26px, relative to ground; restore using current ground coordinates and zero grav. An isStanding-only check can capture a point beyond a ledge.",
                   "unchanged":["enemy damage","boss progression","score","ammo","level exit","movement","artwork","sound","menus"],
                   "observer":{"fields":["_currentframe","health","lives","currentLevel","kills","ammo","player._x","player._y","player.isDead","player._mcSafeX","player._mcSafeY"],"battleRootFrame":516,"playerSymbol":293,"editorPlayerSymbol":2162},
                   "verification":"Static derivation only; Manager must validate all game paths."})
    return variant,report

def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--out",type=Path)
    ap.add_argument("--observe",choices=["original","invincible"],help="QA-only damage and pit traces; never writes shipped resources.")
    args=ap.parse_args()
    if args.observe:
        dest=args.out or ROOT/f"Discussion/.seats/M8/gangster-bros-{args.observe}-observed.swf"
        if not dest.resolve().is_relative_to((ROOT/"Discussion").resolve()) and not str(dest.resolve()).startswith(("/private/tmp/","/tmp/")):
            raise ValueError("diagnostic copies must be under Discussion or /tmp")
        variant,report=derive((GAME/"original.swf").read_bytes(),mode=args.observe,observe=True)
        dest.parent.mkdir(parents=True,exist_ok=True);dest.write_bytes(variant)
        print(json.dumps({"output":str(dest),"sha256":hashlib.sha256(variant).hexdigest(),"mode":args.observe,"diagnostic":True,"damageSites":281,"pitSites":10}))
        return
    variant,report=derive((GAME/"original.swf").read_bytes())
    dest=args.out or GAME/"invincible.swf"
    dest.parent.mkdir(parents=True,exist_ok=True);dest.write_bytes(variant)
    (GAME/"patch.json").write_text(json.dumps(report,indent=2,ensure_ascii=False)+"\n")
    print(json.dumps({"output":str(dest),"sha256":report["invincibleSHA256"],"damageCounts":report["damageOperandCounts"],"recoverySites":report["recoverySites"]}))

if __name__=="__main__":main()
