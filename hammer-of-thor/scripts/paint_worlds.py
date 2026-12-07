"""Regenerate the six original 576-pixel landscapes. Requires Pillow only at authoring time."""
from pathlib import Path
from PIL import Image, ImageDraw
import math
import random

OUT = Path(__file__).resolve().parents[1] / 'Sources/HammerOfThor/Art'
OUT.mkdir(parents=True, exist_ok=True)
W, H = 576, 248
# Zenith, horizon, mountains, sunlit facets, distant forest, near forest,
# grass, path, path highlights, mineral accent.
PALETTES = [
    ('244368','f8cd93','667f91','d6c7aa','587578','304f4d','788255','9a805a','c7ae77','eac675'),
    ('292949','bd939e','65536e','9f8094','574e64','37384a','606254','716765','958274','d79b9f'),
    ('482a42','f8a15f','835158','cc7260','793e40','452e39','724742','865044','bb7251','ffbe62'),
    ('194363','b8efea','5e91a9','dbffed','558997','294e65','96c2c2','91b0bd','c6e3de','86faff'),
    ('16353c','abc69d','496e76','89a897','476c65','254743','526b50','526457','839075','b4e795'),
    ('211e38','cd7380','624459','a46671','573b57','332a40','59434b','70505c','98646a','ff8073')
]
def rgb(s): return tuple(bytes.fromhex(s))
def mix(a,b,t):
    return tuple(max(0,min(255,round(x*(1-t)+y*t))) for x,y in zip(a,b))
