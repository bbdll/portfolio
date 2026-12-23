"""Kedi görünüm merdiveni (Blender, ekransız): katalogdaki `accessory` ve `special` alanları gerçek modellere dönüşür.
Nadirlik arttıkça dönüşüm büyür: Uncommon küçük süs → Rare şapka → Epic tam hayvan kostümü (kapüşon, kuyruk, pati) →
Legendary temalı dönüşüm (baş + sırt + gövde + kuyruk). Mythic ve üstü ayrı yaratıklar (creatures.py).
Her görünüm birden çok takma noktasına bölünür; nesne adı "ks_<görünüm>_<nokta>__<renk>".
Takma noktaları (kedi birim uzayı, +y ÖN, z yukarı; accessories.py ile aynı):
  head: kafa tepesi (kafa merkezi z −0.69, kafa 2.0 × 1.64 × 1.57) · face: göz ortası · neck: boyun ·
  back: sırt tepesi · torso: gövde merkezi (gövde 1.69 × 2.39 × 1.61) · tail: kuyruk ucu (kuyruk −y yönüne uzar).
Renk anahtarları: "main"/"mainLight"/"mainDark" katalogdaki accessoryColor (yoksa varsayılan), "fur*" kedinin tüyü,
diğerleri sabit (PALETTE). "outline" anime dış çizgisi (ters kabuk).

  /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python tools/blender/catlooks.py -- build/catlooks [sheet]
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
import accessories as A  # noqa: E402
import creatures as C  # noqa: E402

PI = math.pi
LOOKS = {}  # görünüm → { nokta: fn }
DEFAULT_MAIN = {}  # görünüm → varsayılan ana renk
HIDE_EARS = set()  # kapüşonlu görünümler: kedinin kendi kulakları gizlenir
HC = (0, 0, -0.69)  # kafa merkezi (head noktasına göre)
NO_OUTLINE = {"shine", "glass", "neon", "sparkle", "lens", "petal", "glow"}


def look(name, slot, main=None, hide_ears=False):
    def deco(fn):
        LOOKS.setdefault(name, {})[slot] = fn
        if main:
            DEFAULT_MAIN[name] = main
        if hide_ears:
            HIDE_EARS.add(name)
        return fn
    return deco


def hood_shell(key_obj_list, scale=(1.13, 1.0, 1.0), open_front=True, lower=-0.85):
    """Kafayı saran kapüşon kabuğu (yüz açık)."""
    bpy.ops.mesh.primitive_uv_sphere_add(segments=36, ring_count=18, radius=1.0, location=(0, 0, 0))
    o = bpy.context.active_object
    bm = bmesh.new()
    bm.from_mesh(o.data)
    kill = []
    for f in bm.faces:
        c = f.calc_center_median()
        if open_front and c.y > 0.3 and c.z < 0.55 and c.z > -0.95:
            kill.append(f)
        elif c.z < lower:
            kill.append(f)
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    bm.to_mesh(o.data)
    bm.free()
    o.scale = (scale[0], scale[1] * 0.86, scale[2] * 0.82)
    o.location = (0, -0.02, HC[2] + 0.02)
    sm = o.modifiers.new("kal", "SOLIDIFY")
    sm.thickness = 0.1
    for p in o.data.polygons:
        p.use_smooth = True
    return o


def hood_rim(key, P):
    P.add(key, D.torus(0.78, 0.08, (0, 0.72, HC[2] - 0.12), rot=(PI / 2 - 0.12, 0, 0), seg=40, minor=8))


def round_ears(P, key, inner, r=0.3, x=0.62, z=0.12):
    for s in (-1, 1):
        P.add(key, D.ball(r, (s * x, -0.05, z), (1, 0.6, 1), seg=16))
        P.add(inner, D.ball(r * 0.6, (s * x, 0.1, z), (1, 0.4, 1), seg=14))


def pointed_ears(P, key, inner, size=0.6, x=0.5, z=0.05, tilt=0.12):
    for s in (-1, 1):
        P.add(key, D.wedge_ear(s * x, -0.02, z, size, 0.3, tilt=-s * tilt))
        P.add(inner, D.wedge_ear(s * x, 0.12, z + 0.05, size * 0.58, 0.08, tilt=-s * tilt))


def paw_cuffs(P, key, n=4):
    """Kostüm kolluğu: gövde noktasında dört bacağın üstüne halka (torso)."""
    for (x, y) in ((-0.36, 0.62), (0.36, 0.62), (-0.42, -0.62), (0.42, -0.62))[:n]:
        P.add(key, D.torus(0.2, 0.07, (x, y, -0.6), seg=24, minor=8))


def body_suit(P, key, belly=None, scale=(1.0, 1.0, 1.0)):
    """Kostüm gövdesi: gövdeyi saran ince kabuk (torso), isteğe bağlı göbek yaması."""
    P.add(key, C.blob([("ell", (0, 0.05, 0.02), 0.86, (1.02 * scale[0], 1.42 * scale[1], 0.97 * scale[2]))], res=0.06))
    if belly:
        P.add(belly, C.blob([("ell", (0, 0.72, -0.12), 0.55, (0.9, 0.5, 0.95))], res=0.05))


# ═══════════════ UNCOMMON: küçük süsler ════════════════════════════════════════════════════════════════
@look("beanie", "head", main=(120, 160, 230))
def beanie(P):
    P.add("main", D.ball(0.72, (0, -0.05, -0.08), (1.05, 1.0, 0.72), seg=24))
    P.add("mainLight", D.torus(0.68, 0.1, (0, -0.02, -0.28), seg=40, minor=10))
    P.add("white", D.ball(0.17, (0, -0.05, 0.47), seg=16))


@look("bigBow", "head", main=(255, 120, 160))
def big_bow(P):
    for s in (-1, 1):
        P.add("main", D.cyl(0.3, 0.42, (s * 0.25, 0.15, 0.02), 20, 0.05, r2=0.08, rot=(0, -s * PI / 2, 0.15 * s)))
        P.add("mainDark", D.box(0.1, 0.06, 0.32, (s * 0.12, 0.2, -0.3), 0.03, rot=(0, s * 0.35, 0)))
    P.add("mainLight", D.ball(0.12, (0, 0.2, 0.02), (1, 0.8, 1.1), seg=14))


@look("scarf", "neck", main=(240, 140, 60))
def scarf(P):
    A.scarf(P)


@look("sprout", "head", main=(120, 200, 110))
def sprout(P):
    P.add("main", C.curve_tube([(0, 0.05, -0.05), (0.02, 0.0, 0.25), (-0.02, 0.02, 0.42)], 0.035, taper=0.6))
    for s in (-1, 1):
        o = D.ball(0.18, (s * 0.18, 0.02, 0.48), (1.3, 0.35, 0.7), seg=14)
        o.rotation_euler = (0, s * -0.4, 0)
        P.add("mainLight", o)


# ═══════════════ RARE: şapkalar ══════════════════════════════════════════════════════════════════════
@look("beret", "head", main=(230, 80, 90))
def beret(P):
    A.beret(P)


@look("cap", "head", main=(80, 150, 240))
def cap(P):
    P.add("main", D.ball(0.66, (0, -0.05, -0.12), (1.0, 1.0, 0.62), seg=24))
    P.add("mainLight", D.box(0.9, 0.55, 0.06, (0, 0.7, -0.3), 0.2, rot=(-0.12, 0, 0)))
    P.add("white", D.ball(0.08, (0, -0.05, 0.28), seg=10))


@look("chefHat", "head", main=(255, 255, 255))
def chef_hat(P):
    A.chef_hat(P)


@look("detectiveHat", "head", main=(170, 130, 90))
def detective(P):
    P.add("main", D.ball(0.7, (0, 0, -0.05), (1.0, 1.1, 0.6), seg=24))
    P.add("mainDark", D.cyl(0.78, 0.05, (0, 0, -0.18), 36, 0.02, rot=(0, 0, 0)))
    P.add("mainDark", D.torus(0.62, 0.06, (0, 0, -0.12), seg=36, minor=8))
    for s in (-1, 1):
        P.add("main", D.box(0.28, 0.06, 0.34, (s * 0.62, 0.05, 0.08), 0.03, rot=(0, s * 0.4, 0)))
    P.add("lens", A.lens_disc(0.55, 0.9, -0.55, 0.16))
    P.add("brass", A.lens_ring(0.55, 0.9, -0.55, 0.17, 0.03))
    P.add("brass", D.cyl(0.03, 0.35, (0.7, 0.9, -0.8), 8, 0.0, rot=(0, 0.5, 0)))


@look("partyHat", "head", main=(255, 140, 200))
def party_hat(P):
    P.add("main", D.cyl(0.36, 0.8, (0.05, 0.05, 0.3), 32, 0.02, r2=0.02, rot=(0, 0.15, 0)))
    for k in range(3):
        P.add("butter" if k % 2 else "mint", D.torus(0.32 - k * 0.1, 0.03, (0.05 + 0.03 * k, 0.05, 0.05 + k * 0.22), seg=24, minor=6))
    P.add("butter", D.ball(0.12, (0.18, 0.05, 0.75), seg=14))


@look("pirateHat", "head", main=(50, 40, 55))
def pirate(P):
    P.add("main", D.ball(0.7, (0, 0, 0.0), (1.2, 0.8, 0.55), seg=24))
    for s in (-1, 1):
        o = D.cyl(0.45, 0.05, (s * 0.55, 0, 0.05), 3, 0.02, rot=(PI / 2, 0, 0))
        o.scale = (1.0, 1.0, 1.3)
        P.add("main", o)
    P.add("white", D.ball(0.1, (0, 0.55, 0.12), (1, 0.4, 1), seg=12))
    P.add("gold", D.torus(0.8, 0.03, (0, 0, -0.18), seg=40, minor=6))


@look("roundGlasses", "face", main=(110, 80, 60))
def round_glasses(P):
    A.glasses_round(P)


@look("strawHat", "head", main=(240, 210, 140))
def straw_hat(P):
    P.add("main", D.cyl(1.05, 0.06, (0, 0, -0.14), 48, 0.03))
    P.add("main", D.ball(0.58, (0, 0, -0.05), (1, 1, 0.65), seg=24))
    P.add("red", D.torus(0.56, 0.07, (0, 0, -0.08), seg=40, minor=8))
    P.add("pink", D.ball(0.12, (0.5, 0.25, -0.02), seg=12))


@look("sunglasses", "face", main=(40, 35, 50))
def sunglasses(P):
    for s in (-1, 1):
        P.add("main", A.flat_mesh("cam", [(-0.22, 0.12), (0.22, 0.12), (0.2, -0.1), (0.0, -0.16), (-0.2, -0.1)], 0.06,
                                  loc=(s * A.EYE_X, A.LENS_Y, 0.02)))
        P.add("shine", D.box(0.08, 0.02, 0.04, (s * A.EYE_X - 0.08, A.LENS_Y + 0.04, 0.08), 0.01, rot=(0, 0.6, 0)))
    P.add("main", D.box(0.3, 0.04, 0.05, (0, A.LENS_Y, 0.1), 0.02))
    A.temples(P, "main", A.LENS_Y, 0.08)


@look("topHat", "head", main=(40, 35, 50))
def top_hat(P):
    A.top_hat(P)


# ═══════════════ EPIC: tam hayvan kostümleri (kapüşon + gövde + kuyruk) ═════════════════════════════════
def hood(name, main, ears_fn, extra=None, tail=None, suit=True, belly=None):
    @look(name, "head", main=main, hide_ears=True)
    def _head(P):
        P.add("main", hood_shell(None))
        hood_rim("mainLight", P)
        ears_fn(P)
        if extra:
            extra(P)

    if suit:
        @look(name, "torso")
        def _torso(P):
            body_suit(P, "main", belly)
            paw_cuffs(P, "mainLight")

    if tail:
        @look(name, "tail")
        def _tail(P):
            tail(P)


hood("bearHood", (190, 140, 100), lambda P: round_ears(P, "main", "mainLight", 0.3),
     tail=lambda P: P.add("main", D.ball(0.28, (0, -0.1, 0), seg=16)), belly="mainLight")
hood("pandaHood", (255, 255, 255), lambda P: round_ears(P, "dark", "dark", 0.28),
     extra=lambda P: [P.add("dark", D.ball(0.16, (s * 0.36, 0.72, -0.62), (1, 0.4, 1.3), seg=12)) for s in (-1, 1)],
     tail=lambda P: P.add("dark", D.ball(0.22, (0, -0.1, 0), seg=16)))
hood("bunnyHood", (255, 245, 250), lambda P: [(P.add("main", C.blob([C.cap_between((s * 0.3, -0.05, 0.1), (s * 0.42, -0.1, 1.15), 0.17)])),
                                                 P.add("pink", C.blob([C.cap_between((s * 0.3, 0.07, 0.2), (s * 0.41, 0.03, 1.05), 0.09)])))
                                                for s in (-1, 1)],
     tail=lambda P: P.add("main", D.ball(0.3, (0, -0.12, 0), seg=16)), belly="pink")
hood("foxHood", (240, 140, 70), lambda P: pointed_ears(P, "main", "white", 0.7, x=0.5),
     extra=lambda P: P.add("white", D.ball(0.3, (0, 0.78, -0.95), (1.4, 0.5, 0.6), seg=14)),
     tail=lambda P: (P.add("main", C.blob([C.cap_between((0, 0, 0), (0, -0.55, 0.25), 0.26)])),
                     P.add("white", D.ball(0.24, (0, -0.72, 0.35), (1, 1, 1.2), seg=14))), belly="white")
hood("frogHood", (130, 200, 110), lambda P: [(P.add("main", D.ball(0.3, (s * 0.42, 0.25, 0.1), seg=16)),
                                                P.add("white", D.ball(0.2, (s * 0.42, 0.45, 0.14), seg=14)),
                                                P.add("dark", D.ball(0.11, (s * 0.42, 0.6, 0.16), seg=12))) for s in (-1, 1)],
     belly="mainLight")
hood("duckHood", (255, 225, 110), lambda P: P.add("main", D.ball(0.16, (0.05, -0.2, 0.3), (0.6, 0.6, 1.6), seg=12)),
     extra=lambda P: P.add("orange", D.ball(0.4, (0, 0.88, -0.2), (1.25, 0.9, 0.25), seg=16)),
     tail=lambda P: P.add("main", D.ball(0.22, (0, -0.1, 0.1), (1, 1, 0.7), seg=14)))
hood("penguinHood", (60, 70, 100), lambda P: None,
     extra=lambda P: (P.add("orange", D.cyl(0.14, 0.26, (0, 0.85, -0.05), 14, 0.03, r2=0.02, rot=(-PI / 2, 0, 0))),
                      P.add("white", D.ball(0.08, (0, 0.2, 0.05), seg=8))),
     belly="white")
hood("sharkHood", (110, 150, 200), lambda P: P.add("main", A.flat_mesh("yuzgec", [(0, 0), (0.25, 0.55), (0.45, 0.0)], 0.1,
                                                                          loc=(0, -0.3, 0.1), rot=(0, 0, PI / 2))),
     extra=lambda P: [P.add("white", D.cyl(0.05, 0.12, (x, 0.83, -0.3), 3, 0.0, r2=0.0, rot=(PI, 0, 0))) for x in (-0.4, -0.2, 0.0, 0.2, 0.4)],
     tail=lambda P: [P.add("main", A.flat_mesh("yuzgec", [(0, 0), (s * 0.3, 0.35), (s * 0.35, -0.05)], 0.07, loc=(0, -0.15, 0))) for s in (-1, 1)],
     belly="white")
hood("sheepHood", (250, 248, 240), lambda P: [P.add("dark", D.ball(0.22, (s * 0.72, 0.1, -0.2), (0.5, 0.9, 1.4), seg=12)) for s in (-1, 1)],
     extra=lambda P: [P.add("main", D.ball(0.2, (math.cos(a) * 0.62, math.sin(a) * 0.5, 0.05 + 0.1 * math.sin(a * 3)), seg=12))
                      for a in [i / 12 * 2 * PI for i in range(12)]])
hood("cowHood", (255, 255, 255), lambda P: (round_ears(P, "main", "pink", 0.2, x=0.72, z=-0.05),
                                             [P.add("cream", C.curve_tube([(s * 0.35, 0, 0.12), (s * 0.5, 0.05, 0.35), (s * 0.45, 0.1, 0.5)], 0.07, taper=0.4))
                                              for s in (-1, 1)]),
     extra=lambda P: [P.add("dark", D.ball(r, (x, y, z), (1, 0.35, 1), seg=12)) for (x, y, z, r) in ((0.45, 0.2, 0.05, 0.2), (-0.5, -0.3, -0.2, 0.22))],
     tail=lambda P: P.add("dark", D.ball(0.12, (0, -0.1, -0.1), (1, 1, 1.6), seg=12)))
hood("dinoHood", (120, 200, 120), lambda P: [P.add("mainLight", D.cyl(0.14, 0.3, (0, 0.2 - k * 0.32, 0.15 - k * 0.14), 4, 0.0, r2=0.0, rot=(-0.3 * k, 0, 0)))
                                               for k in range(4)],
     extra=lambda P: [P.add("white", D.cyl(0.05, 0.12, (x, 0.83, -0.3), 3, 0.0, r2=0.0, rot=(PI, 0, 0))) for x in (-0.3, 0.0, 0.3)],
     tail=lambda P: (P.add("main", C.blob([C.cap_between((0, 0, 0), (0, -0.7, -0.2), 0.2)])),
                     [P.add("mainLight", D.cyl(0.1, 0.2, (0, -0.2 - k * 0.2, 0.15 - k * 0.05), 4, 0.0, r2=0.0)) for k in range(3)]),
     belly="mainLight")


@look("eggHat", "head", main=(255, 250, 235))
def egg_hat(P):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=28, ring_count=14, radius=1.0, location=(0, 0, 0))
    o = bpy.context.active_object
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_center_median().z < -0.05], context="FACES")
    for v in bm.verts:
        a = math.atan2(v.co.y, v.co.x)
        if abs(v.co.z) < 0.12:
            v.co.z += 0.12 * math.sin(a * 8)
    bm.to_mesh(o.data)
    bm.free()
    o.scale = (0.78, 0.72, 0.85)
    o.location = (0, -0.05, -0.15)
    sm = o.modifiers.new("kal", "SOLIDIFY")
    sm.thickness = 0.08
    for p in o.data.polygons:
        p.use_smooth = True
    P.add("main", o)
    P.add("butter", D.ball(0.12, (0.3, 0.3, 0.3), (1, 1, 0.5), seg=12))


@look("headphones", "head", main=(255, 150, 190))
def headphones(P):
    pts = [(math.cos(a) * 0.95, 0.0, -0.69 + math.sin(a) * 0.82) for a in [i / 20 * PI for i in range(21)]]
    P.add("main", D.tube(pts, 0.07))
    for s in (-1, 1):
        P.add("main", D.cyl(0.3, 0.2, (s * 1.0, 0.02, -0.72), 28, 0.06, rot=(0, PI / 2, 0)))
        P.add("mainLight", D.cyl(0.22, 0.05, (s * 1.12, 0.02, -0.72), 24, 0.02, rot=(0, PI / 2, 0)))
        P.add("white", A.flat_mesh("kalp", A.heart_outline(0.1), 0.02, loc=(s * 1.15, 0.02, -0.72), rot=(0, 0, s * PI / 2)))


@look("knightHelmet", "head", main=(200, 205, 215), hide_ears=True)
def knight(P):
    P.add("main", hood_shell(None, scale=(1.16, 1.03, 1.03)))
    P.add("mainDark", D.box(0.14, 0.12, 0.9, (0, 0.78, -0.55), 0.04))
    P.add("mainDark", D.box(1.1, 0.12, 0.12, (0, 0.8, -0.5), 0.04))
    for k in range(5):
        P.add("red", D.ball(0.14, (0, -0.25 - k * 0.14, 0.35 - k * 0.05), (0.6, 1.2, 1.2), seg=12))


@look("ninjaBand", "head", main=(60, 60, 80))
def ninja(P):
    P.add("main", D.torus(0.98, 0.1, HC[:2] + (HC[2] + 0.15,), seg=48, minor=10))
    P.add("silver", D.box(0.38, 0.05, 0.22, (0, 0.95, HC[2] + 0.15), 0.03))
    for s in (-1, 1):
        P.add("main", D.box(0.14, 0.05, 0.55, (s * 0.12, -0.95, HC[2] - 0.15), 0.03, rot=(0.3, s * 0.4, 0)))


@look("santaHat", "head", main=(220, 40, 60))
def santa(P):
    P.add("white", D.torus(0.66, 0.14, (0, 0, -0.1), seg=40, minor=12))
    P.add("main", C.curve_tube([(0, 0, -0.05), (0, -0.05, 0.4), (0.3, -0.2, 0.7), (0.6, -0.3, 0.55)], 0.55, taper=0.12))
    P.add("white", D.ball(0.14, (0.65, -0.32, 0.5), seg=14))


@look("spaceHelmet", "head", main=(245, 245, 250))
def space_helmet(P):
    P.add("glass", D.ball(1.2, HC, (1.0, 0.95, 0.95), seg=32))
    P.add("main", D.torus(0.9, 0.12, (0, 0, HC[2] - 0.95), seg=48, minor=10))
    P.add("main", D.cyl(0.04, 0.35, (0.55, -0.3, 0.45), 8, 0.0))
    P.add("neon", D.ball(0.09, (0.55, -0.3, 0.65), seg=12))


@look("witchHat", "head", main=(90, 60, 140))
def witch(P):
    A.witch_hat(P)


@look("wizardHat", "head", main=(70, 90, 200))
def wizard(P):
    P.add("main", D.cyl(0.7, 0.05, (0, 0, 0.0), 48, 0.02))
    P.add("main", C.curve_tube([(0, 0, 0.0), (0, 0, 0.6), (0.1, -0.1, 1.0), (0.3, -0.25, 1.2)], 0.45, taper=0.05))
    for (x, y, z, r) in ((0.25, 0.3, 0.3, 0.09), (-0.2, 0.25, 0.55, 0.07), (0.1, 0.2, 0.8, 0.06)):
        P.add("butter", A.flat_mesh("yildiz", A.star_outline(r, r * 0.4), 0.03, loc=(x, y, z)))
    P.add("butter", A.flat_mesh("hilal", [(math.cos(t) * 0.12, math.sin(t) * 0.12) for t in [PI * 0.3 + i / 12 * PI * 1.4 for i in range(13)]]
                                + [(0.05 + math.cos(t) * 0.09, math.sin(t) * 0.09) for t in [PI * 1.7 - i / 12 * PI * 1.4 for i in range(13)]],
                                0.03, loc=(-0.3, 0.3, 0.2)))


@look("flowerCrown", "head", main=(255, 170, 200))
def flower_crown(P):
    A.flower_crown(P)


# ═══════════════ LEGENDARY: temalı dönüşümler (baş + sırt + gövde + kuyruk) ═══════════════════════════
@look("lionMane", "head", main=(240, 170, 80))
def lion_head(P):
    for ring, (r, n, size) in enumerate(((0.95, 16, 0.34), (1.12, 20, 0.3))):
        for i in range(n):
            a = i / n * 2 * PI + ring * 0.15
            P.add("main" if (i + ring) % 2 == 0 else "mainDark",
                  D.ball(size, (math.cos(a) * r, -0.25, HC[2] + math.sin(a) * r * 0.95), (1.0, 0.8, 1.2), seg=12))


@look("lionMane", "tail")
def lion_tail(P):
    P.add("main", C.blob([("ball", (0, -0.15, 0.05), 0.28), ("ball", (0.12, -0.25, 0.15), 0.2), ("ball", (-0.1, -0.22, 0.18), 0.18)]))


@look("lionMane", "neck")
def lion_neck(P):
    for i in range(12):
        a = i / 12 * 2 * PI
        if math.sin(a) > 0.6:
            continue
        P.add("mainDark", D.ball(0.24, (math.cos(a) * 0.55, math.sin(a) * 0.55, -0.1), (1, 1, 1.3), seg=12))


@look("beeSet", "head", main=(255, 210, 60))
def bee_head(P):
    for s in (-1, 1):
        P.add("dark", C.curve_tube([(s * 0.25, 0, -0.05), (s * 0.35, 0.1, 0.35), (s * 0.5, 0.25, 0.55)], 0.03, taper=0.8))
        P.add("dark", D.ball(0.09, (s * 0.52, 0.27, 0.58), seg=12))


@look("beeSet", "torso")
def bee_torso(P):
    for k, y in enumerate((0.55, 0.1, -0.35, -0.8)):
        r = 0.86 * math.cos(y / 1.4 * 0.9)
        P.add("dark" if k % 2 == 0 else "main", D.torus(r, 0.13, (0, y, 0.0), rot=(PI / 2, 0, 0), seg=40, minor=10))


@look("beeSet", "back")
def bee_back(P):
    for s in (-1, 1):
        A.wing(P, "wing", s, A.wing_outline(0.9, 0.65), 0.03, 0.0, 0.35, 0.35, 0.45)
        A.wing(P, "wing", s, A.wing_outline(0.6, 0.42), 0.03, -0.03, 0.1, 0.35, -0.2)


@look("beeSet", "tail")
def bee_tail(P):
    P.add("dark", D.cyl(0.12, 0.3, (0, -0.2, 0), 12, 0.0, r2=0.0, rot=(PI / 2, 0, 0)))


def food_hat(name, main, build_head, back=None, tail=None, torso=None):
    look(name, "head", main=main)(build_head)
    if back:
        look(name, "back")(back)
    if tail:
        look(name, "tail")(tail)
    if torso:
        look(name, "torso")(torso)


def sprinkles(P, center, r, z0, n=16):
    cols = ("pink", "mint", "butter", "sky", "white")
    for i in range(n):
        a = i * 2.4
        rr = r * (0.3 + 0.7 * ((i * 0.37) % 1))
        o = D.cyl(0.025, 0.1, (center[0] + math.cos(a) * rr, center[1] + math.sin(a) * rr, z0), 6, 0.01, rot=(PI / 2, 0, a))
        P.add(cols[i % 5], o)


def _fruit_head(P):
    P.add("main", D.ball(0.62, (0, 0, 0.1), (1.05, 1.05, 0.85), seg=24))
    for k in range(5):
        a = k / 5 * 2 * PI
        o = D.ball(0.18, (math.cos(a) * 0.15, math.sin(a) * 0.15, 0.62), (1.3, 0.4, 0.3), seg=10)
        o.rotation_euler = (0.3, 0, a)
        P.add("leaf", o)
    P.add("stem", D.cyl(0.04, 0.18, (0, 0, 0.72), 8, 0.01))
    for i in range(10):
        a = i * 1.7
        P.add("mainLight", D.ball(0.04, (math.cos(a) * 0.5, math.sin(a) * 0.5, 0.1 + 0.25 * math.sin(i)), (1, 1, 1.4), seg=6))


def _fruit_back(P):
    for (x, y, z, r) in ((0.35, 0.2, 0.2, 0.22), (-0.3, -0.25, 0.15, 0.2), (0.05, -0.6, 0.1, 0.17)):
        P.add("main", D.ball(r, (x, y, z), seg=14))
        P.add("leaf", D.ball(r * 0.4, (x, y, z + r), (1.4, 0.5, 0.3), seg=8))


def _fruit_tail(P):
    P.add("main", D.ball(0.24, (0, -0.15, 0.05), seg=14))
    P.add("leaf", D.ball(0.1, (0, -0.15, 0.3), (1.4, 0.5, 0.3), seg=8))


food_hat("fruitHat", (240, 70, 90), _fruit_head, _fruit_back, _fruit_tail)


def _cherries_head(P):
    for s in (-1, 1):
        P.add("red", D.ball(0.24, (s * 0.28, 0.15, 0.0), seg=18))
        P.add("shine", D.ball(0.06, (s * 0.28 - 0.08, 0.35, 0.08), seg=8))
        P.add("stem", C.curve_tube([(s * 0.28, 0.15, 0.22), (s * 0.15, 0.1, 0.5), (0, 0.05, 0.62)], 0.03, taper=0.8))
    P.add("leaf", D.ball(0.2, (0.12, 0.05, 0.66), (1.4, 0.4, 0.5), seg=10))


food_hat("cherries", (220, 40, 60), _cherries_head, _fruit_back, _fruit_tail)


def _donut_head(P):
    P.add("donut", D.torus(0.45, 0.24, (0, 0, 0.12), seg=36, minor=14))
    P.add("main", D.torus(0.45, 0.2, (0, 0, 0.2), seg=36, minor=12))
    sprinkles(P, (0, 0), 0.6, 0.38)


def _donut_torso(P):
    P.add("donut", D.torus(0.95, 0.3, (0, 0.1, -0.15), seg=40, minor=14))
    P.add("main", D.torus(0.95, 0.24, (0, 0.1, -0.05), seg=40, minor=12))
    sprinkles(P, (0, 0.1), 1.1, 0.18, n=24)


food_hat("donut", (255, 150, 200), _donut_head, torso=_donut_torso, tail=lambda P: P.add("main", D.torus(0.14, 0.07, (0, -0.1, 0), seg=20, minor=8)))


def _cupcake_head(P):
    P.add("wrapper", D.cyl(0.5, 0.35, (0, 0, -0.02), 16, 0.02, r2=0.62))
    P.add("main", C.blob([("ball", (0, 0, 0.3), 0.5), ("ball", (0, 0, 0.62), 0.34), ("ball", (0, 0, 0.85), 0.2)]))
    P.add("red", D.ball(0.13, (0, 0, 1.08), seg=14))
    sprinkles(P, (0, 0), 0.4, 0.55)


food_hat("cupcake", (255, 190, 220), _cupcake_head, _fruit_back, tail=lambda P: P.add("main", D.ball(0.22, (0, -0.15, 0.05), seg=14)))


def _boba_head(P):
    P.add("glass", D.cyl(0.36, 0.7, (0, 0, 0.3), 24, 0.03, r2=0.42))
    P.add("main", D.cyl(0.34, 0.45, (0, 0, 0.2), 24, 0.02, r2=0.38))
    for i in range(8):
        a = i * 0.8
        P.add("dark", D.ball(0.07, (math.cos(a) * 0.22, math.sin(a) * 0.22, 0.05 + (i % 3) * 0.05), seg=8))
    P.add("white", D.cyl(0.43, 0.05, (0, 0, 0.67), 24, 0.02))
    P.add("pink", D.cyl(0.05, 0.6, (0.1, 0, 0.9), 10, 0.01, rot=(0, 0.2, 0)))


food_hat("boba", (230, 200, 170), _boba_head, tail=lambda P: [P.add("dark", D.ball(0.08, (x, -0.15, 0.05), seg=8)) for x in (-0.1, 0.1)])


def _pudding_head(P):
    P.add("main", D.cyl(0.5, 0.5, (0, 0, 0.15), 28, 0.08, r2=0.4))
    P.add("caramel", D.cyl(0.41, 0.12, (0, 0, 0.44), 28, 0.05))
    P.add("caramel", D.ball(0.1, (0.25, 0.3, 0.3), (1, 1, 2), seg=10))
    P.add("white", D.ball(0.14, (0, 0, 0.58), (1, 1, 0.7), seg=12))
    P.add("red", D.ball(0.08, (0, 0, 0.7), seg=10))


food_hat("pudding", (255, 225, 150), _pudding_head, tail=lambda P: P.add("caramel", D.ball(0.18, (0, -0.15, 0.05), seg=12)))


def _cookie_head(P):
    P.add("main", D.cyl(0.62, 0.14, (0, 0, 0.05), 32, 0.06))
    for i in range(7):
        a = i * 1.9
        P.add("dark", D.ball(0.08, (math.cos(a) * 0.4 * ((i % 3) / 3 + 0.3), math.sin(a) * 0.4 * ((i % 3) / 3 + 0.3), 0.14), (1, 1, 0.6), seg=8))
    P.add("main", D.cyl(0.25, 0.1, (0.55, 0.45, 0.02), 24, 0.04, rot=(0.4, 0.3, 0)))


food_hat("cookie", (215, 165, 110), _cookie_head, _fruit_back, tail=lambda P: P.add("main", D.cyl(0.2, 0.08, (0, -0.15, 0), 20, 0.03, rot=(PI / 2, 0, 0))))


def _sushi_head(P):
    P.add("white", D.ball(0.45, (0, 0, 0.0), (1.3, 0.9, 0.55), seg=20))
    P.add("salmon", D.ball(0.47, (0, 0, 0.12), (1.35, 0.95, 0.35), seg=20))
    for k in range(4):
        P.add("white", D.box(0.04, 0.9, 0.02, (-0.3 + k * 0.2, 0, 0.26), 0.01, rot=(0, 0.3, 0)))
    P.add("dark", D.box(0.25, 1.0, 0.04, (0, 0, 0.18), 0.01))


food_hat("sushi", (255, 150, 110), _sushi_head, tail=lambda P: P.add("salmon", D.ball(0.18, (0, -0.15, 0.05), (1, 1, 0.6), seg=12)))


@look("bigFlower", "head", main=(255, 120, 160))
def big_flower(P):
    for k in range(10):
        a = k / 10 * 2 * PI
        o = D.ball(0.34, (math.cos(a) * 1.05, -0.2, HC[2] + math.sin(a) * 1.0), (0.55, 0.25, 1.1), seg=14)
        o.rotation_euler = (0, -a + PI / 2, 0)
        P.add("main" if k % 2 == 0 else "mainLight", o)
    P.add("butter", D.ball(0.16, (0.55, 0.1, 0.1), seg=12))


@look("bigFlower", "tail")
def big_flower_tail(P):
    for k in range(5):
        a = k / 5 * 2 * PI
        P.add("main", D.ball(0.12, (math.cos(a) * 0.14, -0.15, math.sin(a) * 0.14), (1, 0.4, 1.2), seg=10))
    P.add("butter", D.ball(0.07, (0, -0.1, 0), seg=8))


@look("tiara", "head", main=(230, 235, 245))
def tiara(P):
    pts = [(math.cos(a) * 0.62, math.sin(a) * 0.62 - 0.05, -0.12) for a in [PI * 0.15 + i / 24 * PI * 0.7 for i in range(25)]]
    P.add("main", D.tube(pts, 0.035))
    for k in range(5):
        a = PI * 0.25 + k / 4 * PI * 0.5
        x, y = math.cos(a) * 0.62, math.sin(a) * 0.62 - 0.05
        h = 0.34 if k == 2 else 0.2
        P.add("main", A.flat_mesh("sivri", [(-0.07, 0), (0.07, 0), (0, h)], 0.03, loc=(x, y, -0.12), rot=(0, 0, a - PI / 2)))
        P.add("gem" if k == 2 else "white", D.ball(0.07 if k == 2 else 0.045, (x * 1.02, y * 1.02, -0.12 + h * 0.6), seg=12))


@look("tiara", "back")
def tiara_back(P):
    C.cape(P if hasattr(P, "parts") else _RigShim(P), "body", "velvet", top_y=0.1, top_z=0.1, w0=0.55, w1=0.68, drop=1.1, back=0.45)


class _RigShim:
    """creatures.cape bir Rig bekler (R.add(kemik, renk, nesne)); Parts'a köprü."""

    def __init__(self, parts):
        self.p = parts

    def add(self, _bone, key, *objs):
        self.p.add(key, *objs)


