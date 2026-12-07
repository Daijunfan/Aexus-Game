#!/usr/bin/env python3
"""Reproduce Mario Remix: Boss Edition's player-only invincibility variant.
Blocks authored damage/life-loss functions, keeps boss damage intact, and rescues
falls at the character's original arena spawn. Requires only Python standard library.
"""
import argparse,hashlib,importlib.util,json
from pathlib import Path
HERE=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location("mario_avm1",HERE/"super-smash-flash.py")
swf=importlib.util.module_from_spec(spec);spec.loader.exec_module(swf)
ROOT=HERE.parents[1]
SLUG="mario-remix-boss"
PIN="6634efeed0767e0ef6554577044e802e08347c91f5c704543a00d55bd35e6100"

def build(movie):
    if hashlib.sha256(movie).hexdigest()!=PIN:raise ValueError("unrecognized original Remix hash")
    edits=[]
    def fn(name,body,ctx):
        if name in ("marioHurt","marioDeath","marioLivesCheck"):
            edits.append({"function":name,"originalBytes":len(body),"patch":"return before player damage/life removal"})
            return swf.ret()
        if name=="gameOverFunction":
            reset=(swf.setv("_root.character._x",swf.get("_root.character.__ogSpawnX"))
             +swf.setv("_root.character._y",swf.get("_root.character.__ogSpawnY")+swf.push(48)+b"\x0b")
             +swf.setv("_root.character.xSpeed",swf.push(0))
             +swf.setv("_root.character.ySpeed",swf.push(0))
             +swf.setv("_root.character.grav_y",swf.push(0))
             +swf.setv("_root.character.jumping",swf.push(False))
             +swf.setv("_root.character.falling",swf.push(True))
             +swf.setv("_root.character.hitTimer",swf.push(30)))
            edits.append({"function":name,"originalBytes":len(body),"patch":"active-stage fall recovery; menu transitions unchanged"})
            return swf.iftrue(swf.get("_global.inStage"),reset+swf.ret())+body
        return body
    def actions(data,ctx):
        if ctx["sprite"]==0 and ctx["frame"]==2 and ctx["tag"]==12:
            return swf.edit_actions(data,fn,ctx)
        return data
    def events(data,ctx):
        if ctx.get("name") in ("character","parentMario","parentLuigi") and ctx.get("event")==2:
            cloned=ctx.get("name")!="character"
            init=swf.setv("__ogSpawnX",swf.get("_root.startX" if cloned else "_x"))+swf.setv("__ogSpawnY",swf.get("_root.startY" if cloned else "_y"))
            init=swf.iftrue(swf.get("__ogSpawnX")+swf.push(None)+b"\x49",init)
            call=swf.push(0)+swf.get("_root")+swf.push("gameOverFunction")+b"\x52\x17"
            # Recover before the original 625px fall death branch or audio.
            rescue=swf.iftrue(swf.get("_y")+swf.push(600)+b"\x67",call)
            guard=init+rescue
            if cloned:
                # Invisible templates are duplicated as 'character'; do not move templates.
                guard=swf.iftrue(swf.get("_name")+swf.push("character")+b"\x49",guard)
            edits.append({"sprite":ctx["sprite"],"frame":ctx["frame"],"depth":ctx["depth"],"patch":"cache authored spawn; rescue falls before death branch"})
            return guard+data
        return data
    def tags(data,ctx):
        if ctx["sprite"]==389 and ctx["frame"]==2 and ctx["tag"]==12:
            edits.append({"sprite":389,"frame":2,"patch":"disable direct player death assignment only"})
            return b"\x00"
        return data
    out=swf.rewrite(movie,actions,events,tags)
    if len([e for e in edits if "function" in e])!=4:raise ValueError("expected all four root health/death functions")
    if not any(e.get("patch","").startswith("cache authored") for e in edits):raise ValueError("missing character recovery")
    return out,edits

