"""Kedi aksesuarları (Blender, ekransız): 32 stil (Accessories.ITEMS style), kedi birim uzayında, tek tarz — yuvarlak,
tombul, pastel. Her stil kendi takma noktasına göre çizilir (orijin = takma noktası):
  head: kafanın tepesi · face: iki gözün ortası · neck: boyun halkasının ortası · back: sırtın tepesi.
Eksen (Blender): x sağ, +y ÖN (kedinin yüzü; Roblox'ta −Z), z yukarı. Nesne adı "ak_<stil>__<renk>"; "main" eşyanın
kendi rengi, "mainLight"/"mainDark" onun tonları, diğerleri sabit (AccessoryModels.PALETTE). Ayrıca müşteri fincanı
"prop_cup__<renk>" (orijin: tabanın ortası).

  /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python tools/blender/accessories.py -- build/accessories [sheet]
Çıktı: build/accessories/Aksesuar.obj + layout.json (stil → OBJ ofseti, takma noktası).
"""
import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import decor as D  # noqa: E402

PI = math.pi

# Önizleme için kedi vekilleri (dışa aktarılmaz): takma noktasına göre kafa/gövde elipsoidi
HEAD = (2.0, 1.64, 1.57)
TORSO = (1.69, 2.39, 1.61)
PROXY = {
    "head": [((0, 0, -0.69), HEAD)],
    "face": [((0, -0.741, 0.024), HEAD)],
    "neck": [((0, -0.76, -0.32), TORSO), ((0, 0.25, 0.75), HEAD)],
    "back": [((0, 0.05, -0.74), TORSO)],
}

STYLES = {}


def style(name, slot):
    def deco(fn):
        STYLES[name] = (fn, slot)
        return fn
    return deco


class Parts:
    def __init__(self):
        self.d = {}

    def add(self, key, *objs):
        for o in objs:
            if isinstance(o, (list, tuple)):
                self.add(key, *o)
            else:
                self.d.setdefault(key, []).append(o)


def ring_pts(R, z, n, y0=0.0, a0=0.0, sx=1.0, sy=1.0):
    return [(math.cos(a0 + i / n * 2 * PI) * R * sx, y0 + math.sin(a0 + i / n * 2 * PI) * R * sy, z) for i in range(n)]


def flat_mesh(name, outline, thick, loc=(0, 0, 0), rot=(0, 0, 0), bevel=0.02):
    """XZ düzleminde (ön +y) kapalı çokgen → kalınlıklı levha (kalp, yıldız, kanat)."""
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    vs = [bm.verts.new((x, 0, z)) for x, z in outline]
    f = bm.faces.new(vs)
    bmesh.ops.triangulate(bm, faces=[f])
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    o.location = loc
    o.rotation_euler = rot
    s = o.modifiers.new("kal", "SOLIDIFY")
    s.thickness = thick
    s.offset = 0
    if bevel > 0:
        b = o.modifiers.new("bev", "BEVEL")
        b.width = bevel
        b.segments = 2
        b.limit_method = "ANGLE"
    for p in me.polygons:
        p.use_smooth = True
    return o


def heart_outline(s, n=40):
    pts = []
    for i in range(n):
        t = i / n * 2 * PI
        x = 16 * math.sin(t) ** 3
        z = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        pts.append((x * s / 16, z * s / 16))
    return pts


def star_outline(r_out, r_in, n=5, a0=PI / 2):
    pts = []
    for i in range(n * 2):
        r = r_out if i % 2 == 0 else r_in
        a = a0 + i * PI / n
        pts.append((math.cos(a) * r, math.sin(a) * r))
    return pts


def ring_band(R, h, t, z, n=48, open_top=True):
    """İçi boş halka bant (taç, şapka bandı): yarıçap R, yükseklik h, kalınlık t."""
    bpy.ops.mesh.primitive_cylinder_add(vertices=n, radius=R, depth=h, location=(0, 0, z), end_fill_type="NOTHING")
    o = bpy.context.active_object
    s = o.modifiers.new("kal", "SOLIDIFY")
    s.thickness = t
    s.offset = 0
    return D._finish(o, 0)


def lens_ring(x, y, z, R, r):
    return D.torus(R, r, (x, y, z), rot=(PI / 2, 0, 0), seg=40, minor=10)


def lens_disc(x, y, z, R):
    return D.cyl(R, 0.03, (x, y, z), 40, 0, rot=(PI / 2, 0, 0))


