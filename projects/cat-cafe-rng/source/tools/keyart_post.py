"""Blender tanıtım render'larına son dokunuş: parlama (bloom), hafif doygunluk, keskinlik ve Roblox boyutları.

  python3 tools/keyart_post.py [build/keyart/full] [build/launch/art]
Girdi tools/blender/keyart.py çıktıları; çıktı adları docs/YAYIN.md ile aynı:
  icon → game_icon.png, icon_title → game_icon_title.png (512 × 512)
  thumb_main/rarity/hatch/cafe → thumbnail_1..4.png (1920 × 1080)
  pass_<id> → pass_<id>.png, product_<id> → product_<id>.png (512 × 512)
"""
import os
import sys

from PIL import Image, ImageChops, ImageEnhance, ImageFilter

SRC = sys.argv[1] if len(sys.argv) > 1 else "build/keyart/full"
OUT = sys.argv[2] if len(sys.argv) > 2 else "build/launch/art"
THUMBS = ["thumb_main", "thumb_rarity", "thumb_hatch", "thumb_cafe"]


def bloom(im, radius, strength=0.35, threshold=200):
    lum = im.convert("L").point(lambda v: 255 if v > threshold else int(v * v / (threshold * 1.6)))
    bright = ImageChops.multiply(im, Image.merge("RGB", (lum, lum, lum)))
    glow = bright.filter(ImageFilter.GaussianBlur(radius))
    glow = ImageEnhance.Brightness(glow).enhance(strength)
    return ImageChops.screen(im, glow)


def finish(im, size):
    im = im.convert("RGB")
    im = bloom(im, max(6, im.width // 70))
    im = ImageEnhance.Color(im).enhance(1.08)
    im = ImageEnhance.Contrast(im).enhance(1.03)
    if im.size != size:
        im = im.resize(size, Image.LANCZOS)
    return im.filter(ImageFilter.UnsharpMask(radius=1.2, percent=60, threshold=2))


def main():
    os.makedirs(OUT, exist_ok=True)
    for f in sorted(os.listdir(SRC)):
        name, ext = os.path.splitext(f)
        if ext != ".png":
            continue
        im = Image.open(os.path.join(SRC, f))
        if name == "icon":
            out, size = "game_icon", (512, 512)
        elif name == "icon_title":
            out, size = "game_icon_title", (512, 512)
        elif name == "icon2":
            out, size = "game_icon_v2", (512, 512)
        elif name == "icon3":
            out, size = "game_icon_paw", (512, 512)
        elif name in THUMBS:
            out, size = "thumbnail_%d" % (THUMBS.index(name) + 1), (1920, 1080)
        elif name.startswith(("pass_", "product_")):
            out, size = name, (512, 512)
        else:
            continue
        finish(im, size).save(os.path.join(OUT, out + ".png"), optimize=True)
        print("OK", out)


if __name__ == "__main__":
    main()
