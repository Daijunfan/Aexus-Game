#!/usr/bin/env python3
import argparse,json,urllib.request
from pathlib import Path
p=argparse.ArgumentParser();p.add_argument('commands');p.add_argument('--port',type=int,default=19382);a=p.parse_args()
s=Path(a.commands).read_text() if not a.commands.lstrip().startswith(('[','{')) else a.commands
commands=json.loads(s);commands=commands if isinstance(commands,list) else [commands]
for c in commands:
 with urllib.request.urlopen(urllib.request.Request(f'http://127.0.0.1:{a.port}/__qa/command',data=json.dumps(c).encode(),headers={'Content-Type':'application/json'}),timeout=180) as r:v=json.loads(r.read())
 if 'error' in v:raise SystemExit(json.dumps(v))
 summary={k:v[k] for k in ['edition','mode','tick','file','path','width','height','colors','nonblank','traceCount','errors','external'] if k in v}
 if v.get('last'):summary['state']={k:w for k,w in v['last'].items() if w not in ['undefined','',None] and k!='source'}
 print(json.dumps({'op':c['op'],**summary},ensure_ascii=False),flush=True)
