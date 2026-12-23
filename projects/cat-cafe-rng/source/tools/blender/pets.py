"""Petler (Blender, ekransız): 13 pet, müşterilerle aynı chibi tarzı; oturan/süzülen tek parça heykelcik (PetFollow
zıplatır/süzdürür). Nesne adı "pet_<id>__<renk>"; renkler Roblox'ta (PetPalette). Önü −Y (OBJ'de +Z), boy ~2.4.

  /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python tools/blender/pets.py -- build/pets [sheet]
"""
import json
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import decor as D  # noqa: E402

PETS = {}


def pet(name, palette):
    def deco(fn):
        PETS[name] = (fn, palette)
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


def face(P, hc, hr, eye_scale=1.0):
    """İri parlak gözler, allık, gülümseme (baş merkezi hc, yarıçap hr)."""
    x0, y0, z0 = hc
    for s in (-1, 1):
        ex, ey, ez = x0 + s * hr * 0.38, y0 - hr * 0.88, z0 - hr * 0.05
        P.add("eye", D.ball(hr * 0.2 * eye_scale, (ex, ey, ez), (0.8, 0.45, 1.05)))
        P.add("white", D.ball(hr * 0.07, (ex + 0.03, ey - hr * 0.09, ez + hr * 0.08)))
        P.add("blush", D.ball(hr * 0.14, (x0 + s * hr * 0.64, y0 - hr * 0.72, z0 - hr * 0.3), (1, 0.4, 0.55)))
    pts = [(x0 - hr * 0.1, y0 - hr * 0.97, z0 - hr * 0.33), (x0, y0 - hr * 1.0, z0 - hr * 0.4),
           (x0 + hr * 0.1, y0 - hr * 0.97, z0 - hr * 0.33)]
    P.add("dark", D.tube(pts, hr * 0.022))


def sitter(P, hc=(0, 0, 1.55), hr=0.75, ears=None, tail=None):
    """Oturan dört ayaklı: armut gövde, iri baş, ön patiler, arka kalçalar."""
    P.add("fur", D.ball(0.72, (0, 0.1, 0.72), (1.0, 1.05, 0.95)))
    P.add("fur2", D.ball(0.5, (0, -0.45, 0.8), (0.9, 0.45, 0.95)))
    for s in (-1, 1):
        P.add("fur", D.ball(0.28, (s * 0.3, -0.55, 0.18), (0.9, 1.2, 0.7)))
        P.add("fur", D.ball(0.38, (s * 0.55, 0.25, 0.35), (0.9, 1.2, 0.8)))
    P.add("fur", D.ball(hr, hc, seg=28))
    face(P, hc, hr)
    if ears == "cat":
        for s in (-1, 1):
            P.add("fur", D.wedge_ear(hc[0] + s * 0.42, hc[1], hc[2] + hr * 0.55, 0.5, 0.2, -0.1 * s))
            P.add("inner", D.wedge_ear(hc[0] + s * 0.42, hc[1] - 0.08, hc[2] + hr * 0.58, 0.32, 0.12, -0.1 * s))
    if tail:
        P.add(tail[0], tail[1])


@pet("mochi", {"fur": (255, 228, 238), "fur2": (255, 255, 255), "inner": (255, 180, 200), "gold": (255, 210, 110),
               "collar": (255, 110, 140), "wisp": (255, 200, 230)})
def mochi(P):
    sitter(P, ears="cat")
    P.add("collar", D.torus(0.5, 0.07, (0, 0.05, 1.05)))
    P.add("gold", D.ball(0.14, (0, -0.52, 0.95)))
    P.add("fur", D.ball(0.2, (0.55, -0.35, 1.55), (0.8, 0.8, 1.2)))  # kalkık pati
    P.add("wisp", D.ball(0.28, (0, 0.85, 0.7), (0.7, 0.7, 1.6)), D.ball(0.18, (0.1, 1.0, 1.25), (0.6, 0.6, 1.3)))


@pet("clover_bunny", {"fur": (200, 240, 200), "fur2": (255, 255, 255), "inner": (255, 190, 205), "leaf": (100, 190, 110)})
def clover_bunny(P):
    sitter(P)
    for s in (-1, 1):
        P.add("fur", D.ball(0.22, (s * 0.28, 0.05, 2.55), (0.8, 0.6, 2.2)))
        P.add("inner", D.ball(0.13, (s * 0.28, -0.07, 2.6), (0.7, 0.4, 1.8)))
    for i in range(4):
        a = i * math.pi / 2 + math.pi / 4
        P.add("leaf", D.ball(0.16, (math.cos(a) * 0.14, 0.2 + math.sin(a) * 0.05, 2.35 + math.sin(a) * 0.14), (1, 0.4, 1)))
    P.add("fur2", D.ball(0.22, (0, 0.8, 0.5)))


