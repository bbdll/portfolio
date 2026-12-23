"""Müşteri hayvanları (Blender, ekransız): 14 tür, ortak chibi iskelet — iri baş, tombul gövde, kısa kol ve bacaklar.
Her parça ayrı mesh, bir kemiğe bağlı: body, head, armL, armR, legL, legR, tail. Nesne adı "cm_<tür>__<kemik>__<renk>";
renkler Roblox'ta tür paletinden (CustomerRig). Oyunda poz verilir: ayakta, zıplayarak yürüme, oturma, içme, el sallama.
Ölçü stud; ayakta boy ~4.6; ön −Y (OBJ'de +Z).

  /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python tools/blender/customers.py -- build/customers [sheet]
Çıktı: build/customers/Musteri.obj + skeleton.json (eklem noktaları, Roblox ekseninde).
"""
import json
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import decor as D  # noqa: E402  (box, cyl, ball, torus, tube, wedge_ear, reset)

# Eklemler (Blender ekseni: x sağ, −y ön, z yukarı)
JOINTS = {
    "body": (0, 0, 1.0),
    "head": (0, 0, 2.55),
    "armL": (-0.9, 0, 2.2),
    "armR": (0.9, 0, 2.2),
    "legL": (-0.42, 0, 1.05),
    "legR": (0.42, 0, 1.05),
    "tail": (0, 0.8, 1.3),
}
HEAD_C = (0, 0, 3.45)
HEAD_R = 1.15


class Rig:
    def __init__(self):
        self.parts = {}  # (kemik, renk) → [nesne]

    def add(self, bone, key, *objs):
        for o in objs:
            if isinstance(o, (list, tuple)):
                self.add(bone, key, *o)
            else:
                self.parts.setdefault((bone, key), []).append(o)


def capsule(a, b, r, key_obj_list=None):
    """a→b arası kapsül (silindir + iki küre)."""
    va, vb = Vector(a), Vector(b)
    mid = (va + vb) / 2
    d = vb - va
    L = d.length
    rot = d.to_track_quat("Z", "Y").to_euler()
    objs = [D.cyl(r, L, tuple(mid), 20, 0, rot=tuple(rot)), D.ball(r, a, seg=16), D.ball(r, b, seg=16)]
    return objs


def eyes(R, style="round"):
    hx, hy, hz = HEAD_C
    for s in (-1, 1):
        x = hx + s * 0.42
        y = hy - HEAD_R * 0.9
        z = hz - 0.05
        R.add("head", "eye", D.ball(0.24, (x, y, z), (0.8, 0.45, 1.05 if style == "round" else 0.8)))
        R.add("head", "white", D.ball(0.08, (x + 0.07 * s * -1 + 0.04, y - 0.1, z + 0.1)))
        R.add("head", "white", D.ball(0.04, (x - 0.06, y - 0.1, z - 0.08)))
        R.add("head", "blush", D.ball(0.16, (hx + s * 0.72, hy - HEAD_R * 0.72, hz - 0.35), (1, 0.4, 0.55)))


def base(R, legs_key="fur", arms_key="fur", belly=True, head_scale=(1, 1, 1), body_scale=(1, 1, 1)):
    """Standart chibi gövde: tombul gövde, göbek, iri baş, kollar, bacaklar ve ayaklar."""
    bs = body_scale
    R.add("body", "fur", D.ball(0.95, (0, 0, 1.75), (1.0 * bs[0], 0.9 * bs[1], 1.0 * bs[2])))
    if belly:
        R.add("body", "fur2", D.ball(0.7, (0, -0.56, 1.65), (0.95, 0.56, 1.0)))  # gövde yüzeyinin önünde (titreşmesin)
    hs = head_scale
    R.add("head", "fur", D.ball(HEAD_R, HEAD_C, hs, seg=28))
    for s, bone in ((-1, "armL"), (1, "armR")):
        sx = JOINTS[bone][0]
        R.add(bone, arms_key, capsule((sx, 0, 2.2), (sx + s * 0.28, -0.12, 1.55), 0.24))
    for s, bone in ((-1, "legL"), (1, "legR")):
        x = JOINTS[bone][0]
        R.add(bone, legs_key, capsule((x, 0, 1.0), (x, 0, 0.35), 0.28))
        R.add(bone, "feet" if legs_key != "fur" else legs_key, D.ball(0.32, (x, -0.12, 0.2), (1, 1.3, 0.62)))


