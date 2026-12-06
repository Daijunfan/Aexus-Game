#!/usr/bin/env python3
"""Compile the bridge with JPEXS and record minimal edits to the decompressed SWF."""
import argparse, base64, json, struct, subprocess, tempfile
from pathlib import Path
from swf_tools import pack, tag, unpack, first_action

root = Path(__file__).resolve().parents[1]
def records(data, start, end):
    while start + 2 <= end:
        header = struct.unpack_from("<H", data, start)[0]
        length, pos = header & 63, start + 2
        if length == 63:
            length = struct.unpack_from("<I", data, pos)[0]
            pos += 4
        yield header >> 6, start, pos, length
        start = pos + length

def compile_code(source, jar, minimum=300):
    with tempfile.TemporaryDirectory(prefix="flash-brawlers-") as tmp:
        p = Path(tmp)
        folder = p / "scripts/frame_1"
        folder.mkdir(parents=True)
        (folder / "DoAction.as").write_text(source)
        head = bytes.fromhex("0800001e0100")
        (p / "stub.swf").write_bytes(pack(9,head,tag(12,b"\x07\0")+tag(1,b"")+tag(0,b"")))
        subprocess.run(["java","-Djava.awt.headless=true","-jar",str(jar),"-importScript",str(p/"stub.swf"),str(p/"bridge.swf"),str(p/"scripts")],check=True,stdout=subprocess.DEVNULL)
        code = first_action(p / "bridge.swf")
        if len(code) < minimum: raise ValueError("Bridge did not compile")
        return code

def conditional_cost():
    def push(s):
        payload = b"\0" + s.encode() + b"\0"
        return b"\x96"+struct.pack("<H",len(payload))+payload
    return push("_global")+b"\x1c"+push("fb")+b"\x4e"+push("flags")+b"\x4e"+push("meter1")+b"\x4e\x12\x9d\x02\x00\x01\x00\x00"

def header(code,length):
    return struct.pack("<H",code<<6|length) if length<63 else struct.pack("<HI",code<<6|63,length)

def build(id,jar):
    movie=root/"OriginalPlayer/movies"/id
    version,head,tags=unpack((movie/"original.swf").read_bytes())
    body=head+tags
    source=(root/"scripts/Bridge.as").read_text().replace("// EDITION_ADAPTER",(root/"scripts/adapters"/(id+".as")).read_text())
    audit = (root/"scripts/damage_audit.as").read_text()
    audit += (root/"scripts/audit"/(id+".as")).read_text()
    source = source.replace("// AUDIT", 'if (_root.brawlerAudit == "1") {\n'+audit+'\nflash.external.ExternalInterface.addCallback("fbVerify",fb,fb.verify);\n}')
    bridge=tag(12,compile_code(source,jar))
    patches=[]
    def edit(at,old,data):
        patches.append([at,old,base64.b64encode(data).decode()])
    injected=False
    special={"cf2":954,"cf3":775}.get(id)
    for code,start,pos,length in records(body,len(head),len(body)):
        if not injected and (code == 1 or (code == 12 and id != "wing")):
            edit(start,0,bridge)
            injected=True
        if code==39 and int.from_bytes(body[pos:pos+2],"little")==special:
            for inner,offset,first,size in records(body,pos+4,pos+length):
                if inner==12:
                    if id == "cf2":
                        # The obfuscated v6 loop leaves its local index uninitialized under Ruffle.
                        # Re-express that one special-cost action, including the original low-HP branch.
                        cost=compile_code("_global.fb.specialCost(this);",jar,5)
                        new=header(12,len(cost))+cost
                        old=first-offset+size
                    else:
                        gate=conditional_cost()
                        new=header(12,size+len(gate))+gate
                        old=first-offset
                    diff=len(new)-old
                    edit(start,pos-start,header(code,length+diff))
                    edit(offset,old,new)
                    break
    if not injected: raise ValueError("Missing SWF frame")
    (movie/"bridge.json").write_text(json.dumps(sorted(patches),separators=(",",":")))
if __name__=="__main__":
    p=argparse.ArgumentParser()
    p.add_argument("jar",type=Path)
    p.add_argument("ids",nargs="+")
    args=p.parse_args()
    for game in args.ids: build(game,args.jar.resolve())