@pet("golden_koi", {"fur": (255, 200, 90), "fur2": (255, 250, 235), "fin": (255, 170, 60), "spot": (255, 255, 255)})
def golden_koi(P):
    P.add("fur", D.ball(0.8, (0, 0, 1.2), (0.85, 1.25, 0.95)))
    face(P, (0, -0.42, 1.35), 0.72, 1.1)  # yüz gövdenin önünde (y −1.0'ın dışı)
    P.add("fin", D.ball(0.45, (0, 1.2, 1.3), (0.2, 1.0, 1.4)))
    for s in (-1, 1):
        o = D.ball(0.3, (s * 0.75, 0.1, 0.9), (0.2, 0.9, 0.6))
        o.rotation_euler = (0, s * 0.5, 0)
        P.add("fin", o)
    P.add("fin", D.ball(0.25, (0, 0.2, 2.05), (0.15, 0.9, 0.6)))
    for (x, y, z) in ((0.4, 0.3, 1.7), (-0.35, 0.5, 1.5), (0.1, 0.7, 1.9)):
        P.add("spot", D.ball(0.2, (x, y, z), (1, 1, 0.5)))


@pet("star_fox", {"fur": (255, 150, 80), "fur2": (255, 250, 240), "inner": (255, 220, 200), "star": (255, 226, 120),
                  "dark": (90, 60, 60)})
def star_fox(P):
    sitter(P, ears="cat")
    P.add("fur2", D.ball(0.35, (0, -0.62, 1.35), (1.1, 0.6, 0.7)))
    P.add("fur", D.ball(0.42, (0.55, 0.85, 1.0), (0.8, 0.8, 1.5)))
    P.add("fur2", D.ball(0.3, (0.7, 1.0, 1.55)))
    P.add("star", D.ball(0.2, (0.72, 1.05, 1.9), (1, 0.5, 1)))


@pet("moon_owl", {"fur": (160, 168, 240), "fur2": (230, 232, 255), "beak": (255, 200, 110), "moon": (255, 226, 150)})
def moon_owl(P):
    P.add("fur", D.ball(0.85, (0, 0, 1.1), (1.0, 0.95, 1.15)))
    P.add("fur2", D.ball(0.55, (0, -0.55, 0.9), (1, 0.4, 1)))
    for s in (-1, 1):
        P.add("fur2", D.ball(0.3, (s * 0.33, -0.72, 1.45), (1, 0.35, 1)))
        P.add("fur", D.ball(0.2, (s * 0.55, 0, 2.05), (0.6, 0.6, 1.4)))
        P.add("fur", D.ball(0.35, (s * 0.85, 0.1, 1.1), (0.4, 0.9, 1.3)))
    face(P, (0, 0, 1.45), 0.8)
    P.add("beak", D.ball(0.1, (0, -0.86, 1.28), (0.9, 0.8, 1.3)))
    P.add("moon", D.torus(0.16, 0.05, (0.1, -0.75, 1.85), rot=(math.pi / 2, 0, 0)))


@pet("sun_dragon", {"fur": (255, 110, 90), "fur2": (255, 220, 170), "wing": (255, 170, 90), "sun": (255, 214, 90),
                    "horn": (255, 245, 225)})
def sun_dragon(P):
    sitter(P)
    for s in (-1, 1):
        P.add("horn", D.cyl(0.1, 0.4, (s * 0.35, 0.05, 2.3), 10, 0, r2=0.02, rot=(0.3, s * 0.3, 0)))
        o = D.ball(0.5, (s * 0.6, 0.6, 1.3), (1, 0.1, 0.8))
        o.rotation_euler = (0, s * 0.5, s * 0.3)
        P.add("wing", o)
    P.add("sun", D.ball(0.22, (0, -0.72, 0.9), (1, 0.4, 1)))
    P.add("fur", D.cyl(0.22, 1.1, (0, 0.95, 0.4), 16, 0.05, r2=0.06, rot=(1.3, 0, 0)))


@pet("aurora_lynx", {"fur": (170, 240, 220), "fur2": (240, 255, 250), "inner": (220, 190, 255), "tuft": (120, 90, 160),
                     "stripe": (180, 160, 255)})
def aurora_lynx(P):
    sitter(P, ears="cat")
    for s in (-1, 1):
        P.add("tuft", D.cyl(0.05, 0.3, (s * 0.42, 0, 2.55), 6, 0, r2=0.01))
    for z in (0.6, 0.85, 1.1):
        P.add("stripe", D.torus(0.66, 0.05, (0, 0.1, z)))
    P.add("fur", D.ball(0.2, (0, 0.8, 0.45)))