def mouth_smile(R, z=None, key="dark"):
    hz = HEAD_C[2] - 0.42 if z is None else z
    pts = [(-0.14, -HEAD_R * 0.97, hz + 0.04), (-0.05, -HEAD_R * 1.0, hz - 0.03), (0.05, -HEAD_R * 1.0, hz - 0.03),
           (0.14, -HEAD_R * 0.97, hz + 0.04)]
    R.add("head", key, D.tube(pts, 0.025))


SPECIES = {}


def species(name, palette):
    def deco(fn):
        SPECIES[name] = (fn, palette)
        return fn
    return deco


@species("bunny", {"fur": (255, 244, 230), "fur2": (255, 255, 255), "inner": (255, 180, 200), "nose": (255, 140, 170)})
def bunny(R):
    base(R)
    eyes(R)
    for s in (-1, 1):
        R.add("head", "fur", D.ball(0.32, (s * 0.45, 0.05, 4.9), (0.9, 0.6, 2.4)))
        R.add("head", "inner", D.ball(0.2, (s * 0.45, -0.1, 4.95), (0.8, 0.4, 2.0)))
    R.add("head", "fur2", D.ball(0.35, (0, -1.02, 3.15), (1.2, 0.6, 0.8)))
    R.add("head", "nose", D.ball(0.1, (0, -1.2, 3.3), (1.2, 0.8, 0.8)))
    R.add("tail", "fur2", D.ball(0.35, (0, 0.9, 1.3)))


@species("hedgehog", {"fur": (196, 150, 110), "fur2": (250, 228, 196), "spike": (130, 92, 66), "nose": (60, 40, 40)})
def hedgehog(R):
    base(R)
    eyes(R)
    R.add("head", "fur2", D.ball(0.55, (0, -0.85, 3.25), (1.1, 0.7, 0.85)))
    R.add("head", "nose", D.ball(0.13, (0, -1.28, 3.28)))
    for i in range(22):
        a = (i / 22) * math.pi * 1.6 - math.pi * 0.8
        for ring, (rz, rr) in enumerate(((3.95, 0.95), (3.4, 1.12), (2.6, 1.0), (1.9, 0.95))):
            if (i + ring) % 2:
                continue
            x = math.sin(a) * rr
            y = math.cos(a) * rr * 0.9 + 0.1
            if y < 0.05 and ring < 2:
                continue
            tip = (x * 1.35, y * 1.35 + 0.15, rz + 0.25)
            o = D.cyl(0.14, 0.55, ((x + tip[0]) / 2, (y + tip[1]) / 2, (rz + tip[2]) / 2), 8, 0, r2=0.01,
                      rot=tuple((Vector(tip) - Vector((x, y, rz))).to_track_quat("Z", "Y").to_euler()))
            R.add("head" if ring < 2 else "body", "spike", o)


@species("duckling", {"fur": (255, 226, 120), "fur2": (255, 240, 170), "beak": (255, 160, 70), "feet": (255, 160, 70)})
def duckling(R):
    base(R, legs_key="feet")
    eyes(R)
    R.add("head", "beak", D.ball(0.42, (0, -1.15, 3.2), (1.2, 0.8, 0.45)))
    R.add("head", "fur", D.ball(0.18, (0.05, 0, 4.65), (0.6, 0.6, 1.4)), D.ball(0.14, (-0.18, 0.05, 4.55), (0.6, 0.6, 1.2)))
    for s, bone in ((-1, "armL"), (1, "armR")):
        R.add(bone, "fur2", D.ball(0.3, (s * 1.15, 0.05, 1.85), (0.6, 0.9, 1.3)))
    R.add("tail", "fur", D.ball(0.3, (0, 0.9, 1.4), (1.0, 0.8, 0.6)))


@species("frog", {"fur": (150, 214, 120), "fur2": (220, 244, 180), "eye": (40, 30, 40), "blush": (255, 150, 170)})
def frog(R):
    base(R, head_scale=(1.15, 1.0, 0.9))
    for s in (-1, 1):
        R.add("head", "fur", D.ball(0.42, (s * 0.55, -0.35, 4.3)))
        R.add("head", "white", D.ball(0.3, (s * 0.55, -0.62, 4.35)))
        R.add("head", "eye", D.ball(0.18, (s * 0.55, -0.82, 4.35), (1, 0.6, 1.1)))
        R.add("head", "blush", D.ball(0.18, (s * 0.8, -0.85, 3.2), (1, 0.4, 0.55)))
    mouth_smile(R, 3.1)
    R.add("head", "fur2", D.ball(0.6, (0, -0.8, 3.0), (1.3, 0.6, 0.55)))


