#!/usr/bin/env python3
"""Lossless SWF tag utilities; original files are never written."""
from pathlib import Path
import struct, zlib, hashlib
def unpack(data):
    assert data[:3] in (b'FWS',b'CWS')
    body=zlib.decompress(data[8:]) if data[:3]==b'CWS' else data[8:]
    assert len(body)+8==struct.unpack_from('<I',data,4)[0]
    nbits=body[0]>>3
    start=(5+4*nbits+7)//8+4
    return data[3],body[:start],body[start:]
def pack(version,head,tags):
    body=head+tags
    return b'CWS'+bytes([version])+struct.pack('<I',len(body)+8)+zlib.compress(body,9)
def tags(data):
    p=0
    while p<len(data):
        h=struct.unpack_from('<H',data,p)[0];p+=2
        code=h>>6;n=h&63
        if n==63:n=struct.unpack_from('<I',data,p)[0];p+=4
        payload=data[p:p+n];assert len(payload)==n;p+=n
        yield code,payload
    assert p==len(data)
def tag(code,payload):
    n=len(payload)
    return (struct.pack('<H',(code<<6)|n) if n<63 else struct.pack('<HI',(code<<6)|63,n))+payload
def actions(data):
    p=0
    while p<len(data):
        start=p;op=data[p];p+=1
        n=0
        if op>=128:n=struct.unpack_from('<H',data,p)[0];p+=2
        yield op,data[p:p+n],start
        p+=n
        if op==0:break
def first_action(path):
    _,_,stream=unpack(Path(path).read_bytes())
    return next(p for t,p in tags(stream) if t==12)
def inject(original,compiled,output):
    version,head,stream=unpack(Path(original).read_bytes())
    code=first_action(compiled);out=[];inserted=False
    for t,p in tags(stream):
        if t==1 and not inserted:out.append(tag(12,code));inserted=True
        out.append(tag(t,p))
    assert inserted
    Path(output).write_bytes(pack(version,head,b''.join(out)))
def sha(data):return hashlib.sha256(data).hexdigest()
if __name__=='__main__':
    import sys
    inject(*sys.argv[1:])
