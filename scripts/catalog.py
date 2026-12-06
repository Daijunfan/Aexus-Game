from pathlib import Path
from urllib.parse import quote
import hashlib,json,sys
root=Path(__file__).resolve().parents[1]
def digest(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def write(p,obj):p.write_text(json.dumps(obj,ensure_ascii=False,indent=2)+'\n')
names=['森林神庙','光明神庙','冰冻神庙','水晶神庙','元素神庙','童话神庙']
eng=['The Forest Temple','The Light Temple','The Ice Temple','The Crystal Temple','Elements','Fairy Tales']
games=[]
for n in range(1,7):
    d=root/'OriginalPlayer/editions'/str(n)
    entry=d/('original.swf' if n<5 else 'original.js')
    local=d/('local.swf' if n<5 else 'game.js')
    if n<5:
        folder=['Forest Temple','Light Temple','Ice Temple','Crystal Temple'][n-1]
        filename='FireBoyAndWaterGirl - '+('ForestTemple' if n==1 else folder)+'.swf'
        source='https://github.com/square-nine/fireboy-and-watergirl-source/blob/3e85582d884991733297f48c209f3d73fe02cc98/'+quote(folder+'/'+filename)
    else:
        slug=['03f124074b0049f89fdace0cacf8ead5','56da8a54fe204845b34ccff750d4a60b'][n-5]
        name=['fireboy-and-watergirl-elements.min.js','fbwg-fairy-tales.min.js'][n-5]
        source='https://html5.gamedistribution.com/rvvASMiM/'+slug+'/'+name
    item=dict(id=n,title=names[n-1],english=eng[n-1],format='SWF' if n<5 else 'HTML5',source=source,original=entry.name,sha256=digest(entry),localSHA256=digest(local))
    if n>=5:
        paths=[entry,d/'game.json']+sorted(p for folder in ['assets','data','bower_components'] for p in (d/folder).rglob('*') if p.is_file())
        files={str(p.relative_to(d)):digest(p) for p in sorted(paths)}
        content=''.join(v+'  '+k+'\n' for k,v in files.items())
        (d/'publisher.sha256').write_text(content);item['packageSHA256']=hashlib.sha256(content.encode()).hexdigest();item['publisherFiles']=len(files)
        levels=[]
        for m in (d/'data').rglob('temple.json'):
            for room in json.loads(m.read_text())['levels']:
                p=d/'data'/room['filename']; assert p.is_file(),p
                levels.append(room['filename'])
        item['mapEntries']=len(levels);item['distinctLevelFiles']=len(set(levels))
    games.append(item)
write(root/'editions.json',games)
if len(sys.argv)>1:
    resources=Path(sys.argv[1])
    write(resources/'checksums.json',{str(p.relative_to(resources)):digest(p) for p in sorted(resources.rglob('*')) if p.is_file() and p.name!='checksums.json'})