@species("bearcub", {"fur": (196, 140, 96), "fur2": (240, 210, 170), "nose": (70, 45, 40), "inner": (240, 190, 160)})
def bearcub(R):
    base(R)
    eyes(R)
    for s in (-1, 1):
        R.add("head", "fur", D.ball(0.38, (s * 0.8, 0.0, 4.35), (1, 0.6, 1)))
        R.add("head", "inner", D.ball(0.22, (s * 0.8, -0.18, 4.35), (1, 0.4, 1)))
    R.add("head", "fur2", D.ball(0.45, (0, -0.95, 3.2), (1.2, 0.7, 0.85)))
    R.add("head", "nose", D.ball(0.15, (0, -1.3, 3.35), (1.3, 0.8, 0.9)))
    R.add("tail", "fur", D.ball(0.25, (0, 0.85, 1.3)))


@species("penguin", {"fur": (70, 80, 110), "fur2": (255, 255, 255), "beak": (255, 170, 60), "feet": (255, 170, 60)})
def penguin(R):
    base(R, legs_key="feet", belly=False)
    R.add("body", "fur2", D.ball(0.8, (0, -0.35, 1.7), (1.0, 0.7, 1.05)))
    R.add("head", "fur2", D.ball(0.85, (0, -0.45, 3.35), (1.05, 0.75, 0.85)))
    eyes(R)
    R.add("head", "beak", D.ball(0.22, (0, -1.25, 3.2), (1.3, 1.0, 0.6)))
    for s, bone in ((-1, "armL"), (1, "armR")):
        R.add(bone, "fur", D.ball(0.3, (s * 1.15, 0.05, 1.8), (0.45, 0.8, 1.4)))


@species("koala", {"fur": (176, 176, 190), "fur2": (240, 240, 245), "nose": (60, 55, 70), "inner": (250, 230, 235)})
def koala(R):
    base(R)
    eyes(R)
    for s in (-1, 1):
        R.add("head", "fur", D.ball(0.55, (s * 1.05, 0.05, 4.05), (1, 0.55, 1)))
        R.add("head", "inner", D.ball(0.36, (s * 1.05, -0.2, 4.05), (1, 0.4, 1)))
    R.add("head", "nose", D.ball(0.28, (0, -1.2, 3.25), (0.9, 0.7, 1.3)))


@species("pandacub", {"fur": (255, 255, 255), "fur2": (255, 255, 255), "patch": (50, 45, 60), "nose": (50, 45, 60)})
def pandacub(R):
    base(R, legs_key="patch", arms_key="patch")
    for s in (-1, 1):
        R.add("head", "patch", D.ball(0.34, (s * 0.8, 0.0, 4.35), (1, 0.6, 1)))
        R.add("head", "patch", D.ball(0.3, (s * 0.42, -0.97, 3.42), (0.9, 0.3, 1.2)))
    eyes(R)
    R.add("head", "nose", D.ball(0.12, (0, -1.2, 3.18), (1.3, 0.8, 0.8)))
    R.add("body", "patch", D.ball(0.5, (0, 0.2, 2.35), (1.9, 0.9, 0.5)))


@species("cloudspirit", {"fur": (255, 255, 255), "fur2": (240, 246, 255), "blush": (170, 210, 255), "accent": (255, 214, 120)})
def cloudspirit(R):
    base(R, belly=False)
    for (x, y, z, r) in ((-0.8, 0.1, 2.0, 0.55), (0.8, 0.1, 2.0, 0.55), (0, 0.5, 2.2, 0.6), (0, -0.2, 1.3, 0.55)):
        R.add("body", "fur2", D.ball(r, (x, y, z)))
    for (x, y, z, r) in ((-0.8, 0.2, 4.2, 0.45), (0.8, 0.2, 4.2, 0.45), (0, 0.3, 4.55, 0.55), (-0.4, 0.5, 4.4, 0.4)):
        R.add("head", "fur2", D.ball(r, (x, y, z)))
    eyes(R)
    mouth_smile(R)
    R.add("head", "accent", D.torus(0.55, 0.06, (0, 0.1, 4.95)))