# ─── özel dönüşümler (catalog "special") ───────────────────────────────────────────────────────────────
@look("mochi", "torso", main=(255, 240, 245))
def mochi_torso(P):
    P.add("main", C.blob([("ell", (0, 0.05, -0.05), 0.95, (1.12, 1.35, 0.9))], res=0.06))
    P.add("pink", D.ball(0.16, (0.55, 0.7, 0.05), (1, 0.35, 0.7), seg=10))
    P.add("pink", D.ball(0.16, (-0.55, 0.7, 0.05), (1, 0.35, 0.7), seg=10))


@look("mochi", "head")
def mochi_head(P):
    P.add("leaf", D.ball(0.2, (0.2, 0.0, -0.02), (1.5, 0.5, 0.25), seg=10))
    P.add("pink", D.ball(0.12, (0, 0, 0.04), seg=12))


@look("cloud", "torso", main=(250, 245, 255))
def cloud_torso(P):
    P.add("main", C.blob([("ball", (x, y, z), r) for (x, y, z, r) in ((0.6, 0.3, -0.3, 0.45), (-0.62, 0.1, -0.35, 0.48), (0.2, -0.8, -0.35, 0.45),
                                                                          (-0.25, 0.8, -0.35, 0.42), (0.55, -0.55, -0.3, 0.38), (-0.6, -0.6, -0.3, 0.4),
                                                                          (0, 0.1, -0.6, 0.5))], res=0.06))


