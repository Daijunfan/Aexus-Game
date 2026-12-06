"""Bake the original paper-doll and battle effect atlas with librsvg."""
from pathlib import Path
from tempfile import TemporaryDirectory
from subprocess import run
import math

ROOT = Path(__file__).resolve().parents[1]
CORPS = [8,3,0,2,7,1,8,3,4,1,9,5,6,1,0,8,9,3,5,2,1,9,4,8,0,6,2,4,1,9,3,5,2,0,5,3,7,6,9,7,4,2,7,9,6,0,8,0]
INK = '#252a32'
GOLD = '#efc464'
def path(d, color, stroke=INK, width=1.8):
    return f'<path d="{d}" fill="{color}" stroke="{stroke}" stroke-width="{width}" stroke-linecap="round" stroke-linejoin="round"/>'
def oval(x,y,rx,ry,color,stroke='none',width=1):
    return f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{color}" stroke="{stroke}" stroke-width="{width}"/>'
def soldier(c, side, frame, hero=None):
    h = hero is not None
    i = hero if h else c
    base = ['#286a99','#a43b38'][side]
    trim = ['#70ccde','#ff9d70'][side]
    hair = ['#51352c','#be6638','#dad9c4','#372c3a','#80502d','#c7934b'][i%6]
    skin = ['#f1bd8c','#dba37a','#ae7657','#f2c99c','#c98c61'][i%5]
    cloak = (['#654b9c','#305f90','#255977','#8a3435','#377557','#a45b2f','#57294f','#537489','#326351','#895833','#eee1ad','#477245'][i%12] if h and not side else base)
    steel = ['#90a7ac','#b5b9a8','#9aa8bd'][i%3]
    f = (0,2,0,-2)[frame]
    horse = c in (3,4)
    s = oval(47,87,29 if horse else 19,4,'#403c3b',width=0)
    if horse:
        s += path(f'M22 68 Q30 57 55 62 L64 46 68 49 75 44 78 53 83 58 79 64 70 63 65 72 62 84 55 84 56 73 43 76 34 {85+f} 27 85 30 74 23 76 19 81 14 80Z','#b47b52')
        s += path('M22 67 Q13 63 10 75 L14 74 12 80 Q22 75 26 68 M63 50 Q64 41 73 44 L68 48 69 52 64 58 59 62Z',hair)
        s += path('M63 58 Q70 64 79 57 M62 60 Q53 72 46 62','none',GOLD,1.6)
        s += oval(73,54,1.6,1.6,INK)
    dy = -7 if horse else f//2
    s += f'<g transform="translate(0 {dy})">'
    s += path(f'M41 55 Q30 58 {18-f} 74 Q28 72 32 78 L44 70 55 74 56 59Z',cloak)
    s += path('M38 59 Q32 65 31 70 L38 66 M36 72 45 65','none',trim,1.25)
    if not horse:
        s += path(f'M36 69 L46 69 45 {79+f} 48 {82+f} 47 {85+f} 34 {85+f} 34 {80+f}Z M48 69 L58 67 57 {77-f} 62 {80-f} 61 {84-f} 49 {84-f}Z','#57423b')
    s += path('M35 52 Q46 48 56 53 L61 66 58 74 35 73 32 64Z',steel if c<4 or c==6 else cloak)
    s += path('M36 62 L58 63 58 69 35 67Z','#655345')
    s += path('M44 63 50 63 50 68 44 67Z',GOLD)
    s += path('M42 54 47 58 54 53 53 59 46 63 40 58Z',trim)
    # Three-quarter face with silhouetted ears, nose, cheek, brows, eye lights.
    s += path('M29 31 Q30 18 45 17 Q62 15 67 32 L66 39 70 43 65 46 Q63 56 52 58 Q38 59 33 50 Q25 49 26 42Z',skin)
    s += path('M29 38 Q27 29 32 23 Q44 12 59 21 L65 28 56 26 49 31 44 28 41 37 36 35 36 45 31 45Z',hair)
    s += path('M58 36 64 34 M44 37 52 35','none',hair,2.5)
    s += oval(50,40,1.9,3.1,INK)+oval(63,38.5,1.3,2.5,INK)+oval(50.6,39,0.7,1,'white')
    s += path('M58 43 61 45 57 46 M52 51 Q56 52 59 50','none','#9b624f',1.2)
    if i in (0,3,6,13,15,17,19,24,26,28,32,36,38,41,42,45):
        s += path('M35 44 Q40 50 45 48 L51 46 58 48 65 45 63 55 55 61 52 58 47 62 40 55Z','#d5cbb2' if i in (0,6,38) else hair)
        s += path('M47 52 51 55 55 52','none','#746152',1)
    if c in (8,9):
        if c==8:
            s += path('M24 32 Q35 30 36 18 L38 4 Q48 12 54 11 L59 23 70 28 Q52 32 24 34Z',cloak)
            s += path('M36 25 Q47 28 61 22 L63 25 Q48 31 34 28Z',GOLD)
            s += path('M40 12 43 16 46 14 44 20Z','#f1d481','none')
        else:
            s += path('M27 39 Q25 25 35 19 L49 8 63 21 65 29 55 24 46 27 37 33 35 45Z','#e4d8b1')
            s += path('M47 14 51 14 51 19 55 19 55 22 50 23 49 26 46 25 47 22 43 22 43 19 47 18Z',GOLD)
    elif c in (4,5,7):
        s += path('M24 39 Q23 25 33 20 L29 14 43 16 Q58 12 63 23 L71 28 Q52 26 45 32 L35 39 32 48Z',cloak)
        s += path('M35 24 Q28 16 21 18 Q29 14 23 8 Q38 12 41 23Z',trim)
    else:
        s += path('M25 39 Q24 20 38 17 Q58 10 65 27 L70 31 64 34 59 29 46 33 40 40 34 40 33 48 27 46Z',steel)
        s += path('M29 31 Q32 20 43 19 L49 18 45 23 33 29Z','#e4e6d8','none')
        s += path('M26 37 Q40 30 64 26 L68 31 Q49 32 32 41 L27 43Z',GOLD if h else '#637982')
        if h or c in (3,1):
            s += path('M43 18 Q40 8 31 12 L22 14 Q25 4 35 5 Q50 4 52 16Z',trim if not h else ['#d75840','#e5cb75','#e65a41','#6fb8d1'][i%4])
    if h and i in (2,3,5,33,39,45):
        s += path('M30 26 27 13 36 20 40 8 48 18 57 9 60 21 65 17 63 25 44 29Z',GOLD)
        s += oval(46,23,2.3,3,'#b8413a')
    # Equipment is carried in the hand; rotation shares a pivot across animation frames.
    rotation=[-8,-20,18,7][frame]
    s+=f'<g transform="rotate({rotation} 59 59)">'
    if c in (0,2,3,1):
        if c in (1,3):
            s+=path('M57 75 73 23','none','#5c4233',3)+path('M70 30 74 13 77 23 74 31Z',steel)
            if c==3 or h:s+=path('M73 25 Q66 20 59 23 L61 27 56 29 68 30Z',cloak)
        else:s+=path('M57 61 69 36 75 29 75 39 63 62Z','#e1e4d8')+path('M56 57 66 62 M59 61 56 68','none',GOLD,3)
    elif c in (4,5):
        s+=path('M66 37 Q86 53 63 73','none','#b98148',3)+path('M66 37 66 56 63 73 M53 58 82 51','none','#eee0b4',1.5)
    elif c in (6,7):
        s+=path('M57 62 64 54 83 47 87 49 86 53 67 61 63 67Z','#7f5c3c')
        s+=path('M65 54 86 46 88 50 68 58Z',steel)
        if c==6:s+=path('M76 43 Q66 50 80 64 M76 43 61 59 80 64','none',GOLD,1.8)
    else:
        s+=path('M61 75 71 29','none','#6b4630',3.7)+path('M65 31 64 21 70 25 75 15 78 23 75 33Z',GOLD)+oval(72,25,4,6,'#8ce7ec' if c==8 else '#fff4b8',INK)
    s+=oval(61,59,4.5,4,skin,INK,1.6)+'</g>'
    if c in (0,2,3):
        s+=path('M25 54 36 51 47 54 45 66 Q41 74 34 77 Q26 73 23 65Z',GOLD)
        s+=path('M27 56 36 54 43 56 41 65 35 72 28 66Z',base)
        s+=path('M35 56 38 61 42 61 38 64 36 70 33 64 29 62 33 61Z',trim,'none')
    return s+'</g>'
