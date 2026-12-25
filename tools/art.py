"""Cuts the Runic style's art out of the source images (1.jpeg ... 10.jpeg, on magenta) into Runic/*.tga.
usage: python3 tools/art.py <folder with the images>      (needs Pillow)
All sizes in "units" are pixels of the mockup, the same numbers as in Runic.lua."""
import os, struct, sys
from PIL import Image, ImageChops, ImageOps
SRC, OUT = sys.argv[1], os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "Runic")

def cut(n, grey=False):
    """The piece without its background, colours multiplied by alpha, cropped to what is painted."""
    im = Image.open(os.path.join(SRC, f"{n}.jpeg")).convert("RGB")
    r, g, b = im.split()
    m = ImageChops.subtract(ImageChops.darker(r, b), g)                      # how magenta
    back = m.point([0 if v < 30 else 255 if v > 215 else round((v - 30) * 255 / 185) for v in range(256)])
    alpha = ImageOps.invert(back)
    r, b = ImageChops.subtract(r, back), ImageChops.subtract(b, back)
    # no pink left on an edge: red and blue never above green by more than gold and cold stone have
    spill = ImageChops.subtract(ImageChops.darker(r, b), g)
    r, b = ImageChops.subtract(r, spill), ImageChops.subtract(b, spill)
    if grey: r = g = b = Image.merge("RGB", (r, g, b)).convert("L")
    out = Image.merge("RGBA", (r, g, b, alpha))
    return out.crop(alpha.point(lambda v: 255 if v > 128 else 0).getbbox())

def slices(im, scale, width, left, right):
    """Scaled, with only the middle stretched to reach the width; left, right: the ends, in source pixels."""
    w, h = im.size
    H, L, R = round(h * scale), round(left * scale), round(right * scale)
    out = Image.new("RGBA", (width, H))
    out.paste(im.crop((0, 0, left, h)).resize((L, H), Image.LANCZOS), (0, 0))
    out.paste(im.crop((left, 0, w - right, h)).resize((width - L - R, H), Image.LANCZOS), (L, 0))
    out.paste(im.crop((w - right, 0, w, h)).resize((R, H), Image.LANCZOS), (width - R, 0))
    return out

def even(im, level=0.80):
    """A fill as bright on the left as on the right."""
    im = im.resize((512, 64), Image.LANCZOS)
    px = im.load()
    cols = [sum(px[x, y][0] for y in range(14, 50)) / 36 for x in range(512)]
    for x in range(512):
        near = cols[max(0, x - 60):min(500, x + 60)] or cols[380:500]
        k = level * 255 / (sum(near) / len(near))
        for y in range(64):
            v, _, _, a = px[x, y]
            v = min(a, round(v * k))
            px[x, y] = (v, v, v, a)
    return im

def save(im, name, size):
    if im.size != size: im = im.resize(size, Image.LANCZOS)
    body = bytearray()
    for r, g, b, a in zip(*[iter(im.tobytes())] * 4):
        k = 255 / a if a else 0
        body += bytes((min(255, round(b * k)), min(255, round(g * k)), min(255, round(r * k)), a))
    with open(os.path.join(OUT, name + ".tga"), "wb") as f:
        f.write(bytes([0, 0, 2] + [0] * 9) + struct.pack("<HH", *size) + bytes([32, 0x28]) + body)

os.makedirs(OUT, exist_ok=True)
U = 4   # work at four pixels a unit
save(cut(1), "Ring", (256, 256))
save(cut(2), "Badge", (128, 128))
health = cut(3)
save(slices(health, 135 * U / health.height, 760 * U, 120, 120), "HealthFrame", (512, 128))
save(cut(8), "GemFrame", (128, 128))
save(cut(9, True), "Gem", (128, 128))
# (nameplate combo points: drawn at about 15 pixels, which the game would sample roughly from a larger one)
save(cut(8), "GemPointFrame", (32, 32))
save(cut(9, True), "GemPoint", (32, 32))
save(cut(8), "GemFrameBig", (256, 256))
save(cut(9, True), "GemBig", (256, 256))
stone = cut(5)
save(stone.crop((round(stone.width * 0.33), 0, stone.width, stone.height)), "Ornament", (64, 128))
power = cut(6)
save(slices(power, 121 * U / power.height, 735 * U, 680, 240), "PowerFrame", (512, 128))
for n, name, w, h, tip in ((4, "HealthFill", 719, 101, 60), (7, "PowerFill", 658, 63, 110)):
    im = cut(n, True)
    im = even(slices(im, h * U / im.height, w * U, 60, tip))
    save(im, name, (512, 64))
    save(ImageOps.mirror(im), name + "Flipped", (512, 64))   # (a status bar can't flip its texture)
# the runes: white, as bright as they glow
glow = Image.open(os.path.join(SRC, "10.jpeg")).convert("L").crop((300, 330, 2690, 930))
glow = glow.point([0 if v < 8 else v for v in range(256)])
save(Image.merge("RGBA", (glow,) * 4), "Runes", (256, 64))
# the frames without a ring: the health frame at its real size, its corners kept by the game's own slicing
small = slices(health, 30 / health.height, 128, 120, 120)
save(small.resize((128, 32), Image.LANCZOS), "SmallFrame", (128, 32))