EYE_X = 0.376
LENS_Y = 0.07  # gözün önünde


# ── kafa (orijin: kafanın tepesi; kafa merkezi z −0.69) ─────────────────────────────────────────────────
@style("beret", "head")
def beret(P):
    P.add("main", D.ball(0.5, (0.08, -0.05, 0.02), (1.0, 1.0, 0.26)))
    P.add("mainDark", D.torus(0.4, 0.045, (0.06, -0.05, -0.04), seg=36, minor=8))
    P.add("mainDark", D.cyl(0.05, 0.14, (0.1, -0.05, 0.17), 12, 0.02))
    for obj in P.d["main"] + P.d["mainDark"]:
        obj.rotation_euler = (0, math.radians(12), 0)


@style("crown_paper", "head")
def crown_paper(P):
    P.add("main", ring_band(0.36, 0.22, 0.04, 0.02))
    for i in range(5):
        a = i / 5 * 2 * PI + PI / 2
        x, y = math.cos(a) * 0.36, math.sin(a) * 0.36
        P.add("main", D.cyl(0.13, 0.26, (x, y, 0.25), 3, 0.0, r2=0.0, rot=(0, 0, a)))
        P.add(("pink", "mint", "sky")[i % 3], D.ball(0.06, (x * 1.02, y * 1.02, 0.39)))
    for i in range(10):
        a = i / 10 * 2 * PI
        P.add("white", D.ball(0.035, (math.cos(a) * 0.385, math.sin(a) * 0.385, 0.02), (1, 1, 1)))


@style("chef_hat", "head")
def chef_hat(P):
    P.add("cream", ring_band(0.31, 0.22, 0.05, 0.05))
    P.add("main", D.cyl(0.3, 0.32, (0, 0, 0.3), 32, 0.05))
    for dx, dy, dz, r in ((0, 0, 0.62, 0.36), (-0.24, 0.05, 0.54, 0.26), (0.24, 0.02, 0.55, 0.27),
                          (0.02, 0.24, 0.52, 0.25), (0, -0.24, 0.53, 0.25)):
        P.add("main", D.ball(r, (dx, dy, dz)))


@style("flower_crown", "head")
def flower_crown(P):
    P.add("leaf", D.torus(0.42, 0.03, (0, 0, -0.02), seg=40, minor=6))
    for i in range(9):
        a = i / 9 * 2 * PI
        cx, cy = math.cos(a) * 0.42, math.sin(a) * 0.42
        key = ("main", "white", "butter")[i % 3]
        for k in range(5):
            b = k / 5 * 2 * PI
            P.add(key, D.ball(0.055, (cx + math.cos(b) * 0.06, cy + math.sin(b) * 0.06, 0.02), (1, 1, 0.6), seg=10))
        P.add("butter" if key != "butter" else "pink", D.ball(0.04, (cx, cy, 0.05), seg=10))
        P.add("leaf", D.ball(0.05, (math.cos(a + 0.35) * 0.43, math.sin(a + 0.35) * 0.43, -0.02), (1.6, 0.8, 0.4), seg=10))


@style("witch_hat", "head")
def witch_hat(P):
    P.add("main", D.cyl(0.58, 0.05, (0, 0, 0.0), 48, 0.02))
    P.add("main", D.cyl(0.36, 0.34, (0, 0, 0.19), 36, 0.02, r2=0.26))
    P.add("main", D.cyl(0.26, 0.3, (0.03, -0.02, 0.5), 28, 0.02, r2=0.14))
    P.add("main", D.cyl(0.14, 0.28, (0.1, -0.06, 0.76), 20, 0.01, r2=0.02, rot=(0.25, 0.35, 0)))
    P.add("band", ring_band(0.35, 0.09, 0.03, 0.08))
    P.add("gold", flat_mesh("toka", star_outline(0.11, 0.05), 0.04, loc=(0, 0.37, 0.08)))


@style("top_hat", "head")
def top_hat(P):
    P.add("main", D.cyl(0.48, 0.05, (0, 0, 0.0), 48, 0.02))
    P.add("main", D.cyl(0.29, 0.58, (0, 0, 0.31), 40, 0.04))
    P.add("band", ring_band(0.3, 0.1, 0.03, 0.1))
    P.add("pink", D.ball(0.07, (0.24, 0.16, 0.12)), D.ball(0.05, (0.3, 0.1, 0.16)))


