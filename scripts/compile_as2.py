#!/usr/bin/env python3
from pathlib import Path
import subprocess,struct,sys
from swf_tools import tag,pack,first_action
root=Path(__file__).resolve().parents[1]
def compile_as2(source):
 name=Path(source).stem; work=root/'.work'/('compile-'+name); folder=work/'scripts/frame_1';folder.mkdir(parents=True,exist_ok=True)
 # 16 signed bits accommodate the complete 850 by 400 stage.
 bits='10000'+''.join(format(n,'016b') for n in [0,17000,0,8000]);bits+='0'*((-len(bits))%8)
 head=int(bits,2).to_bytes(len(bits)//8,'big')+struct.pack('<HH',28*256,1)
 stub=work/'stub.swf';stub.write_bytes(pack(9,head,tag(12,b'\x07\x00')+tag(1,b'')+tag(0,b'')))
 (folder/'DoAction.as').write_text(Path(source).read_text())
 out=work/'compiled.swf'
 subprocess.run(['java','-Djava.awt.headless=true','-jar',str(root/'.work/ffdec/ffdec.jar'),'-importScript',str(stub),str(out),str(work/'scripts')],check=True,stdout=subprocess.DEVNULL)
 code=first_action(out);assert len(code)>10
 return code
if __name__=='__main__':
 code=compile_as2(sys.argv[1]);Path(sys.argv[2]).write_bytes(code);print(sys.argv[2],len(code))