@look("cloud", "head")
def cloud_head(P):
    for (x, y, z, r) in ((0.5, 0.1, 0.05, 0.25), (-0.45, 0.0, 0.1, 0.22), (0.1, -0.1, 0.25, 0.28)):
        P.add("main", D.ball(r, (x, y, z), seg=14))
    P.add("butter", A.flat_mesh("yildiz", A.star_outline(0.12, 0.05), 0.04, loc=(0.35, 0.3, 0.35)))


@look("sakura", "head", main=(255, 190, 215))
def sakura_head(P):
    P.add("wood", C.curve_tube([(-0.2, -0.1, 0.0), (0.1, -0.05, 0.3), (0.5, 0.0, 0.45), (0.8, 0.05, 0.4)], 0.05, taper=0.4))
    for (cx, cy, cz, s) in ((0.45, 0.05, 0.52, 1.0), (0.78, 0.1, 0.48, 0.8), (0.05, 0.0, 0.35, 0.7), (0.62, 0.15, 0.28, 0.6)):
        for k in range(5):
            a = k / 5 * 2 * PI
            P.add("main", D.ball(0.1 * s, (cx + math.cos(a) * 0.1 * s, cy + 0.02, cz + math.sin(a) * 0.1 * s), (1, 0.4, 1.2), seg=10))
        P.add("butter", D.ball(0.04 * s, (cx, cy + 0.06, cz), seg=8))


