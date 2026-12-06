"""Expose the two Brutal II counters to the in-process trainer by changing only
their AVM2 QName namespace in memory. Record offsets against the original file."""
from pathlib import Path
import json,struct,zlib,hashlib
root=Path(__file__).resolve().parents[2]
raw=(root/'Engine/games/brutal-2.swf').read_bytes()
body=zlib.decompress(raw[8:])
off=((body[0]>>3)*4+12)//8+4
changes=[]
while off<len(body):
    h=struct.unpack_from('<H',body,off)[0];off+=2;n=h&63
    if n==63:n=struct.unpack_from('<I',body,off)[0];off+=4
    start=off;off+=n
    if h>>6!=82:continue
    at=body.index(b'\0',start+4)+5
    def read():
        global at
        v=shift=0
        while True:
            x=body[at];at+=1;v|=(x&127)<<shift
            if x<128:return v
            shift+=7
    for _ in range(2):
        for _ in range(1,read()):read()
    count=read();at+=8*max(0,count-1)
    strings=['']
    for _ in range(1,read()):
        size=read();strings.append(body[at:at+size].decode());at+=size
    ns=[None]
    for _ in range(1,read()):
        kind=body[at];at+=1;ns.append((kind,strings[read()]))
    for _ in range(1,read()):
        for _ in range(read()):read()
    records=[]
    for _ in range(1,read()):
        kind=body[at];at+=1
        if kind in (7,13):
            pos=at;space=read();end=at;name=strings[read()]
            records.append((name,space,pos,end))
        elif kind in (15,16,27,28):read()
        elif kind in (17,18):pass
        elif kind in (9,14):read();read()
        elif kind==29:
            read()
            for _ in range(read()):read()
        else:raise ValueError(kind)
    public=next(v for name,v,_,_ in records if name=='_wh324' and ns[v][1]=='')
    for name,space,p,end in records:
        if name not in ('_gd157','_tb356') or ns[space][0]!=5:continue
        width=end-p;value=public;replacement=[]
        for i in range(width):
            replacement.append((value&127)|(128 if i+1<width else 0));value>>=7
        assert value==0
        changes.append(dict(name=name,offset=p,before=list(body[p:end]),after=replacement))
assert {c['name'] for c in changes}=={'_gd157','_tb356'}
(root/'Engine/trainers/ammo.json').write_text(json.dumps(dict(sha256=hashlib.sha256(raw).hexdigest(),changes=changes),indent=2)+'\n')
