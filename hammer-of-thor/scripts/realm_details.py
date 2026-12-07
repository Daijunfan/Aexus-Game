"""Site-specific monuments and landscape silhouettes for each realm."""
import math
from PIL import ImageDraw
from paint_worlds import mix

def atmosphere(d,i,r):
    if i==3:
        for band in range(3):
            for x in range(5,574,2):
                y=18+int(8*math.sin(x/45+band)+12*math.sin(x/97))+band*4
                if 25<x<260 or 440<x<545:
                    d.line((x,y,x+1,y-6-int(3*math.sin(x/15))),fill=['#649caa','#75b3b4','#8ac2bc'][band])
    if i in (1,3,5):
        for _ in range(90):
            x,y=r.randrange(576),r.randrange(2,56)
            d.point((x,y), fill=r.choice(['#ababaa','#bdc3bf','#e7d7b9']))

def monuments(d,i,r,rock,facet,far,near,grass,road,dust,gem):
    ink=mix(near,(15,18,33),.6)
    def p(coords,c):d.polygon(coords,fill=c)
    def line(points,c,w=1):d.line(points,fill=c,width=w,joint="curve")
    def hut(x,y,s):
        def q(v,c):p([(round(x+a*s),round(y+b*s)) for a,b in v],c)
        q([(-24,0),(-24,-17),(-9,-28),(18,-20),(18,0)],'#705943')
        q([(-25,-16),(-11,-34),(17,-29),(28,-15),(-7,-18)],'#51443e')
        q([(-25,-16),(-11,-34),(-4,-19)],'#a18a60')
        q([(-28,-15),(-12,-35),(-9,-35),(-23,-15)],'#cfaa71')
        for k in range(6):
            line([(x+(-7+k*4)*s,y-32*s),(x+(0+k*4)*s,y-19*s)],'#a68658')
        for k in range(5):
            line([(x-21*s,y+(-3-k*2)*s),(x-7*s,y+(-3-k*2)*s)],'#a78760')
        for a in [-21,-6,8,17]:
            line([(x+a*s,y-15*s),(x+a*s,y)],ink,max(1,round(s*2)))
        d.rectangle((x-3*s,y-11*s,x+3*s,y),fill=ink)
        d.rectangle((x+10*s,y-11*s,x+14*s,y-6*s),fill='#f2b75e')
        line([(x+12*s,y-12*s),(x+12*s,y-5*s)],'#61493d')
        q([(1,-31),(1,-39),(5,-40),(6,-31)],'#766f64')
        for j in range(7):
            xx=x+(4+j*j*.29)*s;yy=y-(45+j*3)*s
            d.ellipse((xx-3*s,yy-2*s,xx+5*s,yy+2*s),fill=mix(facet,far,.40+j*.055))
    def tree(x,y,h,c,winter=False):
        line([(x,y),(x+1,y-h*.4),(x-3,y-h*.7)],c,max(2,round(h/11)))
        for sign in [-1,1]:
            for k in range(3):
                yy=y-h*(.32+k*.12);span=h*(.28-k*.045)*sign
                pts=[(x,yy),(x+span*.55,yy-h*.1),(x+span*.67,yy-h*.22),(x+span,yy-h*.28)]
                line(pts,c,max(1,round(h/(18+k*5))))
                line([pts[2],(pts[2][0]-span*.18,pts[2][1]-h*.13)],c,max(1,round(h/47)))
        if winter:
            for k in range(11):
                xx=x+r.randrange(-14,15);yy=y-h*.53+r.randrange(-12,9)
                line([(xx,yy),(xx+4,yy-2)],facet)
    def tomb(x,y,h):
        d.rounded_rectangle((x-4,y-h,x+5,y),radius=3,fill=ink)
        d.rounded_rectangle((x-3,y-h+1,x+3,y-1),radius=2,fill=mix(rock,facet,.25))
        line([(x,y-h+3),(x,y-3)],near);line([(x-2,y-h+5),(x+2,y-h+5)],near)
    if i==0:
        for x,y,s in [(11,150,1.16),(87,149,.93),(448,151,1.18),(521,145,.83)]:hut(x,y,s)
        for x in [33,38,42,48,54,61,66,71,75,80,120,128,136,144,152]:
            p([(x,153),(x,143),(x+2,140),(x+4,143),(x+4,153)],'#695943')
            line([(x+1,144),(x+1,151)],'#ad8d66')
        line([(31,148),(83,147)],'#aa8b63',2)
    elif i==1:
        # Fallen cloister, broken arch and an iron cemetery gate.
        for x in [38,65,106,132,295,320]:
            h=r.randrange(17,36);d.rectangle((x,152-h,x+8,152),fill=rock)
            for y in range(153-h,151,5):line([(x,y),(x+7,y)],near)
            d.rectangle((x-1,149-h,x+9,153-h),fill=facet)
        for x in [38,106,295]:
            line([(x+5,128),(x+12,119),(x+19,117),(x+24,123)],rock,4)
        tree(175,153,70,near);tree(483,153,57,near)
        for x in range(203,300,6):
            h=9+int(6*abs(math.cos((x-203)/30)))
            line([(x,153),(x,153-h)],ink);p([(x-2,155-h),(x,149-h),(x+2,155-h)],ink)
        line([(202,147),(298,147)],ink,2)
        for x in range(6,568,17):
            if r.random()<.65:tomb(x,154+r.randrange(-5,2),r.randrange(6,13))
    elif i==2:
        p([(43,132),(110,104),(155,75),(188,51),(202,53),(213,48),(257,86),(290,97),(340,134)],'#78494e')
        p([(80,133),(161,82),(188,51),(197,54),(167,90),(181,85),(157,105)],'#bc6d56')
        for shift in [0,7,17]:
            line([(191+shift,54),(179+shift,67),(183+shift,71),(159+shift,86),(164+shift,91),(145+shift,107)],'#fb9a50',2)
        for k in range(25):
            x=198+k*3+r.randint(-7,7);y=48-k*2+r.randint(-3,3);w=4+k//3
            d.ellipse((x-w,y-w//2,x+w,y+w//2),fill=mix(rock,far,.4))
        for x in [29,51,342,397,513,542]:
            h=r.randint(18,35)
            p([(x-4,154),(x-3,146-h),(x+3,141-h),(x+6,149-h),(x+7,154)],ink)
            line([(x-2,148-h),(x-1,152)],'#b36c52',2)
            for k in range(5):
                xx=x+r.randrange(-8,8);yy=r.randrange(5,14)
                p([(xx-3,153),(xx+2,153-yy),(xx+4,153)],'#e57d43')
    elif i==3:
        for x in [20,48,81,129,161,190,439,477,526,552]:
            h=r.randrange(15,40);w=r.randrange(7,16)
            p([(x-w,153),(x-4,153-h),(x+2,148-h),(x+w,151)],'#76a8b8')
            p([(x-w,153),(x+2,148-h),(x+2,144)],'#d0eae4')
            line([(x+3,154-h),(x+7,143)],'#91c4c8')
        for x in (214,233,447):tree(x,153,37,far,True)
        for j in range(3):
            x=282+j*23;line([(x,112),(x,88-j*4)],near,2)
            p([(x+1,88-j*4),(x+14,91-j*4),(x+11,94-j*4),(x+1,94-j*4)],'#74d2d6')
    elif i==4:
        for x in [15,68,310,475,554]:
            h=r.randint(47,74);tree(x,154,h,near)
            for j in range(28):
                dx=r.randrange(-30,30);yy=153-h+int(dx*dx/145)+r.randrange(-4,6)
                c=mix(near,far,r.uniform(0,.55))
                d.ellipse((x+dx-9,yy-3,x+dx+8,yy+3),fill=c)
                line([(x+dx,yy+2),(x+dx-1,yy+8+r.randrange(10))],c)
        # Reed piers and a tilted ferryman's hut.
        hut(177,150,.84)
        for x in range(106,232,11):
            line([(x,144),(x,157)],ink,2);line([(x,145),(x+10,145)],road,3)
    elif i==5:
        for x in range(298,574,18):
            h=20+int(11*math.sin(x/20))
            d.rectangle((x,152-h,x+18,153),fill=ink)
            for a in range(0,18,5):d.rectangle((x+a,149-h,x+a+2,152-h),fill=ink)
        for k,(x,h,w) in enumerate([(331,55,11),(375,70,13),(413,107,18),(446,86,14),(487,64,12),(525,46,9)]):
            b=150;t=b-h
            d.rectangle((x-w,t,x+w,b),fill='#573c50')
            d.rectangle((x+4,t,x+w,b),fill='#392a40')
            p([(x-w-6,t),(x-w,t-5),(x-3,t-18),(x,t-32),(x+4,t-18),(x+w,t-5),(x+w+4,t)],'#2b263a')
            line([(x-w-2,t),(x+w+3,t)],'#a86871',2)
            for yy in range(t+7,146,13):
                for xx in [x-5,x+3]:
                    p([(xx-2,yy+5),(xx-1,yy),(xx,yy-2),(xx+2,yy),(xx+2,yy+5)],'#ec9b78')
            if k==2:line([(x,t-32),(x,t-45)],ink);p([(x+1,t-45),(x+16,t-40),(x+5,t-40),(x+2,t-35)],'#bd6266')
        tree(58,153,60,ink);tree(229,150,42,near)

def ground(d,i,r,grass,road,dust,gem,near):
    for _ in range(65):
        x=r.randrange(576);y=r.choice([r.randrange(156,174),r.randrange(222,247)])
        w=r.randrange(1,6)
        d.polygon([(x-w,y),(x-1,y-2),(x+3,y-2),(x+w,y)],fill=mix(grass,dust,.48))
    if i in (3,4):
        for k in range(14):
            y=160+k*6+r.randrange(3)
            x=r.choice([r.randrange(-24,75),r.randrange(411,579)])
            w=r.randrange(15,79);col='#b6d8d7' if i==3 else '#70928a'
            d.polygon([(x,y),(x+w,y),(x+w-7,y+2),(x+6,y+4)],fill=col)
            d.line((x+3,y,x+w-5,y),fill='#e3f3e9' if i==3 else '#91aa92')
    if i in (2,5):
        for x in [31,518]:
            y=224
            for j in range(13):
                xx=x+r.randrange(-20,20);h=r.randrange(4,19)
                d.polygon([(xx-3,y),(xx-1,y-h),(xx+2,y-h-2),(xx+5,y)],fill=mix(near,road,.25))
    # Graphic foreground silhouettes frame the playable lane along its lowest edge.
    for x in list(range(-3,64,3))+list(range(497,578,3)):
        y=246+r.randrange(-1,4);h=r.randrange(3,13)
        d.polygon([(x-3,y),(x-2,y-h),(x+1,y-4),(x+5,y-h+3),(x+4,y)],fill=mix(near,grass,.35))