@style("halo", "head")
def halo(P):
    P.add("main", D.torus(0.36, 0.055, (0, -0.05, 0.32), seg=48, minor=10))
    for i in range(4):
        a = i / 4 * 2 * PI + PI / 4
        P.add("main", flat_mesh("isilti", star_outline(0.07, 0.025, 4), 0.02,
                                loc=(math.cos(a) * 0.46, -0.05 + math.sin(a) * 0.46, 0.38)))


@style("crown_royal", "head")
def crown_royal(P):
    P.add("main", ring_band(0.36, 0.2, 0.05, 0.02))
    P.add("main", D.torus(0.37, 0.035, (0, 0, -0.08), seg=48, minor=8))
    for i in range(6):
        a = i / 6 * 2 * PI + PI / 2
        x, y = math.cos(a) * 0.36, math.sin(a) * 0.36
        P.add("main", D.cyl(0.09, 0.22, (x, y, 0.22), 12, 0.0, r2=0.02))
        P.add("main", D.ball(0.055, (x, y, 0.35)))
        P.add("gem2" if i % 2 else "gem", D.ball(0.045, (x * 1.1, y * 1.1, 0.02), (1, 0.6, 1.2), seg=12))
    P.add("gem", D.ball(0.08, (0, 0.4, 0.03), (1, 0.6, 1.2), seg=16))


# ── yüz (orijin: gözlerin ortası; +y ön) ───────────────────────────────────────────────────────────────
def temples(P, key, y, z):
    for s in (-1, 1):
        P.add(key, D.tube([(s * 0.6, y, z), (s * 0.78, y - 0.2, z + 0.03), (s * 0.86, y - 0.55, z + 0.02)], 0.022))


@style("glasses_round", "face")
def glasses_round(P):
    for s in (-1, 1):
        P.add("main", lens_ring(s * EYE_X, LENS_Y, 0.02, 0.21, 0.03))
        P.add("glass", lens_disc(s * EYE_X, LENS_Y - 0.01, 0.02, 0.2))
    P.add("main", D.tube([(-0.17, LENS_Y, 0.06), (0, LENS_Y + 0.03, 0.1), (0.17, LENS_Y, 0.06)], 0.025))
    temples(P, "main", LENS_Y, 0.06)


@style("blush", "face")
def blush(P):
    for s in (-1, 1):
        P.add("main", flat_mesh("kalp", heart_outline(0.1), 0.03, loc=(s * (EYE_X + 0.13), 0.02, -0.21),
                                rot=(0, 0, -s * 0.35)))
        P.add("white", D.ball(0.025, (s * (EYE_X + 0.1), 0.045, -0.17), seg=8))


@style("star_glasses", "face")
def star_glasses(P):
    for s in (-1, 1):
        P.add("main", flat_mesh("yildiz", star_outline(0.3, 0.16), 0.05, loc=(s * EYE_X, LENS_Y, 0.03)))
        P.add("mainGlass", flat_mesh("cam", star_outline(0.22, 0.11), 0.02, loc=(s * EYE_X, LENS_Y + 0.03, 0.03)))
    P.add("main", D.tube([(-0.15, LENS_Y, 0.08), (0, LENS_Y + 0.02, 0.1), (0.15, LENS_Y, 0.08)], 0.025))
    temples(P, "main", LENS_Y, 0.05)


@style("monocle", "face")
def monocle(P):
    P.add("main", lens_ring(EYE_X, LENS_Y, 0.02, 0.22, 0.035))
    P.add("glass", lens_disc(EYE_X, LENS_Y - 0.01, 0.02, 0.21))
    pts = [(EYE_X + 0.2, LENS_Y, -0.1), (EYE_X + 0.3, LENS_Y - 0.05, -0.35), (EYE_X + 0.22, LENS_Y - 0.12, -0.6)]
    P.add("main", D.tube(pts, 0.015))
    P.add("main", D.ball(0.04, pts[-1]))


@style("heart_glasses", "face")
def heart_glasses(P):
    for s in (-1, 1):
        P.add("main", flat_mesh("kalp", heart_outline(0.27), 0.05, loc=(s * EYE_X, LENS_Y, 0.02)))
        P.add("mainGlass", flat_mesh("cam", heart_outline(0.2), 0.02, loc=(s * EYE_X, LENS_Y + 0.03, 0.03)))
    P.add("main", D.tube([(-0.14, LENS_Y, 0.08), (0, LENS_Y + 0.02, 0.1), (0.14, LENS_Y, 0.08)], 0.025))
    temples(P, "main", LENS_Y, 0.06)


