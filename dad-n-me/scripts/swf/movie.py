"""Pinned Dad 'n Me AVM1 movie tools. No third-party Python dependencies."""
from pathlib import Path
import hashlib, struct, zlib, json, argparse
ROOT = Path(__file__).resolve().parents[2]
ORIGINAL_SHA256 = "7c53c5df5da6908d402b3b31f361fd6e96ce5ed621f8b9ce13232df3183788d0"

def decode(data):
    assert data[:3] in (b"CWS", b"FWS")
    body = zlib.decompress(data[8:]) if data[:3] == b"CWS" else data[8:]
    assert len(body) + 8 == struct.unpack_from("<I", data, 4)[0]
    return body

def encode(body, version=7):
    return b"CWS" + bytes([version]) + struct.pack("<I", len(body)+8) + zlib.compress(body,9)

def tag(code, payload):
    return (struct.pack("<H", code<<6|len(payload)) if len(payload)<63
            else struct.pack("<HI", code<<6|63,len(payload))) + payload

def tags(data):
    p=0
    while p<len(data):
        start=p
        h=struct.unpack_from("<H",data,p)[0];p+=2
        code,n=h>>6,h&63
        if n==63:n=struct.unpack_from("<I",data,p)[0];p+=4
        assert p+n<=len(data)
        yield code,data[p:p+n],data[start:p+n]
        p+=n

def header_size(body):
    return (5+4*(body[0]>>3)+7)//8+4

def actions(data):
    p=0
    while p<len(data):
        start=p;code=data[p];p+=1; n=0
        if code>=128:n=struct.unpack_from("<H",data,p)[0];p+=2
        payload=data[p:p+n];p+=n
        body=b""
        if code in (0x8e,0x9b):
            size=struct.unpack_from("<H",payload,len(payload)-2)[0]
            body=data[p:p+size];assert len(body)==size;p+=size
        yield code,payload,body,data[start:p]
        if code==0:break
    assert p==len(data), (p,len(data))

def act(code,payload=b""):
    return bytes([code])+(struct.pack("<H",len(payload)) if code>=128 else b"")+payload

def push(value):
    if isinstance(value,str):p=b"\0"+value.encode()+b"\0"
    elif isinstance(value,bool):p=b"\5"+bytes([value])
    elif isinstance(value,int):p=b"\7"+struct.pack("<i",value)
    else:raise ValueError(value)
    return act(0x96,p)
def reg(n):return act(0x96,b"\4"+bytes([n]))
def variable(s):return push(s)+b"\x1c"
def member(path):
    parts=path.split("."); a=variable(parts[0])
    for p in parts[1:]:a+=push(p)+b"\x4e"
    return a
def trace(fields,prefix):
    a=push(prefix)
    for key,expr in fields:
        a+=push(" "+key+"=")+b"\x21"+expr+b"\x21"
    return a+b"\x26"

def damage_parts(body):
    items=list(actions(body));end=0
    for code,payload,nested,raw in items:
        end+=len(raw)
        if code==0x4f:break
    assert end==19, (end,body[:end].hex())
    assert body[:end].hex()=="96080004020834040208344e96020004050b4f", body[:end].hex()
    return body[:end],body[end:]

def rewrite_damage(payload, god=False, observe=False):
    out=b"";found=0
    for code,head,body,raw in actions(payload):
        if code==0x8e and head.split(b"\0",1)[0]==b"f_Damage":
            assert head.startswith(b"f_Damage\0\x02\0")
            # Exact original register binding: damage_zone=r2, damage_pow=r5.
            assert b"\x02damage_zone\0\x05damage_pow\0" in head
            first,rest=damage_parts(body)
            prefix=b""
            if god:
                prefix=reg(2)+variable("dude1")+b"\x49"+act(0x9d,struct.pack("<h",len(first)))
            observed=b""
            if observe:
                observed=trace([
                    ("player",reg(2)+variable("dude1")+b"\x49"),
                    ("target",reg(2)+push("_name")+b"\x4e"),
                    ("damage",reg(5)),
                    ("hp",reg(2)+push("health")+b"\x4e"),
                    ("max",reg(2)+push("health_max")+b"\x4e"),
                ],"DAD_HIT_V1")
            revised=prefix+first+observed+rest
            out+=act(code,head[:-2]+struct.pack("<H",len(revised)))+revised
            found+=1
        else:out+=raw
    assert found==1, found
    return out