def atlas():
    cells={}
    for side in range(2):
        for c in range(10):
            for f in range(4):cells[side*40+c*4+f]=soldier(c,side,f)
        for i,c in enumerate(CORPS):cells[80+side*48+i]=soldier(c,side,0,i)
    cells[176]=path('M5 48 78 48','none','#49352b',4)+path('M73 43 92 48 73 54Z','#f9ebc2')+path('M19 47 7 40 9 47 2 52 16 53Z','#e8dfb0')
    cells[177]=path('M4 48 85 43 92 48 84 52Z','#ffdf83','#e68138',1)
    cells[178]=path('M94 1 Q79 17 72 39 L74 25 Q57 34 47 48 L50 36 Q29 43 18 55 Q5 73 22 86 Q39 96 54 79 Q70 61 75 44Z','url(#fire)','none')
    cells[178]+=path('M88 8 Q67 28 55 60 Q48 71 33 74 L34 65 Q45 62 49 48 L47 57 Q66 35 68 25 Q73 24 88 8Z','#ffd779','none')
    cells[178]+=path('M17 64 27 56 41 56 49 65 45 77 34 85 21 80 15 73Z','#9f452d','#ffd78d',2.5)
    cells[178]+=path('M20 65 29 61 35 66 43 63 M35 66 30 73 34 82 M30 73 21 74','none','#ffcc76',2)
    cells[178]+=oval(24,65,5,3,'#fff0af')+oval(57,38,2,4,'#ffdc80')+oval(77,16,1.5,3,'#fff4bc')
    for n,col in [(179,'#baf9bc'),(180,'#a4e4ff'),(181,'#fff19d')]:
        cells[n]=oval(48,48,42,28,'none',col,3)+oval(48,48,34,21,'none',col,1.8)+path('M48 8 51 18 61 21 52 24 49 33 46 24 37 21 46 18Z',col,'none')
    cells[182]=path('M10 76 Q50 68 84 13 Q70 58 32 75Z','#fff1b3','none')
    cells[183]=path('M43 88 43 12','none','#77583b',3)+path('M45 14 Q61 10 88 22 L82 30 90 35 Q67 27 45 33Z','#f6c863')+path('M55 20 67 23 59 26Z','#4a687a','none')
    cells[184]=oval(48,48,37,26,'white')
    for n in range(10):
        cells[185+n]=f'<text x="48" y="74" text-anchor="middle" font-family="Helvetica" font-size="67" font-weight="bold" fill="#fff0ad" stroke="#43291d" stroke-width="5" paint-order="stroke">{n}</text>'
    cells[195]=path('M3 3H93V93H3Z','white','none')
    cells[196]=path('M7 80 30 42 52 18 88 8 72 40 47 61Z','#b6f7ff','#4c9cd4',3)
    cells[197]=path('M5 64 Q50 38 92 42 Q48 49 16 72Z','#e6c88b','none')
    cells[198]=oval(48,48,46,46,'url(#glow)')
    cells[199]=path('M47 3 52 37 64 29 58 41 90 46 59 52 68 66 52 59 47 93 43 59 29 68 37 52 5 47 37 42 31 31 43 37Z','#fff0a6','none')
    defs='<defs><radialGradient id="glow"><stop stop-color="#ffde85" stop-opacity=".75"/><stop offset=".35" stop-color="#ffa943" stop-opacity=".45"/><stop offset="1" stop-color="#ee640a" stop-opacity="0"/></radialGradient><linearGradient id="fire" x1="0" y1="100%" x2="100%" y2="0"><stop stop-color="#fff39d"/><stop offset=".36" stop-color="#ffb434"/><stop offset=".78" stop-color="#ed632a"/><stop offset="1" stop-color="#e82c16" stop-opacity=".1"/></linearGradient></defs>'
    return '<svg xmlns="http://www.w3.org/2000/svg" width="2048" height="2048" viewBox="0 0 1536 1536">'+defs+''.join(f'<g transform="translate({k%16*96} {k//16*96})">{v}</g>' for k,v in cells.items())+'</svg>'
if __name__=='__main__':
    with TemporaryDirectory(prefix='mw-atlas-') as directory:
        source=Path(directory)/'atlas.svg'
        source.write_text(atlas())
        run(['rsvg-convert',str(source),'-o',str(ROOT/'Sources/MiniWarriors/Art/atlas.png')],check=True)
