"""Illustrative offline marker preview using the packaged artwork, not a screenshot."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import numpy as np
import os
root=Path(__file__).resolve().parents[1]
textures=root/'BattleCat/Textures'
fontDir=Path(os.environ.get('WINDIR','C:/Windows'))/'Fonts'
scale=2
w,h=840*scale,306*scale
y,x=np.mgrid[0:h,0:w]/scale
glow=np.exp(-((x-142)**2+(y-157)**2)/27000)
cold=np.exp(-((x-758)**2+(y-120)**2)/30000)
color=np.stack([12+17*glow+1*cold,18+29*glow+9*cold,32+35*glow+12*cold],axis=2)
bg=Image.fromarray(color.astype('uint8')).convert('RGBA')
d=ImageDraw.Draw(bg)
def text(x,y,s,c,z,bold=False,center=False):
    f=ImageFont.truetype(str(fontDir/('msyhbd.ttc' if bold else 'msyh.ttc')),z*scale)
    d.text((x*scale,y*scale),s,fill=c,font=f,anchor='mm' if center else 'lm')
def rect(box,r,fill):d.rounded_rectangle(tuple(i*scale for i in box),radius=r*scale,fill=fill)
def draw(im,pic,x,y,s):
    im.alpha_composite(pic.resize((s*scale,s*scale),Image.Resampling.LANCZOS),(int((x-s/2)*scale),int((y-s/2)*scale)))
rect((284,30,285,276),0,'#344457')
draw(bg,Image.open(root/'BattleCat.png'),141,157,242)
text(320,48,'Battle','#ffcf74',30,True);text(411,48,'Cat','#f7fafc',30,True)
text(733,49,'效果示意','#889eb4',14)
for cx,label,name,fill,fg in ((426,'锁定 · 金色实心','熔岩守卫',.75,'#ffcc40'),(688,'软目标 · 蓝色空心','暗影法师',.92,'#58a5ff')):
    text(cx,151,name,'#f6f6ff',16,True,True)
    rect((cx-100,168,cx+100,186),4,'#050a12')
    rect((cx-98,170,cx+98,184),3,'#412637')
    rect((cx-98,170,cx-98+int(196*fill),184),3,'#cb3e44')
    rect((cx-97,171,cx-99+int(196*fill),175),2,'#ed6260')
    text(cx,215,label,fg,17,True,True)
rect((320,244,795,245),0,'#26364a')
text(320,267,'/bcat','#ffcd73',15,True)
text(373,267,'软目标施法 · 仅敌对技能（默认关闭）','#abbbcf',14)
text(726,267,'v1.1.2','#8194aa',14)
hover=Image.open(textures/'Float.tga')
spin=Image.open(textures/'Spin.tga')
frames=[]
# Three hops in a seamless half-turn preview. The in-game hop and turn periods are 0.95s and 3s.
for n in range(120):
    i=round(n*128/120)
    x,y=(i%16)*64,(i//16)*64
    step=(n%40)/40
    lift=round(4*step*(1-step)*15*scale)/scale
    f=bg.copy()
    draw(f,spin.crop((x,y,x+64,y+64)),426,111-lift,62)
    draw(f,hover.crop((x,y,x+64,y+64)),688,116-lift,51)
    if not n:f.convert('RGB').save(root/'Preview.png')
    frames.append(f.resize((w//2,h//2),Image.Resampling.LANCZOS).convert('RGB'))
# Preserve fine text and eye colors; only the two marker regions change.
# Give the two small triangular markers their own share of the GIF palette.
swatches=Image.new('RGB',(144,72*8))
for row,f in enumerate(frames[::15]):
    for col,(px,py) in enumerate(((426,104),(688,110))):
        swatches.paste(f.crop((px-36,py-36,px+36,py+36)),(72*col,72*row))
palette=frames[0].quantize(200)
palette.putpalette(palette.getpalette()[:600]+swatches.quantize(56).getpalette()[:168])
frames=[f.quantize(palette=palette,dither=Image.Dither.NONE) for f in frames]
frames[0].save(root/'Preview.gif',save_all=True,append_images=frames[1:],duration=[20,30]*60,loop=0,optimize=True)
