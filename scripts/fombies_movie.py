"""Build the offline Fombies edition from the pinned, untouched Y8 release.

Only the game classes that read the first reticle are redirected. The original
shop, controls and display-list timeline keep their compiled instructions.
"""
import struct
from swf_tools import Path, sha, unpack, pack, tags, tag

def vu(n):
    b=bytearray()
    while n>127:
        b.append(128 | (n&127))
        n >>= 7
    return bytes(b)+bytes([n])

class Reader:
    def __init__(self,data): self.data=data; self.pos=0
    def take(self,n):
        a=self.pos; self.pos+=n
        assert self.pos<=len(self.data)
        return self.data[a:self.pos]
    def byte(self): return self.take(1)[0]
    def u(self):
        n=0
        for shift in range(0,35,7):
            b=self.byte(); n|=(b&127)<<shift
            if b<128:return n
        raise ValueError("varint")

def adjust(data):
    r=Reader(data); r.take(4)
    for _ in range(2):
        for _ in range(1,r.u()):r.u()
    r.take(max(0,r.u()-1)*8)
    string_pos=r.pos; strings=[b""]; ns=r.u()
    for _ in range(1,ns):strings.append(r.take(r.u()))
    string_end=r.pos; names=[b"aimPX",b"aimPY",b"harborBits"]
    namespaces=[None]
    for _ in range(1,r.u()):namespaces.append((r.byte(),r.u()))
    public=next(i for i,v in enumerate(namespaces) if v and v[0]==0x16 and strings[v[1]]==b"")
    for _ in range(1,r.u()):
        for _ in range(r.u()):r.u()
    multi_pos=r.pos; mn=r.u(); multis=[None]
    for i in range(1,mn):
        kind=r.byte(); name=0
        if kind in (7,13):space=r.u();name=r.u()
        elif kind in (15,16):name=r.u()
        elif kind in (17,18):pass
        elif kind in (9,14):name=r.u();r.u()
        elif kind in (27,28):r.u()
        elif kind==29:
            r.u()
            for _ in range(r.u()):r.u()
        else:raise ValueError(kind)
        multis.append(strings[name])
    multi_end=r.pos
    def qname(s):
        nonlocal ns,mn
        return b'\x07'+vu(public)+vu(ns+names.index(s))
    extra=b"".join(qname(n) for n in names)
    def pub(name):
        # Existing string constants are shared across namespaces. Add an explicit
        # empty-package QName for each property referenced by a new instruction.
        nonlocal extra
        idx=mn+len(names)+len(props);props[name]=idx
        extra+=b'\x07'+vu(public)+vu(strings.index(name))
        return idx
    props={};rt=pub(b"rt");root=pub(b"root");owner=pub(b"myObject");clip=pub(b"mC");stage=pub(b"stage");firepoint=pub(b"firePoint")
    def get(index): return b'\x66'+vu(index)
    owners={}
    def traits(owner):
        for _ in range(r.u()):
            name=r.u();kind=r.byte();k=kind&15
            if k in (0,6):
                r.u();r.u()
                if r.u():r.byte()
            elif k in (1,2,3):
                r.u();method=r.u();owners[method]=(owner,multis[name])
            elif k in (4,5):r.u();r.u()
            else:raise ValueError(k)
            if kind&64:
                for _ in range(r.u()):r.u()
    for _ in range(r.u()):
        count=r.u();r.u()
        for j in range(count):r.u()
        r.u();flags=r.byte()
        if flags&8:
            for j in range(r.u()):r.u();r.byte()
        if flags&128:
            for j in range(count):r.u()
    for _ in range(r.u()):
        r.u();n=r.u()
        for j in range(2*n):r.u()
    classes=[]
    for _ in range(r.u()):
        name=multis[r.u()];classes.append(name);r.u();flags=r.byte()
        if flags&8:r.u()
        for j in range(r.u()):r.u()
        owners[r.u()]=(name,b"<init>");traits(name)
    for c in classes:r.u();traits(c)
    for _ in range(r.u()):r.u();traits(None)
    total=r.u();before_bodies=r.pos
    out=bytearray();changed=set();redirect=[0,0]
    for _ in range(total):
        start=r.pos;method=r.u();r.u();r.u();r.u();r.u();pos=r.pos
        code=r.take(r.u());c,n=owners.get(method,(None,None))
        prefix=b''
        if (c,n) in [(b'MochiBot',b'track'),(b'GameLoop',b'sendScore')]:
            code=b'\x20\x48';changed.add((c,n))
        if (c,n)==(b'ColorAdjustPlugin',b'tween'):
            # GTween interprets a finite return as permission to write target.brightness.
            # Once the filter owns the effect, a duplicate ratio or detached filter is
            # already handled. Preserve the first return for a disabled plug-in.
            return_value=bytes([0xd3,0x48])
            blocks=code.split(return_value)
            assert len(blocks)==4,code.hex()
            code=blocks[0]+return_value+bytes([0x28,0x48]).join(blocks[1:])
        if (c,n)==(b'GamePlayer',b'<init>'):
            call_super=bytes([0x49,0])
            assert code.count(call_super)==1
            code=code.replace(call_super,call_super+bytes([0xd3,0xd0,0x61])+vu(owner))
        if (c,n)==(b'GamePlayer',b'mainLoop'):
            prefix=bytes([0xd0])+get(clip)+get(stage)+bytes([0x11,2,0,0,0x21,0x48])
        def skip_detached(path):
            return bytes([0xd0])+path+bytes([0x11,2,0,0,0x21,0x48])
        if c and b'standing_with' in c and n and n.startswith(b'frame'):
            prefix=skip_detached(get(stage))
        if (c,n)==(b'GameBadGuy',b'fireProjectile'):
            # The fish animation supplies its release socket as argument one.
            # Some frames have no child named firePoint.
            lookup=next(bytes([0x60])+vu(i)+get(j)
                        for i,name in enumerate(multis) if name==b"animMc"
                        for j,field in enumerate(multis) if field==b"firePoint"
                        if bytes([0x60])+vu(i)+get(j) in code)
            code=code.replace(lookup,bytes([0xd1])+bytes([2])*(len(lookup)-1))
            prefix=bytes([0xd1,0x11,2,0,0,0x21,0x48,0xd1])+get(stage)+bytes([0x11,2,0,0,0x21,0x48])
        if c in (b'GamePlayer',b'GameGame'):
            for i,name in enumerate((b'mouseX',b'mouseY')):
                for idx,prop in enumerate(multis):
                    if prop!=name:continue
                    old=get(idx);new=get(mn+i)
                    if old in code:
                        assert len(old)==len(new),(idx,mn)
                        redirect[i]+=code.count(old);code=code.replace(old,new)
        if (c,n) in [(b'GameStatsScreen',b'decreaseAmmo'),(b'GameStatsScreen',b'decreaseEnergy'),(b'GamePlayer',b'checkForAmmoLeft')]:
            flag=1 if n==b'decreaseEnergy' else 4
            path=get(rt)+get(rt) if c==b'GamePlayer' else get(root)
            ret=b'\x26\x48' if n==b'checkForAmmoLeft' else b'\x27\x48'
            prefix=b'\xd0'+path+get(mn+2)+b'\x24'+bytes([flag])+b'\xa8\x12'+len(ret).to_bytes(3,'little')+ret
            changed.add((c,n))
        suffix=r.pos;ex=r.u()
        if prefix or (c,n) in [(b'MochiBot',b'track'),(b'GameLoop',b'sendScore')]: assert ex==0
        for j in range(ex):
            for m in range(5):r.u()
        traits(None)
        out+=data[start:pos]+vu(len(prefix)+len(code))+prefix+code+data[suffix:r.pos]
    assert len(changed)==5 and redirect==[6,6], (changed,redirect)
    assert r.pos==len(data)
    sr=Reader(data);sr.pos=string_pos;sr.u()
    mr=Reader(data);mr.pos=multi_pos;mr.u()
    return (data[:string_pos]+vu(ns+len(names))+data[sr.pos:string_end]+b''.join(vu(len(n))+n for n in names)+data[string_end:multi_pos]+vu(mn+len(names)+len(props))+data[mr.pos:multi_end]+extra+data[multi_end:before_bodies]+bytes(out))

base=Path(__file__).resolve().parents[1]
folder=base/'OriginalPlayer/editions/fombies'
if __name__=='__main__':
    original=(folder/'original.swf').read_bytes()
    assert sha(original)=='c40e72ba121f5eaed9b40fd60a6c5da94d5ce76e807ed2cc9a275af74fbaa310'
    v,h,stream=unpack(original);out=[];patched=False
    for k,p in tags(stream):
        if k==82:
            off=p.index(0,4)+1;p=p[:off]+adjust(p[off:])
            out.append(tag(k,p));out.append(tag(82,(base/'scripts/avm2/FombiesLive.abc-tag').read_bytes()));continue
        if k==76 and b'classesAS3.GameLoop\0' in p:
            p=p.replace(b'classesAS3.GameLoop\0',b'FombiesLive\0');patched=True
        out.append(tag(k,p))
    assert patched
    (folder/'live.swf').write_bytes(pack(max(v,14),h,b''.join(out)))
