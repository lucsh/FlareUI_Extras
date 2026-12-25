"""Makes the addon's icon from Runic's art: Icon.tga for the game, docs/icon.png for GitHub (needs Pillow)."""
import os
from PIL import Image, ImageChops, ImageDraw
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
art = lambda name: Image.open(os.path.join(root, "Runic", name + ".tga")).convert("RGBA")
N = 512
icon = Image.new("RGBA", (N, N))
ImageDraw.Draw(icon).ellipse((40, 40, N - 40, N - 40), fill=(22, 24, 32, 255))
icon.alpha_composite(art("Ring").resize((N, N), Image.LANCZOS))
def centred(image, w, h):
    image = image.resize((w, h), Image.LANCZOS)
    icon.alpha_composite(image, ((N - w) // 2, (N - h) // 2))
gem = art("GemBig")
tint = ImageChops.multiply(gem.convert("RGB"), Image.new("RGB", gem.size, (70, 170, 255)))
tint.putalpha(gem.getchannel("A"))
k = 1.12
centred(tint, int(187 * k), int(216 * k))
centred(art("GemFrameBig"), int(320 * k), int(361 * k))
icon.resize((256, 256), Image.LANCZOS).save(os.path.join(root, "docs", "icon.png"))
icon.resize((64, 64), Image.LANCZOS).save(os.path.join(root, "Icon.tga"))