def movie_variant(source,god=False,observe=False):
    assert hashlib.sha256(source).hexdigest()==ORIGINAL_SHA256
    original=decode(source);hs=header_size(original);found=0
    def walk(stream,sprite=None,frame=1):
        nonlocal found
        out=b""
        for code,payload,raw in tags(stream):
            if code==39:
                sid=struct.unpack_from("<H",payload)[0]
                rewritten=payload[:4]+walk(payload[4:],sid)
                out+=raw if rewritten==payload else tag(code,rewritten)
            elif code==12 and sprite==1741 and frame==1:
                found+=1;out+=tag(code,rewrite_damage(payload,god,observe))
            else:out+=raw
            if code==1:frame+=1
        return out
    body=original[:hs]+walk(original[hs:])
    assert found==1
    if observe:body=add_observer(body)
    return encode(body,source[3])

def observation_fields():
    base=[
        ("scene","_root._currentframe"),("hp","_root.game.dude1.health"),
        ("max","_root.game.dude1.health_max"),("x","_root.game.dude1.x"),
        ("y","_root.game.dude1.y"),("pose","_root.game.dude1._currentframe"),
        ("body","_root.game.dude1.body._currentframe"),("alive","_root.game.dude1.alive"),
        ("rage","_root.game.dude1.rage"),("group","_root.game.dude1.punch_group"),
        ("punch","_root.game.dude1.punch_num"),("dashing","_root.game.dude1.dashing"),
        ("holding","_root.game.dude1.holding"),("item","_root.game.dude1.item._name"),
        ("kills","_root.game.kills"),("goal","_root.game.kills_goal"),
        ("checkpoint","_root.game.checkpoint"),("gx","_root.game.game_x"),
        ("hx","_root.game.object5.x"),("hy","_root.game.object5.y"),("rider","_root.game.object5.rider"),("face","_root.game.dude1._xscale"),("pause","_root.game.pause"),("total","_root.game.total_kids")
    ]
    for k in ["limit_topleft","limit_bottomright","soccer1","soccer2","soccer3","soccer4","fence1","fence2"]:
        for v in ["_x","_y","_width","_height"]:base.append((k+v,"_root.game."+k+"."+v))
    for i in range(1,25):
        for suffix,prop in [("x","x"),("y","y"),("hp","health"),("alive","alive"),
                            ("pose","_currentframe"),("nohit","nohit"),("type","kid_type"),("name","name")]:
            base.append((f"e{i}{suffix}",f"_root.game.kid{i}.{prop}"))
    return [(k,member(v)) for k,v in base]

def add_observer(body):
    hs=header_size(body);out=body[:hs];added=False
    a=trace(observation_fields(),"DAD_OBS_V1")+b"\0"
    timeline=tag(12,a)+tag(1,b"")+tag(12,a)+tag(1,b"")+tag(0,b"")
    for code,payload,raw in tags(body[hs:]):
        if code==1 and not added:
            out+=tag(39,struct.pack("<HH",65000,2)+timeline)
            out+=tag(26,b"\x06"+struct.pack("<HH",30000,65000)+b"\x00")
            added=True
        out+=raw
    assert added
    return out

def main():
    ap=argparse.ArgumentParser();ap.add_argument("--observe",action="store_true")
    ap.add_argument("--mode",choices=["original","god"],default="god")
    ap.add_argument("--out",type=Path)
    args=ap.parse_args();source=(ROOT/"OriginalPlayer/original.swf").read_bytes()
    output=args.out or ROOT/"OriginalPlayer/god.swf"
    result=movie_variant(source,args.mode=="god",args.observe)
    output.parent.mkdir(parents=True,exist_ok=True);output.write_bytes(result)
    print(json.dumps({"path":str(output),"sha256":hashlib.sha256(result).hexdigest(),"bytes":len(result)}))
if __name__=="__main__":main()