@look("sakura", "back")
def sakura_back(P):
    for i in range(9):
        a = i * 2.1
        o = D.ball(0.1, (math.cos(a) * (0.4 + i * 0.08), 0.1 - i * 0.12, 0.35 + math.sin(a * 1.3) * 0.25), (1, 0.3, 1.3), seg=8)
        o.rotation_euler = (a, 0.5, 0)
        P.add("petal", o)


PALETTE = dict(**{
    "white": (255, 255, 255), "cream": (255, 248, 236), "dark": (55, 45, 60), "pink": (255, 176, 196), "mint": (176, 226, 200),
    "butter": (255, 226, 150), "sky": (186, 222, 250), "orange": (255, 160, 60), "red": (230, 50, 70), "gold": (255, 205, 90),
    "brass": (240, 196, 110), "silver": (225, 228, 235), "lens": (220, 240, 255), "shine": (255, 255, 255), "glass": (210, 240, 255),
    "neon": (255, 120, 180), "leaf": (120, 190, 100), "stem": (110, 80, 60), "wrapper": (255, 170, 190), "donut": (225, 170, 110),
    "caramel": (190, 110, 50), "salmon": (255, 140, 110), "wing": (235, 250, 255), "gem": (255, 70, 120), "velvet": (180, 40, 80),
    "wood": (120, 80, 60), "petal": (255, 200, 220), "glow": (255, 240, 200),
    "main": (240, 120, 160), "mainLight": (250, 180, 205), "mainDark": (190, 80, 120), "mainGlass": (250, 190, 210),
    "fur": (230, 200, 170), "furLight": (250, 235, 220), "furDark": (180, 150, 120), "outline": (92, 58, 82),
})

