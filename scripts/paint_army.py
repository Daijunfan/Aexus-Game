"""Draw original equipment, five poses per combatant, and the Mjölnir app icon."""
from pathlib import Path
from PIL import Image, ImageDraw
import math
from paint_worlds import OUT, mix, rgb
ROOT=OUT.parents[2]
INK='#1b1e2a'; DEEP='#303042'; IRON='#667487'; SILVER='#adbed0'; LIGHT='#e1e3d8'
SKIN='#d88c59'; GOLD='#dfaa57'; PALE='#ffd58a'; WOOD='#804e3c'; RED='#b04a42'
TEAM=['#618988','#426f98','#9c6c52','#62845b','#996254','#678fa8','#b85842','#ede0a4','#927249','#626f79','#917a97','#57777a','#bd8253','#99657a']
from paint_champions import champion

def sprite(index,frame):
    if index==42 or index>=51:
        return champion(index,frame).resize((64,64),Image.Resampling.NEAREST)
    im=Image.new('RGBA',(64,64)); d=ImageDraw.Draw(im)
    boss=index>=51;hero=index==42;enemy=index>=43; role=index%14 if not enemy else [0,3,1,5,9,6,2,11,1,5,9,2,6,12][index-43]
    tier=index//14 if index<42 else 2
    cloth=TEAM[role] if not enemy else ['#8b754f','#7c6880','#5e7780','#797389','#866753','#867297','#9c7867','#728ba0','#416e66','#826784','#975346','#5685a2','#657257','#9f5059'][index-43]
    if hero:cloth='#ad4d44'
    shadow=mix(rgb(cloth[1:]),rgb('282436'),.42)
    def poly(points,color,outline=INK):d.polygon(points,fill=color,outline=outline)
    def line(points,color,w=1):d.line(points,fill=color,width=w,joint='curve')
    def box(bounds,color):d.rectangle(bounds,fill=color)
    bob=[0,-1,0,1,-2][frame];step=[-2,0,2,0,1][frame];attack=frame==4
    mount=(role in (8,12) and not hero) or (boss and index==55)
    siege=role in (9,13) and not hero and not boss
    if siege:
        poly([(4,42),(12,37),(39,38),(51,44),(45,51),(11,50)],WOOD)
        for x in (14,42):
            d.ellipse((x-7,44,x+7,58),fill=INK);d.ellipse((x-5,46,x+5,56),fill=IRON)
            line([(x-4,51),(x+4,51)],GOLD);line([(x,47),(x,55)],GOLD);box((x-1,50,x+1,52),INK)
        if role==9:
            poly([(15,41),(43,28),(47,31),(20,46)],WOOD)
            line([(34,23),(48,27),(51,40)],SILVER,3);line([(34,23),(24,38),(51,40)],GOLD)
            line([(20,42),(54,26)],LIGHT,2)
        else:
            poly([(14,37),(41,25),(50,23),(54,31),(20,45)],IRON)
            poly([(44,25),(51,22),(55,31),(48,34)],SILVER);line([(20,37),(42,28)],LIGHT)
        if attack:poly([(48,29),(61,18),(57,27),(63,29),(55,34)],PALE,None)
        return im
    if mount:
        for x,i in [(13,-1),(23,1),(37,-1),(43,1)]:
            poly([(x,44),(x+4,45),(x+step*i,58),(x-4+step*i,58)],WOOD)
        poly([(5,36),(14,38),(20,35),(39,36),(45,24),(49,23),(49,18),(53,23),(59,28),(58,33),(50,32),(48,45),(39,50),(15,47),(6,51)],'#976544')
        line([(12,39),(9,44),(4,47)],DEEP,4);line([(43,29),(46,23),(50,21)],PALE,2)
        box((54,26,55,27),INK)
    # Body is drawn at larger scale for the hero and bosses at runtime.
    for x,delta in [(21,step),(33,-step)]:
        top=44+bob if not mount else 34+bob;bottom=(56 if not mount else 46)+delta//2
        poly([(x-2,top-4),(x+5,top-4),(x+3+delta,bottom-3),(x+6+delta,bottom-1),(x+6+delta,bottom+2),(x-3+delta,bottom+2),(x-4+delta,bottom-2)],WOOD)
        line([(x,top),(x+delta,bottom-6)],GOLD,2)
    origin=Image.new('RGBA',im.size); od=d;d=ImageDraw.Draw(origin)
    bulky=4 if hero or boss or role in (0,1,8) else 0
    poly([(16,27),(25,22),(35,23),(43+bulky,33),(37,43),(40,47),(16,46),(12-bulky,47),(15,37),(10,40)],shadow)
    poly([(19,27),(33,24),(39,31),(34,41),(19,42),(14,35)],cloth)
    if hero or role==0 or (boss and index in (51,53)):
        poly([(14,24),(22,25),(24,31),(21,39),(15,41),(10,38),(10,30)],SKIN)
        line([(12,30),(15,27),(19,28)],PALE,2)
        poly([(27,25),(34,24),(39,29),(36,34),(30,33)],SKIN)
    else:
        poly([(13,25),(21,23),(26,27),(22,32),(12,32)],IRON);line([(14,26),(20,25),(22,26)],LIGHT,2)
        for yy in range(30,40,3):
            for xx in range(21+(yy%2)*2,34,4):box((xx,yy,xx+1,yy),SILVER)
    line([(18,27),(32,41)],WOOD,4);line([(18,26),(32,40)],GOLD)
    box((17,39,37,42),INK);box((25,39,29,41),GOLD)
    face='#b8bea3' if enemy else SKIN
    poly([(20,11),(25,8),(34,9),(39,13),(38,19),(41,20),(39,23),(33,25),(26,24),(20,20)],face)
    box((33,16,37,18),INK);box((35,16,36,17),'#ff9d77' if enemy else '#e7f3e1')
    line([(31,20),(34,21),(37,20)],WOOD)
    if hero or role in (0,2,8,12) or boss:
        hair='#ce7446' if hero else WOOD
        poly([(21,16),(25,18),(27,21),(31,20),(32,22),(38,21),(36,25),(31,27),(28,26),(26,29),(23,25),(21,24)],hair)
        line([(26,22),(28,24),(30,23)],GOLD)
    if role in (5,6,7,10) and not hero and not boss:
        poly([(17,18),(18,12),(25,3),(31,2),(32,6),(41,13),(37,14),(31,11),(25,14),(23,21)],cloth)
        line([(20,14),(26,7),(30,6)],LIGHT)
    else:
        poly([(17,16),(17,12),(21,6),(30,4),(36,7),(39,11),(39,14),(29,14),(23,16)],IRON)
        poly([(20,12),(22,8),(29,6),(26,11)],SILVER,None)
        line([(18,14),(29,12),(39,12)],GOLD,2)
        if hero or boss or tier==2:
            poly([(20,11),(14,10),(9,5),(10,1),(14,6),(22,7)],PALE)
            poly([(32,6),(38,4),(40,0),(42,2),(40,8),(36,10)],PALE)
        elif tier==1:poly([(23,7),(20,3),(28,0),(35,2),(29,4)],cloth)
    if boss:
        for x in [12,17,37,42]:poly([(x-3,28),(x-4,18),(x+4,25)],GOLD)
        if index in (52,54,56):poly([(23,8),(21,0),(27,4),(31,0),(34,4),(39,0),(38,10)],GOLD)
    hx=38+(5 if attack else 0);hy=33-(3 if attack else 0)
    if hero or role in (8,12) or index in (51,53):
        a=(hx+4,hy-13) if not attack else (hx+12,hy+2)
        line([(hx-5,hy+7),a],INK,5);line([(hx-5,hy+7),a],WOOD,3)
        x,y=a
        poly([(x-8,y-5),(x+3,y-8),(x+10,y-4),(x+10,y+4),(x-2,y+8),(x-8,y+4)],IRON)
        poly([(x-7,y-4),(x+3,y-7),(x+8,y-4),(x-2,y)],SILVER)
        line([(x+4,y-3),(x+1,y),(x+4,y),(x+1,y+4)],'#97efde',2)
    elif role==1:
        poly([(32,28),(40,24),(47,29),(46,40),(40,47),(33,41)],IRON)
        poly([(35,29),(40,27),(44,30),(43,39),(40,43),(36,39)],cloth)
        box((39,30,41,39),GOLD)
    elif role in (3,11):
        line([(43,16),(49,24),(51,31),(49,38),(43,45)],GOLD,2)
        line([(43,16),(38 if attack else 43,31),(43,45)],LIGHT);line([(34,32),(55,31)],WOOD,2)
    elif role==4:
        poly([(33,32),(42,28),(58,26),(59,30),(45,33),(37,36),(33,38)],WOOD)
        line([(42,28),(59,26)],SILVER,3)
    elif role in (5,6,7,10):
        line([(37,48),(45,14)],WOOD,3);c=['#9de8ff','#ff9758','#f7da86','#b6efaa'][[5,6,7,10].index(role)]
        poly([(41,14),(45,8),(49,13),(46,18),(42,18)],c);box((44,12,45,14),LIGHT)
    else:
        end=(58,26) if attack else (49,9 if role==2 else 16)
        line([(hx-5,hy+7),end],WOOD,3)
        poly([(end[0]-5,end[1]+4),(end[0]+3,end[1]-5),(end[0]+2,end[1]+4),(end[0]-2,end[1]+7)],SILVER)
    box((hx-3,hy-1,hx+1,hy+2),face)
    if enemy:
        # Hollow skull sockets, jaw fragments and exposed ribs distinguish the undead.
        poly([(23,15),(37,13),(39,17),(38,20),(35,21),(35,25),(28,25),(27,22),(23,21)],'#c2c5aa')
        box((31,16,36,18),INK);box((34,16,35,17),'#f39976')
        box((27,17,29,19),INK);box((32,20,33,21),INK)
        for xx in [28,31,34]:line([(xx,23),(xx,25)],INK)
        for yy in [30,33,36]:line([(23,yy),(28,yy+1),(30,yy),(33,yy)],'#b2b39e',1)
    d=od;im.alpha_composite(origin,(0,bob-(9 if mount else 0)))
    if enemy:im=im.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    return im

