"""Generate BattleCat's two rounded triangular prisms, without input artwork."""
from math import cos, sin, pi, sqrt
from pathlib import Path
import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parents[1] / 'BattleCat/Textures'
SS, CELL, FRAMES = 4, 64, 128
N = SS * CELL
Y, X = (np.mgrid[0:N, 0:N].astype('f') + .5) / SS
X -= CELL / 2


def rgb(code):
    return np.array(list(bytes.fromhex(code)), dtype='f')


def mix(a, b, f):
    return a + (b-a)*np.clip(f, 0, 1)[..., None]


def profile(y, top, tip, radius):
    """Half-width of the horizontal slices of a filleted equilateral triangle."""
    shoulder, foot = top+radius, tip-radius
    straight = (foot-y+2*radius)/sqrt(3)
    cap = np.sqrt(np.maximum(0, radius**2-(y-shoulder)**2))
    toe = np.sqrt(np.maximum(0, radius**2-(y-foot)**2))
    width = np.where(y < shoulder+radius*.5, cap+(foot-shoulder)/sqrt(3), straight)
    return np.where(y > foot+radius*.5, toe, width), (y >= top) & (y <= tip)


def expand(mask, r):
    # Screen-space keyline of constant thickness even at the narrowest angle.
    out = np.zeros_like(mask)
    for dy in range(-r, r+1):
        dx = round(sqrt(r*r-dy*dy))
        row = np.roll(mask, dy, axis=0)
        out |= np.roll(row, dx, axis=1) | np.roll(row, -dx, axis=1)
    return out | mask


def render(hollow, angle):
    # Project front and back faces of a yawed, extruded triangle. At a grazing
    # angle the inner wall naturally occludes the aperture of the blue ring.
    c = abs(cos(angle))
    shift = (3.6 if hollow else 5.2)*sin(angle)*(1 if angle < pi/2 else -1)
    y = Y + .058*X*sin(2*angle)
    width, rows = profile(y, 6.75, 56.5, 4.7)
    outer = rows & (abs(X) <= width*c+abs(shift))
    front = rows & (abs(X-shift) <= width*c)
    hole = np.zeros_like(outer)
    if hollow:
        inside, open_rows = profile(y, 15.25, 39.5, 2.3)
        hole = open_rows & (abs(X) < inside*c-abs(shift))
        front &= ~(open_rows & (abs(X-shift) < inside*c))
        high, low, shadow, rim = map(rgb, ['489fff','1766e9','0c3f9a','97d1ff'])
    else:
        high, low, shadow, rim = map(rgb, ['ffda4a','f2b317','b2750b','fff1a0'])
    surface = outer & ~hole
    # Plain satin color. Only the bevel and the extruded edge pick up light.
    face = mix(high,low,(y-8)/45) * (.86+.14*c)
    inset = ~expand(~front, 5)
    lip = front & ~inset
    light = np.clip(.2+.42*(y<10)-.015*X,0,.72)
    face = mix(face,rim,lip*light)
    side = mix(shadow,low,.19+.24*np.cos((y-10)*.084))
    side = mix(side, high, np.exp(-((y-9)/4)**2)*.57)
    fill = np.where(front[..., None],face,side)
    ink = rgb('10101a')
    col = np.where(surface[...,None],fill,ink)
    # Keep the aperture truly transparent, including at small in-game scales.
    border = expand(outer, 8) & expand(~hole, 5)
    data = np.empty((N,N,4), dtype=np.uint8)
    data[:,:,:3] = col.clip(0,255)
    data[:,:,3] = border*255
    return Image.fromarray(data).resize((CELL,CELL),Image.Resampling.LANCZOS)


if __name__ == '__main__':
    for hollow, still, moving in ((False,'Lock','Spin'),(True,'Soft','Float')):
        atlas = Image.new('RGBA',(16*CELL,8*CELL))
        for i in range(FRAMES):
            tile = render(hollow, pi*i/FRAMES)
            if i == 0:
                tile.save(OUT/(still+'.tga'))
            atlas.paste(tile, ((i%16)*CELL,(i//16)*CELL))
        atlas.save(OUT/(moving+'.tga'))
