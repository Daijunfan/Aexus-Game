"""Four pieces of field equipment in four metal grades."""
from PIL import Image,ImageDraw
from paint_worlds import OUT
def relic(slot,rarity):
    im=Image.new('RGBA',(96,96));d=ImageDraw.Draw(im)
    ink='#21232e';gold=['#b89563','#aad0be','#cb97bf','#f0c673'][rarity]
    pale=['#dec8a0','#d3ede5','#edc9e4','#fff0a9'][rarity]
    steel='#67778b';light='#b7c9ce';wood='#946448'
    def p(pts,c):d.polygon(pts,fill=c,outline=ink,width=2)
    def l(pts,c,w=2):d.line(pts,fill=c,width=w,joint='curve')
    if slot==0:
        l([(22,83),(63,29)],ink,10);l([(22,83),(63,29)],wood,6)
        for k in range(6):l([(23+k*4,76-k*5),(29+k*4,79-k*5)],gold)
        p([(31,26),(43,13),(51,10),(82,31),(83,40),(69,55),(58,56),(31,38)],steel)
        p([(33,25),(46,13),(51,12),(78,30),(64,42)],light)
        l([(40,28),(53,15)],gold,4);l([(61,44),(75,31)],gold,4);l([(61,26),(54,32),(59,33),(54,37)],'#417981')
        p([(33,65),(24,60),(12,66),(17,67),(8,74),(22,72),(30,75)],'#b7574b')
    elif slot==1:
        p([(19,27),(33,17),(41,20),(49,26),(58,20),(64,17),(77,26),(68,45),(66,66),(49,80),(29,70),(28,48)],steel)
        p([(18,23),(30,16),(37,21),(31,32),(21,39),(12,35)],light)
        p([(61,22),(67,16),(79,22),(86,36),(75,37),(64,29)],light)
        for k in range(4):
            y=37+k*8
            p([(29,y),(46,y+5),(66,y-2),(64,y+5),(47,y+12),(30,y+6)],light if k%2==0 else steel)
        l([(27,24),(49,52),(68,66)],wood,5);l([(32,65),(64,60)],gold,4);d.rectangle((44,61,51,66),outline=pale,width=2)
    elif slot==2:
        for k in range(13):
            x=20+k*4;y=15+int(23*(1-abs(k-6)/6)**.6)
            d.ellipse((x,y,x+5,y+7),outline=gold,width=2)
        p([(29,58),(41,42),(50,38),(59,43),(70,59),(58,77),(47,83),(34,73)],gold)
        p([(35,58),(47,45),(55,46),(63,59),(53,72),(46,76),(37,68)],'#34737b')
        p([(37,57),(47,46),(51,47),(45,60),(38,67)],'#8ddacc')
        l([(54,53),(46,61),(53,61),(47,68)],pale,2)
    else:
        l([(33,87),(45,16)],ink,7);l([(33,87),(45,16)],wood,4)
        p([(28,21),(68,14),(72,17),(31,25)],gold)
        p([(33,24),(68,17),(67,45),(64,60),(54,57),(44,70),(39,62),(31,66)],'#994a49')
        l([(35,25),(34,60),(41,56),(44,63),(53,53),(62,54),(66,22)],gold,2)
        l([(46,33),(54,28),(47,42),(55,39),(44,53)],pale,3)
        p([(39,13),(45,6),(49,12),(45,19)],gold)
    return im
if __name__=='__main__':
    sheet=Image.new('RGBA',(384,384))
    for r in range(4):
        for s in range(4):sheet.paste(relic(s,r),(96*s,96*r))
    sheet.save(OUT/'relics.png')
