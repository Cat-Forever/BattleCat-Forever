"""Paint the controller badges and navigation glyphs from vector primitives."""
from pathlib import Path
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parents[1] / 'BattleCat/Textures/Party.tga'
S = 6
INK, ICE, MINT = '#081722', '#e9fff5', '#54f4bb'
LILAC, GOLD = '#cfabff', '#ffce69'


def tile(index):
    img = Image.new('RGBA', (64*S, 64*S))
    draw = ImageDraw.Draw(img)

    def coords(points):
        return tuple(int(p*S) for p in points)

    def box(x, y, w, h, radius, color):
        draw.rounded_rectangle(coords((x, y, x+w, y+h)), radius*S, color)

    def disk(x, y, r, color):
        draw.ellipse(coords((x-r, y-r, x+r, y+r)), color)

    def line(points, color, width):
        draw.line(coords(points), color, width*S, joint='curve')
        for x, y in (points[:2], points[-2:]):
            disk(x, y, width/2, color)

    accent = [MINT, MINT, LILAC, GOLD][index] if index < 4 else '#72d6f8'
    if index == 8:
        accent = '#435969'
    box(0, 0, 64, 64, 12, INK)
    box(2, 2, 60, 60, 10, accent)
    box(4, 4, 56, 56, 8, '#0c2130')
    box(5, 5, 54, 34, 7, '#143245')
    if index == 0:  # D-pad
        box(23, 10, 18, 44, 4, ICE)
        box(10, 23, 44, 18, 4, ICE)
        disk(32, 32, 8, '#115555')
        disk(32, 32, 5, MINT)
    elif index == 1:  # stick with inset healing cross
        box(12, 40, 40, 12, 6, MINT)
        box(26, 25, 12, 22, 4, ICE)
        disk(32, 24, 17, INK)
        disk(32, 24, 14, MINT)
        box(29, 15, 6, 18, 1, INK)
        box(23, 21, 18, 6, 1, INK)
    elif index == 2:  # focus
        for sx in (-1, 1):
            for sy in (-1, 1):
                line((32+sx*8, 32+sy*18, 32+sx*18, 32+sy*18, 32+sx*18, 32+sy*8), accent, 5)
        disk(32, 32, 9, ICE)
    elif index == 3:  # self
        disk(32, 22, 10, ICE)
        draw.pieslice(coords((13, 35, 51, 65)), 180, 360, GOLD)
    elif index < 8:
        line((36, 16, 20, 32, 36, 48), accent, 9)
        line((22, 32, 47, 32), ICE, 7)
        img = img.rotate(-90*(index-4))
    else:  # reserved
        box(22, 30, 20, 4, 2, accent)
    return img.resize((64, 64), Image.Resampling.LANCZOS)


if __name__ == '__main__':
    atlas = Image.new('RGBA', (256, 256))
    for i in range(9):
        atlas.paste(tile(i), (i % 4 * 64, i // 4 * 64))
    atlas.save(OUT)
