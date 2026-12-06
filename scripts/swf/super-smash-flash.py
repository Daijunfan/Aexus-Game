#!/usr/bin/env python3
"""Pinned Super Smash Flash human-player invincibility patch (AVM1, 2006).
CPU damage and match progression remain authored. Human hit processing is skipped;
ringouts use the original recovery animation while retaining stock and score.
No decompiler or network needed to reproduce. Original input is immutable.
"""
import argparse, hashlib, json, struct, zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SLUG = "super-smash-flash"
PIN = "395d8a67da92d6f7f5ab84a229da671a94086f9c672453f1d073f73cc6c43731"

def u16(b, p=0): return struct.unpack_from("<H", b, p)[0]
def u32(b, p=0): return struct.unpack_from("<I", b, p)[0]
def pack16(n): return struct.pack("<H", n)
def pack32(n): return struct.pack("<I", n)
def instr(op, data=b""):
    return bytes([op]) + (pack16(len(data)) + data if op >= 128 else b"")
def push(v):
    if v is None: q = b"\x03"
    elif isinstance(v, bool): q = b"\x05" + bytes([v])
    elif isinstance(v, int): q = b"\x07" + struct.pack("<i", v)
    else: q = b"\x00" + str(v).encode() + b"\x00"
    return instr(0x96, q)
def get(path):
    parts = path.split(".")
    b = push(parts[0]) + b"\x1c"
    for p in parts[1:]: b += push(p) + b"\x4e"
    return b
def setv(path, expr):
    parts = path.split(".")
    if len(parts) == 1: return push(path) + expr + b"\x1d"
    return get(".".join(parts[:-1])) + push(parts[-1]) + expr + b"\x4f"
def iftrue(condition, body):
    return condition + b"\x12" + instr(0x9d, struct.pack("<h", len(body))) + body
def ret(): return push(None) + b"\x3e"
def human(n):
    return get("_root.player%d.control" % n) + push("human") + b"\x49"

def cstring(b, pos):
    end = b.index(0, pos)
    return b[pos:end].decode("utf8", "replace"), end + 1