def icon():
    n=256;im=Image.new('RGBA',(n,n));d=ImageDraw.Draw(im)
    d.rounded_rectangle((5,7,250,249),radius=52,fill='#182c39',outline='#8a7857',width=4)
    mask=Image.new('L',(n,n));ImageDraw.Draw(mask).rounded_rectangle((12,14,243,242),radius=46,fill=255)
    bg=Image.new('RGBA',(n,n));b=ImageDraw.Draw(bg)
    for y in range(n):b.line((0,y,n,y),fill=mix(rgb('335969'),rgb('12222f'),y/n))
    for r in (90,82,68):b.ellipse((128-r,121-r,128+r,121+r),outline='#69817f',width=1)
    for j in range(32):
        a=j*math.pi/16
        b.line([(128+math.cos(a)*80,121+math.sin(a)*80),(128+math.cos(a)*87,121+math.sin(a)*87)],fill='#dbb773',width=2)
    b.polygon([(162,32),(115,112),(142,105),(93,194),(180,87),(149,94)],fill='#8ad6ce')
    b.line([(67,214),(151,108)],fill=INK,width=22);b.line([(67,214),(151,108)],fill=WOOD,width=14)
    for j in range(7):
        x=67+j*8;y=210-j*10;b.line([(x-4,y-5),(x+7,y+3)],fill=GOLD,width=3)
    def p(points,c):b.polygon(points,fill=c,outline=INK,width=3)
    p([(88,79),(114,51),(135,47),(207,102),(208,118),(185,147),(161,150),(89,97)],IRON)
    p([(88,79),(114,51),(135,47),(112,75)],LIGHT)
    p([(112,75),(135,47),(207,102),(184,129)],'#b9c6bd')
    p([(89,79),(111,76),(184,130),(161,147),(90,96)],'#5d7680')
    for x,y in [(113,63),(175,110)]:
        b.line([(x-8,y+8),(x+9,y-11)],fill=GOLD,width=5)
    b.line([(157,78),(144,87),(154,91),(140,99)],fill='#15606a',width=5)
    b.polygon([(94,168),(76,162),(48,171),(65,175),(43,190),(70,184),(87,183)],fill='#d8654e',outline=INK)
    im.paste(bg,(0,0),mask);im.resize((1024,1024),Image.Resampling.NEAREST).save(ROOT/'assets/icon_1024.png')
if __name__=='__main__':
    atlas=Image.new('RGBA',(320,57*64))
    for i in range(57):
        for f in range(5):atlas.paste(sprite(i,f),(f*64,i*64))
    atlas.save(OUT/'army.png');champion(42,0).save(OUT/'chieftain.png');icon()
    (OUT/'icon.png').write_bytes((ROOT/'assets/icon_1024.png').read_bytes())
