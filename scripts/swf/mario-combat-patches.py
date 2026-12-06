"""Pinned, narrowly scoped AVM1 invincibility patches for D-SuN's two games.

Does not alter enemy damage, level transitions, controls, art, or scores.
All replacement sites are tied to original SHA256 plus exact tag/event identity.
"""
from pathlib import Path
import argparse, hashlib, json, struct, zlib

ROOT = Path(__file__).resolve().parents[2]
PINNED = {
    "mario-combat": "c84f6d2ded7e4481253dbf199c0de5428055e4554be6362fc9774c0294a04647",
    "mario-combat-deluxe": "4c8b036e033bf74c1023d43a77a099b18903b3672371be948155899c99b75e41",
}
class Bits:
    def __init__(self, data, pos=0): self.data=data; self.bit=pos*8
    def n(self, n):
        v=0
        for _ in range(n):
            v=(v<<1)|((self.data[self.bit//8]>>(7-self.bit%8))&1)
            self.bit+=1
        return v
    def signed(self,n):
        x=self.n(n); return x-(1<<n) if n and x&(1<<(n-1)) else x
    def byte(self): return (self.bit+7)//8

def skip_matrix(data,pos):
    b=Bits(data,pos)
    if b.n(1): n=b.n(5);b.n(n*2)
    if b.n(1): n=b.n(5);b.n(n*2)
    n=b.n(5);b.n(n*2)
    return b.byte()

def placement(data):
    flags=data[0]; depth=struct.unpack_from("<H",data,1)[0];p=3;symbol=None;name=None
    if flags&2: symbol=struct.unpack_from("<H",data,p)[0];p+=2
    if flags&4:p=skip_matrix(data,p)
    if flags&8:
        b=Bits(data,p);add=b.n(1);mul=b.n(1);n=b.n(4)
        if mul:b.n(n*4)
        if add:b.n(n*4)
        p=b.byte()
    if flags&16:p+=2
    if flags&32:
        end=data.index(0,p);name=data[p:end].decode("utf8","replace");p=end+1
    if flags&64:p+=2
    return flags,depth,symbol,name,p

def unpack_swf(movie):
    if movie[:3] not in (b"CWS",b"FWS"):raise ValueError("Unsupported SWF")
    body=zlib.decompress(movie[8:]) if movie[:3]==b"CWS" else movie[8:]
    if len(body)+8 != struct.unpack_from("<I",movie,4)[0]:raise ValueError("SWF length")
    b=Bits(body);n=b.n(5);rect=[b.signed(n) for _ in range(4)];p=b.byte()
    fps,frames=struct.unpack_from("<HH",body,p)
    return body,p+4,{"width":(rect[1]-rect[0])//20,"height":(rect[3]-rect[2])//20,"fps":fps/256,"frames":frames,"version":movie[3]}

def pack_swf(body,version=10):
    return b"CWS"+bytes([version])+struct.pack("<I",len(body)+8)+zlib.compress(body,9)

def tags(data):
    p=0
    while p<len(data):
        h=struct.unpack_from("<H",data,p)[0];code,n=h>>6,h&63;first=p+2
        if n==63:n=struct.unpack_from("<I",data,first)[0];first+=4
        end=first+n
        if end>len(data):raise ValueError("Truncated tag")
        yield p,code,data[first:end],data[p:end]
        p=end

def tag(code,payload):return struct.pack("<HI",code<<6|63,len(payload))+payload

def push(*values):
    p=bytearray()
    for v in values:
        if isinstance(v,str):p+=b"\0"+v.encode()+b"\0"
        elif isinstance(v,bool):p+=b"\x05"+bytes([v])
        elif isinstance(v,int):p+=b"\x07"+struct.pack("<i",v)
        else:raise ValueError(v)
    return b"\x96"+struct.pack("<H",len(p))+p

def member(path):
    a=push("_root")+b"\x1c"
    for key in path.split("."):a+=push(key)+b"\x4e"
    return a

def set_member(path,value):
    parent,key=path.rsplit(".",1)
    return member(parent)+push(key)+value+b"\x4f"

def snapshot(fields,prefix="MARIO_OBS_V1"):
    a=push(prefix)
    for label,path in fields:
        a+=push(" "+label+"=")+b"\x21"+member(path)+b"\x21"
    return a+b"\x26"

def actions(data,start=0,end=None):
    if end is None:end=len(data)
    p=start
    while p<end:
        op=data[p];first=p+1;n=0
        if op>=0x80:n=struct.unpack_from("<H",data,first)[0];first+=2
        last=first+n
        yield p,op,data[first:last],last
        if op in (0x8e,0x9b):
            size=struct.unpack_from("<H",data,last-2)[0]
            yield from actions(data,last,last+size)
            last+=size
        p=last

def pools(data):
    out=[]
    for p,op,b,e in actions(data):
        if op==0x88:
            n=struct.unpack_from("<H",b)[0]
            out.extend(b[2:].split(b"\0")[:n])
    return [x.decode("utf8","replace") for x in out]

def clip_events(payload):
    flags,depth,symbol,name,p=placement(payload)
    if not flags&128:return
    p+=6
    while p+4<=len(payload):
        flags=struct.unpack_from("<I",payload,p)[0]
        if not flags:break
        size=struct.unpack_from("<I",payload,p+4)[0];first=p+8
        yield p,flags,first,payload[first:first+size]
        p=first+size

def examine(slug):
    movie=(ROOT/"OriginalPlayer/games"/slug/"original.swf").read_bytes()
    body,start,meta=unpack_swf(movie);print(slug,meta)
    for _,code,p,_ in tags(body[start:]):
        if code==26:
            info=placement(p)
            if info[2] in (440,445,555,558,795,832,837,852,958,961):
                print(info[:4],[(flags,len(a),pools(a)[:10]) for _,flags,_,a in clip_events(p) or []])
        if code==39:
            sid=struct.unpack_from("<H",p)[0]
            if sid in (163,850,875,912):
                for _,c,a,_ in tags(p[4:]):
                    if c==12:
                        cp=pools(a);print("sprite",sid,"pool",cp)
                        ops=list(actions(a))
                        for i,(at,op,v,e) in enumerate(ops):
                            if op==0xb and i+1<len(ops) and ops[i+1][1]==0x4f:
                                print("subtract-setmember",at,a[max(0,at-65):at+2].hex())

DAMAGE = {
    "mario-combat": {("sprite",163):[5261,5524], ("clip",555):[1219], ("clip",558):[481]},
    "mario-combat-deluxe": {("sprite",850):[6831], ("sprite",875):[6787], ("sprite",912):[6787], ("clip",958):[1305], ("clip",961):[519]},
}

def inject_actions(data, before=None, after=None, base=0):
    """Relocate AVM1 branches and nested function byte lengths around traces."""
    before=before or {};after=after or {}
    entries=[];p=0;newpos=0;mapping={}
    while p<len(data):
        op=data[p];head=1;n=0
        if op>=0x80:n=struct.unpack_from("<H",data,p+1)[0];head=3
        rawend=p+head+n
        raw=bytearray(data[p:rawend]);oldend=rawend
        if op in (0x8e,0x9b):
            size=struct.unpack_from("<H",data,rawend-2)[0]
            oldend+=size
            nested=inject_actions(data[rawend:oldend],before,after,base+rawend)
            struct.pack_into("<H",raw,len(raw)-2,len(nested));raw+=nested
        lead=before.get(base+p,b"");trail=after.get(base+p,b"")
        mapping[p]=newpos
        entries.append((p,op,rawend,raw,lead,trail,newpos))
        newpos+=len(lead)+len(raw)+len(trail);p=oldend
    mapping[len(data)]=newpos
    out=bytearray()
    for p,op,rawend,raw,lead,trail,newpos in entries:
        if op in (0x99,0x9d):
            dest=rawend+struct.unpack_from("<h",data,p+3)[0]
            if dest not in mapping:raise ValueError(f"branch target not instruction: {dest}")
            displacement=mapping[dest]-(newpos+len(lead)+5)
            struct.pack_into("<h",raw,3,displacement)
        out+=lead+raw+trail
    return bytes(out)

def pit_event(observe=False):
    # The original hazard is invisible; same hitTest, but restore stage spawn.
    condition=push("",7,False)+b"\x23"
    condition+=push("this")+b"\x1c"+push(1)+member("mario")+push("hitTest")+b"\x52\x12"
    recovery=set_member("mario._x",member("mario.__mcSpawnX"))
    recovery+=set_member("mario._y",member("mario.__mcSpawnY"))
    recovery+=set_member("mario.grav",push(0))+set_member("mario.xSpeed",push(0))
    recovery+=set_member("mario.hurt",push(False))
    recovery+=push(1,1)+member("mario")+push("gotoAndStop")+b"\x52\x17"
    if observe:recovery+=snapshot([("hp","mario.life"),("x","mario._x"),("y","mario._y")],"MARIO_PIT_V1")
    return condition+b"\x9d\x02\x00"+struct.pack("<h",len(recovery))+recovery+b"\x00"

def build(slug, invincible=True, observe=False):
    source=ROOT/"OriginalPlayer/games"/slug/"original.swf"
    movie=source.read_bytes()
    if hashlib.sha256(movie).hexdigest()!=PINNED[slug]:raise ValueError("Original SHA256 mismatch")
    body,start,meta=unpack_swf(movie);actor="hero" if slug=="mario-combat" else "mario"
    mode="invincible" if invincible else "original";changes=[];seen=set();pitcount=0;spawncount=0
    fields=[("scene","_currentframe"),("hp",actor+".life"),("x",actor+"._x"),("y",actor+"._y"),("pose",actor+"._currentframe"),("activated",actor+".activated"),("ground",actor+".onGround"),("bossHP","bowser.life")]
    sampling=snapshot(fields,"MARIO_OBS_V1 game="+slug+" mode="+mode)
    def transform_action(a,key):
        before={};after={}
        mutable=bytearray(a)
        if key in DAMAGE[slug]:
            if key in seen:raise ValueError("Duplicate damage action")
            seen.add(key)
            for at in DAMAGE[slug][key]:
                if a[at:at+2]!=b"\x0b\x4f":raise ValueError("Unexpected damage opcode")
                if invincible:mutable[at]=0x17
                label=f"{key[0]}-{key[1]}-{at}"
                changes.append({"kind":"damage","site":label,"opcodeOffset":at,"from":"Subtract","to":"Pop","healthStackPreserved":True})
                if observe:
                    # Duplicate amount, compose trace using swap, leave original amount.
                    before[at]=b"\x4c"+push(f"MARIO_ATTEMPT_V1 game={slug} mode={mode} site={label} amount=")+b"\x4d\x21\x26"
                    after[at+1]=snapshot([("hp",actor+".life")],f"MARIO_DAMAGE_V1 game={slug} mode={mode} site={label}")
        if observe and key==("sprite",440) and slug=="mario-combat":
            functions=[end for _,op,_,end in actions(a) if op in (0x8e,0x9b)]
            if len(functions)>1:raise ValueError("Unexpected combat player functions")
            if functions:before[functions[0]]=sampling+before.get(functions[0],b"")
        if observe and key==("clip",795) and slug=="mario-combat-deluxe":
            before[0]=sampling+before.get(0,b"")
        if before or after:return inject_actions(bytes(mutable),before,after)
        return bytes(mutable)
    def rewrite_placement(payload):
        nonlocal pitcount,spawncount
        flags,depth,symbol,name,_=placement(payload)
        if not flags&128:return payload
        replacement=bytearray(payload)
        for record,events,first,a in reversed(list(clip_events(payload))):
            changed=a
            if events==2:
                changed=transform_action(a,("clip",symbol))
                if slug=="mario-combat-deluxe" and symbol==832 and invincible:
                    pitcount+=1;changed=pit_event(observe)
            elif events==1 and slug=="mario-combat-deluxe" and symbol==852 and invincible:
                spawncount+=1
                store_spawn=set_member("mario.__mcSpawnX",member("mario._x"))+set_member("mario.__mcSpawnY",member("mario._y"))
                if not a.endswith(b"\x00"):raise ValueError("Spawn ActionEnd missing")
                changed=a[:-1]+store_spawn+b"\x00"
            if changed!=a:
                replacement[first:first+len(a)]=changed
                struct.pack_into("<I",replacement,record+4,len(changed))
        return bytes(replacement)
    def timeline(data,sprite=None):
        out=bytearray();frame=1
        for _,code,p,record in tags(data):
            changed=p
            if code==39:
                sid=struct.unpack_from("<H",p)[0];changed=p[:4]+timeline(p[4:],sid)
            elif code==12:
                changed=transform_action(p,("sprite",sprite))
            elif code==26:
                changed=rewrite_placement(p)
            if observe and code==1 and sprite is None:
                out+=tag(12,push(f"MARIO_SCENE_V1 game={slug} mode={mode} scene={frame}")+b"\x26\x00")
            if code==1:frame+=1
            out+=record if changed==p else tag(code,changed)
        return bytes(out)
    result=body[:start]+timeline(body[start:])
    if seen!=set(DAMAGE[slug]):raise ValueError("Missing damage sites")
    if slug=="mario-combat-deluxe" and invincible:
        if (pitcount,spawncount)!=(4,6):raise ValueError(f"Unexpected hazard/spawn count: {pitcount},{spawncount}")
        changes+=[{"kind":"pitRecovery","hazardScripts":pitcount,"spawnScripts":spawncount,"behavior":"Teleport to authored current-stage spawn; no HP loss or enemy reset"}]
    encoded=pack_swf(result,movie[3])
    return encoded,{"game":slug,"mode":mode,"originalSHA256":PINNED[slug],"invincibleSHA256":hashlib.sha256(encoded).hexdigest(),"swf":meta,"changes":changes,"observed":observe,"runtimeStatus":"pending-manager-verification"}

def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--game",choices=PINNED)
    ap.add_argument("--mode",choices=["original","invincible"],default="invincible")
    ap.add_argument("--observe",action="store_true")
    ap.add_argument("--out",type=Path)
    ap.add_argument("--examine",choices=PINNED)
    args=ap.parse_args()
    if args.examine:return examine(args.examine)
    names=[args.game] if args.game else list(PINNED)
    if args.out and len(names)!=1:ap.error("--out requires --game")
    if args.observe and not args.out:ap.error("--observe requires explicit --out (never instrument shipped files)")
    for slug in names:
        inv=args.mode=="invincible"
        if not inv and not args.out:ap.error("original mode requires --out")
        b,report=build(slug,inv,args.observe)
        dest=args.out or ROOT/"OriginalPlayer/games"/slug/"invincible.swf"
        source=ROOT/"OriginalPlayer/games"/slug/"original.swf"
        if dest.resolve()==source.resolve():raise ValueError("Cannot overwrite original")
        dest.parent.mkdir(parents=True,exist_ok=True);dest.write_bytes(b)
        if not args.out:(dest.parent/"patch.json").write_text(json.dumps(report,indent=2)+"\n")
        print(slug,args.mode,len(b),hashlib.sha256(b).hexdigest(),dest)

if __name__=="__main__":main()