@pet("celestial_whale", {"fur": (90, 120, 230), "fur2": (220, 234, 255), "star": (255, 226, 130)})
def celestial_whale(P):
    P.add("fur", D.ball(0.9, (0, 0, 1.2), (1.05, 1.2, 0.85)))
    P.add("fur2", D.ball(0.7, (0, -0.35, 0.85), (1.1, 0.8, 0.5)))
    face(P, (0, -0.15, 1.3), 0.8)
    P.add("fur", D.ball(0.35, (0, 1.2, 1.35), (1.8, 0.4, 0.3)))
    for s in (-1, 1):
        o = D.ball(0.3, (s * 0.9, 0.0, 0.9), (0.2, 0.8, 0.5))
        P.add("fur", o)
    for (x, y, z) in ((0.5, 0.4, 1.8), (-0.6, 0.2, 1.7), (0.1, 0.8, 1.9), (0.7, -0.2, 1.6)):
        P.add("star", D.ball(0.1, (x, y, z)))
    P.add("fur2", D.tube([(0, 0.1, 1.95), (0.1, 0.1, 2.3), (0.3, 0.1, 2.4)], 0.06))


@pet("pawsocks_phoenix", {"fur": (255, 90, 150), "fur2": (255, 200, 225), "flame": (255, 170, 90), "gold": (255, 214, 110),
                          "beak": (255, 200, 110)})
def phoenix(P):
    P.add("fur", D.ball(0.75, (0, 0, 1.2), (0.95, 1.0, 1.05)))
    P.add("fur2", D.ball(0.5, (0, -0.5, 1.0), (1, 0.4, 1)))
    face(P, (0, 0, 1.55), 0.7)
    P.add("beak", D.ball(0.1, (0, -0.76, 1.4), (0.9, 0.9, 1.2)))
    for s in (-1, 1):
        o = D.ball(0.55, (s * 0.8, 0.2, 1.4), (1, 0.12, 0.6))
        o.rotation_euler = (0, s * 0.6, 0)
        P.add("flame", o)
    for i in range(3):
        P.add("gold", D.ball(0.1, (-0.15 + i * 0.15, 0, 2.35 + (i % 2) * 0.12), (0.6, 0.6, 1.5)))
    for i in range(3):
        a = -0.4 + i * 0.4
        P.add("flame", D.ball(0.22, (math.sin(a) * 0.4, 1.0 + i * 0.05, 0.6 + i * 0.15), (0.6, 0.6, 2.0)))


@pet("sakura_kitsune", {"fur": (255, 196, 214), "fur2": (255, 250, 250), "inner": (255, 150, 180), "petal": (255, 130, 170)})
def sakura_kitsune(P):
    sitter(P, ears="cat")
    P.add("fur2", D.ball(0.35, (0, -0.62, 1.35), (1.1, 0.6, 0.7)))
    for i, a in enumerate((-0.6, 0, 0.6)):
        P.add("fur", D.ball(0.32, (math.sin(a) * 0.6, 0.85, 0.9 + i % 2 * 0.2), (0.7, 0.7, 1.5)))
        P.add("fur2", D.ball(0.18, (math.sin(a) * 0.72, 0.95, 1.4 + i % 2 * 0.2)))
    for i in range(5):
        a = i * 1.256
        P.add("petal", D.ball(0.08, (0.35 + math.cos(a) * 0.1, -0.1, 2.25 + math.sin(a) * 0.1), (1, 0.4, 1)))


@pet("pumpkin_bat", {"fur": (255, 150, 60), "fur2": (230, 120, 40), "wing": (90, 70, 110), "stem": (110, 170, 90)})
def pumpkin_bat(P):
    P.add("fur", D.ball(0.85, (0, 0, 1.1), (1.1, 1.0, 0.9)))
    for i in range(8):
        a = i * math.pi / 4
        P.add("fur2", D.ball(0.35, (math.cos(a) * 0.72, math.sin(a) * 0.65, 1.1), (0.5, 0.5, 1.9)))
    face(P, (0, -0.1, 1.15), 0.82)
    P.add("stem", D.cyl(0.08, 0.35, (0, 0, 1.95), 10, 0.02))
    for s in (-1, 1):
        o = D.ball(0.6, (s * 1.05, 0.2, 1.4), (1, 0.08, 0.55))
        o.rotation_euler = (0, s * 0.4, 0)
        P.add("wing", o)
        P.add("wing", D.wedge_ear(s * 0.45, 0, 1.85, 0.35, 0.12))


