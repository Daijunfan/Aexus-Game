"""Render the author's original vector character in a standalone diagnostic stage."""
import struct
from movie import *
def matrix(scale,x,y):
    bits=""
    def put(v,n):
        nonlocal bits
        bits+=format(v&((1<<n)-1),f"0{n}b")
    fixed=round(scale*65536);n=fixed.bit_length()+1
    put(1,1);put(n,5);put(fixed,n);put(fixed,n);put(0,1)
    x=round(x*20);y=round(y*20);n=max(abs(x),abs(y)).bit_length()+1
    put(n,5);put(x,n);put(y,n)
    bits+="0"*((-len(bits))%8)
    return int(bits,2).to_bytes(len(bits)//8,"big")
source=(ROOT/"OriginalPlayer/original.swf").read_bytes();body=decode(source);hs=header_size(body)
header=body[:hs-2]+struct.pack("<H",1)
out=header
for code,p,raw in tags(body[hs:]):
    if code not in [0,1,4,5,9,12,15,18,19,26,28,43,45,59,69,77]:
        out+=raw
out+=tag(26,b"\x26"+struct.pack("<HH",1,370)+matrix(2.8,320,440)+b"avatar\0")
out+=tag(12,push(2)+push(1)+variable("avatar")+push("gotoAndStop")+b"\x52\x17\x07\x00")
out+=tag(1,b"")+tag(0,b"")
(ROOT/".work/artwork.swf").write_bytes(encode(out,6))
