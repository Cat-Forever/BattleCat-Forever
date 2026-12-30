"""Paint the BattleCat variant of the 512px ChatCat icon. Python + numpy/Pillow."""
from pathlib import Path
import sys,math,re
import numpy as np
from PIL import Image,ImageDraw,ImageChops,ImageFilter

root=Path(__file__).resolve().parents[1]
ref=Path(sys.argv[1]) if len(sys.argv)>1 else root.parent/'ChatCat-Forever/ChatCat.png'
cat=Image.open(ref).convert('RGBA')
assert cat.size==(512,512)
N=512
size=(N,N)
y,x=np.mgrid[0:N,0:N].astype('f')
rng=np.random.default_rng(19)
def noise(length):
    n=int(N/length)
    return np.asarray(Image.fromarray(rng.normal(size=(n,n)).astype('f')).resize(size,Image.Resampling.BICUBIC))
paper=5*noise(1)+6*noise(2)+6*noise(4)+4*noise(10)+4*noise(22)
def rgb(h):return np.array(tuple(bytes.fromhex(h)),dtype='f')
def grad(t,*colors):
    d=np.array([rgb(c) for c in colors]); stops=np.linspace(0,1,len(d))
    return np.stack([np.interp(t,stops,c) for c in d.T],axis=2).astype('f')
def clamp(t):return np.clip(t,0,1)
def blend(a,b,f):return a+(b-a)*f[...,None]
def bitmap(data):return Image.fromarray(data.clip(0,255).astype('uint8'))
def soft(m,r):return m.filter(ImageFilter.GaussianBlur(r))
def expand(m,r):return m.filter(ImageFilter.MaxFilter(r*2+1))
def parse(path):
    seq=iter(re.findall(r'[CQ]|-?[0-9.]+',path)); pts=[]
    def pt(v=None):return np.array([float(next(seq) if v==None else v),float(next(seq))])
    for v in seq:
        if v in ('C','Q'):
            a,b,c=pts[-1],pt(),pt()
            if v=='C':
                d=pt();pts.extend((1-t)**3*a+3*t*(1-t)**2*b+3*t*t*(1-t)*c+t**3*d for t in np.linspace(.05,1,20))
            else:pts.extend((1-t)**2*a+2*t*(1-t)*b+t*t*c for t in np.linspace(.05,1,20))
        else:pts.append(pt(v))
    return np.array(pts)
def pathmask(s,stroke=0):
    pts=parse(s) if type(s)==str else s
    pts=[tuple(p) for p in np.round(pts*2).astype(int)]
    m=Image.new('L',(N*2,N*2)); draw=ImageDraw.Draw(m)
    if stroke:draw.line(pts,255,int(stroke*2),joint='curve')
    else:draw.polygon(pts,255)
    return m.resize(size,Image.Resampling.LANCZOS)

def disk(cx,cy,rx,ry=None):return bitmap(255*clamp(0.5+(1-np.hypot((x-cx)/rx,(y-cy)/(ry or rx)))*rx))

def paint(m,col,alpha=1,grain=0.65):
    if isinstance(m,str):m=pathmask(m)
    if isinstance(col,str):col=rgb(col)
    im=bitmap(col+grain*paper[...,None]);im.putalpha(m.point(lambda t:t*alpha));art.alpha_composite(im)

# Preserve the expression, whiskers, paper grain and paw contours. White undercoat,
# shaded silver tipping over the crown, blue-green irises instead of amber.
a=np.array(cat,dtype='f');r,g,b,al=a.transpose(2,0,1)
l=.22*r+.67*g+.11*b
fur=clamp((b-r+3)/12)*clamp((l-27)/52)
white=clamp((y-83)/110)
coat=grad(l/255,'121223','2a283e','87879a','b9bdca','d6dce3','e6eaf0','f7f6f3','fffdf4')
coat=blend(coat,grad(l/255,'131020','393849','9d9eab','d7d6dc','e7e8ed','f1f1f1','fbfaf7','fffffc'),white)
face=blend(a[:,:,:3],coat,fur*(.42+.32*white))
# Iris masks leave the pupil, catchlights and ink outline intact.
eye=clamp(np.maximum(1-np.hypot((x-174)/48,(y-205)/47),1-np.hypot((x-328)/49,(y-186)/49))*30)
iris=clamp((r-b-6)/33)*clamp((l-26)/50)*eye
jewel=grad(l/245,'172239','134848','167872','3ebbaa','87e4bf','edffcc')
face=blend(face,jewel,iris*clamp((244-l)/37))
for X,Y in ((194,213),(337,196)):
    face=blend(face,rgb('fff7d1'),clamp(6.1-np.hypot(x-X,y-Y)+paper*.05))
