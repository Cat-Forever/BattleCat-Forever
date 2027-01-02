"""Draw the iron party-mode badges. Requires Pillow and Times New Roman Bold."""
from pathlib import Path
from random import Random
from PIL import Image, ImageChops, ImageColor, ImageDraw, ImageFilter, ImageFont

OUT = Path(__file__).resolve().parents[1] / 'BattleCat/Textures/PartyMode.tga'
S = 8  # Supersample the 96 x 48 design, centred on the control.


def xy(x, y):
    return round((48 + x) * S), round((24 + y) * S)


def box(x, y, w, h):
    return xy(x-w, y-h) + xy(x+w, y+h)


def wings(im):
    # Paired stepped iron plates with a recessed field and brass rivets.
    draw = ImageDraw.Draw(im)
    for side in (-1, 1):
        def facet(color, *points):
            draw.polygon([xy(side*x, y) for x, y in points], '#' + color)
        facet('0d0b09', (3,-9), (21,-9), (25,-6), (36,-6), (35,1), (29,4),
              (29,7), (21,9), (18,12), (9,12), (3,8))
        facet('5e4834', (4,-8), (21,-8), (25,-5), (34,-5), (34,0), (27,3),
              (27,6), (20,8), (17,10), (10,10), (4,7))
        facet('a5875b', (5,-8), (21,-8), (25,-5), (34,-5), (33,-3.5),
              (24,-3.5), (20,-6), (5,-6))
        facet('242323', (6,-6), (20,-6), (24,-3.5), (33,-3.5), (32,-1),
              (25,2), (25,5), (19,6), (16,8), (6,8))
        facet('49494a', (9,-5), (20,-5), (24,-2.5), (31,-2.5), (23,0), (11,3))
        facet('836440', (17,8.5), (20,6), (27,4.5), (27,6), (20,8))
        x = side*20
        draw.ellipse(box(x, 0, 3.5, 3.5), '#100e0c')
        draw.ellipse(box(x, 0, 2.5, 2.5), '#745535')
        draw.ellipse(box(x-.3, -.6, 2, 1.6), '#c0a06c')


def dpad(im):
    draw = ImageDraw.Draw(im)
    # Deep outer keyline and a broad worn rim, cut back at the corners.
    for length, width, offset, color in [
        (16,6.6,.3,'0a0908'), (14.8,5.45,-.25,'60462f'), (14.7,5.35,-1,'ac8b5c'),
        (13.4,4,-.4,'181512'), (12.6,3.2,-.3,'343233')
    ]:
        for w, h in ((length, width), (width, length)):
            draw.rounded_rectangle(box(0, offset, w, h), S, '#' + color)
    for u, v in [(0,-1), (-1,0), (0,1), (1,0)]:
        def facet(color, *points):
            draw.polygon([xy(x*u-y*v, x*v+y*u-.45) for x, y in points], '#' + color)
        facet('100e0c', (13,-3.7), (13,3.7), (6.2,3.7), (3,0), (6.2,-3.7))
        facet('957956', (12,-3), (12,3), (7,3), (4,0), (7,-3))
        facet('e1cda5', (12,-3), (12,3), (8,3), (5.5,0), (8,-3))
    draw.ellipse(box(0, -.4, 1.6, 1.6), '#171411')


def stick(im):
    def oval(y, w, h, colors):
        left, top, right, bottom = box(0, y, w, h)
        size = right-left, bottom-top
        mask = Image.new('L', size)
        ImageDraw.Draw(mask).ellipse((0, 0, size[0]-1, size[1]-1), 255)
        stops = [ImageColor.getrgb('#' + color) for color in colors.split()]
        fill = Image.new('RGB', (1, len(stops)))
        fill.putdata(stops)
        im.paste(fill.resize(size, Image.Resampling.BILINEAR), (left, top), mask)

    # Cast socket and a matte charcoal face, with an antique bronze lip.
    oval(4.8, 15, 11.5, '100e0b 080706')
    oval(4.6, 13.8, 10, '584733 443729 977449')
    oval(4.3, 12.7, 8.6, '181715 282726 151312')
    oval(-1.3, 14.5, 14.5, '110f0d 0b0908')
    oval(-2, 13.3, 13.3, 'b49868 85643f 59402a 92734f')
    oval(-2, 11.3, 11.3, '100e0b 251f19 352f2a')
    oval(-1.7, 10.3, 10.3, '292827 393838 222223')
    draw = ImageDraw.Draw(im)
    face = ImageFont.truetype('timesbd.ttf', 19*S)
    l, t, r, b = face.getbbox('R')
    for dy, color, stroke in [(1.1,'090806',1.15), (.65,'806343',.33), (0,'ead8b3',0)]:
        x, y = xy(-.1, -2+dy)
        draw.text((x-(l+r)//2, y-(t+b)//2), 'R', '#' + color, font=face,
                  stroke_width=round(stroke*S), stroke_fill='#060402')


def finish(tile):
    # Seeded mottling at two scales, confined to the painted metal.
    rng = Random(17)
    alpha = tile.getchannel('A')
    rgb = tile.convert('RGB')
    for scale, amount in [(3, 12), (1, 18)]:
        size = 96//scale, 48//scale
        grain = Image.new('L', size)
        grain.putdata([128 + rng.randint(-amount, amount) for _ in range(size[0]*size[1])])
        rgb = ImageChops.add(rgb, grain.resize(tile.size).convert('RGB'), offset=-128)
    rgb.putalpha(alpha)
    shadow = Image.new('RGBA', tile.size)
    shadow.putalpha(ImageChops.offset(alpha.filter(ImageFilter.GaussianBlur(1.65*S)), 0, S))
    return Image.alpha_composite(shadow, rgb)


if __name__ == '__main__':
    atlas = Image.new('RGBA', (256, 256))
    for row, paint in enumerate((dpad, stick)):
        tile = Image.new('RGBA', (96*S, 48*S))
        wings(tile)
        paint(tile)
        atlas.paste(finish(tile).resize((256, 128), Image.Resampling.LANCZOS), (0, row*128))
    atlas.save(OUT)
