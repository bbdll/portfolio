"""Yayın görselleri: game pass / geliştirici ürünü ikonları (512 × 512, Roblox daire kırpar) ve oyun ikonu.
Blender ikonlarını (build/icons, tools/blender/icons.py) pastel daire zemine yerleştirir.

  python3 tools/launch_assets.py        → build/launch/pass_<id>.png, product_<id>.png, game_icon.png
"""
import math
import os

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
ICONS = os.path.join(ROOT, "build", "icons")
OUT = os.path.join(ROOT, "build", "launch")

C = {
    "cream": (255, 248, 236), "plum": (92, 58, 82), "pink": (255, 170, 190), "hotPink": (255, 120, 160),
    "lavender": (206, 190, 240), "mint": (176, 226, 200), "baby": (186, 222, 250), "butter": (255, 226, 150),
    "peach": (255, 205, 178),
}

# kimlik → (ikon, renk, köşe rozeti)
ITEMS = {
    "pass_starter_paws": ("gift", "butter", None),
    "pass_lucky_paws": ("star", "mint", None),
    "pass_fast_paws": ("paw", "baby", None),
    "pass_big_storage": ("house", "peach", None),
    "pass_vip": ("heart", "pink", None),
    "pass_cafe_themes": ("bag", "lavender", None),
    "pass_double_cash": ("coin", "butter", "2x"),
    "product_treat_snack": ("fish", "baby", None),
    "product_treat_potion": ("drink_berry_tea", "pink", None),
    "product_customer_call": ("drink_latte", "mint", None),
}


def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def disc(size, color):
    """Radyal gradyanlı daire, beyaz kenar ve mürdüm dış çizgi."""
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = im.load()
    c = size / 2
    light = mix(color, (255, 255, 255), 0.55)
    for y in range(size):
        for x in range(size):
            d = math.hypot(x - c * 0.85, y - c * 0.75) / (size * 0.75)
            px[x, y] = (*mix(light, color, min(1, d)), 255)
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).ellipse((6, 6, size - 6, size - 6), fill=255)
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.paste(im, (0, 0), mask)
    d = ImageDraw.Draw(out)
    d.ellipse((6, 6, size - 6, size - 6), outline=C["plum"], width=14)
    d.ellipse((22, 22, size - 22, size - 22), outline=(255, 255, 255, 200), width=8)
    # yumuşak parıltı noktaları
    for (x, y, r) in ((0.26, 0.24, 26), (0.78, 0.3, 14), (0.2, 0.7, 10)):
        d.ellipse((size * x - r, size * y - r, size * x + r, size * y + r), fill=(255, 255, 255, 150))
    return out


def with_shadow(icon, offset=10, blur=12):
    sh = Image.new("RGBA", icon.size, (0, 0, 0, 0))
    alpha = icon.split()[3].point(lambda a: int(a * 0.35))
    sh.paste((92, 58, 82, 255), (0, 0), alpha)
    sh = sh.filter(ImageFilter.GaussianBlur(blur))
    out = Image.new("RGBA", (icon.width, icon.height + offset), (0, 0, 0, 0))
    out.alpha_composite(sh, (0, offset))
    out.alpha_composite(icon, (0, 0))
    return out


def font(size):
    for path in ("/System/Library/Fonts/Supplemental/Arial Rounded Bold.ttf",
                 "/Library/Fonts/Arial Rounded Bold.ttf", "/System/Library/Fonts/Supplemental/Arial Bold.ttf"):
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def badge(img, text):
    d = ImageDraw.Draw(img)
    w = 170
    box = (img.width - w - 18, 22, img.width - 18, 22 + 110)
    d.rounded_rectangle(box, 50, fill=C["hotPink"], outline=C["plum"], width=10)
    f = font(76)
    tw = d.textlength(text, font=f)
    d.text(((box[0] + box[2] - tw) / 2, box[1] + 12), text, font=f, fill=(255, 255, 255), stroke_width=6,
           stroke_fill=C["plum"])


def make(name, icon, color, tag):
    base = disc(512, C[color])
    ic = Image.open(os.path.join(ICONS, icon + ".png")).convert("RGBA").resize((360, 360), Image.LANCZOS)
    ic = with_shadow(ic)
    base.alpha_composite(ic, ((512 - ic.width) // 2, (512 - 360) // 2 - 4))
    if tag:
        badge(base, tag)
    base.save(os.path.join(OUT, name + ".png"))


def game_icon():
    """Oyun ikonu: pembe zemin, ortada kedi yüzü, altta fincan ve kutu, köşede yıldız."""
    size = 512
    bg = Image.new("RGBA", (size, size))
    px = bg.load()
    top, bot = (255, 214, 230), (206, 190, 240)
    for y in range(size):
        for x in range(size):
            t = (y / size) * 0.8 + (x / size) * 0.2
            px[x, y] = (*mix(top, bot, t), 255)
    d = ImageDraw.Draw(bg)
    for i in range(14):  # pati deseni
        x, y = (i * 97) % size, (i * 151) % size
        d.ellipse((x - 18, y - 14, x + 18, y + 14), fill=(255, 255, 255, 70))
    cat = with_shadow(Image.open(os.path.join(ICONS, "catface.png")).convert("RGBA").resize((330, 330), Image.LANCZOS))
    bg.alpha_composite(cat, (91, 40))
    cup = with_shadow(Image.open(os.path.join(ICONS, "drink_latte.png")).convert("RGBA").resize((170, 170), Image.LANCZOS))
    bg.alpha_composite(cup, (18, 318))
    box = with_shadow(Image.open(os.path.join(ICONS, "box_fancy.png")).convert("RGBA").resize((170, 170), Image.LANCZOS))
    bg.alpha_composite(box, (322, 318))
    star = with_shadow(Image.open(os.path.join(ICONS, "star.png")).convert("RGBA").resize((120, 120), Image.LANCZOS))
    bg.alpha_composite(star, (380, 20))
    d = ImageDraw.Draw(bg)
    d.rounded_rectangle((4, 4, size - 4, size - 4), 60, outline=C["plum"], width=10)
    bg.save(os.path.join(OUT, "game_icon.png"))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, (icon, color, tag) in ITEMS.items():
        make(name, icon, color, tag)
    game_icon()
    print("yayın görselleri:", OUT, len(ITEMS) + 1)
