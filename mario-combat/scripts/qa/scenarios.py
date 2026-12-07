#!/usr/bin/env python3
"""Manager-authored silent gameplay routes through the originals' own menus.
Never writes Flash variables. Replays mouse/keyboard only. session.cjs owns browser.
"""
import argparse,json,urllib.request
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
class Driver:
 def __init__(self,port=19382):self.url=f'http://127.0.0.1:{port}/__qa/command'
 def q(self,op,**kw):
  with urllib.request.urlopen(urllib.request.Request(self.url,data=json.dumps(dict(op=op,**kw)).encode(),headers={'Content-Type':'application/json'}),timeout=180) as r:v=json.loads(r.read())
  if isinstance(v,dict) and 'error' in v:raise RuntimeError(v)
  return v
 def rt(self,n):return self.q('realtime',frames=n)
 def step(self,n):return self.q('step',frames=n)
 def click(self,x,y):return self.q('click',x=x,y=y)
 def keys(self,*keys):return self.q('keys',keys=list(keys))
 def drag(self,x,y,a,b):
  self.q('move',x=x,y=y,down=True,frames=2)
  for n in range(1,6):self.q('move',x=x+(a-x)*n/5,y=y+(b-y)*n/5,frames=2)
  self.q('move',x=a,y=b,up=True,frames=2)
 def enter(self,game,mode='original',movie=None,cpu=False):
  load=dict(edition=game,mode=mode)
  if movie:load['movie']=str(movie)
  self.q('load',**load)
  if game=='mario-combat':
   self.rt(140)
   for _ in range(3):self.click(350,358);self.rt(35)
   self.rt(530)
   for _ in range(3):self.click(130,162);self.rt(45)
  elif game=='mario-combat-deluxe':
   self.rt(45);self.click(163,351);self.rt(300);self.click(180,282);self.rt(300)
  elif game=='mario-remix-boss':
   self.rt(35);self.click(362,339);self.rt(130);self.click(362,455);self.rt(80);self.click(183,457);self.rt(80);self.click(202,312);self.rt(80)
  elif game=='super-mario-rampage':
   self.rt(15);self.click(259,147);self.step(5);self.click(243,148);self.step(10)
  elif game=='gangster-bros':
   self.rt(560);self.click(360,240);self.step(20);self.click(224,260);self.step(10);self.click(360,240);self.rt(230)
  elif game=='super-smash-flash':
   self.rt(45);self.click(548,355);self.rt(20);self.click(373,333);self.q('type',text='Mario');self.click(530,334);self.rt(15);self.click(516,344);self.rt(30);self.click(350,204);self.rt(15);self.click(350,204);self.rt(20);self.click(231,159);self.rt(35);self.click(211,194);self.rt(20)
   if cpu:self.click(259,253);self.drag(257,383,313,383)
   self.drag(172,224,405,140);self.drag(274,224,452,140);self.click(630,305);self.rt(20);self.click(155,145);self.rt(75)
  else:raise ValueError(game)
  return self.q('state')['last']
 def showcase(self,game):
  if game=='mario-combat':
   self.keys('ArrowRight');self.rt(60);self.keys('ArrowRight','ArrowUp');self.rt(62);self.keys();self.rt(35);self.keys('ArrowRight','ArrowUp');self.rt(30);self.keys();self.rt(30);self.keys('a');self.rt(18);self.keys()
  elif game=='mario-combat-deluxe':
   self.keys('ArrowRight','s');self.rt(65);self.keys('s');self.rt(15);self.keys()
  elif game=='super-smash-flash':
   self.keys('ArrowDown');self.rt(22);self.keys('d');self.rt(14);self.keys('f');self.rt(8);self.keys('p');self.rt(8);self.keys()
  elif game=='mario-remix-boss':
   self.keys('ArrowRight');self.rt(28);self.keys();self.rt(6);self.q('tap',key='s',frames=6)
  elif game=='super-mario-rampage':
   self.keys('Space');self.step(30);self.keys('Space','ArrowRight');self.step(12);self.keys()
  elif game=='gangster-bros':
   self.keys('ArrowRight');self.step(16);self.keys('ArrowRight','ArrowUp');self.step(45);self.keys('ArrowRight');self.step(45);self.keys();self.step(10);self.click(590,350);self.step(5)
 def save(self,name):return self.q('save',path=str(ROOT/'docs/verification'/name))
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--port',type=int,default=19382);p.add_argument('--game',required=True);p.add_argument('--mode',default='original');p.add_argument('--movie');p.add_argument('--cpu',action='store_true');p.add_argument('--showcase',action='store_true');p.add_argument('--capture',action='store_true');p.add_argument('--report');a=p.parse_args();d=Driver(a.port)
 print(json.dumps({'entered':d.enter(a.game,a.mode,a.movie,a.cpu)},ensure_ascii=False),flush=True)
 if a.showcase:d.showcase(a.game)
 if a.capture:
  dest=ROOT/'OriginalPlayer/frames'/(a.game+'.png') if a.mode=='original' else ROOT/'docs/verification/screenshots'/(a.game+'-invincible.png')
  print(json.dumps(d.q('snapshot',path=str(dest))),flush=True)
 if a.report:print(json.dumps(d.save(a.report)),flush=True)
 print(json.dumps({'state':d.q('state')['last']},ensure_ascii=False),flush=True)
