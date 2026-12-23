"""Bake repeating stud tiles and a proof sheet. Requires Pillow."""
from pathlib import Path
import math
import sys
from PIL import Image, ImageColor, ImageDraw, ImageFont

# Albedo, second tone, stud half-width, corner radius, bevel height.
TILES = {
    "grass":        ("#6CCB4A", "#72CE4E", 45, 13, 5),
    "base_floor":   ("#F3CB88", "#F7D191", 48, 10, 4),
    "walkway":      ("#C9A06A", "#CDA570", 47, 12, 4),
    "pebble_shore": ("#E5C78D", "#EBD099", 44, 24, 6),
    "moss":         ("#3F6B4A", "#44724E", 46, 19, 6),
    "snow":         ("#E8F1F8", "#E2ECF6", 46, 16, 4),
    "bed_shallows": ("#74CABA", "#7CD0BF", 43, 23, 5),
    "bed_deep":     ("#245079", "#28567F", 45, 17, 6),
}
CELL = 128
SIZE = 1024


def clamp(v):
    return min(1.0, max(0.0, v))


def smooth(v):
    t = clamp(v)
    return t*t*(3 - 2*t)


def distance(x, y, w, r):
    a, b = abs(x)-w+r, abs(y)-w+r
    return math.hypot(max(a, 0), max(b, 0)) + min(max(a, b), 0) - r


def bake(spec):
    first, second, w, r, height = spec
    tones = [ImageColor.getrgb(c) for c in (first, second)]
    average = tuple((a+b)/2 for a,b in zip(*tones))
    buffers = [[], [], []]

    def surface(x, y):
        return height * smooth((4 - distance(x, y, w, r)) / 9)

    for j in range(CELL):
        y = j + .5 - CELL/2
        for i in range(CELL):
            x = i + .5 - CELL/2
            dx = (surface(x+1, y) - surface(x-1, y)) / 2
            dy = (surface(x, y+1) - surface(x, y-1)) / 2
            length = math.sqrt(1 + dx*dx + dy*dy)
            buffers[2].append(tuple(round(127.5*(1 + v/length)) for v in (-dx, dy, 1)))
            d = distance(x, y, w, r)
            rim = smooth((4-d)/9)
            occlusion = .09 * (1-smooth(abs(d-3)/7))
            shadow = .13 * (1-rim) * smooth((7-distance(x-2, y-4, w, r))/10)
            light_dir = (.48*dx + .88*dy) / length
            shade = .982 + rim*(.055 - .025*y/w) + .34*light_dir - occlusion - shadow
            checker = smooth((CELL/2 - .5 - max(abs(x),abs(y))) / 3)
            for dest, rgb in zip(buffers, tones):
                tint = [a+(b-a)*checker for a,b in zip(average,rgb)]
                dest.append(tuple(round(min(255, c*shade + 33*max(light_dir, 0))) for c in tint))

    cells = []
    for buf in buffers:
        cell = Image.new("RGB", (CELL, CELL))
        cell.putdata(buf)
        cells.append(cell)
    color, normal = (Image.new("RGB", (SIZE, SIZE)) for _ in range(2))
    for y in range(0, SIZE, CELL):
        for x in range(0, SIZE, CELL):
            color.paste(cells[((x+y)//CELL) % 2], (x, y))
            normal.paste(cells[2], (x, y))
    return color, normal


def generate(folder):
    folder.mkdir(parents=True, exist_ok=True)
    sheet = Image.new("RGB", (2200, 1440), "#112B39")
    draw = ImageDraw.Draw(sheet)
    def label(x, y, text, size, color="#F9F4DF", anchor="lm"):
        draw.text((x, y), text, font=ImageFont.load_default(size), fill=color, anchor=anchor)
    label(52, 73, "SKIP AND SUMMON   /   Stud surfaces", 51)
    label(2148, 77, "1024 x 1024     /     ALBEDO + NORMAL", 25, "#92E4D0", "rm")
    for index, (key, spec) in enumerate(TILES.items()):
        color, normal = bake(spec)
        color.save(folder / f"{key}_albedo.png")
        normal.save(folder / f"{key}_normal.png")
        x, y = 52 + (index % 4)*528, 148 + (index//4)*638
        sheet.paste(color.resize((512, 512), Image.Resampling.LANCZOS), (x, y))
        sheet.paste(normal.crop((0, 0, 1024, 256)).resize((512, 128), Image.Resampling.LANCZOS), (x, y+384))
        draw.line((x, y+384, x+511, y+384), "#112B39", 4)
        label(x, y+552, key.replace("_", " ").title(), 33)
        label(x+510, y+552, spec[0], 24, "#92E4D0", "rm")
    sheet.save(folder / "contact_sheet.png")


if __name__ == "__main__":
    generate(Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).with_name("textures"))