recolor=bitmap(face);recolor.putalpha(cat.getchannel('A'))
art=Image.new('RGBA',size)
# Rebuild the bib and shoulders below the old prop.
bib=pathmask('85 258 C82 311 80 373 130 400 Q169 441 219 439 L214 449 Q250 451 275 437 L269 449 Q342 436 367 405 Q414 404 423 353 Q447 304 392 253')
ink='100d1b'
paint(expand(bib,10),ink)
paint(bib,grad(np.hypot((x-225)/277,(y-308)/182),'fffff9','e1e4f1','9fa9c0','505c7d','2b2943'))
paint('108 283 Q167 338 270 313 L317 310 Q275 386 225 404 L234 392 L191 405 L198 392 Q115 388 108 283','fffef2')
paint('349 338 Q400 321 410 298 Q415 336 392 355 L400 350 Q378 383 361 381','bfc8dc')
paint('369 357 Q415 323 406 291 Q400 325 372 346 L378 334','f6f2ef')
headmask=pathmask('0 0 512 0 512 246 474 268 446 274 409 290 388 298 Q340 280 318 289 Q278 307 236 292 Q213 276 186 275 Q139 263 107 278 Q94 285 90 285 66 281 45 251 0 242')
head=recolor.copy();head.putalpha(ImageChops.multiply(headmask,cat.getchannel('A')));art.alpha_composite(head)
# Subtle tapered silver shading rather than distinct tabby bars.
for s in ['158 97 Q189 102 220 141 Q191 121 173 122','211 81 Q241 85 258 127 Q233 105 221 109','323 79 Q291 86 274 126 Q305 94 321 100']:
    paint(soft(pathmask(s),4),'565c72',.21)
paint('49 251 Q66 288 119 271 L116 284 Q85 294 73 321 L74 307 63 308 66 290','100d1b')
paint('64 264 Q74 277 94 271 L110 263 Q137 279 155 277 L121 290 Q89 278 80 298 L81 287 73 292','cdd4e0')
paint('72 264 Q104 287 125 267 Q107 280 100 280 L93 285 92 279','e6e9ef')
paint('384 286 L423 265 409 278 416 275 407 296 385 299','767e95')
paint('389 282 L412 269 396 285 399 278','d2d6de')
# Restore a few bright brush strokes under the lower lip and shade the chin.
paint('124 272 Q171 259 228 287 Q193 280 161 281 L174 278','fcfaf6')
paint('289 302 Q332 272 385 297 Q343 287 319 302 L327 294','efeff3')
paint('212 288 Q267 319 313 291 Q268 325 219 305 L231 303','8f97ad',.65)

left='52 310 Q60 287 103 284 C129 278 150 302 145 321 Q144 331 128 335 Q125 370 90 377 Q50 382 48 342 Q45 324 52 310'
right='367 339 Q364 310 397 310 Q448 310 459 345 C469 390 430 417 406 405 Q387 391 386 369 Q368 358 367 339'
def paw(shape,dx,dy,angle):
    m=pathmask(shape); src=recolor.copy();src.putalpha(ImageChops.multiply(m,cat.getchannel('A')))
    rim=Image.new('RGBA',size,'#120f1b');rim.putalpha(expand(m,7));rim.alpha_composite(src)
    if shape==left:rim=rim.transform(size,Image.Transform.AFFINE,(1.19,0,-18,0,1.17,-56),Image.Resampling.BICUBIC)
    rim=rim.rotate(angle,Image.Resampling.BICUBIC,center=(96,330) if shape==left else (413,357),translate=(dx,dy))
    paint(soft(ImageChops.offset(rim.getchannel('A'),1,6),6),ink,.66)
    art.alpha_composite(rim)

# Local sword space: u runs from pommel to tip, v follows the swept quillons.
angle=math.radians(14);co,si=math.cos(angle),math.sin(angle); pos=np.array([167,389])
rot=np.array([[co,-si],[si,co]])
u=(x-pos[0])*co-(y-pos[1])*si;v=(x-pos[0])*si+(y-pos[1])*co

def sword(shape,col,stroke=0,grain=.7,alpha=1,edge=0):
    m=pathmask((parse(shape) if type(shape)==str else shape)@rot+pos,stroke)
    if edge:paint(expand(m,edge),ink)
    paint(m,col,alpha,grain);return m

def oval(a,b,w,h):
    t=np.linspace(0,np.pi*2,60)
    return np.stack((a+w*np.cos(t),b+h*np.sin(t)),axis=1)

