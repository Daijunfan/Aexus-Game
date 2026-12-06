#!/usr/bin/env python3
"""Round 3: exercise the actual signed installation, from outside the source tree."""
from pathlib import Path
from datetime import datetime
import struct, json, hashlib, os, subprocess, tempfile, plistlib
ROOT=Path(__file__).resolve().parents[2]
APP=Path('/Applications/Dad n Me.app')
BIN=APP/'Contents/MacOS/DadNMe'
CLI=Path.home()/'.local/bin/dad-n-me'
HUB=CLI.with_name('old-games')
EV=ROOT/'evidence'
resources=APP/'Contents/Resources'
manifest=json.loads((ROOT/'old-game.json').read_text())
def sha(f):return hashlib.sha256(f.read_bytes()).hexdigest()
def dims(f):
    raw=f.read_bytes(); assert raw[:8]==bytes.fromhex('89504e470d0a1a0a')
    return list(struct.unpack('>II',raw[16:24]))
def call(*args,cwd,check=True):
    run=subprocess.run([str(x) for x in args],cwd=cwd,capture_output=True,text=True,timeout=110)
    if check and run.returncode:raise RuntimeError(str(args)+': '+run.stderr+run.stdout)
    return run
def obj(*args,cwd):return json.loads(call(*args,cwd=cwd).stdout)
def main():
    (ROOT/'.work').mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='installed-check-',dir=ROOT/'.work') as dirname:
        tmp=Path(dirname)
        call('/usr/bin/codesign','--verify','--deep','--strict',APP,cwd=tmp)
        plist=plistlib.loads((APP/'Contents/Info.plist').read_bytes())
        assert plist['CFBundleIdentifier']==manifest['bundleIdentifier'] and os.access(BIN,os.X_OK) and os.access(CLI,os.X_OK)
        assert sum((root/manifest['appBundleName']).exists() for root in [Path('/Applications'),Path.home()/'Applications'])==1
        modes={}
        for launch,mode,arg in [(BIN,'original','--self-test'),(CLI,'god','self-test')]:
            d=obj(launch,arg,'--mode',mode,'--json',cwd=tmp)
            assert d['ok'] and d['resources']==str(resources) and d['player']['mode']==mode and d['player']['volume']==d['visibleWindows']==0
            modes[mode]=d
        assert obj(CLI,'status','--json',cwd=tmp)['resources']==str(resources)
        assert '出招' in call(CLI,'help',cwd=tmp).stdout or 'render-ui' in call(CLI,'--help',cwd=tmp).stdout
        assert manifest['version'] in call(CLI,'version',cwd=tmp).stdout
        assert '升龙' in call(CLI,'controls',cwd=tmp).stdout
        assert call(CLI,'snapshot','--scene','invalid','--out',tmp/'invalid.png',cwd=tmp,check=False).returncode!=0
        screenshots={}
        for scene in ('playground','title','street','boss'):
            target=tmp/(scene+'.png')
            call(CLI,'snapshot','--scene',scene,'--scale','2','--out',target,cwd=tmp)
            screenshots[scene]=dims(target);assert dims(target)==[1280,960]
        target=tmp/'icon.png';call(CLI,'render-icon','--size','1024','--out',target,cwd=tmp);assert dims(target)==[1024,1024]
        call(CLI,'render-ui','--out',EV/'window.png',cwd=tmp)
        gallery=[manifest['coverImage'],manifest['heroImage']]+manifest['screenshots']
        for f in gallery:
            assert dims(ROOT/f)==[1280,960] and sha(ROOT/f)==sha(resources/f)
        for f in ('old-game.json','assets/AppIcon.icns','assets/AppIcon.png','OriginalPlayer/original.swf','OriginalPlayer/god.swf'):
            assert sha(ROOT/f)==sha(resources/f)
        assert sha(resources/'AppIcon.icns')==sha(ROOT/'assets/AppIcon.icns')
        for f in (ROOT/'OriginalPlayer').rglob('*'):
            if f.is_file(): assert sha(f)==sha(resources/f.relative_to(ROOT))
        line=next(s for s in call(HUB,'list',cwd=tmp).stdout.splitlines() if s.split()[:1]==['dad-n-me'])
        assert 'INSTALLED' in line
        interaction=json.loads((EV/'window-interactions.json').read_text())
        assert interaction['ok'] and interaction['restart'] and interaction['switchedTo']=='god' and interaction['visibleWindows']==0
        assert all(json.loads((EV/f).read_text())['ok'] for f in ('round1-integrity.json','round2-combat.json'))
        report=dict(ok=True,reviewed=datetime.now().astimezone().isoformat(timespec='seconds'),installedBundle=str(APP),cli=str(CLI),signed='codesign --verify --deep --strict: exit 0',bundleSize=call('/usr/bin/du','-sh',APP,cwd=tmp).stdout.split()[0],binaryBytes=BIN.stat().st_size,binaryModified=datetime.fromtimestamp(BIN.stat().st_mtime).astimezone().isoformat(timespec='seconds'),hub=line.strip(),headless=modes,play=interaction,snapshots=screenshots,icon=dims(target),nativeWindow=dims(EV/'window.png'),moves=dims(EV/'window.controls.png'),gallery=gallery,gamepad='Native-to-Ruffle input mask exercised; no physical controller',testAudio='Offline stereo PCM render only; no speaker output',commands=['play --headless','status','self-test','--self-test','help','version','controls','snapshot','render-icon','render-ui'])
        (EV/'round3-installed.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n')
        print(json.dumps({k:report[k] for k in ('ok','bundleSize','hub','binaryModified')},ensure_ascii=False))
if __name__=='__main__':main()