@style("mask", "face")
def mask(P):
    for s in (-1, 1):
        o = D.torus(0.2, 0.09, (s * EYE_X, LENS_Y - 0.02, 0.03), rot=(PI / 2, 0, 0), seg=36, minor=10)
        o.scale = (1.25, 0.9, 1.0)
        P.add("main", o)
        P.add("main", D.ball(0.12, (s * (EYE_X + 0.3), LENS_Y - 0.08, 0.12), (1.3, 0.5, 0.8), seg=14))
    P.add("main", D.ball(0.12, (0, LENS_Y + 0.02, 0.05), (1.3, 0.5, 0.8), seg=14))
    P.add("gold", D.tube([(-0.62, LENS_Y - 0.1, 0.25), (0, LENS_Y + 0.02, 0.26), (0.62, LENS_Y - 0.1, 0.25)], 0.02))
    for k, (dx, h) in enumerate(((0.62, 0.55), (0.7, 0.45))):
        P.add("feather", D.ball(0.07, (dx, LENS_Y - 0.12, 0.3 + h / 2), (0.9, 0.4, h / 0.14), seg=12))
    P.add("gem", D.ball(0.05, (0, LENS_Y + 0.08, 0.1), seg=12))


@style("visor", "face")
def visor(P):
    me = bpy.data.meshes.new("vizor")
    bm = bmesh.new()
    R, n, a0, a1 = 0.95, 16, math.radians(35), math.radians(145)
    rows = []
    for i in range(n + 1):
        a = a0 + (a1 - a0) * i / n
        x, y = math.cos(a) * R, math.sin(a) * R - 0.85
        rows.append((bm.verts.new((x, y, -0.09)), bm.verts.new((x, y, 0.13))))
    for i in range(n):
        bm.faces.new((rows[i][0], rows[i + 1][0], rows[i + 1][1], rows[i][1]))
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("vizor", me)
    bpy.context.collection.objects.link(o)
    s = o.modifiers.new("kal", "SOLIDIFY")
    s.thickness = 0.05
    b = o.modifiers.new("bev", "BEVEL")
    b.width = 0.02
    b.segments = 2
    for p in me.polygons:
        p.use_smooth = True
    P.add("main", o)
    for s in (-1, 1):
        P.add("silver", D.cyl(0.07, 0.08, (s * 0.8, -0.2, 0.02), 16, 0.02, rot=(0, PI / 2, 0)))


@style("eyepatch_galaxy", "face")
def eyepatch_galaxy(P):
    P.add("main", D.ball(0.19, (-EYE_X, LENS_Y - 0.03, 0.02), (1.0, 0.25, 0.95), seg=20))
    P.add("star", flat_mesh("yildiz", star_outline(0.06, 0.025), 0.02, loc=(-EYE_X + 0.05, LENS_Y + 0.02, 0.07)))
    P.add("star", D.ball(0.02, (-EYE_X - 0.07, LENS_Y + 0.02, -0.04), seg=8))
    pts = [(-EYE_X - 0.18, LENS_Y - 0.05, 0.1), (-0.8, -0.3, 0.28), (-0.6, -0.8, 0.5), (0, -1.1, 0.62),
           (0.6, -0.8, 0.5), (0.85, -0.25, 0.3), (EYE_X + 0.3, LENS_Y - 0.1, 0.22)]
    P.add("dark", D.tube(pts, 0.025))


# ── boyun (orijin: tasma halkasının ortası; halka yarıçapı 0.46, +y ön) ────────────────────────────────
NR = 0.46


@style("bell_collar", "neck")
def bell_collar(P):
    P.add("main", D.torus(NR, 0.075, (0, 0, 0), seg=48, minor=10))
    P.add("gold", D.ball(0.12, (0, NR + 0.08, -0.12)))
    P.add("gold", D.torus(0.05, 0.015, (0, NR + 0.06, -0.01), rot=(0, PI / 2, 0), seg=16, minor=6))
    P.add("dark", D.box(0.02, 0.04, 0.1, (0, NR + 0.19, -0.16), 0.005))


