"""Prepare the local entry point from pinned, already extracted publisher builds."""
from pathlib import Path
import shutil,sys
root=Path(__file__).resolve().parents[1]
for n in (5,6):
    source=Path(sys.argv[1])/str(n)
    dest=root/'OriginalPlayer'/'editions'/str(n)
    dest.mkdir(exist_ok=True)
    for name in ('assets','data','bower_components'):
        shutil.copytree(source/name,dest/name,dirs_exist_ok=True)
    shutil.copy2(source/'game.json',dest/'game.json')
    script=source/'original.js'
    shutil.copy2(script,dest/'original.js')
    data=script.read_text()
    changes={'devSkipAds:!1':'devSkipAds:!0','prototype.liquidTouched=function(a){':'prototype.liquidTouched=function(a){if(window.temple.shield)return;',
             ('l=new g.Game(j)' if n==5 else 'n=new h.Game(l)'):('l=window.templeGame=new g.Game(j)' if n==5 else 'n=window.templeGame=new h.Game(l)'),
             'devUnlock:!1':'devUnlock:localStorage.getItem("unlocked-'+('elements' if n==5 else 'fairytales')+'")==="1"'}
    changes['define("h5branding",["exports"],b)']='define("publisher/h5branding",["exports"],b)'
    if n==5:
        changes['return window.h5branding=g}']='return window.h5branding=g,this.startGame()}'
        changes['b.prototype.resize=function(a){var b,e;if(a=!0,null!=this.game']='b.prototype.resize=function(a){return;var b,e;if(a=!0,null!=this.game'
        changes['this.game.progress.get("temples")[1].levels[0].played||']='this.game.config.devUnlock||this.game.progress.get("temples")[1].levels[0].played||'
        changes['l.SideBanners.resize("level"!==a.key)']='void 0'
        data=data.replace('"branding_logo",null,','"__default",null,')
    else:
        changes['return window.h5branding=e}']='return window.h5branding=e,this.game.state.start("menu")}'
    # The publisher normally initializes its timed-ad Signal inside its online provider.
    changes['return e.adWrapper.onTimeAddTriggered.add(a,this)']='return'
    changes['return e.adWrapper.onTimeAddTriggered.remove(a,this)']='return'
    if n==6:
        changes['devSkipTutorial:!1']='devSkipTutorial:localStorage.getItem("unlocked-fairytales")==="1"'
        changes['f.prototype.preloadAd=function(){return e.adWrapper.preloadAd(e.AdType.rewarded)}']='f.prototype.preloadAd=function(){}'
    for old,new in changes.items():
        assert data.count(old)==1,old
        data=data.replace(old,new)
    (dest/'game.js').write_text(data)
    (dest/'index.html').write_text('''<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><link rel="icon" href="data:,"><style>html,body{margin:0;overflow:hidden;background:#101410}</style><script src="../../controls.js"></script><script>window.version="local";window.gtag=function(){};window.enableAnalytics=false;window._azerionIntegration={af:false,sa:false,la:false,bd:0,playBtn:true,cp:false};</script></head><body><div id="root"><div id="container"></div><div id="hammer"></div><div id="debug-fps"></div></div><script src="bower_components/requirejs/require.js"></script><script src="../../platform.js"></script><script src="game.js"></script></body></html>''')