@species("mushroomfairy", {"fur": (255, 232, 214), "fur2": (255, 248, 240), "cap": (240, 90, 110), "dot": (255, 255, 255),
                           "wing": (200, 240, 255)})
def mushroomfairy(R):
    base(R)
    eyes(R)
    mouth_smile(R)
    R.add("head", "cap", D.ball(1.45, (0, 0.05, 4.2), (1, 1, 0.55)))
    for (x, y, z) in ((0.6, -0.9, 4.35), (-0.7, -0.7, 4.45), (0.1, -0.4, 4.9), (0.9, 0.4, 4.5), (-0.8, 0.6, 4.4)):
        R.add("head", "dot", D.ball(0.18, (x, y, z), (1, 1, 0.5)))
    for s in (-1, 1):
        o = D.ball(0.6, (s * 0.75, 0.8, 2.4), (0.9, 0.12, 1.5))
        o.rotation_euler = (0, s * 0.4, 0)
        R.add("body", "wing", o)


@species("moonowl", {"fur": (160, 168, 240), "fur2": (230, 232, 255), "beak": (255, 200, 110), "moon": (255, 226, 150),
                     "feet": (255, 200, 110)})
def moonowl(R):
    base(R, legs_key="feet")
    for s in (-1, 1):
        R.add("head", "fur2", D.ball(0.42, (s * 0.42, -0.95, 3.4), (1, 0.4, 1)))
        R.add("head", "fur", D.ball(0.22, (s * 0.8, 0.0, 4.55), (0.7, 0.6, 1.4)))
        R.add(("armL", "armR")[(s + 1) // 2], "fur", D.ball(0.32, (s * 1.12, 0.1, 1.85), (0.5, 0.85, 1.35)))
    eyes(R)
    R.add("head", "beak", D.ball(0.14, (0, -1.22, 3.12), (0.9, 0.8, 1.2)))
    R.add("head", "moon", D.torus(0.2, 0.06, (0.15, -1.02, 4.1), rot=(math.pi / 2, 0, 0)))


@species("starwhale", {"fur": (100, 130, 230), "fur2": (220, 234, 255), "star": (255, 226, 130)})
def starwhale(R):
    base(R, head_scale=(1.15, 1.1, 0.95))
    eyes(R)
    mouth_smile(R)
    R.add("head", "fur2", D.ball(0.8, (0, -0.55, 3.0), (1.25, 0.8, 0.5)))
    for (x, y, z) in ((0.6, 0.6, 4.3), (-0.7, 0.4, 4.1), (0.2, 0.9, 3.8), (0.9, 0.2, 3.9)):
        R.add("head", "star", D.ball(0.12, (x, y, z)))
    R.add("tail", "fur", D.ball(0.4, (0, 1.0, 1.35), (1.8, 0.5, 0.35)))
    R.add("head", "fur2", D.tube([(0, 0.1, 4.55), (0.1, 0.1, 5.0), (0.35, 0.1, 5.15)], 0.07))


@species("auroradragon", {"fur": (140, 224, 200), "fur2": (230, 250, 236), "horn": (255, 240, 220),
                          "wing": (190, 170, 255), "spike": (200, 180, 255)})
def auroradragon(R):
    base(R)
    eyes(R)
    mouth_smile(R)
    for s in (-1, 1):
        R.add("head", "horn", D.cyl(0.14, 0.6, (s * 0.5, 0.15, 4.55), 12, 0, r2=0.03, rot=(0.3, s * 0.35, 0)))
        o = D.ball(0.7, (s * 0.85, 0.85, 2.5), (1.0, 0.1, 0.8))
        o.rotation_euler = (0, s * 0.5, s * 0.3)
        R.add("body", "wing", o)
    R.add("tail", "fur", D.cyl(0.3, 1.4, (0, 1.4, 1.1), 16, 0.05, r2=0.08, rot=(1.3, 0, 0)))
    for z in (4.6, 4.2, 3.7, 2.6, 2.0):
        R.add("head" if z > 3 else "body", "spike", D.cyl(0.14, 0.35, (0, 1.05 if z > 3 else 0.95, z), 8, 0, r2=0.01, rot=(-0.6, 0, 0)))


@species("duchess_velvet", {"fur": (206, 180, 236), "fur2": (240, 228, 250), "gold": (255, 210, 110), "pearl": (255, 250, 245),
                            "inner": (255, 200, 225)})
def duchess_velvet(R):
    base(R, belly=False)
    eyes(R)
    mouth_smile(R)
    for s in (-1, 1):  # kaniş kulakları (kabarık)
        R.add("head", "fur2", D.ball(0.42, (s * 1.08, 0.05, 3.5), (0.8, 0.7, 1.4)))
    R.add("head", "fur2", D.ball(0.55, (0, 0.1, 4.6)))  # tepe ponponu
    R.add("head", "gold", D.torus(0.35, 0.07, (0, 0.1, 5.1)))
    for i in range(5):
        a = i / 5 * 2 * math.pi
        R.add("head", "gold", D.cyl(0.07, 0.3, (math.cos(a) * 0.33, 0.1 + math.sin(a) * 0.33, 5.27), 8, 0, r2=0.02))
    for i in range(14):  # inci kolye
        a = -math.pi * 0.85 + i / 13 * math.pi * 0.7
        R.add("body", "pearl", D.ball(0.09, (math.sin(a) * 0.85, -math.cos(a) * 0.75, 2.45)))
    R.add("body", "fur2", D.ball(0.4, (0, 0.2, 1.0)))
    R.add("tail", "fur2", D.ball(0.32, (0, 0.95, 1.55)))
    for s, bone in ((-1, "armL"), (1, "armR")):
        R.add(bone, "fur2", D.ball(0.26, (s * 1.2, -0.12, 1.55)))


def build(out_dir, only=None):
    D.reset()
    col = 0
    palettes = {}
    for name, (fn, palette) in SPECIES.items():
        if only and name not in only:
            continue
        R = Rig()
        fn(R)
        gx = col * 8.0
        col += 1
        palettes[name] = {k: list(v) for k, v in palette.items()}
        for (bone, key), objs in R.parts.items():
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
            j.name = f"cm_{name}__{bone}__{key}"
            j.data.name = j.name
            j.location = (j.location[0] + gx, j.location[1], j.location[2])
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    out = os.path.join(out_dir, "Musteri.obj")
    bpy.ops.wm.obj_export(filepath=out, export_selected_objects=True, export_materials=False, export_uv=False,
                          export_normals=False, forward_axis="NEGATIVE_Z", up_axis="Y", apply_modifiers=True,
                          export_triangulated_mesh=True)
    # Roblox ekseni: (x, y, z)_blender → (x, z, −y)
    joints = {b: [p[0], p[2], -p[1]] for b, p in JOINTS.items()}
    json.dump({"joints": joints, "palettes": palettes}, open(os.path.join(out_dir, "skeleton.json"), "w"), indent=1)
    tris = sum(len(o.data.polygons) for o in bpy.context.scene.objects if o.type == "MESH")
    print("MUSTERI", out, len(palettes), "tür", tris, "üçgen")
    return palettes


def sheet(out_dir, palettes):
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
    sh.object_outline_color = (0.36, 0.23, 0.32)
    sc.render.resolution_x = sc.render.resolution_y = 360
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    sc.collection.objects.link(cam)
    sc.camera = cam
    shared = {"eye": (40, 30, 40), "white": (255, 255, 255), "blush": (255, 160, 180), "dark": (70, 50, 60)}
    groups = {}
    for o in sc.objects:
        if o.type == "MESH" and o.name.startswith("cm_"):
            sp, bone, key = o.name[3:].split("__")
            c = palettes[sp].get(key) or shared.get(key, (200, 200, 200))
            o.color = (c[0] / 255, c[1] / 255, c[2] / 255, 1)
            groups.setdefault(sp, []).append(o)
    for sp, objs in groups.items():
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
        d = Vector((0.45, -1.0, 0.3)).normalized()
        cam.location = center + d * (radius * 4 + 5)
        cam.rotation_euler = (center - cam.location).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(prev, sp + ".png")
        bpy.ops.render.render(write_still=True)
    print("SAYFA", prev, len(groups))


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out_dir = os.path.abspath(argv[0] if argv else "build/customers")
    os.makedirs(out_dir, exist_ok=True)
    pal = build(out_dir, argv[2:] or None)
    if len(argv) > 1 and argv[1] == "sheet":
        sheet(out_dir, pal)