@style("bandana", "neck")
def bandana(P):
    P.add("main", D.torus(NR, 0.07, (0, 0, 0), seg=48, minor=10))
    tri = [(-0.26, 0.02), (0.26, 0.02), (0.0, -0.36)]
    o = flat_mesh("ucgen", tri, 0.06, loc=(0, NR + 0.06, -0.02), rot=(-0.25, 0, 0), bevel=0.03)
    P.add("main", o)
    for dx, dz in ((-0.1, -0.06), (0.1, -0.08), (0, -0.2), (-0.02, 0.0)):
        P.add("white", D.ball(0.035, (dx, NR + 0.11 - dz * 0.25, -0.02 + dz), (1, 0.4, 1), seg=10))
    P.add("main", D.ball(0.07, (0.12, NR + 0.02, 0.02)))


@style("bow_tie", "neck")
def bow_tie(P):
    y = NR + 0.06
    for s in (-1, 1):
        P.add("main", D.cyl(0.14, 0.22, (s * 0.12, y, -0.05), 20, 0.03, r2=0.05, rot=(0, -s * PI / 2, 0)))
    P.add("mainLight", D.ball(0.07, (0, y + 0.02, -0.05), (1, 0.8, 1.1)))
    P.add("main", D.torus(NR, 0.03, (0, 0, 0), seg=48, minor=6))


@style("scarf", "neck")
def scarf(P):
    for i in range(3):
        P.add("main" if i % 2 == 0 else "mainLight", D.torus(NR, 0.1, (0, 0, 0.06 - i * 0.07), seg=40, minor=10))
    o = D.box(0.24, 0.1, 0.5, (0.28, NR - 0.02, -0.3), 0.04, rot=(0.25, 0, -0.2))
    P.add("main", o)
    P.add("mainLight", D.box(0.25, 0.11, 0.07, (0.33, NR + 0.03, -0.46), 0.03, rot=(0.25, 0, -0.2)))
    for k in range(4):
        P.add("main", D.cyl(0.02, 0.1, (0.24 + k * 0.05, NR + 0.06, -0.57 + k * 0.012), 6, 0))


@style("pearls", "neck")
def pearls(P):
    for i in range(18):
        a = i / 18 * 2 * PI
        P.add("main", D.ball(0.06, (math.cos(a) * 0.47, math.sin(a) * 0.47, 0), seg=12))
    P.add("main", D.ball(0.09, (0, 0.52, -0.1), seg=14))


@style("pendant_clover", "neck")
def pendant_clover(P):
    P.add("gold", D.torus(NR, 0.022, (0, 0, 0), seg=48, minor=6))
    y = NR + 0.08
    for k in range(4):
        a = k / 4 * 2 * PI + PI / 4
        P.add("main", flat_mesh("yaprak", heart_outline(0.06), 0.03, loc=(math.cos(a) * 0.06, y, -0.18 + math.sin(a) * 0.06),
                                rot=(0, a - PI / 2, 0)))
    P.add("gold", D.ball(0.025, (0, y + 0.02, -0.18), seg=8))
    P.add("gold", D.tube([(0, NR, 0), (0, y, -0.1)], 0.012))


@style("chain_gold", "neck")
def chain_gold(P):
    n = 16
    for i in range(n):
        a = i / n * 2 * PI
        P.add("main", D.torus(0.07, 0.022, (math.cos(a) * 0.48, math.sin(a) * 0.48, 0),
                              rot=(PI / 2 if i % 2 else 0, 0, a + PI / 2), seg=16, minor=6))
    P.add("main", D.ball(0.1, (0, 0.55, -0.14), (1, 0.5, 1)))
    P.add("gem", D.ball(0.05, (0, 0.6, -0.14), seg=10))


@style("ruff_rainbow", "neck")
def ruff_rainbow(P):
    keys = ("r1", "r2", "r3", "r4", "main")
    for i in range(14):
        a = i / 14 * 2 * PI
        P.add(keys[i % 5], D.ball(0.16, (math.cos(a) * 0.5, math.sin(a) * 0.5, 0), (1.0, 0.7, 0.8), seg=14))
    for i in range(14):
        a = (i + 0.5) / 14 * 2 * PI
        P.add("white", D.ball(0.09, (math.cos(a) * 0.52, math.sin(a) * 0.52, 0.05), (1, 0.7, 0.8), seg=10))


# ── sırt (orijin: sırtın tepesi; +y ön, kanatlar yana ve yukarı) ─────────────────────────────────────────
def wing_outline(w, h, lobes=1):
    """Kanat yaprağı: kökten dışa yuvarlak uç (x dışa, z yukarı)."""
    pts = []
    n = 24
    for i in range(n + 1):
        t = i / n * PI
        x = math.sin(t) * w
        z = math.cos(t) * h * 0.5 + h * 0.2 * math.sin(t * 2) * lobes
        pts.append((x, z))
    return pts


