#!/usr/bin/env python3
"""Manager-owned persistent read-only observation clip, including stopped root timelines.
Original/variant sources are never edited. Only a zero-geometry observer clip is added.
"""
import argparse,hashlib,json,struct,zlib
from pathlib import Path
from avm1_observer import parse_fields,read_path,push_string,encode_tag as make_tag,iter_tags,walk_nested_tags,publish
DEFS={2,6,7,10,11,14,20,21,22,32,33,34,35,36,37,39,46,48,60,75,83,84,87,90,91}
def instrument(movie,fields):
 sig,version=movie[:3],movie[3]
 if sig not in (b'FWS',b'CWS') or version<5:raise ValueError('Expected AVM1 FWS/CWS version5+')
 body=zlib.decompress(movie[8:]) if sig==b'CWS' else movie[8:]
 if len(body)+8!=struct.unpack_from('<I',movie,4)[0]:raise ValueError('SWF length mismatch')
 off=(5+4*(body[0]>>3)+7)//8+4
 records=list(iter_tags(body[off:]))
 used={struct.unpack_from('<H',p)[0] for _,c,p,_ in walk_nested_tags(body[off:]) if c in DEFS and len(p)>=2}
 char=next(v for v in range(65534,60000,-1) if v not in used)
 depths=set()
 for c,p,_ in records:
  if c==26:depths.add(struct.unpack_from('<H',p,1)[0])
  if c==70:depths.add(struct.unpack_from('<H',p,2)[0])
 depth=next(v for v in range(65000,60000,-1) if v not in depths)
 digest=hashlib.sha256(movie).hexdigest()
 a=bytearray(push_string('QA_STATE source='+digest))
 for key,p in fields:a+=push_string(' '+key+'=')+b'\x21'+read_path(p)+b'\x21'
 a+=b'\x26\x00'
 flag=lambda n:struct.pack('<I' if version>=6 else '<H',n)
 events=b'\x00\x00'+flag(2)+flag(2)+struct.pack('<I',len(a))+a+flag(0)
 sprite=make_tag(39,struct.pack('<HH',char,1)+make_tag(1,b'')+make_tag(0,b''))
 placement=make_tag(26,b'\xa6'+struct.pack('<HH',depth,char)+b'\x00'+b'__managerQAFrameObserver\x00'+events)
 out=bytearray(body[:off]);defined=False
 for c,p,_ in records:
  if c==1:
   if not defined:out+=sprite;defined=True
   out+=placement
  out+=make_tag(c,p)
 final=sig+bytes([version])+struct.pack('<I',len(out)+8)+(zlib.compress(bytes(out),9) if sig==b'CWS' else bytes(out))
 return final,dict(sourceSHA256=digest,observerSHA256=hashlib.sha256(final).hexdigest(),version=version,character=char,depth=depth,fields=dict(fields),readOnlyGameplay=True)
if __name__=='__main__':
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--source',type=Path,required=True);p.add_argument('--out',type=Path,required=True);p.add_argument('--fields',required=True)
 a=p.parse_args()
 if 'OriginalPlayer' in a.out.resolve().parts:raise SystemExit('Observers must stay outside shipping resources')
 data,report=instrument(a.source.read_bytes(),parse_fields("@"+a.fields if Path(a.fields).is_file() else a.fields));publish(a.out,data,a.source);print(json.dumps(report,sort_keys=True))
