"""Harita eşyaları (Blender, ekransız): lunapark ve bahçe süsleri, liderlik tablosu, bulut denizi, kule korkuluğu.
decor.py ile aynı tarz ve hat: nesne adı "<eşya>__<renk anahtarı>", önü −Y (OBJ'de +Z), taban ortası orijinde;
Roblox'ta `assemble.py dekor KediKafe_Cila` → HaritaKit.BL_<eşya>, renkler PALETTE_EXTRA + decor.PALETTE'ten.
Kule korkuluğu (tower_rail_*) dünya konumunda çizilir; taban ortası `props.json`'a yazılır, CatTreeMap oraya koyar.

  /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python tools/blender/mapprops.py -- build/mapprops [önizleme.png]
"""
import json
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import decor as D  # noqa: E402

PI = math.pi

PALETTE_EXTRA = {
    "canopyPink": (255, 170, 205), "canopyMint": (170, 232, 205), "canopyLav": (205, 185, 245),
    "trunk": (214, 166, 128), "bloom": (255, 250, 245), "bloomPink": (255, 120, 170),
    "lolliA": (255, 140, 185), "lolliB": (255, 255, 255), "lolliC": (150, 225, 205),
    "bush": (150, 214, 165), "bushPink": (255, 190, 215), "flowerPink": (255, 140, 180),
    "flowerButter": (255, 226, 120), "flowerLav": (200, 170, 245), "flowerWhite": (255, 255, 255),
    "yarnPink": (255, 150, 190), "yarnDark": (230, 105, 155), "needle": (255, 226, 150),
    "giftA": (255, 170, 200), "giftB": (160, 225, 200), "giftC": (255, 226, 140), "ribbon": (255, 255, 255),
    "capPink": (255, 140, 180), "stem": (255, 244, 228), "dot": (255, 255, 255),
    "stone": (236, 230, 246), "stoneDark": (208, 198, 232), "water": (150, 210, 255),
    "archWhite": (232, 214, 250), "lampPole": (140, 100, 150), "lampGlow": (255, 236, 190),
    "envA": (255, 160, 200), "envB": (255, 248, 236), "basket": (214, 166, 128), "ropeW": (255, 250, 240),
    "awningA": (255, 150, 190), "awningB": (255, 255, 255), "wafer": (236, 186, 120), "scoopA": (255, 170, 200),
    "scoopB": (170, 232, 205), "cherry": (240, 70, 100), "fence": (255, 255, 252), "fenceRail": (255, 196, 214),
    "rock": (214, 206, 232), "statue": (246, 240, 252), "statueGold": (255, 205, 90),
    "carFloor": (255, 248, 236), "carRim": (255, 150, 190), "carPole": (255, 205, 90), "carTopA": (255, 150, 196),
    "carTopB": (255, 250, 240), "carCeil": (210, 190, 245), "bulb": (255, 240, 190),
    "catPink": (255, 190, 215), "catMint": (175, 230, 210), "catButter": (255, 226, 150), "catLav": (210, 190, 245),
    "saddle": (255, 110, 150),
    "lbFrame": (92, 58, 82), "lbBorder": (255, 176, 200), "screen": (255, 250, 242), "titlePlate": (255, 214, 120),
    "cloud": (255, 255, 255), "railTop": (255, 176, 200), "railPost": (255, 255, 255), "railBall": (255, 150, 190),
    "soilDark": (140, 105, 85),
}

D.PALETTE.update(PALETTE_EXTRA)
item = D.item
box, cyl, ball, torus, tube, wedge_ear = D.box, D.cyl, D.ball, D.torus, D.tube, D.wedge_ear
PROPS = {}  # eşya → ek bilgi (props.json)


# ── yardımcılar ──────────────────────────────────────────────────────────────────────────────────────────

def blob(elems, res=0.4, decimate=0.3):
    """Metaball kümesi: elems = [(merkez, yarıçap, (sx, sy, sz))]. Yumuşak bulut/ağaç tacı."""
    mb = bpy.data.metaballs.new("mb")
    mb.resolution = res
    mb.render_resolution = res
    mb.threshold = 0.6
    for co, r, sc in elems:
        el = mb.elements.new(type="ELLIPSOID")
        el.co = co
        el.radius = r / 0.67
        el.size_x, el.size_y, el.size_z = sc
        el.stiffness = 2.0
    o = bpy.data.objects.new("mbo", mb)
    bpy.context.collection.objects.link(o)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.convert(target="MESH")
    m = bpy.context.active_object
    for p in m.data.polygons:
        p.use_smooth = True
    if decimate < 1:
        dec = m.modifiers.new("dec", "DECIMATE")
        dec.ratio = decimate
        bpy.ops.object.modifier_apply(modifier="dec")
    return m