def wing(P, key, s, outline, thick, y, z, yaw, roll, bevel=0.02):
    o = flat_mesh("kanat", [(s * x, z2) for x, z2 in outline], thick, loc=(s * 0.12, y, z),
                  rot=(0, -s * roll, -s * yaw), bevel=bevel)
    P.add(key, o)
    return o


@style("backpack", "back")
def backpack(P):
    P.add("main", D.box(0.7, 0.55, 0.52, (0, -0.1, 0.24), 0.14))
    P.add("mainLight", D.box(0.72, 0.4, 0.2, (0, -0.02, 0.45), 0.08, rot=(0.25, 0, 0)))
    P.add("mainLight", D.box(0.42, 0.12, 0.22, (0, -0.4, 0.18), 0.05))
    P.add("gold", D.ball(0.04, (0, -0.47, 0.22)))
    for s in (-1, 1):
        P.add("mainDark", D.tube([(s * 0.25, 0.1, 0.35), (s * 0.35, 0.45, 0.05), (s * 0.3, 0.55, -0.3)], 0.04))
    P.add("white", D.wedge_ear(-0.18, -0.38, 0.47, 0.15, 0.05), D.wedge_ear(0.18, -0.38, 0.47, 0.15, 0.05))


@style("wings_bee", "back")
def wings_bee(P):
    for s in (-1, 1):
        wing(P, "wing", s, wing_outline(0.62, 0.44), 0.03, 0.02, 0.28, 0.35, 0.45)
        wing(P, "wing", s, wing_outline(0.42, 0.3), 0.03, -0.02, 0.1, 0.35, -0.2)
        P.add("main", D.tube([(s * 0.14, 0.02, 0.28), (s * 0.55, -0.1, 0.58)], 0.012))


@style("cape", "back")
def cape(P):
    me = bpy.data.meshes.new("pelerin")
    bm = bmesh.new()
    rows = []
    nx, nz = 10, 8
    for j in range(nz + 1):
        v = j / nz
        row = []
        for i in range(nx + 1):
            u = i / nx - 0.5
            w = 0.5 + 0.45 * v
            x = u * 2 * w
            y = 0.25 - v * 0.9 - 0.1 * math.cos(u * PI) ** 2 * v
            z = 0.12 - v * 0.35 + 0.05 * math.sin(u * PI * 3) * v
            row.append(bm.verts.new((x, y, z)))
        rows.append(row)
    for j in range(nz):
        for i in range(nx):
            bm.faces.new((rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i]))
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("pelerin", me)
    bpy.context.collection.objects.link(o)
    s = o.modifiers.new("kal", "SOLIDIFY")
    s.thickness = 0.04
    sub = o.modifiers.new("yum", "SUBSURF")
    sub.levels = 1
    for p in me.polygons:
        p.use_smooth = True
    P.add("main", o)
    P.add("gold", D.ball(0.08, (-0.42, 0.3, 0.12), (1, 0.6, 1)), D.ball(0.08, (0.42, 0.3, 0.12), (1, 0.6, 1)))


@style("wings_butterfly", "back")
def wings_butterfly(P):
    for s in (-1, 1):
        wing(P, "main", s, wing_outline(0.78, 0.7, 1), 0.035, 0.0, 0.4, 0.35, 0.5)
        wing(P, "mainLight", s, wing_outline(0.55, 0.46), 0.035, -0.02, 0.08, 0.35, -0.25)
        for k, (dx, dz) in enumerate(((0.38, 0.5), (0.28, 0.32))):
            P.add("white", D.ball(0.06, (s * (0.12 + dx * 0.85), 0.03 - dx * 0.35, dz), (1, 0.4, 1), seg=10))


@style("wings_bat", "back")
def wings_bat(P):
    for s in (-1, 1):
        pts = [(0, 0.08), (0.2, 0.26), (0.46, 0.3), (0.7, 0.18), (0.66, 0.0), (0.54, 0.06), (0.46, -0.08),
               (0.34, -0.02), (0.24, -0.14), (0.12, -0.04), (0, -0.08)]
        wing(P, "main", s, [(x * 1.3, z * 1.3) for x, z in pts], 0.04, 0.0, 0.26, 0.3, 0.3)
        P.add("mainLight", D.tube([(s * 0.16, 0.0, 0.36), (s * 0.52, -0.12, 0.62), (s * 0.86, -0.24, 0.52)], 0.02))