def world(idx):
    rng=random.Random(910+idx)
    sky,low,rock,facet,far,near,grass,road,dust,gem=map(rgb,PALETTES[idx])
    ink=mix(near,(13,19,32),.56)
    im=Image.new('RGB',(W,H)); d=ImageDraw.Draw(im)
    dark=lambda c,n:mix(c,ink,n)
    for y in range(H):
        d.line((0,y,W,y),fill=mix(sky,low,min(1,y/135)**.85))
    sx=[411,102,442,395,146,439][idx]; sy=[44,47,55,52,54,45][idx]
    for rad,amount in [(51,.07),(42,.09),(33,.17),(24,.77),(22,1)]:
        d.ellipse((sx-rad,sy-rad,sx+rad,sy+rad),fill=mix(mix(sky,low,sy/135),mix(low,(255,238,186),.55),amount))
    if idx in (1,5): d.ellipse((sx-12,sy-19,sx+22,sy+12), fill=mix(sky,low,.34))
    for i in range(65):
        x=rng.randrange(-35,W); y=rng.randrange(9,87); w=rng.randint(8,64)
        cloud=mix(mix(sky,low,y/135),low,rng.uniform(.08,.39))
        for j in range(rng.randint(2,5)):
            xx=x+rng.randrange(w); yy=y+rng.randrange(4)
            d.rectangle((xx,yy,xx+rng.randrange(5,w+3),yy+rng.randrange(1,3)),fill=cloud)
    from realm_details import atmosphere, monuments, ground
    atmosphere(d,idx,rng)
    for layer in range(2):
        x=-60
        while x<W+30:
            span=rng.randint(66,139); top=rng.randint(29,90)+layer*14; peak=x+span*rng.uniform(.40,.67); base=130+layer*11
            if idx in (1,4): top=round(top*.46+70)
            if idx==2: top=round(top*.62+46)
            pts=[(x-20,base),(x+span*.17,top+(base-top)*.57),(peak-12,top+8),(peak-4,top+3),(peak,top),(peak+5,top+2),(peak+span*.21,top+(base-top)*.43),(x+span+20,base)]
            c=mix(rock,low,.33 if layer==0 else .04)
            d.polygon(pts,fill=c)
            for j in range(9):
                end=peak-rng.uniform(4,span*.72); ridge=top+rng.randrange(2,12)
                d.polygon([(peak,ridge),(end+7,base-11),(end-6,base),(peak-11,ridge+14)],fill=mix(c,facet,rng.uniform(.18,.72)))
            d.polygon([(peak,top),(peak+11,top+12),(peak+3,top+8),(peak+9,top+17),(peak,top+9),(peak-11,top+17),(peak-5,top+7),(peak-12,top+10)],fill=mix(facet,low,.16))
            x+=int(span*.74)
    def pine(x,y,h,c):
        w=h*.23
        d.rectangle((x-1,y-h*.73,x+1,y),fill=c)
        for t in range(4):
            top=y-h+h*t*.16; bot=top+h*(.40+t*.035); ww=w*(.45+t*.2)
            d.polygon([(x,top),(x+ww,bot-2),(x+ww*.5,bot-3),(x+ww*.74,bot),(x-ww,bot),(x-ww*.7,bot-3)],fill=c)
    sky_layer=im.copy()
    sky_layer.save(OUT/f'sky{idx}.png')
    im=Image.new('RGBA',(W,H));d=ImageDraw.Draw(im)
    for layer in range(2):
        for x in range(-5,W+10,3+layer*3):
            y=round(135+layer*14+5*math.sin(x/43))
            pine(x+rng.randint(-4,4),y,rng.randrange(12,31)+4*layer,mix(far,near,layer*.63))
        d.rectangle((0,140+layer*13,W,168),fill=mix(far,near,layer*.63))
    def hall(x,y,s):
        def p(points,col):d.polygon([(x+u*s,y+v*s) for u,v in points],fill=col)
        p([(-16,-1),(-16,-15),(-4,-25),(15,-18),(15,0)],dark(grass,.25))
        p([(-21,-13),(-6,-30),(1,-26),(18,-22),(22,-11),(-6,-18)],ink)
        p([(-20,-14),(-8,-29),(-3,-26),(-7,-23)],dust)
        for i in range(-13,15,5):d.line((x+i*s,y-13*s,x+i*s,y),fill=dark(road,.7),width=max(1,round(s)))
        d.rectangle((x-3*s,y-10*s,x+2*s,y),fill=ink)
        d.rectangle((x+7*s,y-11*s,x+11*s,y-6*s),fill=gem)
    def tower(x,y,h,w,ice=False):
        c=dark(facet,.42) if ice else dark(rock,.44)
        d.rectangle((x-w,y-h,x+w,y),fill=c)
        d.rectangle((x+2,y-h,x+w,y),fill=dark(c,.38))
        for yy in range(y-h+5,y,6):
            d.line((x-w+1,yy,x+w-1,yy),fill=dark(c,.13))
            for xx in range(x-w+(yy%3)*3,x+w-2,8):d.point((xx,yy-1),fill=facet)
        for xx in range(x-w,x+w+1,5):d.rectangle((xx,y-h-4,xx+2,y-h),fill=c)
        for yy in range(y-h+8,y-4,13):d.rectangle((x-2,yy,x,yy+5),fill=gem)
        if not ice:
            d.polygon([(x-w-4,y-h),(x,y-h-18),(x+w+4,y-h)],fill=ink)
            d.line((x,y-h-18,x,y-h-28),fill=ink)
            d.polygon([(x+1,y-h-28),(x+12,y-h-26),(x+1,y-h-23)],fill=gem)
    if idx==0:
        for x,y,s in [(40,149,1),(103,145,.8),(155,150,1.1),(444,148,1.2),(501,140,.8)]:hall(x,y,s)
        for x in range(215,380,10):d.line((x,147,x,137),fill=near,width=2)
        d.line((215,141,379,141),fill=near,width=2)
    elif idx==1:
        for x in [46,78,191,234,303,455,502,531]:
            y=rng.randint(143,155); h=rng.randint(9,17)
            d.rounded_rectangle((x-4,y-h,x+4,y),radius=3,fill=dark(rock,.43))
            d.line((x,y-h+3,x,y-3),fill=rock);d.line((x-2,y-h+6,x+2,y-h+6),fill=rock)
        tower(402,149,48,12);hall(377,150,1.2)
    elif idx==2:
        for x in [23,109,299,443,495]:
            tower(x,151,rng.randint(11,23),rng.randint(4,9))
            for j in range(15):
                xx=x+rng.randrange(-9,10);h=rng.randrange(2,16)
                d.polygon([(xx-3,150),(xx+1,150-h),(xx+3,149)],fill=rng.choice([gem,low,rock]))
    elif idx in (3,5):
        cx=357 if idx==3 else 431
        d.rectangle((cx-65,104,cx+68,150),fill=dark(rock,.4))
        for j,hh in enumerate([28,52,40,73,42,55,30]):tower(cx-67+j*22,148,hh,8 if j!=3 else 14,idx==3)
    else:
        for x in [18,84,198,361,445,541]:
            y=146; h=rng.randint(22,54)
            d.polygon([(x-5,y),(x+1,y-h),(x+7,y-h-3),(x+3,y-7),(x+14,y)],fill=near)
            for _ in range(12):
                xx=x+rng.randrange(-25,25); yy=y-h+rng.randrange(-9,9)
                d.ellipse((xx-9,yy-4,xx+13,yy+3),fill=near)
                d.line((xx,yy,xx-2,yy+rng.randrange(6,20)),fill=near)
    monuments(d,idx,rng,rock,facet,far,near,grass,road,dust,gem)
    for y in range(155,H):
        t=(y-155)/(H-155)
        c=mix(grass,road,min(1,t*4)) if t<.8 else mix(road,dark(grass,.32),(t-.8)*4)
        d.line((0,y,W,y),fill=c)
    for _ in range(3100):
        xx=rng.randrange(W); yy=rng.randrange(153,H); ww=rng.randrange(1,6 if yy<170 else 12)
        col=im.getpixel((xx,yy))
        d.line((xx,yy,min(W,xx+ww),yy),fill=mix(col,rng.choice([dust,near,grass]),rng.uniform(.09,.38)))
    for _ in range(220):
        x=rng.randrange(W);y=rng.choice([rng.randrange(155,171),rng.randrange(226,H)])
        d.line((x,y,x-1,y-rng.randrange(2,6)),fill=dark(grass,.28))
        d.line((x,y,x+3,y-2),fill=grass)
        if rng.random()<.18:d.point((x-1,y-4),fill=gem)
    ground(d,idx,rng,grass,road,dust,gem,near)
    im.save(OUT/f'ridge{idx}.png')
    sky_layer.paste(im,(0,0),im);sky_layer.save(OUT/f'world{idx}.png')
if __name__=='__main__':
    for i in range(6):world(i)
