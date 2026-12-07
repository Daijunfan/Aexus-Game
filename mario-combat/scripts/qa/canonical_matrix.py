#!/usr/bin/env python3
"""Replay real menus/controls on byte-identical shipping resources; capture 2x frames."""
import argparse,json,hashlib
from pathlib import Path
from scenarios import Driver,ROOT
p=argparse.ArgumentParser();p.add_argument('--port',type=int,default=19383);p.add_argument('--games',nargs='*');p.add_argument('--modes',nargs='*',default=['original','invincible']);a=p.parse_args()
catalog=json.loads((ROOT/'OriginalPlayer/catalog.json').read_text())['games'];rows=[]
for g in catalog:
 if a.games and g['id'] not in a.games:continue
 for mode in a.modes:
  d=Driver(a.port);d.enter(g['id'],mode);d.showcase(g['id'])
  out=ROOT/'OriginalPlayer/frames'/(g['id']+'.png') if mode=='original' else ROOT/'docs/verification/screenshots'/(g['id']+'-invincible.png')
  picture=d.q('snapshot',path=str(out));state=d.q('state')
  assert picture['nonblank'] and picture['width']==g['width']*2 and picture['height']==g['height']*2,picture
  assert not state['observer'] and state['canonicalSha256']==g[mode+'SHA256']==state['sourceBinding']['sha256'],state
  assert state['binding']['volume']==0
  report=g['id']+'-'+mode+'-canonical.json';d.save(report)
  row=dict(game=g['id'],mode=mode,sha256=state['canonicalSha256'],route=state['binding']['source'],picture=picture,networkBlocked=state['external'],report=report)
  rows.append(row);print(json.dumps(row,ensure_ascii=False),flush=True)
print(json.dumps({'completed':len(rows)}),flush=True)
