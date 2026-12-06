"""Build the native icon and hero using the bundled capture. Pillow is a build-time artwork tool."""
from pathlib import Path
from PIL import Image,ImageDraw
root=Path(__file__).resolve().parents[1]
asset=root/'assets'
# An original cartridge-case emblem. Work on a 64-pixel grid and retain hard edges.
im=Image.new('RGBA',(64,64));d=ImageDraw.Draw(im)
def poly(points,c):d.polygon(points,fill=c)
def box(rect,c):d.rectangle(rect,fill=c)
poly([(9,1),(54,1),(54,2),(58,2),(58,4),(61,4),(61,7),(62,7),(62,11),(63,11),(63,52),(62,52),(62,56),(60,56),(60,59),(57,59),(57,61),(54,61),(54,62),(10,62),(10,61),(6,61),(6,59),(3,59),(3,56),(2,56),(2,53),(1,53),(1,10),(2,10),(2,7),(4,7),(4,4),(7,4),(7,2),(9,2)],'#101c20')
poly([(10,4),(54,4),(59,9),(59,51),(54,57),(10,57),(5,52),(5,9)],'#59766c')
poly([(11,6),(52,6),(57,11),(57,49),(52,54),(11,54),(7,50),(7,11)],'#263c3c')
for y in range(11,53,4):box((9,y,54,y),'#2b4240')
# Three offset brass arcade rounds, with a broad dark relief and highlights.
for x,y in [(15,20),(27,14),(39,9)]:
 poly([(x+4,y),(x+7,y),(x+7,y+2),(x+9,y+2),(x+9,y+5),(x+11,y+5),(x+11,y+29),(x+1,y+29),(x+1,y+6),(x+3,y+6),(x+3,y+2),(x+4,y+2)],'#122220')
 poly([(x+4,y),(x+6,y),(x+6,y+2),(x+8,y+4),(x+8,y+10),(x+1,y+10),(x+1,y+5),(x+3,y+3)],'#df7b3b')
 box((x+2,y+6,x+3,y+9),'#ffcf7a');box((x,y+10,x+9,y+23),'#e5ac51');box((x+1,y+11,x+3,y+21),'#fff0a5');box((x+7,y+11,x+9,y+23),'#aa6835')
 box((x+1,y+24,x+8,y+25),'#705134');box((x,y+26,x+9,y+27),'#e4ac55')
for x,y in [(9,10),(53,10),(9,50),(53,50)]:box((x,y,x+1,y+1),'#a3b3a0')
box((17,57,47,58),'#102020')
im.resize((1024,1024),Image.Resampling.NEAREST).save(asset/'AppIcon.png')