def observe_contacts(movie):
    accepted={PIN,json.loads((ROOT/"OriginalPlayer/games"/SLUG/"patch.json").read_text())["outputSHA256"]}
    if hashlib.sha256(movie).hexdigest() not in accepted:raise ValueError("observer needs pinned original or current derived variant")
    count=[]
    def fn(name,body,ctx):
        if name=="marioHurt":
            trace=swf.push("REMIX_CONTACT")
            for label,path in [("hp","_global.characterStatus"),("lives","_global.marioLives"),("enemyHP","_root.enemy.enemyHealth"),("x","_root.character._x"),("y","_root.character._y"),("scene","_root._currentframe")]:
                trace+=swf.push(" "+label+"=")+b"\x21"+swf.get(path)+b"\x21"
            count.append(name)
            return trace+b"\x26"+body
        return body
    def action(data,ctx):
        return swf.edit_actions(data,fn,ctx) if ctx["sprite"]==0 and ctx["frame"]==2 and ctx["tag"]==12 else data
    result=swf.rewrite(movie,action)
    if count!=["marioHurt"]:raise ValueError("missing one authored damage function")
    return result

def metadata():
    return {
      "id":SLUG,"title":"Mario Remix: Boss Edition","titleZh":"马里奥混战：Boss 版",
      "year":2008,"creator":"Phendrana",
      "description":"35 位跨游戏 Boss 轮番登场，蘑菇、火花与冰冻能力搭配的经典 Boss Rush。",
      "tags":["Boss 连战","道具组合","35 位 Boss"],"players":1,"width":725,"height":550,"fps":25,
      "controls":[{"action":"移动 / 蹲下","keyboard":"← → / ↓"},{"action":"加速跑","keyboard":"A（按住）"},{"action":"跳跃 / 踩踏","keyboard":"S"},{"action":"特殊攻击（有道具时）","keyboard":"D"},{"action":"使用道具栏","keyboard":"1–6"},{"action":"选择 Boss / 商店","keyboard":"鼠标"}],
      "p1":{"left":"ArrowLeft","right":"ArrowRight","up":"ArrowUp","down":"ArrowDown","jump":"KeyS","attack":"KeyD","run":"KeyA"},
      "sourceURLs":["https://www.newgrounds.com/portal/view/422430","https://uploads.ungrounded.net/422000/422430_Mario_Remix_Boss_Edition.swf"],
      "downloadURL":"https://uploads.ungrounded.net/422000/422430_Mario_Remix_Boss_Edition.swf","originalSHA256":PIN,
      "invincibleDescription":"阻止马里奥受伤、掉命和直接死亡；跌落自动回到当前竞技场出生点。Boss 仍按原规则受伤与解锁。",
      "runtimeVerified":False}
def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--source",type=Path,default=ROOT/"OriginalPlayer/games"/SLUG/"original.swf")
    p.add_argument("--out",type=Path,default=ROOT/"OriginalPlayer/games"/SLUG/"invincible.swf")
    p.add_argument("--observe-contact",action="store_true",help="temporary damage-attempt trace, outside shipped assets")
    a=p.parse_args()
    if a.source.resolve()==a.out.resolve():raise ValueError("refusing original overwrite")
    if a.observe_contact:
        if (ROOT/"OriginalPlayer").resolve() in a.out.resolve().parents:raise ValueError("observer output must not be a shipped asset")
        out=observe_contacts(a.source.read_bytes());a.out.parent.mkdir(parents=True,exist_ok=True);a.out.write_bytes(out)
        print(json.dumps({"observer":str(a.out),"sha256":hashlib.sha256(out).hexdigest(),"mutatesGameplay":False}))
        return
    out,edits=build(a.source.read_bytes());a.out.parent.mkdir(parents=True,exist_ok=True);a.out.write_bytes(out)
    report={"sourceSHA256":PIN,"outputSHA256":hashlib.sha256(out).hexdigest(),"format":"AVM1 root-function protection and pit recovery","edits":edits,"runtimeVerified":False,"notes":"Enemy HP, movement, attacks, stage transitions and item progression remain original. Player health means characterStatus; original smallMario is a one-hit state."}
    (a.out.parent/"patch.json").write_text(json.dumps(report,ensure_ascii=False,indent=2)+"\n")
    (a.out.parent/"metadata.json").write_text(json.dumps(metadata(),ensure_ascii=False,indent=2)+"\n")
    print(json.dumps(report,ensure_ascii=False))
if __name__=="__main__":main()