class Bits:
    def __init__(self, b, pos): self.b, self.p = b, pos*8
    def n(self, count):
        v=0
        for _ in range(count):
            v=(v<<1)|((self.b[self.p//8]>>(7-self.p%8))&1);self.p+=1
        return v
    def end(self): return (self.p+7)//8

def matrix_end(b, p):
    z=Bits(b,p)
    if z.n(1): z.n(z.n(5)*2)
    if z.n(1): z.n(z.n(5)*2)
    z.n(z.n(5)*2)
    return z.end()
def color_end(b, p):
    z=Bits(b,p);a=z.n(1);m=z.n(1);n=z.n(4)
    z.n((a+m)*n*4)
    return z.end()
def filter_end(b,p):
    n=b[p];p+=1
    for _ in range(n):
        f=b[p];p+=1
        if f==0:p+=23
        elif f==1:p+=9
        elif f==2:p+=15
        elif f==3:p+=27
        elif f in (4,7):p+=1+5*b[p]+19
        elif f==5:p+=15+4*b[p]*b[p+1]
        elif f==6:p+=80
        else:raise ValueError("Unknown SWF filter")
    return p
def placement(b, code):
    f=b[0];f2=b[1] if code==70 else 0;p=2 if code==70 else 1
    depth=u16(b,p);p+=2;symbol=None;name=""
    if code==70 and ((f2&8) or ((f2&16) and (f&2))): _,p=cstring(b,p)
    if f&2:symbol=u16(b,p);p+=2
    if f&4:p=matrix_end(b,p)
    if f&8:p=color_end(b,p)
    if f&16:p+=2
    if f&32:name,p=cstring(b,p)
    if f&64:p+=2
    if f2&1:p=filter_end(b,p)
    if f2&2:p+=1
    if f2&4:p+=1
    if f2&32:p+=1
    if f2&64:p+=4
    return {"name":name,"symbol":symbol,"depth":depth,"events":p if f&128 else None}

def tag(code,b):
    return (pack16((code<<6)|len(b)) if len(b)<63 else pack16((code<<6)|63)+pack32(len(b)))+b

def edit_actions(data, cb, context):
    """Rebuild AVM1 function containers and relocate surrounding If/Jump targets."""
    rows=[];p=0
    while p<len(data):
        s=p;op=data[p];p+=1
        if op>=128:
            n=u16(data,p);p+=2;q=data[p:p+n];p+=n
        else:q=b""
        raw=data[s:p]
        if op in (0x8e,0x9b):
            name,_=cstring(q,0);size=u16(q,len(q)-2)
            body=data[p:p+size]
            if len(body)!=size:raise ValueError("truncated function")
            body=cb(name,body,context)
            if len(body)>65535:raise ValueError("function too large")
            raw=instr(op,q[:-2]+pack16(len(body)))+body
            p+=size
        rows.append([s,p,op,raw])
        if op==0:
            if p<len(data):rows.append([p,len(data),-1,data[p:]])
            p=len(data)
    positions={};pos=0
    for s,e,op,raw in rows: positions[s]=pos;pos+=len(raw)
    positions[len(data)]=pos
    out=bytearray()
    for s,e,op,raw in rows:
        if op in (0x99,0x9d):
            target=e+struct.unpack_from("<h",data,s+3)[0]
            if target not in positions:raise ValueError("branch into an instruction")
            raw=raw[:3]+struct.pack("<h",positions[target]-(positions[s]+len(raw)))
        out+=raw
    return bytes(out)

def rewrite(movie, action_fn, event_fn=None, tag_fn=None):
    if movie[:3] not in (b"CWS",b"FWS"):raise ValueError("not a supported SWF")
    version=movie[3]
    body=zlib.decompress(movie[8:]) if movie[:3]==b"CWS" else movie[8:]
    if len(body)+8!=u32(movie,4):raise ValueError("SWF length mismatch")
    start=(5+4*(body[0]>>3)+7)//8+4
    def walk(stream,sprite=0):
        p=0;frame=1;out=bytearray()
        while p<len(stream):
            h=u16(stream,p);p+=2;code=h>>6;n=h&63
            if n==63:n=u32(stream,p);p+=4
            b=stream[p:p+n];p+=n
            if len(b)!=n:raise ValueError("truncated tag")
            ctx={"sprite":sprite,"frame":frame,"tag":code}
            if code==39:b=b[:4]+walk(b[4:],u16(b))
            elif code in (12,59):
                pre=2 if code==59 else 0
                b=b[:pre]+action_fn(b[pre:],ctx)
            elif code in (26,70):
                place=placement(b,code);ctx.update(place);q=place["events"]
                if q is not None:
                    flaglen=4 if version>=6 else 2
                    pos=q+2+flaglen;nb=bytearray(b[:pos])
                    while pos<len(b):
                        flags=int.from_bytes(b[pos:pos+flaglen],"little");pos+=flaglen
                        nb+=flags.to_bytes(flaglen,"little")
                        if not flags:break
                        n=u32(b,pos);pos+=4;actions=b[pos:pos+n];pos+=n
                        key=actions[:1] if flags&0x20000 else b""
                        ec={**ctx,"event":flags}
                        a=action_fn(actions[len(key):],ec)
                        if event_fn:a=event_fn(a,ec)
                        nb+=pack32(len(a)+len(key))+key+a
                    if pos!=len(b):raise ValueError("unexpected clip-event trailer")
                    b=bytes(nb)
            if tag_fn:b=tag_fn(b,ctx)
            out+=tag(code,b)
            if code==1:frame+=1
        return bytes(out)
    result=body[:start]+walk(body[start:])
    return b"CWS"+bytes([version])+pack32(len(result)+8)+zlib.compress(result,9)

def build(movie):
    if hashlib.sha256(movie).hexdigest()!=PIN:raise ValueError("unrecognized original SSF hash")
    edits=[]
    def action(data,ctx):
        # Seventy-three P1 and forty P2 authored engine copies cover every arena.
        if ctx.get("event")!=1 or b"checkdeath\0" not in data or b"checkhit\0" not in data:return data
        player=1 if ctx.get("name")=="ground" else (2 if ctx.get("name")=="player2" else 0)
        if not player:return data
        def fn(name,body,c):
            if name in ("checkhit","hit","checkPoints"):
                edits.append({"function":name,"player":player,"sprite":ctx["sprite"],"frame":ctx["frame"],"originalBytes":len(body)})
                recovery=setv("jumps",push(0)) if name=="checkPoints" else b""
                return iftrue(human(player),recovery+ret())+body
            if name=="checkdeath":
                edits.append({"function":name,"player":player,"sprite":ctx["sprite"],"frame":ctx["frame"],"originalBytes":len(body)})
                save=setv("__ogSavedLives",get("lives"))+setv("__ogSavedP1Lives",get("_root.p1lives"))
                restore=setv("lives",get("__ogSavedLives"))+setv("_root.p1lives",get("__ogSavedP1Lives"))+setv("health",push(0))
                return iftrue(human(player),save)+body+iftrue(human(player),restore)
            return body
        return edit_actions(data,fn,ctx)
    out=rewrite(movie,action)
    if len(edits)!=452:raise ValueError("expected 452 human-sensitive function changes, got "+str(len(edits)))
    return out,edits

def observe_contacts(movie):
    """Observational copy only: trace the authored P1/P2 attack-overlap predicate."""
    accepted={PIN,json.loads((ROOT/"OriginalPlayer/games"/SLUG/"patch.json").read_text())["outputSHA256"]}
    if hashlib.sha256(movie).hexdigest() not in accepted:raise ValueError("observer needs pinned original or current derived variant")
    changes=[]
    def hit_test(target,box):
        return get(box)+push(1)+get(target)+push("hitTest")+b"\x52"
    def trace(prefix,fields):
        out=push(prefix)
        for label,path in fields:
            out+=push(" "+label+"=")+b"\x21"+get(path)+b"\x21"
        return out+b"\x26"
    def action(data,ctx):
        if ctx.get("event")!=1 or b"checkdeath\0" not in data or b"checkhit\0" not in data:return data
        player=1 if ctx.get("name")=="ground" else (2 if ctx.get("name")=="player2" else 0)
        if not player:return data
        other=2 if player==1 else 1
        target="_parent.player%d.player%d"%(player,player)
        condition=(hit_test(target,"_parent.player%d.player%d.attackbox"%(other,other))
                   +hit_test(target,"_parent.p%dattackbox"%other)+b"\x11"
                   +get("p%dhurt"%other)+b"\x10"+get("fading")+b"\x12\x10")
        damage="_parent.player2.damage" if player==1 else "_parent.ground.damage"
        report=trace("SSF_CONTACT player=%d other=%d"%(player,other),
          [("hp","health"),("attempted",damage),("control","_root.player%d.control"%player),
           ("lives","lives"),("scene","_root._currentframe")])
        def fn(name,body,c):
            if name=="checkhit":
                changes.append({"sprite":ctx["sprite"],"player":player})
                return iftrue(condition,report)+body
            return body
        return edit_actions(data,fn,ctx)
    result=rewrite(movie,action)
    if len(changes)!=113:raise ValueError("expected all 113 contact-observed engines")
    return result

def metadata():
    return {
      "id":SLUG,"title":"Super Smash Flash","titleZh":"任天堂明星大乱斗 Flash",
      "year":2006,"creator":"Gregory McLeod (Cleod-9 / McLeodGaming)",
      "description":"28 位角色登场的初代 Flash 跨界擂台格斗，包含经典、冒险与本地双人对战。",
      "tags":["擂台乱斗","本地双人","28 位角色"],"players":2,
      "width":700,"height":400,"fps":30,
      "controls":[{"action":"一号玩家移动 / 蹲下","keyboard":"方向键"},{"action":"一号玩家跳跃 / 攻击","keyboard":"O / P"},{"action":"二号玩家移动","keyboard":"W A S D"},{"action":"二号玩家跳跃 / 攻击","keyboard":"G / F"},{"action":"暂停","keyboard":"Backspace"}],
      "p1":{"left":"ArrowLeft","right":"ArrowRight","up":"ArrowUp","down":"ArrowDown","jump":"KeyO","attack":"KeyP","pause":"Backspace"},
      "p2":{"left":"KeyA","right":"KeyD","up":"KeyW","down":"KeyS","jump":"KeyG","attack":"KeyF","pause":"Backspace"},
      "sourceURLs":["https://www.newgrounds.com/portal/view/333995","https://www.supersmashflash.com/play/ssf1/","https://www.supersmashflash.com/flash/games/SuperSmash"],
      "downloadURL":"https://www.supersmashflash.com/flash/games/SuperSmash",
      "originalSHA256":PIN,
      "invincibleDescription":"保护人类 P1/P2：伤害百分比不增长、跌落回场不扣命或计死亡。CPU 仍可正常受击及落败。",
      "runtimeVerified":False}

def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--source",type=Path,default=ROOT/"OriginalPlayer/games"/SLUG/"original.swf")
    ap.add_argument("--out",type=Path,default=ROOT/"OriginalPlayer/games"/SLUG/"invincible.swf")
    ap.add_argument("--observe-contact",action="store_true",help="write a temporary contact-observed copy; requires --out outside shipped assets")
    args=ap.parse_args()
    if args.source.resolve()==args.out.resolve():raise ValueError("refusing original overwrite")
    if args.observe_contact:
        if (ROOT/"OriginalPlayer").resolve() in args.out.resolve().parents:raise ValueError("observer output must not be a shipped asset")
        out=observe_contacts(args.source.read_bytes());args.out.parent.mkdir(parents=True,exist_ok=True);args.out.write_bytes(out)
        print(json.dumps({"observer":str(args.out),"sha256":hashlib.sha256(out).hexdigest(),"mutatesGameplay":False}))
        return
    out,edits=build(args.source.read_bytes());args.out.parent.mkdir(parents=True,exist_ok=True);args.out.write_bytes(out)
    report={"sourceSHA256":PIN,"outputSHA256":hashlib.sha256(out).hexdigest(),"format":"AVM1 function guards; human only","edits":edits,"runtimeVerified":False,"notes":"Original damage, CPU, menu and stage bytes preserved outside the 452 guarded function bodies across all 73 arena definitions. Native ringout recovery is retained but human life/death counters are protected."}
    (args.out.parent/"patch.json").write_text(json.dumps(report,ensure_ascii=False,indent=2)+"\n")
    (args.out.parent/"metadata.json").write_text(json.dumps(metadata(),ensure_ascii=False,indent=2)+"\n")
    print(json.dumps(report,ensure_ascii=False))
if __name__=="__main__":main()