@style("jetpack", "back")
def jetpack(P):
    for s in (-1, 1):
        x = s * 0.2
        P.add("main", D.cyl(0.14, 0.5, (x, -0.12, 0.22), 24, 0.05))
        P.add("main", D.ball(0.14, (x, -0.12, 0.47)))
        P.add("mainDark", D.cyl(0.1, 0.12, (x, -0.12, -0.08), 20, 0.02, r2=0.13))
        P.add("flame", D.cyl(0.09, 0.26, (x, -0.12, -0.27), 16, 0, r2=0.0, rot=(PI, 0, 0)))
        P.add("flameCore", D.cyl(0.05, 0.16, (x, -0.12, -0.22), 12, 0, r2=0.0, rot=(PI, 0, 0)))
        P.add("mainDark", D.torus(0.145, 0.02, (x, -0.12, 0.3), seg=24, minor=6))
    P.add("pink", D.box(0.12, 0.08, 0.3, (0, -0.1, 0.25), 0.03))
    P.add("red", D.ball(0.04, (0, -0.2, 0.38)))


def feathers(P, key, s, n, length, y, z, spread, tilt, width=0.09):
    for k in range(n):
        a = math.radians(tilt + k * spread)
        L = length * (1 - k * 0.1)
        cx, cz = math.cos(a) * L * 0.55, math.sin(a) * L * 0.55
        o = D.ball(width, (s * (0.15 + cx), y - 0.02 * k, z + cz), (L / width / 2, 0.35, 1.0), seg=12)
        o.rotation_euler = (0, -s * a, 0)
        P.add(key, o)


@style("wings_angel", "back")
def wings_angel(P):
    for s in (-1, 1):
        feathers(P, "main", s, 6, 1.15, 0.0, 0.36, 13, 8, 0.13)
        feathers(P, "mainLight", s, 5, 0.72, 0.03, 0.26, 15, -10, 0.1)


@style("wings_phoenix", "back")
def wings_phoenix(P):
    for s in (-1, 1):
        feathers(P, "main", s, 7, 1.3, 0.0, 0.36, 11, 4, 0.12)
        feathers(P, "flameCore", s, 5, 0.75, 0.04, 0.28, 14, -8, 0.09)
    P.add("flame", D.ball(0.08, (0, -0.05, 0.4), (1, 1, 1.6)))


# müşteri fincanı (orijin: taban ortası)
@style("prop_cup", "prop")
def prop_cup(P):
    P.add("cup", D.cyl(0.2, 0.32, (0, 0, 0.16), 28, 0.04, r2=0.24))
    P.add("coffee", D.cyl(0.21, 0.02, (0, 0, 0.29), 28, 0))
    P.add("cup", D.torus(0.08, 0.025, (0.25, 0, 0.17), rot=(PI / 2, 0, 0), seg=16, minor=6))
    P.add("cupEar", D.wedge_ear(-0.1, 0, 0.3, 0.12, 0.04), D.wedge_ear(0.1, 0, 0.3, 0.12, 0.04))
    P.add("white", D.cyl(0.02, 0.01, (0, 0, 0.302), 12, 0))


PALETTE = {
    "white": (255, 255, 255), "cream": (255, 248, 236), "pink": (255, 176, 196), "mint": (176, 226, 200),
    "sky": (186, 222, 250), "butter": (255, 226, 150), "leaf": (150, 210, 130), "gold": (255, 205, 90),
    "silver": (225, 228, 235), "glass": (220, 240, 255), "band": (255, 130, 170), "gem": (255, 90, 150),
    "gem2": (120, 200, 255), "dark": (60, 44, 70), "feather": (255, 250, 240), "star": (255, 240, 160),
    "wing": (255, 250, 220), "flame": (255, 150, 60), "flameCore": (255, 236, 130), "red": (255, 90, 110),
    "r1": (255, 150, 180), "r2": (255, 220, 130), "r3": (160, 235, 180), "r4": (150, 200, 255),
    "cup": (255, 214, 226), "coffee": (150, 100, 70), "cupEar": (255, 176, 196),
    "main": (240, 120, 160), "mainLight": (250, 180, 205), "mainDark": (190, 80, 120), "mainGlass": (250, 190, 210),
}