gold=grad((v+32)/61,'fff8c9','ffde78','eba333','94401b','462033')
# Forged silver blade, cool reflections on the fuller and a warm brass grip.
sword('-134 -21 -2 -21 -2 21 -134 21',gold,edge=9)
sword('-125 -16 -4 -16 -4 17 -125 17',grad((v+16)/33,'8272a5','443963','30192f','141024'))
for i in range(-119,-15,20):
    sword(f'{i} -16 {i+11} 17','c07b3c',4)
sword(oval(-131,0,24,28),gold,edge=7)
sword(oval(-131,0,15,19),grad((v+19)/36,'1d1832','189896','a6ffe4'),edge=3)
sword(oval(-135,-9,5,5),'fcfff1')
sword('4 -34 45 -39 249 -34 337 0 249 34 45 39 4 34',grad((v+34)/68,'fbffff','dcecf9','89bada','3a588a','abc7d8'),edge=8)
sword('29 0 311 0 247 27 28 31',grad(u/307,'123159','416a9a','82bfe6','315687','68b2d6'))
sword('27 -14 244 -10 304 0 244 10 27 14',grad((v+13)/28,'6499b9','c2f3ff','f0ffff','939dbb','346288'))
sword('30 -2 291 -1 265 3 30 4','ffffff',grain=.2)
sword('28 -35 247 -32 328 -1 245 -23 30 -24','fffef1')
sword('30 30 247 23 329 1 249 32 28 38','d5f9ff')
sword('226 -29 239 -29 205 29 181 30','ffffff',alpha=.38)
sword('242 -27 249 -26 218 29 211 29','f5ffff',alpha=.53)
sword('258 -21 314 0 267 16 282 3 301 0 271 -7','ffffff',alpha=.6)
sword('21 -22 65 -22 85 0 66 22 21 22','234168')
sword('21 -15 62 -14 76 0 60 14 21 14','84d0ec')
sword('32 0 54 -9 69 0 55 9','fcfff2')
# Twin wing guard, chased edges and a bright cabochon.
for sign in (-1,1):
    def wing(s,c,**k):sword(parse(s)*[1,sign],c,**k)
    wing('-29 10 Q-24 48 18 78 L54 84 40 56 25 49 21 21 8 5',grad(abs(v)/85,'813b14','ec932a','ffdb63','b76120'),edge=8)
    wing('-23 22 0 32 Q7 65 47 80 L17 73 Q-12 53 -23 22','ac5226')
    wing('-23 22 0 30 11 56 Q-13 44 -23 22','673021')
    wing('4 30 21 25 22 52 38 58 49 79 18 64','ffd66a')
    wing('11 36 20 31 20 53 36 60 40 68 16 56','fff8bc')
    wing('-17 44 Q9 75 44 79 L17 78','ffda78')
sword('0 -41 36 -21 43 0 21 28 -1 41 -32 24 -39 -3 -26 -27',gold,edge=5)
sword('-33 -9 -27 -27 1 -39 35 -19 1 -26 -25 -13','fff8c6')
sword('0 34 34 10 19 29 0 40 -29 22','ffcf60')
sword('0 -26 26 -9 22 11 -1 25 -24 9 -24 -10',grad((v+24)/46,'092331','106472','19b5b0','7ffcd1'),edge=4)
sword('-24 -10 0 -26 -3 -3 -24 8','86ffe1')
sword('0 -26 26 -9 17 11 10 -9','077179')
sword('-22 8 -3 -3 17 11 -1 23','38d3b1')
sword('-15 -9 -3 -18 3 -9 -9 -4','fffde8')
sword('0 23 25 5 9 22','f0ffeb')
# Forepaws overlap the hilt and blade, leaving the point unobstructed.
paw(left,-6,38,2)
paw(right,-79,-36,7)
def gleam(a,b,r):
    p=np.array([a,b])@rot+pos
    paint(soft(disk(*p,r*.67),r*.45),'fbffdc',.63)
    paint(pathmask(np.array([[0,-1],[.14,-.19],[.76,0],[.12,.14],[0,1],[-.15,.18],[-.81,0],[-.13,-.11]])*r+p),'fffef0',1,0)
gleam(254,-28,27);gleam(278,-45,9);gleam(-7,-17,13)
# Uneven pigment at contours complements the dry-brush edge in the parent mark.
jx=noise(2)*.55+noise(5)*.5;jy=noise(2)*.55+noise(5)*.5
f=clamp((y-270)/22)
art=bitmap(np.asarray(art)[np.clip(np.rint(y+jy*f).astype(int),0,511),np.clip(np.rint(x+jx*f).astype(int),0,511)])
art.putalpha(art.getchannel('A').point(lambda a: a if a>5 else 0))
art.save(root/'BattleCat.png')
art.resize((128,128),Image.Resampling.LANCZOS).save(root/'BattleCat/Textures/BattleCat.tga')