@pet("snow_seal", {"fur": (240, 246, 255), "fur2": (255, 255, 255), "flake": (170, 210, 255), "nose": (60, 55, 70)})
def snow_seal(P):
    P.add("fur", D.ball(0.8, (0, 0.2, 0.75), (1.0, 1.4, 0.9)))
    P.add("fur", D.ball(0.72, (0, -0.35, 1.35)))
    face(P, (0, -0.35, 1.35), 0.72)
    P.add("nose", D.ball(0.09, (0, -1.05, 1.18)))
    for s in (-1, 1):
        P.add("fur", D.ball(0.28, (s * 0.7, -0.3, 0.45), (0.5, 0.9, 0.3)))
    P.add("fur", D.ball(0.3, (0, 1.4, 0.4), (1.6, 0.5, 0.3)))
    for a in range(3):
        ang = a * math.pi / 3
        P.add("flake", D.box(0.5, 0.05, 0.06, (0.35, -0.1, 2.05), 0.01, rot=(0, ang, 0)))


@pet("heart_puppy", {"fur": (255, 214, 226), "fur2": (255, 255, 255), "heart": (255, 110, 150), "nose": (80, 60, 70)})
def heart_puppy(P):
    sitter(P)
    for s in (-1, 1):
        P.add("heart", D.ball(0.28, (s * 0.72, 0.0, 1.55), (0.5, 0.6, 1.3)))
    P.add("fur2", D.ball(0.32, (0, -0.62, 1.32), (1.1, 0.6, 0.7)))
    P.add("nose", D.ball(0.08, (0, -0.82, 1.45)))
    P.add("heart", D.ball(0.2, (0.35, 0.3, 1.0), (1, 0.4, 1)))
    P.add("fur", D.ball(0.18, (0, 0.85, 0.7), (0.6, 0.6, 1.4)))


def build(out_dir, only=None):
    D.reset()
    palettes = {}
    for col, (name, (fn, palette)) in enumerate(PETS.items()):
        if only and name not in only:
            continue
        P = Parts()
        fn(P)
        palettes[name] = {k: list(v) for k, v in palette.items()}
        gx = col * 6.0
        for key, objs in P.d.items():
            for o in objs:
                bpy.context.view_layer.objects.active = o
                for m in list(o.modifiers):
                    bpy.ops.object.modifier_apply(modifier=m.name)
            bpy.ops.object.select_all(action="DESELECT")
            for o in objs:
                o.select_set(True)
            bpy.context.view_layer.objects.active = objs[0]
            if len(objs) > 1:
                bpy.ops.object.join()
            j = bpy.context.active_object
            j.name = f"pet_{name}__{key}"
            j.data.name = j.name
            j.location = (j.location[0] + gx, j.location[1] - 20, j.location[2])
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    out = os.path.join(out_dir, "Evcil.obj")
    bpy.ops.wm.obj_export(filepath=out, export_selected_objects=True, export_materials=False, export_uv=False,
                          export_normals=False, forward_axis="NEGATIVE_Z", up_axis="Y", apply_modifiers=True,
                          export_triangulated_mesh=True)
    json.dump(palettes, open(os.path.join(out_dir, "palettes.json"), "w"), indent=1)
    print("EVCIL", out, len(palettes))
    return palettes


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out_dir = os.path.abspath(argv[0] if argv else "build/pets")
    os.makedirs(out_dir, exist_ok=True)
    pal = build(out_dir, argv[2:] or None)
    if len(argv) > 1 and argv[1] == "sheet":
        import customers as C  # önizleme için müşterinin sheet'ini kullan (cm_ öneki yerine pet_)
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
        shared = {"eye": (40, 30, 40), "white": (255, 255, 255), "blush": (255, 160, 180), "dark": (70, 50, 60)}
        groups = {}
        for o in sc.objects:
            if o.type == "MESH" and o.name.startswith("pet_"):
                pid, key = o.name[4:].split("__")
                c = pal[pid].get(key) or shared.get(key, (200, 200, 200))
                o.color = (c[0] / 255, c[1] / 255, c[2] / 255, 1)
                groups.setdefault(pid, []).append(o)
        for pid, objs in groups.items():
            lo = Vector((1e9,) * 3)
            hi = Vector((-1e9,) * 3)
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
            d = Vector((0.45, -1.0, 0.35)).normalized()
            cam.location = center + d * (radius * 4 + 5)
            cam.rotation_euler = (center - cam.location).to_track_quat("-Z", "Y").to_euler()
            sc.render.filepath = os.path.join(prev, pid + ".png")
            bpy.ops.render.render(write_still=True)
        print("SAYFA", prev, len(groups))
