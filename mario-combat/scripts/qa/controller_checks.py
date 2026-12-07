#!/usr/bin/env python3
"""Exercise the same JS input boundary called by GCController, in muted real Ruffle."""
import argparse,json
from scenarios import Driver,ROOT
a=argparse.ArgumentParser();a.add_argument('--port',type=int,default=19382);d=Driver(a.parse_args().port)
def js(s):return d.q('evaluate',js=s)
def keylog():return js('window.__keyLog.map(x=>x[0]+":"+x[1])')
def listen():js("(()=>{window.__keyLog=[];for(const kind of ['keydown','keyup'])window.addEventListener(kind,e=>window.__keyLog.push([kind,e.code,e.isTrusted]),true);return true})()")
def clear():js('window.__keyLog=[]')
def masks(a,b):js(f'window.marioInput.setControllers([{a},{b}]) ?? true')
def expect(label,v,w):assert v==w,(label,v,w);return {'case':label,'observed':v}
def stepmask(a=0,b=0):masks(a,b);d.step(1)
rows=[];d.q('load',edition='mario-combat',mode='original');d.rt(45);listen()
stepmask(16);stepmask(16|1024);stepmask(16);stepmask()
rows.append(expect('overlapping X and RT map to one A press and release',keylog(),['keydown:KeyA','keyup:KeyA']))
clear();d.keys('a');stepmask(16);d.keys();stepmask()
rows.append(expect('physical A releases before controller A',keylog(),['keydown:KeyA','keyup:KeyA']))
clear();stepmask(16);d.keys('a');stepmask();d.keys()
rows.append(expect('controller A releases before physical A',keylog(),['keydown:KeyA','keyup:KeyA']))
clear();stepmask(16);js('window.marioInput.setFocus(false) ?? true');stepmask(16);js('window.marioInput.setFocus(true) ?? true')
rows.append(expect('focus loss releases held inputs; background presses ignored',keylog(),['keydown:KeyA','keyup:KeyA']))
d.q('load',edition='super-smash-flash',mode='invincible');d.rt(30);listen();stepmask(64);stepmask(0,64);stepmask()
rows.append(expect('same-frame pause handoff between two pads',keylog(),['keydown:Backspace','keyup:Backspace']))
d.q('load',edition='gangster-bros',mode='invincible',movie=str(ROOT/'Discussion/snapshots/gangster-bros-invincible-observed.swf'));d.rt(560)
# From title through main, use the 13th bit (right stick press) to click the actual stage.
js('window.marioInput.movePointer(1,1,0)');masks(4096,0);d.step(2);masks(0,0);d.step(8)
rows.append(expect('right stick click activates original menu',d.q('state')['last']['scene'],514))
d.click(224,260);d.step(10);d.click(360,240);d.rt(230)
s=d.q('state')['last'];assert s['scene']==516 and s['ammo']==25
js('window.marioInput.movePointer(180,100,0)');stepmask(1024);d.step(10);stepmask()
rows.append(expect('virtual aim + RT shoots in the actual game',d.q('state')['last']['ammo'],24))
d.q('evaluate',js='window.marioHost.setPaused(true)');d.step(30);assert js('window.marioDesiredPaused') is True
d.q('evaluate',js='window.marioHost.setPaused(false)');assert js('window.marioDesiredPaused') is False
rows.append({'case':'pause/resume host state and silent volume','volume':js('window.marioHost.player.ruffle().volume')})
out=ROOT/'docs/verification/controller-integration.json';out.write_text(json.dumps({'method':'Synthetic GCController samples and trusted browser keyboard; no physical device connected for test','checks':rows},ensure_ascii=False,indent=2)+'\n');print(json.dumps(rows,ensure_ascii=False))
