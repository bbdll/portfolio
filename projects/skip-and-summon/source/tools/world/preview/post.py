"""Bloom + contact sheet for render.py output (Pillow only).
python3 tools/world/preview/post.py OUTDIR PREFIX [views...]"""
import sys
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageFilter

out, prefix = Path(sys.argv[1]), sys.argv[2]
views = sys.argv[3:] or ["topdown_day", "topdown_night", "spawn_day", "spawn_night"]
tiles = []
for v in views:
    p = out / f"{prefix}_{v}.png"
    if not p.exists():
        continue
    im = Image.open(p).convert("RGB")
    dp = out / f"{prefix}_{v}_depth.png"
    if dp.exists() and not v.startswith("topdown"):
        import math
        night = v.endswith("night")
        import json as _j
        fj = out / f"{prefix}_{v}_fog.json"
        cfg = _j.loads(fj.read_text()) if fj.exists() else {"color": [214, 230, 246], "density": 0.3}
        dens = 0.6 + 3.2 * float(cfg["density"])
        fogc = tuple(int(c) for c in cfg["color"])
        if night:
            fogc = tuple(int(c * 0.45) for c in fogc)
        depth = Image.open(dp).convert("L").resize(im.size)
        # depth 0..255 maps 0..fog-far; linear depth is stored gamma-free (Standard view, sRGB file).
        mask = depth.point(lambda d: int(255 * (1 - math.exp(-dens * ((d / 255.0) ** 2.2)))))
        im = Image.composite(Image.new("RGB", im.size, fogc), im, mask)
    lum = im.convert("L").point(lambda x: 255 if x > (150 if v.endswith("night") else 230) else 0)
    bright = Image.composite(im, Image.new("RGB", im.size), lum)
    glow = bright.filter(ImageFilter.GaussianBlur(im.width / 120)).point(lambda x: int(x * (0.9 if v.endswith("night") else 0.35)))
    im = ImageChops.add(im, glow)
    im.save(p)
    tiles.append((v, im))
if tiles:
    tw = 800
    th = int(tiles[0][1].height * tw / tiles[0][1].width)
    cols = 2
    rows = (len(tiles) + 1) // 2
    sheet = Image.new("RGB", (tw * cols, th * rows), (20, 16, 28))
    d = ImageDraw.Draw(sheet)
    for i, (v, im) in enumerate(tiles):
        x, y = (i % cols) * tw, (i // cols) * th
        sheet.paste(im.resize((tw, th)), (x, y))
        d.text((x + 10, y + 8), v, fill=(255, 255, 255))
    sheet.save(out / f"{prefix}_sheet.jpg", quality=88)
    print("sheet", out / f"{prefix}_sheet.jpg")