def ring_tube(points, r, sides=8, name="boru"):
    """Çokgen boru (kıvrımlar keskin, köşe sayısı az): uzun korkuluk için Bezier yerine."""
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    rings = []
    pts = [Vector(p) for p in points]
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        up = Vector((0, 0, 1)) if abs(d.z) < 0.95 else Vector((1, 0, 0))
        a = d.cross(up).normalized()
        b = d.cross(a).normalized()
        rings.append([bm.verts.new(p + (a * math.cos(t) + b * math.sin(t)) * r)
                      for t in [k / sides * 2 * PI for k in range(sides)]])
    for i in range(len(rings) - 1):
        for k in range(sides):
            k2 = (k + 1) % sides
            bm.faces.new((rings[i][k], rings[i][k2], rings[i + 1][k2], rings[i + 1][k]))
    bm.faces.new(rings[0])
    bm.faces.new(list(reversed(rings[-1])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    for p in me.polygons:
        p.use_smooth = True
    return o


def sector_cone(r0, r1, z0, h, n, keys, sub=3, bulge=0.0):
    """Dilimli huni/çatı: n dilim, dilimler sırayla keys renklerinde (ayrı nesneler)."""
    objs = {k: bmesh.new() for k in keys}
    rings = 4
    for s in range(n):
        bm = objs[keys[s % len(keys)]]
        grid = []
        for j in range(rings + 1):
            t = j / rings
            r = r0 + (r1 - r0) * t
            z = z0 + h * t + bulge * math.sin(PI * t)
            row = []
            for i in range(sub + 1):
                a = (s + i / sub) / n * 2 * PI
                row.append(bm.verts.new((math.cos(a) * r, math.sin(a) * r, z)))
            grid.append(row)
        for j in range(rings):
            for i in range(sub):
                bm.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
    out = []
    for k, bm in objs.items():
        me = bpy.data.meshes.new("dilim")
        bm.to_mesh(me)
        bm.free()
        o = bpy.data.objects.new("dilim", me)
        bpy.context.collection.objects.link(o)
        sm = o.modifiers.new("kal", "SOLIDIFY")
        sm.thickness = 0.25
        for p in me.polygons:
            p.use_smooth = True
        out.append((k, o))
    return out


def little_cat(P, x, y, z, key, face_yaw=0.0, s=1.0):
    """Atlıkarınca kedisi: tombul gövde, iri baş, kulaklar, kuyruk, eyer; yüzü face_yaw yönünde (0 = −Y)."""
    ca, sa = math.cos(face_yaw), math.sin(face_yaw)

    def at(lx, ly, lz):
        return (x + (lx * ca - ly * sa) * s, y + (lx * sa + ly * ca) * s, z + lz * s)
    body = ball(1.0 * s, at(0, 0.3, 0), (0.85, 1.25, 0.8), seg=20)
    body.rotation_euler = (0, 0, face_yaw)
    P.add(key, body)
    P.add(key, ball(0.95 * s, at(0, -1.25, 0.75), seg=20))
    for sx in (-1, 1):
        e = wedge_ear(0, 0, 0, 0.7 * s, 0.25 * s, -0.1 * sx)
        e.rotation_euler = (0, 0, face_yaw)
        e.location = at(sx * 0.5, -1.2, 1.45)
        P.add(key, e)
        P.add("black", ball(0.16 * s, at(sx * 0.36, -2.08, 0.85), (1, 0.5, 1.25), seg=10))
        P.add("white", ball(0.06 * s, at(sx * 0.33, -2.16, 0.95), (1, 0.5, 1), seg=8))
        P.add("pink", ball(0.14 * s, at(sx * 0.62, -1.98, 0.5), (1.1, 0.4, 0.7), seg=8))
        for ly in (-0.45, 1.0):
            P.add(key, ball(0.32 * s, at(sx * 0.55, ly, -0.7), (1, 1.1, 0.8), seg=10))
    P.add("saddle", ball(0.7 * s, at(0, 0.3, 0.65), (1.1, 1.3, 0.35), seg=14))
    P.add(key, tube([at(0, 1.4, 0.2), at(0, 1.9, 0.9), at(0, 1.7, 1.5)], 0.18 * s))


def flower_ball(P, x, y, z, key, r=0.5):
    P.add(key, ball(r, (x, y, z), seg=10))
    P.add("butter" if key != "flowerButter" else "white", ball(r * 0.35, (x, y - r * 0.8, z), (1, 0.4, 1), seg=8))


# ── lunapark: atlıkarınca ────────────────────────────────────────────────────────────────────────────────

@item("carousel_base")
def carousel_base(P):
    R = 15.0
    P.add("carRim", cyl(R + 2.2, 0.6, (0, 0, 0.3), 64, 0.2))
    P.add("carFloor", cyl(R, 1.6, (0, 0, 0.8), 64, 0.35))
    P.add("carRim", torus(R, 0.4, (0, 0, 1.6), seg=64, minor=8))
    for k in range(36):
        a = k / 36 * 2 * PI
        P.add("carRim" if k % 2 else "carFloor", ball(0.8, (math.cos(a) * (R + 0.3), math.sin(a) * (R + 0.3), 0.85), (1, 1, 0.9), seg=10))
    P.add("butter", cyl(4.5, 0.12, (0, 0, 1.66), 40, 0))
    P.add("carRim", box(6, 3.2, 0.5, (0, -R - 2.8, 0.25), 0.15))
    P.add("carFloor", box(5, 2.2, 0.5, (0, -R - 1.6, 0.75), 0.15))


@item("carousel_ride")
def carousel_ride(P):
    """Dönen kısım (orijin: dönme ekseni, zemin z = 0). Oyunda istemci Y ekseninde döndürür ("Don" özniteliği)."""
    base_z, top_z = 1.7, 19.5
    P.add("carTopB", cyl(1.1, top_z - base_z, (0, 0, (base_z + top_z) / 2), 32, 0.1))
    pts = [(math.cos(t) * 1.14, math.sin(t) * 1.14, base_z + 0.3 + t / (2 * PI) * 2.2) for t in [i * 0.35 for i in range(140)]]
    P.add("carTopA", tube(pts, 0.16, res=2))
    P.add("carCeil", cyl(15.6, 0.3, (0, 0, top_z), 64, 0.1))
    for key, o in sector_cone(16.2, 2.0, top_z, 6.2, 16, ("carTopA", "carTopB"), bulge=0.9):
        P.add(key, o)
    for k in range(32):  # fırfırlı saçak ve ampuller
        a = (k + 0.5) / 32 * 2 * PI
        P.add("carTopA" if k % 2 == 0 else "carTopB", ball(1.0, (math.cos(a) * 16.2, math.sin(a) * 16.2, top_z - 0.25), (1, 1, 0.75), seg=10))
        P.add("bulb", ball(0.3, (math.cos(a) * 15.6, math.sin(a) * 15.6, top_z - 1.0), seg=8))
    P.add("carTopA", ball(1.3, (0, 0, top_z + 6.6), seg=20))
    for sx in (-1, 1):
        P.add("carTopA", wedge_ear(sx * 0.8, 0, top_z + 7.2, 1.2, 0.4, tilt=-sx * 0.1))
    P.add("carPole", cyl(0.12, 3.4, (0, 0, top_z + 9.2), 8, 0))
    P.add("bloomPink", D.plate(1.6, 1.1, 0.12, (0.85, 0, top_z + 10.3), 0.3))
    keys = ("catPink", "catMint", "catButter", "catLav")
    for k in range(8):
        a = k / 8 * 2 * PI
        x, y = math.cos(a) * 11.0, math.sin(a) * 11.0
        P.add("carPole", cyl(0.22, top_z - base_z, (x, y, (base_z + top_z) / 2), 12, 0.05))
        P.add("carPole", ball(0.4, (x, y, top_z - 0.5), seg=10))
        # kedi teğet yönde (dönüş yönüne) bakar
        little_cat(P, x, y, 6.0 + (k % 2) * 1.6, keys[k % 4], face_yaw=a, s=1.35)


# ── liderlik tablosu ─────────────────────────────────────────────────────────────────────────────────────

@item("leaderboard")
def leaderboard(P):
    """Kedi kulaklı pano: "screen" (13 × 13.5) ve "titlePlate" ön yüzlerine SurfaceGui konur."""
    zc = 11.75
    P.add("lbBorder", D.plate(16.4, 17.4, 1.0, (0, 0.2, zc), 1.6))
    P.add("lbFrame", D.plate(14.6, 15.2, 0.4, (0, -0.4, zc), 1.0))
    P.add("screen", box(13.0, 0.2, 13.5, (0, -0.7, zc - 0.35), 0.05))
    for sx in (-1, 1):
        P.add("lbBorder", wedge_ear(sx * 5.6, 0.2, zc + 7.6, 3.6, 0.9, tilt=-sx * 0.12))
        P.add("pink", wedge_ear(sx * 5.6, -0.35, zc + 8.0, 2.1, 0.25, tilt=-sx * 0.12))
        P.add("trunk", cyl(0.6, 4.2, (sx * 5.4, 0.2, 2.1), 16, 0.1))
        P.add("lbBorder", ball(1.0, (sx * 5.4, -0.2, 0.55), (1.1, 1.3, 0.6), seg=14))
        for dx in (-0.45, 0.0, 0.45):
            P.add("pink", ball(0.22, (sx * 5.4 + dx, -1.25, 0.8), (1, 0.6, 1), seg=8))
    P.add("titlePlate", D.plate(12.2, 2.6, 0.5, (0, -0.95, zc + 8.4), 1.0))
    # taç
    cz = zc + 10.3
    P.add("gold", cyl(1.5, 0.7, (0, 0.2, cz), 24, 0.1))
    for i in range(5):
        a = i / 5 * 2 * PI + PI / 2
        P.add("gold", cyl(0.32, 1.1, (math.cos(a) * 1.3, 0.2 + math.sin(a) * 1.3, cz + 0.85), 8, 0.0, r2=0.06))
        P.add("gold", ball(0.2, (math.cos(a) * 1.3, 0.2 + math.sin(a) * 1.3, cz + 1.45), seg=8))
    P.add("hotpink", ball(0.32, (0, -1.25, cz), (1, 0.6, 1.2), seg=12))
    for sx in (-1, 1):  # yan yıldızlar
        o = D.plate(0.9, 0.9, 0.2, (sx * 8.6, 0, zc + 4), 0.45)
        P.add("butter", o)
    # saksılar (ayakların önünde)
    for sx in (-1, 1):
        P.add("pot", cyl(1.2, 1.3, (sx * 3.2, -1.6, 0.65), 20, 0.15, r2=1.0))
        for k in range(5):
            a = k / 5 * 2 * PI
            flower_ball(P, sx * 3.2 + math.cos(a) * 0.6, -1.6 + math.sin(a) * 0.5, 1.7 + (k % 2) * 0.3,
                        ("flowerPink", "flowerButter", "flowerLav")[k % 3], 0.38)


# ── ağaçlar, çalılar, çiçekler ───────────────────────────────────────────────────────────────────────────

def puff_tree(P, key, seed):
    rnd = random.Random(seed)
    P.add("trunk", tube([(0, 0, 0), (0.4, 0.2, 3.5), (-0.3, 0.1, 7.5), (0.2, 0, 10.5)], 0.9, res=4))
    P.add("trunk", cyl(1.3, 0.8, (0, 0, 0.4), 20, 0.2, r2=0.9))
    elems = [((0, 0, 13.5), 4.6, (1, 1, 0.85))]
    for k in range(6):
        a = k / 6 * 2 * PI + rnd.uniform(-0.3, 0.3)
        elems.append(((math.cos(a) * 3.8, math.sin(a) * 3.8, 12.2 + rnd.uniform(-0.8, 1.2)), rnd.uniform(2.6, 3.4), (1, 1, 0.9)))
    elems.append(((0, 0, 16.4), 3.0, (1, 1, 0.9)))
    P.add(key, blob(elems, res=0.55, decimate=0.25))
    for k in range(10):
        a = rnd.uniform(0, 2 * PI)
        r = rnd.uniform(3.5, 6.0)
        P.add("bloom" if k % 2 else "bloomPink", ball(0.45, (math.cos(a) * r, math.sin(a) * r * 0.9 - 0.5, 12.5 + rnd.uniform(-1.5, 3)), seg=8))


@item("puff_tree_pink")
def puff_tree_pink(P):
    puff_tree(P, "canopyPink", 1)


@item("puff_tree_mint")
def puff_tree_mint(P):
    puff_tree(P, "canopyMint", 2)


@item("puff_tree_lav")
def puff_tree_lav(P):
    puff_tree(P, "canopyLav", 3)


@item("lolli_tree")
def lolli_tree(P):
    """Dev lolipop: çizgili sap, iki renkli spiral disk (önü −Y), fiyonk."""
    P.add("lolliB", cyl(0.35, 9.5, (0, 0, 4.75), 16, 0.05))
    pts = [(math.cos(t) * 0.38, math.sin(t) * 0.38, 0.4 + t / (2 * PI) * 1.1) for t in [i * 0.4 for i in range(130)]]
    P.add("lolliA", tube([p for p in pts if p[2] < 8.8], 0.1, res=2))
    zc, R = 12.5, 3.6
    P.add("lolliB", cyl(R, 0.9, (0, 0, zc), 48, 0.35, rot=(PI / 2, 0, 0)))
    for key, ph in (("lolliA", 0.0), ("lolliC", PI)):
        pts = []
        for i in range(90):
            t = i / 89
            a = ph + t * 3.2 * 2 * PI
            r = 0.3 + t * (R - 0.55)
            pts.append((math.cos(a) * r, -0.5, zc + math.sin(a) * r))
        P.add(key, tube(pts, 0.28, res=2))
    for sx in (-1, 1):
        o = ball(0.7, (sx * 0.75, -0.2, 8.6), (1.2, 0.5, 0.7), seg=12)
        o.rotation_euler = (0, sx * 0.4, 0)
        P.add("hotpink", o)
    P.add("hotpink", ball(0.32, (0, -0.35, 8.6), seg=10))


@item("bush_round")
def bush_round(P):
    rnd = random.Random(7)
    elems = [((0, 0, 1.4), 2.0, (1.2, 1, 0.85)), ((1.8, 0.3, 1.1), 1.5, (1, 1, 0.9)), ((-1.7, -0.2, 1.1), 1.6, (1, 1, 0.9)),
             ((0.4, -1.2, 1.0), 1.3, (1, 1, 0.9)), ((-0.3, 1.2, 1.3), 1.4, (1, 1, 0.9))]
    P.add("bush", blob(elems, res=0.3, decimate=0.3))
    for k in range(12):
        a = rnd.uniform(0, 2 * PI)
        flower_ball(P, math.cos(a) * 2.9, math.sin(a) * 2.2 - 0.3, rnd.uniform(1.0, 2.4),
                    ("flowerPink", "flowerButter", "flowerWhite", "flowerLav")[k % 4], 0.4)
    for k in range(4):
        flower_ball(P, rnd.uniform(-1.5, 1.5), rnd.uniform(-0.8, 0.8), 2.75, ("flowerPink", "flowerButter")[k % 2], 0.4)


@item("bush_pink")
def bush_pink(P):
    rnd = random.Random(9)
    elems = [((0, 0, 1.2), 1.7, (1.2, 1, 0.9)), ((1.4, 0.4, 1.0), 1.3, (1, 1, 0.9)), ((-1.3, 0.1, 1.0), 1.3, (1, 1, 0.9))]
    P.add("bushPink", blob(elems, res=0.3, decimate=0.3))
    for k in range(6):
        a = rnd.uniform(0, 2 * PI)
        flower_ball(P, math.cos(a) * 1.6, math.sin(a) * 1.2 - 0.3, rnd.uniform(1.2, 2.2), ("flowerWhite", "flowerButter")[k % 2], 0.3)


@item("flower_bed")
def flower_bed(P):
    rnd = random.Random(11)
    P.add("fence", torus(2.6, 0.3, (0, 0, 0.3), seg=40, minor=8))
    P.add("soilDark", cyl(2.5, 0.4, (0, 0, 0.2), 32, 0.05))
    for k in range(13):
        a = rnd.uniform(0, 2 * PI)
        r = rnd.uniform(0, 2.0)
        x, y = math.cos(a) * r, math.sin(a) * r
        h = rnd.uniform(0.8, 1.6)
        P.add("leafDark", cyl(0.06, h, (x, y, 0.4 + h / 2), 6, 0))
        flower_ball(P, x, y, 0.4 + h, ("flowerPink", "flowerButter", "flowerLav", "flowerWhite")[k % 4], 0.34)


@item("rock_pastel")
def rock_pastel(P):
    P.add("rock", blob([((0, 0, 0.9), 1.6, (1.3, 1, 0.7)), ((1.3, 0.6, 0.6), 1.0, (1.1, 1, 0.8)),
                        ((-1.1, -0.4, 0.5), 0.9, (1, 1, 0.8))], res=0.25, decimate=0.25))


# ── kedi oyun alanı ──────────────────────────────────────────────────────────────────────────────────────

@item("yarn_giant")
def yarn_giant(P):
    R = 3.2
    P.add("yarnPink", ball(R, (0, 0, R), seg=32))
    rnd = random.Random(5)
    for k in range(7):
        rot = (rnd.uniform(0, PI), rnd.uniform(0, PI), rnd.uniform(0, PI))
        P.add("yarnDark", torus(R * 1.0, 0.09, (0, 0, R), rot=rot, seg=56, minor=5))
    pts = [(R * 0.2, -R * 0.8, 0.3), (1.5, -4.5, 0.2), (3.4, -5.4, 0.15), (5.2, -4.6, 0.15), (6.4, -6.2, 0.15)]
    P.add("yarnDark", tube(pts, 0.14, res=4))
    for sx in (-1, 1):
        o = cyl(0.12, 7.5, (sx * 0.6, 0.4, R + 1.5), 8, 0.02, rot=(0.2, sx * 0.55, 0))
        P.add("needle", o)
        P.add("needle", ball(0.3, (sx * 0.6 + sx * math.sin(0.55) * 3.75, 0.4 - 0.75, R + 1.5 + math.cos(0.55) * 3.75), seg=10))


@item("gift_stack")
def gift_stack(P):
    def gift(w, h, z, key, rot):
        P.add(key, box(w, w, h, (0, 0, z + h / 2), 0.12, rot=(0, 0, rot)))
        for r2 in (rot, rot + PI / 2):
            P.add("ribbon", box(w + 0.06, 0.45, h + 0.06, (0, 0, z + h / 2), 0.05, rot=(0, 0, r2)))
    gift(4.2, 3.0, 0, "giftA", 0.1)
    gift(3.2, 2.4, 3.0, "giftB", -0.35)
    gift(2.2, 1.8, 5.4, "giftC", 0.3)
    for sx in (-1, 1):
        o = torus(0.55, 0.16, (sx * 0.5, 0, 7.55), rot=(PI / 2, 0, sx * 0.4), seg=20, minor=6)
        P.add("ribbon", o)
    P.add("ribbon", ball(0.3, (0, 0, 7.4), seg=10))


@item("mushroom_cat")
def mushroom_cat(P):
    P.add("stem", cyl(1.4, 4.2, (0, 0, 2.1), 28, 0.3, r2=1.1))
    cap = ball(3.4, (0, 0, 4.6), (1, 1, 0.62), seg=32)
    P.add("capPink", cap)
    for sx in (-1, 1):
        P.add("capPink", wedge_ear(sx * 1.6, 0, 6.2, 1.5, 0.5, tilt=-sx * 0.15))
        P.add("pink", wedge_ear(sx * 1.6, -0.28, 6.35, 0.9, 0.1, tilt=-sx * 0.15))
    rnd = random.Random(13)
    for k in range(9):
        a = k / 9 * 2 * PI + rnd.uniform(-0.2, 0.2)
        el = rnd.uniform(0.25, 0.75)
        x, y = math.cos(a) * 3.1 * math.cos(el), math.sin(a) * 3.1 * math.cos(el)
        z = 4.6 + 2.1 * math.sin(el)
        P.add("dot", ball(0.42, (x, y, z), (1, 1, 0.5), seg=10))
    # kapı ve pencere (ön)
    P.add("woodDark", D.plate(1.3, 2.0, 0.2, (0, -1.3, 1.1), 0.6))
    P.add("brass", ball(0.12, (0.35, -1.45, 1.0), seg=8))
    P.add("glassWarm", cyl(0.45, 0.2, (0.9, -1.15, 3.0), 16, 0.05, rot=(PI / 2, 0, 0.6)))


@item("cat_statue")
def cat_statue(P):
    """Anıt kedi: oturan tombul kedi heykeli (mermer) + kaide; ön −Y."""
    P.add("stoneDark", cyl(4.2, 1.6, (0, 0, 0.8), 40, 0.3))
    P.add("stone", cyl(3.6, 3.4, (0, 0, 3.3), 40, 0.3))
    P.add("statueGold", torus(3.62, 0.18, (0, 0, 4.9), seg=48, minor=6))
    P.add("statueGold", D.plate(2.6, 1.2, 0.2, (0, -3.62, 3.2), 0.4))
    z0 = 5.0
    P.add("statue", ball(2.9, (0, 0.5, z0 + 2.6), (1, 0.9, 1.05), seg=32))
    P.add("statue", ball(2.6, (0, -0.6, z0 + 6.6), (1.12, 1, 0.95), seg=32))
    for sx in (-1, 1):
        P.add("statue", wedge_ear(sx * 1.55, -0.6, z0 + 8.4, 1.9, 0.7, tilt=-sx * 0.12))
        P.add("statue", ball(0.75, (sx * 1.2, -2.2, z0 + 0.6), (1, 1.2, 0.7), seg=14))
        P.add("statue", ball(0.9, (sx * 2.1, 0.8, z0 + 0.8), (1, 1.3, 0.8), seg=14))
        P.add("statueGold", ball(0.34, (sx * 1.0, -3.0, z0 + 6.8), (1, 0.4, 1.3), seg=10))
    P.add("statue", tube([(0.5, 2.6, z0 + 0.8), (2.6, 2.4, z0 + 1.2), (3.4, 0.8, z0 + 2.2), (3.0, -0.6, z0 + 3.0)], 0.55, res=4))
    P.add("statueGold", torus(1.6, 0.22, (0, -0.6, z0 + 4.6), rot=(0.25, 0, 0), seg=40, minor=6))
    P.add("statueGold", ball(0.45, (0, -2.1, z0 + 4.3), seg=12))


# ── bahçe: çeşme, kemer, fener, bank, çit ────────────────────────────────────────────────────────────────

@item("fountain_cat")
def fountain_cat(P):
    P.add("stone", torus(9.2, 0.9, (0, 0, 1.0), seg=64, minor=12))
    P.add("stoneDark", cyl(9.4, 0.5, (0, 0, 0.25), 64, 0.1))
    P.add("water", cyl(8.8, 0.3, (0, 0, 1.15), 64, 0))
    P.add("stone", cyl(1.8, 3.4, (0, 0, 2.5), 28, 0.2))
    P.add("stone", torus(3.0, 0.45, (0, 0, 4.4), seg=48, minor=10))
    P.add("stone", cyl(3.0, 0.4, (0, 0, 4.2), 40, 0.1))
    P.add("water", cyl(2.7, 0.2, (0, 0, 4.5), 40, 0))
    z = 4.6
    P.add("statue", ball(1.1, (0, 0.2, z + 1.0), (1, 0.9, 1.05), seg=24))
    P.add("statue", ball(1.0, (0, -0.25, z + 2.55), (1.12, 1, 0.95), seg=24))
    for sx in (-1, 1):
        P.add("statue", wedge_ear(sx * 0.6, -0.25, z + 3.25, 0.8, 0.3, tilt=-sx * 0.12))
    for k in range(4):  # su kavisleri: üst çanaktan havuza
        a = k / 4 * 2 * PI + PI / 4
        p0 = (math.cos(a) * 2.9, math.sin(a) * 2.9, 4.6)
        p1 = (math.cos(a) * 4.8, math.sin(a) * 4.8, 4.2)
        p2 = (math.cos(a) * 6.0, math.sin(a) * 6.0, 1.3)
        P.add("water", tube([p0, p1, p2], 0.28, res=4))
    for k in range(10):
        a = k / 10 * 2 * PI
        P.add("flowerPink" if k % 2 else "flowerButter", ball(0.45, (math.cos(a) * 9.2, math.sin(a) * 9.2, 1.95), seg=10))


@item("flower_arch")
def flower_arch(P):
    R = 6.0
    for sx in (-1, 1):
        P.add("archWhite", cyl(0.4, 6.2, (sx * R, 0, 3.1), 16, 0.05))
        P.add("stone", cyl(0.8, 0.6, (sx * R, 0, 0.3), 16, 0.1))
    arc = [(math.cos(t) * R, 0, 6.2 + math.sin(t) * R) for t in [i / 24 * PI for i in range(25)]]
    P.add("archWhite", tube(arc, 0.4, res=3))
    rnd = random.Random(17)
    keys = ("flowerPink", "flowerButter", "flowerLav", "flowerWhite")
    for k in range(46):
        t = rnd.uniform(0, 1)
        if t < 0.2:
            sx = -1 if k % 2 else 1
            p = (sx * R + rnd.uniform(-0.5, 0.5), rnd.uniform(-0.6, 0.6), 1.5 + t / 0.2 * 4.7)
        else:
            a = (t - 0.2) / 0.8 * PI
            p = (math.cos(a) * R + rnd.uniform(-0.5, 0.5), rnd.uniform(-0.7, 0.7), 6.2 + math.sin(a) * R + rnd.uniform(-0.4, 0.4))
        if k % 3 == 0:
            P.add("leaf", ball(0.55, p, (1, 0.8, 0.8), seg=8))
        else:
            flower_ball(P, p[0], p[1] - 0.2, p[2], keys[k % 4], 0.5)


@item("lamp_cat")
def lamp_cat(P):
    P.add("lampPole", cyl(0.7, 0.6, (0, 0, 0.3), 16, 0.15))
    P.add("lampPole", cyl(0.2, 8.2, (0, 0, 4.4), 12, 0.05))
    P.add("lampPole", tube([(0, 0, 7.8), (0, 0.6, 8.6), (0, 0.2, 9.2)], 0.12, res=4))
    P.add("lampGlow", ball(1.0, (0, 0, 9.6), seg=20))
    P.add("lampPole", cyl(1.05, 0.25, (0, 0, 10.5), 20, 0.08))
    for sx in (-1, 1):
        P.add("pink", wedge_ear(sx * 0.55, 0, 10.55, 0.75, 0.25, tilt=-sx * 0.12))
    P.add("hotpink", D.plate(0.6, 0.55, 0.1, (0, -0.2, 7.2), 0.25))


@item("bench_cat")
def bench_cat(P):
    P.add("wood", box(5.6, 1.8, 0.35, (0, 0, 1.6), 0.12))
    P.add("pink", D.plate(5.6, 1.8, 0.3, (0, 0.85, 2.8), 0.7))
    for sx in (-1, 1):
        P.add("pink", wedge_ear(sx * 1.9, 0.85, 3.55, 0.9, 0.3, tilt=-sx * 0.1))
        for sy in (-0.6, 0.6):
            P.add("wood", cyl(0.14, 1.5, (sx * 2.4, sy, 0.75), 10, 0.03))
        P.add("pink", ball(0.25, (sx * 2.4, -0.6, 0.12), (1.2, 1.3, 0.5), seg=8))


@item("fence_picket")
def fence_picket(P):
    for z in (0.9, 2.0):
        P.add("fenceRail", box(8.0, 0.2, 0.3, (0, 0.15, z), 0.08))
    for k in range(7):
        x = -3.43 + k * 1.143
        P.add("fence", box(0.7, 0.18, 2.4, (x, 0, 1.2), 0.08))
        P.add("fence", cyl(0.36, 0.5, (x, 0, 2.6), 4, 0.02, r2=0.02, rot=(0, 0, PI / 4)))


@item("giant_ear")
def giant_ear(P):
    """Terasın dev kedi kulağı (fotoğraf köşesi): tombul, yuvarlatılmış, içi pembe; taban z = 0, önü −Y."""
    me = bpy.data.meshes.new("kulak")
    bm = bmesh.new()
    prof = [(-5.0, 0.0), (5.0, 0.0), (0.6, 13.0), (-0.6, 13.0)]
    for depth, y0 in ((2.2, 0.0),):
        a = [bm.verts.new((x, y0 - depth / 2, z)) for x, z in prof]
        b = [bm.verts.new((x, y0 + depth / 2, z)) for x, z in prof]
        bm.faces.new(a)
        bm.faces.new(list(reversed(b)))
        for i in range(4):
            j = (i + 1) % 4
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("kulak", me)
    bpy.context.collection.objects.link(o)
    bv = o.modifiers.new("bev", "BEVEL")
    bv.width = 0.9
    bv.segments = 5
    sub = o.modifiers.new("sub", "SUBSURF")
    sub.levels = 2
    for pl in me.polygons:
        pl.use_smooth = True
    P.add("carTopA", o)
    inner = wedge_ear(0, -1.25, 1.2, 7.0, 0.4, 0.0)
    inner.scale = (1.0, 1.0, 1.25)
    P.add("pink", inner)
    for k in range(5):  # kenarda fırfır ponponlar
        t = k / 4
        P.add("carTopB", ball(0.6, (-4.4 + t * 3.8, -1.1, 0.7 + t * 11.2), seg=10))
        P.add("carTopB", ball(0.6, (4.4 - t * 3.8, -1.1, 0.7 + t * 11.2), seg=10))


# ── gökyüzü ve dükkânlar ─────────────────────────────────────────────────────────────────────────────────

@item("balloon_hot")
def balloon_hot(P):
    """Kedi yüzlü sıcak hava balonu (taban: sepetin altı)."""
    zc, rx, rz = 16.0, 7.0, 8.2
    bms = {"envA": bmesh.new(), "envB": bmesh.new()}
    n, rings = 12, 14
    for s in range(n):
        bm = bms["envA" if s % 2 == 0 else "envB"]
        grid = []
        for j in range(rings + 1):
            v = -PI / 2 + j / rings * PI
            row = []
            for i in range(4):
                u = (s + i / 3) / n * 2 * PI
                taper = 1.0 if v > -0.6 else 0.45 + 0.55 * (v + PI / 2) / (PI / 2 - 0.6)
                row.append(bm.verts.new((math.cos(u) * math.cos(v) * rx * taper, math.sin(u) * math.cos(v) * rx * taper,
                                         zc + math.sin(v) * rz)))
            grid.append(row)
        for j in range(rings):
            for i in range(3):
                bm.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
    for key, bm in bms.items():
        me = bpy.data.meshes.new("zarf")
        bm.to_mesh(me)
        bm.free()
        o = bpy.data.objects.new("zarf", me)
        bpy.context.collection.objects.link(o)
        for p in me.polygons:
            p.use_smooth = True
        P.add(key, o)
    for sx in (-1, 1):
        P.add("envA", wedge_ear(sx * 3.4, 0, zc + 6.6, 3.2, 1.0, tilt=-sx * 0.15))
        P.add("black", ball(0.7, (sx * 2.1, -6.6, zc + 0.8), (1, 0.4, 1.3), seg=12))
        P.add("white", ball(0.25, (sx * 1.95, -6.95, zc + 1.2), (1, 0.4, 1), seg=8))
        P.add("pink", ball(0.8, (sx * 3.5, -6.0, zc - 0.6), (1.2, 0.4, 0.7), seg=10))
    P.add("hotpink", ball(0.35, (0, -6.95, zc + 0.1), (1.2, 0.6, 0.8), seg=10))
    P.add("basket", box(3.6, 3.6, 2.4, (0, 0, 1.2), 0.3))
    P.add("carRim", torus(1.85, 0.2, (0, 0, 2.4), seg=24, minor=6))
    for sx in (-1, 1):
        for sy in (-1, 1):
            P.add("ropeW", tube([(sx * 1.6, sy * 1.6, 2.4), (sx * 2.6, sy * 2.6, zc - rz + 1.5)], 0.07))
    P.add("dark", cyl(1.8, 0.8, (0, 0, zc - rz + 0.6), 20, 0.1))


@item("icecream_stand")
def icecream_stand(P):
    P.add("cream", box(8.0, 4.0, 3.4, (0, 0, 1.7), 0.3))
    for k in range(5):
        P.add("pink", box(0.9, 0.12, 3.0, (-3.2 + k * 1.6, -2.02, 1.7), 0.05))
    P.add("wood", box(8.4, 4.4, 0.4, (0, 0, 3.6), 0.12))
    for sx in (-1, 1):
        P.add("fence", cyl(0.22, 4.2, (sx * 3.7, -1.9, 5.8), 12, 0.03))
        P.add("fence", cyl(0.22, 4.2, (sx * 3.7, 1.9, 5.8), 12, 0.03))
    for k in range(8):
        x = -3.5 + k * 1.0
        P.add("awningA" if k % 2 == 0 else "awningB", box(1.0, 5.2, 0.25, (x, -0.4, 8.1), 0.05, rot=(-0.22, 0, 0)))
        P.add("awningA" if k % 2 == 0 else "awningB", ball(0.5, (x, -3.0, 7.55), (1, 1, 0.8), seg=10))
    P.add("wafer", cyl(1.3, 3.2, (0, 0.6, 10.6), 20, 0.05, r2=0.15, rot=(PI, 0, 0)))
    P.add("scoopA", ball(1.45, (0, 0.6, 12.6), seg=24))
    P.add("scoopB", ball(1.2, (0, 0.6, 14.2), seg=24))
    P.add("cherry", ball(0.45, (0, 0.6, 15.5), seg=12))
    P.add("titlePlate", D.plate(5.0, 1.3, 0.25, (0, -2.4, 9.3), 0.5))


# ── bulut denizi ─────────────────────────────────────────────────────────────────────────────────────────

def cloud(P, seed, n, span, height, puff):
    rnd = random.Random(seed)
    elems = []
    for k in range(n):
        x = rnd.uniform(-span[0], span[0])
        y = rnd.uniform(-span[1], span[1])
        r = puff * rnd.uniform(0.7, 1.25) * (1.0 - 0.35 * abs(x) / span[0])
        elems.append(((x, y, height + rnd.uniform(-0.2, 0.6) * r), r, (1, 1, 0.8)))
    P.add("cloud", blob(elems, res=puff * 0.28, decimate=0.2))


@item("cloud_a")
def cloud_a(P):
    cloud(P, 21, 14, (38, 16), 14, 14)


@item("cloud_b")
def cloud_b(P):
    cloud(P, 22, 10, (22, 18), 16, 15)


@item("cloud_c")
def cloud_c(P):
    cloud(P, 23, 18, (55, 28), 10, 11)


# ── kule korkuluğu (dünya konumunda) ─────────────────────────────────────────────────────────────────────
# CatTreeMap sabitleri (tower.py ile aynı)
RAMP_OUT = 72.0
START, STEP, FIRST, RISE, N, TY = -90.0, 90.0, 36.0, 0.4, 8, 520.0
RAMP_START = START - FIRST / RISE
RAMP_END = RAMP_START + TY / RISE
RAIL_R = RAMP_OUT - 0.5
BRIDGE_HALF = math.degrees(math.asin(5.7 / RAIL_R))  # köprü korkuluğunun rampaya değdiği açı


def ramp_height(a):
    return min(TY, max(0.0, (a - RAMP_START) * RISE))


def cafe_height(i):
    return FIRST + (i - 1) * STEP * RISE


def W(X, Y, Z):
    """Roblox dünya → Blender (OBJ'de yine Roblox ekseni çıkar)."""
    return (X, -Z, Y)


def rpolar(a, r, y):
    t = math.radians(a)
    return W(math.cos(t) * r, y, math.sin(t) * r)


def rail_sections():
    """Rampanın korkuluklu açı aralıkları: köprü açıklıklarında (kafe açısı ± BRIDGE_HALF) kesilir."""
    cuts = sorted(START + (i - 1) * STEP for i in range(1, N + 1))
    sections, a0 = [], RAMP_START + 8
    for c in cuts:
        if c - BRIDGE_HALF > a0:
            sections.append((a0, c - BRIDGE_HALF, c))
        a0 = c + BRIDGE_HALF
    sections.append((a0, RAMP_END, None))
    return sections


def tower_rail(P, part, parts):
    """part. dilim (0..parts-1): üst trabzan, orta trabzan, direkler, direk topları; köprü köşesinde uzun direk."""
    secs = rail_sections()
    per = math.ceil(len(secs) / parts)
    for (a0, a1, bridge) in secs[part * per:(part + 1) * per]:
        n = max(2, int(math.ceil((a1 - a0) / 2.0)))
        top = [rpolar(a0 + (a1 - a0) * k / n, RAIL_R, ramp_height(a0 + (a1 - a0) * k / n) + 3.2) for k in range(n + 1)]
        mid = [rpolar(a0 + (a1 - a0) * k / n, RAIL_R, ramp_height(a0 + (a1 - a0) * k / n) + 1.8) for k in range(n + 1)]
        P.add("railTop", ring_tube(top, 0.3, 8))
        P.add("railPost", ring_tube(mid, 0.16, 6))
        posts = list(range(0, n + 1, 3))
        if posts[-1] != n:
            posts.append(n)
        for k in posts:
            a = a0 + (a1 - a0) * k / n
            h = ramp_height(a)
            end = k in (0, n)
            tall = 1.2 if end else 0.0
            P.add("railPost", ring_tube([rpolar(a, RAIL_R, h + 0.4), rpolar(a, RAIL_R, h + 3.4 + tall)], 0.3 if end else 0.22, 8))
            P.add("railBall", ball(0.55 if end else 0.4, rpolar(a, RAIL_R, h + 3.7 + tall), seg=10))


def make_rail_items(parts=3):
    for part in range(parts):
        def fn(P, part=part):
            tower_rail(P, part, parts)
        D.ITEMS[f"tower_rail_{part + 1}"] = fn
    return [f"tower_rail_{p + 1}" for p in range(parts)]


RAIL_ITEMS = make_rail_items(3)
ALL = ["carousel_base", "carousel_ride", "leaderboard", "puff_tree_pink", "puff_tree_mint", "puff_tree_lav", "lolli_tree",
       "bush_round", "bush_pink", "flower_bed", "rock_pastel", "yarn_giant", "gift_stack", "mushroom_cat", "cat_statue",
       "fountain_cat", "flower_arch", "lamp_cat", "bench_cat", "fence_picket", "balloon_hot", "icecream_stand",
       "cloud_a", "cloud_b", "cloud_c", "giant_ear"] + RAIL_ITEMS


def rail_bases():
    """Her korkuluk diliminin OBJ (= Roblox) taban ortası: CatTreeMap modeli buraya koyar."""
    out = {}
    for name in RAIL_ITEMS:
        lo = Vector((1e9, 1e9, 1e9))
        hi = -lo
        for o in bpy.context.scene.objects:
            if o.type == "MESH" and o.name.startswith(name + "__"):
                for v in o.data.vertices:
                    w = o.matrix_world @ v.co
                    obj = Vector((w.x, w.z, -w.y))
                    lo = Vector((min(lo[i], obj[i]) for i in range(3)))
                    hi = Vector((max(hi[i], obj[i]) for i in range(3)))
        out[name] = [(lo.x + hi.x) / 2, lo.y, (lo.z + hi.z) / 2]
    return out


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out_dir = os.path.abspath(argv[0] if argv else "build/mapprops")
    os.makedirs(out_dir, exist_ok=True)
    names = [a for a in argv[1:] if not a.endswith(".png")] or ALL
    # korkuluk dünya konumunda kalmalı: ızgara ofseti vermeden kurulur
    rails = [n for n in names if n in RAIL_ITEMS]
    others = [n for n in names if n not in RAIL_ITEMS]
    D.build_all(out_dir, others + rails)
    # build_all her eşyayı ızgaraya kaydırdı; korkulukları geri al (dünya konumu)
    layout = json.load(open(os.path.join(out_dir, "layout.json")))
    for name in rails:
        gx, gy, _ = layout[name]["offset"]
        for o in bpy.context.scene.objects:
            if o.type == "MESH" and o.name.startswith(name + "__"):
                for v in o.data.vertices:
                    v.co.x -= gx
                    v.co.y -= gy
    bpy.ops.object.select_all(action="SELECT")
    out = os.path.join(out_dir, "Dekor.obj")
    bpy.ops.wm.obj_export(filepath=out, export_selected_objects=True, export_materials=False, export_uv=False,
                          export_normals=False, forward_axis="NEGATIVE_Z", up_axis="Y", apply_modifiers=True,
                          export_triangulated_mesh=True)
    info = {"rails": rail_bases() if rails else {}}
    worst = []
    for o in bpy.context.scene.objects:
        if o.type == "MESH":
            t = sum(len(p.vertices) - 2 for p in o.data.polygons)
            if t > 18000:
                worst.append((o.name, t))
    info["tooBig"] = worst
    json.dump(info, open(os.path.join(out_dir, "props.json"), "w"), indent=1)
    print("HARITA", out, len(names), "eşya", "büyük:", worst)
    pngs = [a for a in argv[1:] if a.endswith(".png")]
    if pngs:
        D.preview(os.path.abspath(pngs[0]))
