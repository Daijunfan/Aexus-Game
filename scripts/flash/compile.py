"""Compile only the supplemental control tags. Inputs FFDEC_JAR, HAXE and HAXE_STD_PATH."""
import os,struct,subprocess,tempfile,zlib
from pathlib import Path
root=Path(__file__).resolve().parents[2]
out=root/'Engine/trainers'
def tag(t,b):return struct.pack('<HI',t*64+63,len(b))+b
def tags(d):
    b=zlib.decompress(d[8:]) if d[:3]==b'CWS' else d[8:]
    i=((b[0]>>3)*4+12)//8+4
    while i<len(b):
        h=struct.unpack_from('<H',b,i)[0];i+=2;n=h&63
        if n==63:n=struct.unpack_from('<I',b,i)[0];i+=4
        yield h>>6,b[i:i+n]
        i+=n
with tempfile.TemporaryDirectory() as tmp:
    t=Path(tmp)
    body=bytes.fromhex('080000180100')+tag(12,b'\x06\x00')+bytes.fromhex('40000000')
    (t/'base.swf').write_bytes(b'FWS\x08'+struct.pack('<I',len(body)+8)+body)
    f=t/'src/scripts/frame_1';f.mkdir(parents=True)
    (f/'DoAction.as').write_bytes((root/'scripts/flash/Timeline.as').read_bytes())
    subprocess.run(['java','-Djava.awt.headless=true','-jar',os.environ['FFDEC_JAR'],'-importScript',str(t/'base.swf'),str(t/'as2.swf'),str(t/'src')],check=True)
    (out/'avm1.bin').write_bytes(b''.join(tag(h,b) for h,b in tags((t/'as2.swf').read_bytes()) if h==12))
    subprocess.run([os.environ['HAXE'],'-cp',str(root/'scripts/flash'),'Trainer','-swf',str(t/'as3.swf'),'-swf-version','10','-dce','no'],check=True)
    abc=b''.join(tag(h,b) for h,b in tags((t/'as3.swf').read_bytes()) if h==82)
    assert abc
    symbol=65000
    sprite=tag(39,struct.pack('<HHHH',symbol,1,64,0))
    binding=tag(76,struct.pack('<HH',1,symbol)+b'Trainer\x00')
    place=tag(26,struct.pack('<BHHB',6,16000,symbol,0))
    (out/'avm2.bin').write_bytes(abc+sprite+binding+place)