PROXY = dict(A.PROXY, torso=[((0, 0, 0), (1.69, 2.39, 1.61)), ((0, 1.35, 0.9), (2.0, 1.64, 1.57))], tail=[((0, 0.4, 0), (0.35, 1.2, 0.35))])


def build(out_dir, only=None, proxies=False):
    D.reset()
    layout = {}
    col = 0
    for name, slots in LOOKS.items():
        if only and name not in only:
            continue
        gx = (col % 8) * 5.0
        gz = (col // 8) * 5.0
        col += 1
        layout[name] = {"obj": [gx, gz, 0], "slots": {}, "hideEars": name in HIDE_EARS,
                        "main": list(DEFAULT_MAIN.get(name, PALETTE["main"]))}
        for slot, fn in slots.items():
            P = A.Parts()
            fn(P)
            layout[name]["slots"][slot] = True
            # anime dış çizgi: büyük parçalara ters kabuk
            hulls = []
            for key, objs in P.d.items():
                if key in NO_OUTLINE:
                    continue
                for o in objs:
                    bpy.context.view_layer.objects.active = o
                    for m in list(o.modifiers):
                        bpy.ops.object.modifier_apply(modifier=m.name)
                    bpy.ops.object.select_all(action="DESELECT")
                    o.select_set(True)
                    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
                    if max(o.dimensions) > 0.3:
                        hulls.append(C.outline(o, 0.03))
            if hulls:
                P.d["outline"] = hulls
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
                bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
                if len(objs) > 1:
                    bpy.ops.object.join()
                j = bpy.context.active_object
                j.name = f"ks_{name}_{slot}__{key}"
                j.data.name = j.name
                j.location = (j.location[0] + gx, j.location[1], j.location[2] + gz)
    bpy.ops.object.select_all(action="DESELECT")
    for o in bpy.context.scene.objects:
        if o.type == "MESH" and not o.name.startswith("proxy_"):
            o.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    out = os.path.join(out_dir, "KediSus.obj")
    bpy.ops.wm.obj_export(filepath=out, export_selected_objects=True, export_materials=False, export_uv=False,
                          export_normals=False, forward_axis="NEGATIVE_Z", up_axis="Y", apply_modifiers=True,
                          export_triangulated_mesh=True)
    json.dump(layout, open(os.path.join(out_dir, "layout.json"), "w"), indent=1)
    tris = sum(len(o.data.polygons) for o in bpy.context.scene.objects if o.type == "MESH" and not o.name.startswith("proxy_"))
    print("KEDISUS", out, len(layout), "görünüm", tris, "üçgen")


def sheet(out_dir):
    A.PALETTE.clear()
    A.PALETTE.update(PALETTE)
    sc = bpy.context.scene
    for o in list(sc.objects):
        if o.type == "MESH" and o.name.endswith("__outline"):
            bpy.data.objects.remove(o, do_unlink=True)  # önizlemede kabuk parçaları örtmesin
    # accessories.sheet ks_ adlarını tanısın
    for o in sc.objects:
        if o.type == "MESH" and o.name.startswith("ks_"):
            base, _, key = o.name.partition("__")
            name = base[3:].rsplit("_", 1)[0]
            o.name = f"ak_{name}__{key}"
    A.sheet(out_dir)


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out_dir = os.path.abspath(argv[0] if argv else "build/catlooks")
    os.makedirs(out_dir, exist_ok=True)
    if len(argv) > 1 and argv[1] == "sheet":
        build(out_dir, argv[2:] or None, proxies=True)
        sheet(out_dir)
    else:
        build(out_dir, argv[1:] or None)