def build(out_dir, only=None, proxies=False):
    D.reset()
    layout = {}
    col = 0
    for name, (fn, slot) in STYLES.items():
        if only and name not in only:
            continue
        P = Parts()
        fn(P)
        gx = (col % 8) * 4.0
        gz = (col // 8) * 4.0
        col += 1
        prefix = "prop_cup" if name == "prop_cup" else "ak_" + name
        layout[name] = {"slot": slot, "blender": [gx, 0, gz], "obj": [gx, gz, 0]}
        if proxies and slot in PROXY:
            for (c, size) in PROXY[slot]:
                o = D.ball(0.5, (c[0] + gx, c[1], c[2] + gz), size, seg=24)
                o.name = f"proxy_{name}"
        for key, objs in P.d.items():
            for o in objs:
                bpy.context.view_layer.objects.active = o
                for m in list(o.modifiers):
                    bpy.ops.object.modifier_apply(modifier=m.name)
            bpy.ops.object.select_all(action="DESELECT")
            for o in objs:
                o.select_set(True)
            bpy.context.view_layer.objects.active = objs[0]
            bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
            if len(objs) > 1:
                bpy.ops.object.join()
            j = bpy.context.active_object
            j.name = f"{prefix}__{key}"
            j.data.name = j.name
            j.location = (j.location[0] + gx, j.location[1], j.location[2] + gz)
    bpy.ops.object.select_all(action="DESELECT")
    for o in bpy.context.scene.objects:
        if o.type == "MESH" and not o.name.startswith("proxy_"):
            o.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    out = os.path.join(out_dir, "Aksesuar.obj")
    bpy.ops.wm.obj_export(filepath=out, export_selected_objects=True, export_materials=False, export_uv=False,
                          export_normals=False, forward_axis="NEGATIVE_Z", up_axis="Y", apply_modifiers=True,
                          export_triangulated_mesh=True)
    json.dump(layout, open(os.path.join(out_dir, "layout.json"), "w"), indent=1)
    tris = sum(len(o.data.polygons) for o in bpy.context.scene.objects
               if o.type == "MESH" and not o.name.startswith("proxy_"))
    print("AKSESUAR", out, len(layout), "stil", tris, "üçgen")


def sheet(out_dir):
    prev = os.path.join(out_dir, "onizleme")
    os.makedirs(prev, exist_ok=True)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.view_settings.view_transform = "Standard"
    sh = sc.display.shading
    sh.light = "STUDIO"
    sh.color_type = "OBJECT"
    sh.show_cavity = True
    sh.show_object_outline = True
    sc.render.resolution_x = sc.render.resolution_y = 300
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    sc.collection.objects.link(cam)
    sc.camera = cam
    groups = {}
    for o in sc.objects:
        if o.type != "MESH":
            continue
        if o.name.startswith("proxy_"):
            o.color = (0.93, 0.9, 0.88, 1)
            groups.setdefault(o.name[6:].split(".")[0], []).append(o)
            continue
        key = o.name.split("__")[-1]
        c = PALETTE.get(key, (200, 200, 200))
        o.color = (c[0] / 255, c[1] / 255, c[2] / 255, 1)
        name = o.name.split("__")[0]
        name = name[3:] if name.startswith("ak_") else name
        groups.setdefault(name, []).append(o)
    for name, objs in groups.items():
        lo = Vector((1e9, 1e9, 1e9))
        hi = -lo
        for o in objs:
            for c in o.bound_box:
                w = o.matrix_world @ Vector(c)
                lo = Vector((min(lo[i], w[i]) for i in range(3)))
                hi = Vector((max(hi[i], w[i]) for i in range(3)))
        for o in sc.objects:
            if o.type == "MESH":
                o.hide_render = o not in objs
        center = (lo + hi) / 2
        radius = (hi - lo).length / 2
        cam.data.ortho_scale = radius * 2.1
        d = Vector((0.5, 1.0, 0.45)).normalized()  # önden (ön +y)
        cam.location = center + d * (radius * 4 + 5)
        cam.rotation_euler = (center - cam.location).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(prev, name + ".png")
        bpy.ops.render.render(write_still=True)
    print("SAYFA", prev, len(groups))


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out_dir = os.path.abspath(argv[0] if argv else "build/accessories")
    os.makedirs(out_dir, exist_ok=True)
    if len(argv) > 1 and argv[1] == "sheet":
        build(out_dir, argv[2:] or None, proxies=True)
        sheet(out_dir)
    else:
        build(out_dir, argv[1:] or None)
