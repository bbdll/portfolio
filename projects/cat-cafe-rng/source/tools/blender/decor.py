"""Kafe dekor kütüphanesi (Blender, ekransız): 63 eşya + kafe parçaları, tek tarz — yuvarlatılmış kenarlar, tombul
minderler, kedi kulağı/pati süsleri, pastel. Her eşya renk anahtarlı parçalardan oluşur: nesne adı "<eşya>__<anahtar>"
(ör. sofa__cushion); renk ve malzeme Roblox'ta paletten (DecorPalette) verilir. Ölçüler oyun ölçüsünde (stud),
ayak izinin içinde; önü −Y (OBJ'de +Z), arkası +Y. Masa sandalyeleri DecorModels.SEATS ile birebir.

  /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python tools/blender/decor.py -- build/decor [önizleme.png]
Çıktı: build/decor/Dekor.obj + layout.json (eşya → ızgara ofseti).
"""
import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

SEG = 3  # eğim segmenti (üçgen bütçesi)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _finish(o, bevel=0.0, seg=SEG, smooth=True):
    if bevel > 0:
        m = o.modifiers.new("bev", "BEVEL")
        m.width = bevel
        m.segments = seg
        m.limit_method = "ANGLE"
        m.harden_normals = False
    if smooth and o.type == "MESH":
        for p in o.data.polygons:
            p.use_smooth = True
    return o


def box(sx, sy, sz, loc, bevel=0.08, rot=(0, 0, 0), seg=SEG):
    bpy.ops.mesh.primitive_cube_add(location=loc, rotation=rot)
    o = bpy.context.active_object
    o.scale = (sx / 2, sy / 2, sz / 2)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return _finish(o, min(bevel, sx / 2 - 0.001, sy / 2 - 0.001, sz / 2 - 0.001), seg)


def cyl(r, h, loc, verts=32, bevel=0.05, rot=(0, 0, 0), r2=None):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=h, location=loc, rotation=rot)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r2, depth=h, location=loc, rotation=rot)
    o = bpy.context.active_object
    return _finish(o, min(bevel, h / 2 - 0.001, r * 0.5), SEG)


def ball(r, loc, scale=(1, 1, 1), seg=20):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=max(8, seg // 2), radius=r, location=loc)
    o = bpy.context.active_object
    o.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return _finish(o, 0)


def torus(R, r, loc, rot=(0, 0, 0), seg=40, minor=10):
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, location=loc, rotation=rot,
                                     major_segments=seg, minor_segments=minor)
    return _finish(bpy.context.active_object, 0)


def tube(points, radius, closed=False, res=6, poly=False):
    """Noktalardan geçen yuvarlak boru (neon tabela, dal, askı ipi). poly: köşeler keskin (eğri yumuşatılmaz)."""
    cu = bpy.data.curves.new("tube", "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = radius
    cu.bevel_resolution = 2
    cu.resolution_u = res
    sp = cu.splines.new("POLY" if poly or len(points) < 3 else "BEZIER")
    if sp.type == "BEZIER":
        sp.bezier_points.add(len(points) - 1)
        for bp, p in zip(sp.bezier_points, points):
            bp.co = p
            bp.handle_left_type = bp.handle_right_type = "AUTO"
    else:
        sp.points.add(len(points) - 1)
        for pt, p in zip(sp.points, points):
            pt.co = (*p, 1)
    sp.use_cyclic_u = closed
    o = bpy.data.objects.new("tube", cu)
    bpy.context.collection.objects.link(o)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.convert(target="MESH")
    return _finish(bpy.context.active_object, 0)


def wedge_ear(x, y, z, s, depth=0.2, tilt=0.0):
    """Kedi kulağı: yuvarlatılmış üçgen prizma (ön −Y)."""
    me = bpy.data.meshes.new("kulak")
    bm = bmesh.new()
    pts = [(-0.5, 0.0), (0.5, 0.0), (0.05 + tilt, 0.9)]
    a = [bm.verts.new((x + p[0] * s, y - depth / 2, z + p[1] * s)) for p in pts]
    b = [bm.verts.new((x + p[0] * s, y + depth / 2, z + p[1] * s)) for p in pts]
    bm.faces.new(a)
    bm.faces.new(list(reversed(b)))
    for i in range(3):
        j = (i + 1) % 3
        bm.faces.new((a[i], a[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("kulak", me)
    bpy.context.collection.objects.link(o)
    return _finish(o, min(0.06, depth * 0.4), 3)


def paw(x, y, z, s, face="-y"):
    """Pati süsü (ön yüzde kabartma): yastık + dört parmak."""
    objs = []
    if face == "-y":
        objs.append(ball(0.22 * s, (x, y, z - 0.05 * s), (1.2, 0.4, 1.0)))
        for dx, dz in ((-0.24, 0.2), (-0.09, 0.32), (0.09, 0.32), (0.24, 0.2)):
            objs.append(ball(0.08 * s, (x + dx * s, y, z + dz * s), (1, 0.45, 1)))
    else:  # yukarı bakan
        objs.append(ball(0.22 * s, (x, y - 0.05 * s, z), (1.2, 1.0, 0.4)))
        for dx, dy in ((-0.24, 0.2), (-0.09, 0.32), (0.09, 0.32), (0.24, 0.2)):
            objs.append(ball(0.08 * s, (x + dx * s, y + dy * s, z), (1, 1, 0.45)))
    return objs


def flame(x, y, z, h):
    """Alev dili: yuvarlak dip + sivri uç (ön −Y), taban z."""
    r = h * 0.32
    return [ball(r, (x, y, z + r), (1, 0.7, 1)), cyl(r, h - r, (x, y, z + r + (h - r) / 2), 20, 0, r2=0.0)]


def round_rect(w, h, r, y, zc, n=6):
    """XZ düzleminde yuvarlatılmış dikdörtgen yol (tabela çerçevesi), merkez (0, y, zc)."""
    pts = []
    for cx, cz, a0 in ((w / 2 - r, h / 2 - r, 0), (-(w / 2 - r), h / 2 - r, 90), (-(w / 2 - r), -(h / 2 - r), 180),
                       (w / 2 - r, -(h / 2 - r), 270)):
        for i in range(n + 1):
            a = math.radians(a0 + 90 * i / n)
            pts.append((cx + math.cos(a) * r, y, zc + cz + math.sin(a) * r))
    return pts


def plate(w, h, t, loc, r):
    """Kenarları yuvarlatılmış levha (ön −Y): köşe yarıçapı r."""
    return box(w, t, h, loc, min(r, t / 2 - 0.001) if r < t / 2 else t / 2 - 0.001)


# ── eşyalar ──────────────────────────────────────────────────────────────────────────────────────────────
ITEMS = {}


def item(name):
    def deco(fn):
        ITEMS[name] = fn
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
        return self


def chair(P, x, y, face_angle, seat=1.72):
    """Kafe sandalyesi: taban ortası (x, y), yüzü face_angle yönüne (radyan, 0 = −Y). Minder üstü = seat."""
    ca, sa = math.cos(face_angle), math.sin(face_angle)

    def at(lx, ly, lz):  # yerel (ön −Y) → dünya
        return (x + lx * ca - ly * sa, y + lx * sa + ly * ca, lz)
    rot = (0, 0, face_angle)
    for lx in (-0.55, 0.55):
        for ly in (-0.55, 0.55):
            P.add("wood", cyl(0.09, seat - 0.3, at(lx, ly, (seat - 0.3) / 2), 12, 0.03))
    P.add("cream", box(1.55, 1.55, 0.2, at(0, 0, seat - 0.28), 0.07, rot))
    P.add("cushion", box(1.35, 1.35, 0.16, at(0, 0.02, seat - 0.1), 0.07, rot))
    P.add("cream", box(1.5, 0.2, 1.55, at(0, 0.7, seat + 0.62), 0.09, rot))
    for s in (-1, 1):
        lx, ly, lz = at(s * 0.45, 0.7, seat + 1.35)
        P.add("cream", wedge_ear(0, 0, 0, 0.5, 0.18, -0.12 * s))
        o = P.d["cream"][-1]
        o.rotation_euler = (0, 0, face_angle)
        o.location = (lx, ly, lz)


def cafe_table(P, radius, height=2.6):
    P.add("white", cyl(radius, 0.24, (0, 0, height - 0.12), 48, 0.08))
    P.add("pink", cyl(radius + 0.05, 0.1, (0, 0, height - 0.28), 48, 0.04))
    P.add("wood", cyl(0.17, height - 0.35, (0, 0, (height - 0.35) / 2), 16, 0.03))
    P.add("wood", cyl(0.7, 0.16, (0, 0, 0.08), 32, 0.06))
    P.add("sky", cyl(0.14, 0.4, (0.05, 0.1, height + 0.2), 16, 0.03))
    P.add("pink", ball(0.17, (0.05, 0.1, height + 0.5)))
    for a in (0.6, 3.7):
        cx, cy = math.cos(a) * radius * 0.6, math.sin(a) * radius * 0.6
        P.add("white", cyl(0.15, 0.3, (cx, cy, height + 0.15), 16, 0.04))
        P.add("brown", cyl(0.12, 0.02, (cx, cy, height + 0.3), 16, 0))


@item("table_2")
def table_2(P):
    cafe_table(P, 1.25)
    # sandalyenin önü yerel −Y; açı onu masaya çevirir (sol sandalye +X'e, sağdaki −X'e bakar, arkalık dışarıda)
    chair(P, -2.05, 0, math.pi / 2)
    chair(P, 2.05, 0, -math.pi / 2)


@item("table_4")
def table_4(P):
    cafe_table(P, 1.65)
    chair(P, -2.75, 0, math.pi / 2)
    chair(P, 2.75, 0, -math.pi / 2)
    chair(P, 0, -2.75, math.pi)
    chair(P, 0, 2.75, 0)


@item("cushion")
def cushion(P):
    P.add("cushion", box(1.6, 1.6, 0.45, (0, 0, 0.25), 0.2, seg=4))
    for c in ((-0.8, -0.8), (0.8, -0.8), (-0.8, 0.8), (0.8, 0.8)):
        P.add("cushionAlt", ball(0.12, (c[0], c[1], 0.28)))
    P.add("cream", paw(0, 0, 0.5, 0.9, "up"))


@item("food_bowl")
def food_bowl(P):
    P.add("pink", cyl(0.7, 0.4, (0, 0, 0.2), 32, 0.12, r2=0.55))
    P.add("cream", cyl(0.55, 0.06, (0, 0, 0.38), 32, 0))
    for i in range(7):
        a = i * 0.9
        P.add("brown", ball(0.1, (math.cos(a) * 0.3, math.sin(a) * 0.3, 0.44), (1, 1, 0.7)))
    P.add("white", paw(0, -0.68, 0.2, 0.5))


@item("cardboard_box")
def cardboard_box(P):
    P.add("kraft", box(1.7, 1.5, 1.1, (0, 0, 0.55), 0.06))
    for s in (-1, 1):
        o = box(1.7, 0.08, 0.6, (0, s * 0.95, 1.25), 0.03, rot=(s * 0.55, 0, 0))
        P.add("kraft", o)
    P.add("kraftDark", box(1.72, 0.05, 0.15, (0, -0.76, 0.7), 0.02))
    P.add("kraftDark", wedge_ear(-0.45, 0, 1.1, 0.4, 0.1), wedge_ear(0.45, 0, 1.1, 0.4, 0.1))


@item("yarn_basket")
def yarn_basket(P):
    P.add("kraft", cyl(0.8, 0.8, (0, 0, 0.4), 32, 0.08, r2=0.9))
    P.add("kraftDark", torus(0.9, 0.07, (0, 0, 0.8)))
    for i, key in enumerate(("pink", "mint", "lavender")):
        a = i * 2.1
        P.add(key, ball(0.34, (math.cos(a) * 0.35, math.sin(a) * 0.35, 0.95)))
    P.add("kraftDark", torus(0.55, 0.05, (0, 0, 1.25), rot=(1.2, 0, 0)))


@item("scratch_post")
def scratch_post(P):
    P.add("cream", box(1.7, 1.7, 0.3, (0, 0, 0.15), 0.1))
    P.add("rope", cyl(0.3, 3.0, (0, 0, 1.8), 24, 0.02))
    for z in (0.6, 1.2, 1.8, 2.4, 3.0):
        P.add("kraftDark", torus(0.31, 0.03, (0, 0, z)))
    P.add("pink", box(1.3, 1.3, 0.25, (0, 0, 3.4), 0.1))
    P.add("pink", wedge_ear(-0.35, 0, 3.5, 0.45, 0.16), wedge_ear(0.35, 0, 3.5, 0.45, 0.16))
    P.add("butter", ball(0.18, (0.55, -0.4, 2.9)))
    P.add("white", tube([(0.4, -0.3, 3.3), (0.5, -0.35, 3.1), (0.55, -0.4, 3.0)], 0.02))


@item("cat_bed")
def cat_bed(P):
    P.add("cushionAlt", box(3.4, 1.7, 0.5, (0, 0, 0.25), 0.22, seg=4))
    for y in (-0.72, 0.72):
        P.add("cushionAlt", cyl(0.26, 3.3, (0, y, 0.55), 20, 0.1, rot=(0, math.pi / 2, 0)))
    for x in (-1.6, 1.6):
        P.add("cushionAlt", cyl(0.26, 1.4, (x, 0, 0.55), 20, 0.1, rot=(math.pi / 2, 0, 0)))
    P.add("cushion", box(3.0, 1.25, 0.25, (0, 0, 0.55), 0.12))
    P.add("cream", paw(0.9, 0, 0.72, 0.8, "up"))


@item("water_fountain")
def water_fountain(P):
    P.add("mint", cyl(0.8, 0.5, (0, 0, 0.25), 32, 0.12, r2=0.7))
    P.add("water", cyl(0.62, 0.06, (0, 0, 0.47), 32, 0))
    P.add("mint", cyl(0.25, 0.7, (0, 0, 0.8), 20, 0.06))
    P.add("white", ball(0.3, (0, 0, 1.25), (1, 1, 0.6)))
    P.add("water", tube([(0, 0, 1.4), (0.2, 0.05, 1.3), (0.35, 0.05, 0.6)], 0.05))
    P.add("white", paw(0, -0.72, 0.25, 0.5))


@item("window_perch")
def window_perch(P):
    P.add("wood", box(3.4, 1.4, 0.2, (0, -0.1, 3.0), 0.06))
    P.add("cushion", box(3.0, 1.1, 0.25, (0, -0.1, 3.2), 0.12))
    for x in (-1.3, 1.3):
        P.add("wood", box(0.18, 1.1, 0.8, (x, 0.3, 2.55), 0.04, rot=(0.6, 0, 0)))
    P.add("woodDark", box(3.4, 0.15, 0.4, (0, 0.62, 2.9), 0.04))


def platform(P, key, r, z, h=0.3):
    P.add(key, cyl(r, h, (0, 0, z), 32, 0.1))


@item("cat_tree_small")
def cat_tree_small(P):
    P.add("cream", box(3.4, 3.4, 0.35, (0, 0, 0.17), 0.14))
    P.add("rope", cyl(0.28, 3.8, (0.7, 0.6, 2.1), 20, 0.02))
    P.add("rope", cyl(0.28, 2.0, (-0.9, -0.5, 1.2), 20, 0.02))
    P.add("cushion", cyl(1.0, 0.3, (-0.9, -0.5, 2.2), 32, 0.12))
    P.add("cushion", cyl(1.05, 0.3, (0.6, 0.5, 4.1), 32, 0.12))
    P.add("cushionAlt", torus(0.95, 0.14, (0.6, 0.5, 4.3)))
    P.add("cushion", wedge_ear(0.25, 0.5, 4.35, 0.45, 0.14), wedge_ear(0.95, 0.5, 4.35, 0.45, 0.14))
    P.add("butter", ball(0.18, (-1.5, -1.2, 1.7)))
    P.add("white", tube([(-1.55, -1.1, 2.15), (-1.52, -1.15, 1.95), (-1.5, -1.2, 1.85)], 0.02))


@item("cat_tree_tall")
def cat_tree_tall(P):
    P.add("cream", box(5.2, 5.2, 0.4, (0, 0, 0.2), 0.16))
    for (x, y, h) in ((1.4, 1.3, 7.8), (-1.5, -1.2, 5.6), (-1.4, 1.4, 3.2)):
        P.add("rope", cyl(0.32, h, (x, y, 0.4 + h / 2), 20, 0.02))
    P.add("cushion", cyl(1.3, 0.35, (-1.4, 1.4, 3.7), 32, 0.12))
    P.add("cushionAlt", cyl(1.3, 0.35, (-1.5, -1.2, 6.1), 32, 0.12))
    # tepede kulaklı ev
    P.add("pink", box(2.4, 2.4, 1.9, (1.3, 1.2, 8.9), 0.2))
    P.add("dark", cyl(0.55, 0.2, (1.3, 0.0, 8.8), 24, 0.05, rot=(math.pi / 2, 0, 0)))
    P.add("pink", wedge_ear(0.7, 1.2, 9.8, 0.7, 0.2), wedge_ear(1.9, 1.2, 9.8, 0.7, 0.2))
    P.add("butter", ball(0.2, (2.3, -1.9, 3.0)))


@item("heater")
def heater(P):
    P.add("white", box(1.7, 0.9, 1.6, (0, 0, 0.9), 0.2))
    for i in range(5):
        P.add("peach", box(1.2, 0.05, 0.1, (0, -0.47, 0.6 + i * 0.18), 0.02))
    P.add("neonWarm", box(1.1, 0.04, 0.8, (0, -0.44, 0.95), 0.02))
    for x in (-0.6, 0.6):
        P.add("wood", cyl(0.08, 0.2, (x, 0, 0.1), 12, 0.02))
    P.add("pink", ball(0.1, (0.6, -0.46, 1.5)))
    P.add("white", wedge_ear(-0.45, 0, 1.65, 0.45, 0.2), wedge_ear(0.45, 0, 1.65, 0.45, 0.2))


@item("jukebox")
def jukebox(P):
    P.add("pink", box(3.3, 1.5, 3.4, (0, 0, 1.7), 0.25))
    P.add("pink", cyl(1.65, 1.5, (0, 0, 3.4), 40, 0.2, rot=(math.pi / 2, 0, 0)))
    P.add("neon", torus(1.4, 0.07, (0, -0.77, 3.4), rot=(math.pi / 2, 0, 0)))
    P.add("glass", box(2.2, 0.1, 1.1, (0, -0.78, 2.4), 0.05))
    P.add("butter", box(2.4, 0.1, 0.5, (0, -0.78, 1.3), 0.08))
    for i in range(5):
        P.add("mint", cyl(0.12, 0.08, (-0.8 + i * 0.4, -0.84, 1.3), 16, 0.02, rot=(math.pi / 2, 0, 0)))
    P.add("pink", wedge_ear(-1.0, 0, 4.6, 0.8, 0.3), wedge_ear(1.0, 0, 4.6, 0.8, 0.3))


@item("rug_round")
def rug_round(P):
    P.add("cushion", cyl(2.7, 0.08, (0, 0, 0.04), 64, 0.03))
    P.add("cream", torus(2.35, 0.07, (0, 0, 0.08)))
    P.add("cream", paw(0, 0.05, 0.1, 2.4, "up"))


@item("rug_long")
def rug_long(P):
    P.add("lavender", box(7.2, 5.2, 0.08, (0, 0, 0.04), 0.03))
    P.add("cream", box(6.6, 4.6, 0.03, (0, 0, 0.09), 0.01))
    P.add("lavender", box(6.2, 4.2, 0.03, (0, 0, 0.11), 0.01))
    for x in (-1.8, 0, 1.8):
        P.add("cream", paw(x, 0, 0.13, 1.3, "up"))
    for i in range(14):
        x = -3.4 + i * 0.52
        for y in (-2.65, 2.65):
            P.add("cream", box(0.1, 0.25, 0.04, (x, y, 0.03), 0))


@item("plant_pot")
def plant_pot(P):
    P.add("pot", cyl(0.6, 0.9, (0, 0, 0.45), 28, 0.1, r2=0.75))
    P.add("potRim", torus(0.73, 0.08, (0, 0, 0.9)))
    P.add("soil", cyl(0.65, 0.05, (0, 0, 0.88), 28, 0))
    for i in range(7):
        a = i * 0.9
        P.add("leaf", ball(0.38, (math.cos(a) * 0.3, math.sin(a) * 0.3, 1.35 + (i % 3) * 0.2), (0.8, 0.8, 1.1)))
    P.add("leafDark", ball(0.4, (0, 0, 1.9)))


@item("flower_pot")
def flower_pot(P):
    P.add("pink", cyl(0.55, 0.7, (0, 0, 0.35), 28, 0.1, r2=0.65))
    P.add("cream", torus(0.63, 0.07, (0, 0, 0.7)))
    for i, key in enumerate(("butter", "white", "lavender", "hotpink", "peach")):
        a = i * 1.25
        x, y = math.cos(a) * 0.3, math.sin(a) * 0.3
        P.add("leafDark", cyl(0.03, 0.6, (x, y, 1.0), 6, 0))
        for k in range(5):
            b = k * 1.256
            P.add(key, ball(0.12, (x + math.cos(b) * 0.13, y + math.sin(b) * 0.13, 1.33), (1, 1, 0.5)))
        P.add("butter" if key != "butter" else "peach", ball(0.07, (x, y, 1.36)))
    for i in range(5):
        a = i * 1.25 + 0.6
        P.add("leaf", ball(0.2, (math.cos(a) * 0.4, math.sin(a) * 0.4, 0.85), (1.3, 0.6, 0.4)))


@item("plant_tall")
def plant_tall(P):
    P.add("white", cyl(0.6, 1.3, (0, 0, 0.65), 28, 0.1, r2=0.7))
    P.add("mint", torus(0.65, 0.06, (0, 0, 1.0)))
    P.add("woodDark", cyl(0.07, 2.2, (0, 0, 2.3), 8, 0))
    for i in range(9):
        a = i * 0.7
        z = 2.0 + i * 0.26
        L = 0.9 - i * 0.05
        P.add("leaf" if i % 2 else "leafDark",
              ball(0.36, (math.cos(a) * L * 0.6, math.sin(a) * L * 0.6, z), (1.5, 0.7, 0.3)))
        P.d["leaf" if i % 2 else "leafDark"][-1].rotation_euler = (0.3, 0, a)


@item("yarn_ball")
def yarn_ball(P):
    P.add("pink", ball(0.55, (0, 0, 0.55)))
    for i in range(4):
        P.add("hotpink", torus(0.53, 0.035, (0, 0, 0.55), rot=(i * 0.8, 0.4 * i, 0), seg=32, minor=6))
    P.add("hotpink", tube([(0.4, -0.3, 0.3), (0.8, -0.6, 0.05), (1.1, -0.3, 0.03)], 0.03))


@item("armchair")
def armchair(P):
    P.add("cushion", box(3.2, 3.0, 1.0, (0, 0.1, 0.85), 0.3, seg=4))
    P.add("cushionAlt", box(2.3, 2.2, 0.4, (0, -0.1, 1.45), 0.18, seg=4))
    P.add("cushion", box(3.2, 0.8, 2.2, (0, 1.2, 1.9), 0.35, seg=4))
    for x in (-1.35, 1.35):
        P.add("cushion", box(0.6, 2.8, 1.5, (x, 0.1, 1.45), 0.28, seg=4))
    for x in (-1.2, 1.2):
        for y in (-1.1, 1.3):
            P.add("wood", cyl(0.12, 0.35, (x, y, 0.18), 12, 0.03))
    P.add("cushion", wedge_ear(-0.8, 1.2, 2.95, 0.6, 0.35), wedge_ear(0.8, 1.2, 2.95, 0.6, 0.35))
    P.add("white", paw(0, 0.78, 2.2, 0.9))


@item("floor_lamp")
def floor_lamp(P):
    P.add("wood", cyl(0.55, 0.15, (0, 0, 0.08), 28, 0.06))
    P.add("brass", cyl(0.06, 4.0, (0, 0, 2.1), 10, 0))
    P.add("shade", cyl(0.75, 0.8, (0, 0, 4.2), 28, 0.08, r2=0.45))
    P.add("glow", ball(0.25, (0, 0, 3.9)))
    P.add("shade", wedge_ear(-0.3, 0, 4.55, 0.35, 0.12), wedge_ear(0.3, 0, 4.55, 0.35, 0.12))


@item("sofa")
def sofa(P):
    P.add("cushion", box(5.4, 3.0, 1.0, (0, 0.1, 0.8), 0.3, seg=4))
    for x in (-1.25, 1.25):
        P.add("cushionAlt", box(2.3, 2.2, 0.42, (x, -0.1, 1.45), 0.18, seg=4))
    P.add("cushion", box(5.4, 0.8, 2.1, (0, 1.2, 1.85), 0.35, seg=4))
    for x in (-2.55, 2.55):
        P.add("cushion", box(0.6, 2.8, 1.4, (x, 0.1, 1.4), 0.28, seg=4))
    for x in (-2.3, 2.3):
        for y in (-1.1, 1.3):
            P.add("wood", cyl(0.12, 0.3, (x, y, 0.15), 12, 0.03))
    P.add("cushion", wedge_ear(-1.8, 1.2, 2.85, 0.6, 0.35), wedge_ear(1.8, 1.2, 2.85, 0.6, 0.35))
    P.add("butter", box(0.9, 0.35, 0.9, (-1.9, 0.55, 2.0), 0.3, rot=(0.2, 0, 0.2)))


@item("bench")
def bench(P):
    P.add("wood", box(3.6, 1.3, 0.25, (0, 0, 1.3), 0.08))
    for x in (-1.5, 1.5):
        P.add("woodDark", box(0.25, 1.1, 1.2, (x, 0, 0.6), 0.06))
    P.add("cushion", box(3.2, 1.1, 0.18, (0, 0, 1.5), 0.08))
    P.add("wood", box(3.6, 0.2, 1.0, (0, 0.55, 2.2), 0.08))
    P.add("wood", wedge_ear(-1.2, 0.55, 2.7, 0.45, 0.16), wedge_ear(1.2, 0.55, 2.7, 0.45, 0.16))


@item("bookshelf")
def bookshelf(P):
    W, D, H = 3.5, 1.3, 5.2
    P.add("wood", box(W, 0.15, H, (0, D / 2 - 0.075, H / 2), 0.04))  # arka pano (duvar tarafı)
    for x in (-W / 2 + 0.1, W / 2 - 0.1):
        P.add("wood", box(0.2, D, H, (x, 0, H / 2), 0.06))
    P.add("wood", box(W, D, 0.22, (0, 0, H - 0.11), 0.06))
    P.add("wood", box(W, D, 0.28, (0, 0, 0.14), 0.06))
    for z in (1.85, 3.45):
        P.add("wood", box(W - 0.3, D - 0.1, 0.14, (0, -0.02, z), 0.03))
    keys = ("pink", "mint", "lavender", "butter", "sky", "peach")
    for row, z in enumerate((0.28, 1.92, 3.52)):
        x, k = -1.45, row * 2
        while x < 1.15:
            w = 0.18 + (k % 3) * 0.06
            h = 0.95 + (k % 4) * 0.12
            tilt = 0.18 if k % 7 == 5 else 0
            P.add(keys[k % len(keys)], box(w, 0.8, h, (x + w / 2, -0.05, z + h / 2), 0.03, rot=(0, tilt, 0)))
            x += w + 0.03 + tilt
            k += 1
    P.add("pink", ball(0.28, (1.2, -0.1, 3.8)))
    P.add("leaf", ball(0.26, (1.2, -0.1, 2.2)))
    P.add("wood", wedge_ear(-1.1, 0.1, 5.2, 0.6, 0.3), wedge_ear(1.1, 0.1, 5.2, 0.6, 0.3))


@item("cake_stand")
def cake_stand(P):
    P.add("white", cyl(0.25, 0.1, (0, 0, 0.05), 20, 0.03))
    P.add("brass", cyl(0.05, 1.8, (0, 0, 1.0), 10, 0))
    for z, r in ((0.8, 0.75), (1.5, 0.55)):
        P.add("white", cyl(r, 0.08, (0, 0, z), 32, 0.03))
        for i in range(5):
            a = i * 1.256
            P.add("peach", cyl(0.14, 0.18, (math.cos(a) * r * 0.65, math.sin(a) * r * 0.65, z + 0.13), 16, 0.05))
            P.add("pink", ball(0.1, (math.cos(a) * r * 0.65, math.sin(a) * r * 0.65, z + 0.25), (1, 1, 0.6)))
    P.add("brass", ball(0.1, (0, 0, 1.95)))


@item("cat_condo")
def cat_condo(P):
    P.add("cream", box(3.4, 3.4, 0.3, (0, 0, 0.15), 0.12))
    P.add("lavender", box(3.0, 2.6, 2.0, (0, 0.2, 1.3), 0.25))
    P.add("dark", cyl(0.6, 0.2, (-0.6, -1.12, 1.2), 24, 0.05, rot=(math.pi / 2, 0, 0)))
    P.add("lavender", box(2.0, 2.0, 1.6, (0.4, 0.3, 3.1), 0.25))
    P.add("dark", cyl(0.45, 0.2, (0.4, -0.72, 3.0), 24, 0.05, rot=(math.pi / 2, 0, 0)))
    P.add("cushion", cyl(0.8, 0.25, (-0.9, -0.2, 2.45), 28, 0.1))
    P.add("lavender", wedge_ear(-0.1, 0.3, 3.9, 0.55, 0.2), wedge_ear(0.9, 0.3, 3.9, 0.55, 0.2))
    P.add("rope", cyl(0.2, 1.1, (1.2, -0.9, 0.85), 16, 0.02))


@item("fish_tank")
def fish_tank(P):
    P.add("woodDark", box(5.4, 1.6, 1.6, (0, 0.1, 0.8), 0.1))
    P.add("glass", box(5.2, 1.4, 2.4, (0, 0.1, 2.8), 0.08))
    P.add("water", box(5.0, 1.2, 2.0, (0, 0.1, 2.7), 0.04))
    P.add("woodDark", box(5.4, 1.6, 0.25, (0, 0.1, 4.1), 0.06))
    P.add("sand", box(5.0, 1.2, 0.2, (0, 0.1, 1.72), 0.04))
    for x, key in ((-1.5, "fishOrange"), (0.4, "fishPink"), (1.6, "butter")):
        P.add(key, ball(0.25, (x, -0.1, 2.8 + (x % 1) * 0.3), (1.4, 0.6, 1)))
        P.add(key, wedge_ear(x + 0.35, -0.1, 2.72, 0.3, 0.08))
    for x in (-2.0, -0.6, 1.0, 2.2):
        P.add("leaf", ball(0.2, (x, 0.3, 2.1), (0.5, 0.5, 1.8)))


@item("fireplace")
def fireplace(P):
    # ocak ağzı açık: iki yan sütun + üst kiriş, arkada koyu pano; içinde odun ve ateş görünür
    for x in (-2.1, 2.1):
        P.add("brick", box(1.2, 1.5, 2.7, (x, 0.2, 1.35), 0.1))
    P.add("brick", box(5.4, 1.5, 1.5, (0, 0.2, 3.45), 0.1))
    P.add("dark", box(3.0, 0.2, 2.7, (0, 0.85, 1.35), 0.02))
    P.add("dark", box(3.0, 1.5, 0.12, (0, 0.2, 0.06), 0.02))
    P.add("cream", box(5.8, 1.8, 0.35, (0, 0.1, 4.35), 0.1))
    P.add("woodDark", cyl(0.2, 2.0, (0, 0.2, 0.4), 16, 0.04, rot=(0, math.pi / 2, 0.3)))
    P.add("woodDark", cyl(0.2, 2.0, (0, 0.3, 0.4), 16, 0.04, rot=(0, math.pi / 2, -0.3)))
    for x, h in ((-0.55, 0.95), (0, 1.35), (0.55, 1.05)):
        P.add("fire", flame(x, 0.25, 0.55, h))
    for x, h in ((-0.3, 0.6), (0.3, 0.7), (0, 0.85)):
        P.add("flameCore", flame(x, 0.05, 0.6, h))
    P.add("brick", wedge_ear(-1.8, 0.2, 4.5, 0.9, 0.35), wedge_ear(1.8, 0.2, 4.5, 0.9, 0.35))
    for x in (-1.6, 1.8):
        P.add("pink" if x < 0 else "mint", cyl(0.2, 0.5, (x, 0, 4.77), 16, 0.05))


@item("piano")
def piano(P):
    P.add("pianoBody", box(5.2, 2.2, 3.0, (0, 0.6, 1.9), 0.18))
    P.add("pianoBody", box(5.2, 1.2, 0.3, (0, -0.8, 1.6), 0.08))
    P.add("white", box(4.8, 0.9, 0.12, (0, -0.85, 1.8), 0.02))
    for i in range(15):
        if i % 7 not in (2, 6):
            P.add("dark", box(0.14, 0.5, 0.1, (-2.2 + i * 0.3 + 0.15, -0.6, 1.9), 0.01))
    for x in (-2.3, 2.3):
        P.add("pianoBody", box(0.35, 0.4, 1.5, (x, -1.1, 0.75), 0.06))
    P.add("brass", cyl(0.06, 0.6, (0, -1.3, 0.3), 10, 0))
    P.add("cream", box(1.6, 0.1, 0.9, (0, -0.2, 2.9), 0.04, rot=(-0.3, 0, 0)))
    P.add("pianoBody", wedge_ear(-1.6, 0.6, 3.4, 0.8, 0.3), wedge_ear(1.6, 0.6, 3.4, 0.8, 0.3))
    P.add("pink", wedge_ear(-1.6, 0.42, 3.5, 0.45, 0.1), wedge_ear(1.6, 0.42, 3.5, 0.45, 0.1))
    P.add("white", paw(0, -0.52, 2.4, 1.1))


@item("bar_stool")
def bar_stool(P):
    P.add("mint", cyl(0.75, 0.3, (0, 0, 2.3), 32, 0.12))
    P.add("brass", cyl(0.1, 2.1, (0, 0, 1.1), 12, 0))
    P.add("brass", torus(0.45, 0.05, (0, 0, 0.8)))
    P.add("brass", cyl(0.55, 0.1, (0, 0, 0.05), 28, 0.04))
    P.add("mint", wedge_ear(-0.35, 0, 2.4, 0.35, 0.12), wedge_ear(0.35, 0, 2.4, 0.35, 0.12))


@item("coffee_table")
def coffee_table(P):
    P.add("wood", box(3.4, 3.4, 0.3, (0, 0, 1.25), 0.15))
    P.add("white", box(3.0, 3.0, 0.05, (0, 0, 1.42), 0.02))
    for x in (-1.3, 1.3):
        for y in (-1.3, 1.3):
            P.add("woodDark", cyl(0.14, 1.1, (x, y, 0.55), 12, 0.04, r2=0.1))
    P.add("pink", cyl(0.3, 0.4, (0.6, 0.4, 1.65), 20, 0.06))
    P.add("leaf", ball(0.25, (0.6, 0.4, 1.95)))
    P.add("sky", box(0.8, 0.6, 0.15, (-0.6, -0.5, 1.52), 0.04, rot=(0, 0, 0.3)))


@item("side_table")
def side_table(P):
    P.add("wood", cyl(0.8, 0.2, (0, 0, 1.8), 32, 0.08))
    P.add("woodDark", cyl(0.1, 1.7, (0, 0, 0.9), 12, 0))
    P.add("woodDark", cyl(0.5, 0.12, (0, 0, 0.06), 24, 0.04))
    P.add("cream", cyl(0.22, 0.5, (0, 0, 2.15), 16, 0.05, r2=0.15))
    P.add("pink", ball(0.2, (0, 0, 2.55)))


@item("bean_bag")
def bean_bag(P):
    P.add("cushion", ball(1.6, (0, 0, 0.9), (1.05, 1.05, 0.62)))
    P.add("cushion", ball(1.1, (0, 0.5, 1.5), (1.05, 0.7, 0.8)))
    P.add("cushion", wedge_ear(-0.6, 0.6, 2.05, 0.55, 0.35), wedge_ear(0.6, 0.6, 2.05, 0.55, 0.35))
    P.add("white", paw(0, -1.55, 0.9, 0.8))


@item("cat_pouf")
def cat_pouf(P):
    P.add("cushionAlt", cyl(0.8, 0.9, (0, 0, 0.5), 32, 0.3))
    P.add("cushionAlt", wedge_ear(-0.35, 0, 0.95, 0.4, 0.18), wedge_ear(0.35, 0, 0.95, 0.4, 0.18))
    P.add("black", ball(0.07, (-0.25, -0.79, 0.6)), ball(0.07, (0.25, -0.79, 0.6)))
    P.add("pink", ball(0.05, (0, -0.8, 0.5)))


@item("mushroom_stool")
def mushroom_stool(P):
    P.add("cream", cyl(0.35, 0.9, (0, 0, 0.45), 24, 0.08, r2=0.3))
    P.add("red", ball(0.8, (0, 0, 1.0), (1, 1, 0.55)))
    for (x, y, z) in ((0.35, -0.5, 1.2), (-0.45, -0.3, 1.25), (0.1, 0.5, 1.3), (-0.2, 0.0, 1.43)):
        P.add("white", ball(0.12, (x, y, z), (1, 1, 0.5)))


@item("lantern")
def lantern(P):
    P.add("brass", cyl(0.45, 0.15, (0, 0, 0.08), 6, 0.03))
    P.add("glassWarm", cyl(0.4, 1.2, (0, 0, 0.8), 6, 0.02))
    for i in range(6):
        a = i * math.pi / 3
        P.add("brass", cyl(0.04, 1.2, (math.cos(a) * 0.4, math.sin(a) * 0.4, 0.8), 6, 0))
    P.add("brass", cyl(0.5, 0.4, (0, 0, 1.6), 6, 0.04, r2=0.1))
    P.add("brass", torus(0.15, 0.03, (0, 0, 1.95), rot=(math.pi / 2, 0, 0)))
    P.add("glow", ball(0.18, (0, 0, 0.75)))


@item("balloons")
def balloons(P):
    P.add("white", box(0.6, 0.6, 0.2, (0, 0, 0.1), 0.08))
    for i, (key, x, y, z) in enumerate((("pink", -0.4, 0, 3.4), ("sky", 0.4, 0.1, 3.7), ("butter", 0.0, -0.3, 4.1))):
        P.add(key, ball(0.55, (x, y, z), (1, 1, 1.15)))
        P.add("white", tube([(0, 0, 0.2), (x * 0.5, y * 0.5, z * 0.5), (x, y, z - 0.6)], 0.012))
    P.add("pink", wedge_ear(-0.65, 0, 3.9, 0.3, 0.1), wedge_ear(-0.15, 0, 3.9, 0.3, 0.1))


@item("toy_box")
def toy_box(P):
    P.add("sky", box(3.4, 1.6, 1.3, (0, 0, 0.65), 0.15))
    P.add("butter", box(3.5, 1.7, 0.25, (0, 0, 1.4), 0.1))
    P.add("pink", ball(0.35, (-0.9, 0, 1.75)))
    P.add("mint", cyl(0.07, 0.8, (0.6, 0.2, 1.8), 8, 0, rot=(0.4, 0.3, 0)))
    P.add("lavender", ball(0.18, (0.75, 0.3, 2.2)))
    P.add("white", paw(0, -0.82, 0.65, 0.9))


@item("cat_house")
def cat_house(P):
    P.add("peach", box(3.0, 3.0, 2.2, (0, 0.1, 1.1), 0.25))
    roof = []
    for s in (-1, 1):
        roof.append(box(1.9, 3.3, 0.25, (s * 0.72, 0.1, 2.75), 0.08, rot=(0, s * 0.75, 0)))
    P.add("pink", roof)
    P.add("dark", cyl(0.7, 0.2, (0, -1.35, 0.9), 28, 0.05, rot=(math.pi / 2, 0, 0)))
    P.add("cushion", box(1.8, 0.6, 0.15, (0, -1.3, 0.1), 0.06))
    P.add("pink", wedge_ear(-0.9, 0.1, 3.1, 0.6, 0.25), wedge_ear(0.9, 0.1, 3.1, 0.6, 0.25))
    P.add("white", paw(0.85, -1.42, 1.8, 0.6))


@item("donut_bed")
def donut_bed(P):
    P.add("donut", torus(1.15, 0.5, (0, 0, 0.5), seg=48, minor=16))
    P.add("frosting", torus(1.15, 0.42, (0, 0, 0.65), seg=48, minor=16))
    P.add("cushion", cyl(0.9, 0.3, (0, 0, 0.3), 32, 0.12))
    for i in range(12):
        a = i * 0.52
        P.add(("mint", "butter", "sky", "white")[i % 4],
              box(0.2, 0.06, 0.06, (math.cos(a) * 1.15, math.sin(a) * 1.15, 1.03), 0.02, rot=(0, 0, a * 1.7)))


@item("cat_tunnel")
def cat_tunnel(P):
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=0.75, depth=5.0, location=(0, 0, 0.75),
                                        rotation=(0, math.pi / 2, 0), end_fill_type="NOTHING")
    o = bpy.context.active_object
    sol = o.modifiers.new("kal", "SOLIDIFY")
    sol.thickness = 0.12
    P.add("lavender", _finish(o, 0))
    for x in (-2.0, -1.0, 0, 1.0, 2.0):
        P.add("white", torus(0.8, 0.05, (x, 0, 0.75), rot=(0, math.pi / 2, 0)))
    P.add("pink", ball(0.2, (2.6, -0.3, 0.2)))


@item("cat_hammock")
def cat_hammock(P):
    for x in (-1.5, 1.5):
        for y in (-1.3, 1.3):
            P.add("wood", cyl(0.1, 2.8, (x, y, 1.4), 12, 0.03))
        P.add("wood", cyl(0.1, 2.8, (x, 0, 2.75), 12, 0.03, rot=(math.pi / 2, 0, 0)))
    me = bpy.data.meshes.new("hamak")
    bm = bmesh.new()
    nu, nv = 16, 10
    grid = []
    for j in range(nv + 1):
        row = []
        for i in range(nu + 1):
            u, v = i / nu, j / nv
            x, y = -1.4 + 2.8 * u, -1.2 + 2.4 * v
            z = 2.6 - 0.7 * math.sin(u * math.pi) * (0.6 + 0.4 * math.sin(v * math.pi))
            row.append(bm.verts.new((x, y, z)))
        grid.append(row)
    for j in range(nv):
        for i in range(nu):
            bm.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
    bm.to_mesh(me)
    bm.free()
    h = bpy.data.objects.new("hamak", me)
    bpy.context.collection.objects.link(h)
    s = h.modifiers.new("kal", "SOLIDIFY")
    s.thickness = 0.1
    P.add("cushion", _finish(h, 0))


@item("cabinet")
def cabinet(P):
    P.add("cream", box(3.5, 1.4, 3.2, (0, 0.1, 1.6), 0.12))
    for x in (-0.85, 0.85):
        P.add("mint", box(1.5, 0.1, 2.3, (x, -0.62, 1.9), 0.08))
        P.add("brass", ball(0.08, (x + (0.55 if x < 0 else -0.55), -0.7, 1.9)))
    P.add("mint", box(3.3, 0.1, 0.5, (0, -0.62, 0.4), 0.06))
    P.add("pink", cyl(0.25, 0.5, (-1.0, 0.1, 3.45), 16, 0.05), ball(0.25, (-1.0, 0.1, 3.85)))
    P.add("white", cyl(0.3, 0.25, (1.0, 0.1, 3.33), 20, 0.05))


@item("coffee_machine")
def coffee_machine(P):
    P.add("wood", box(3.5, 1.5, 1.6, (0, 0.1, 0.8), 0.1))
    P.add("silver", box(2.0, 1.2, 1.8, (0, 0.15, 2.5), 0.18))
    P.add("pink", box(2.1, 1.25, 0.35, (0, 0.15, 3.55), 0.12))
    P.add("dark", box(1.2, 0.1, 0.5, (0, -0.47, 2.7), 0.05))
    for x in (-0.4, 0.4):
        P.add("silver", cyl(0.12, 0.35, (x, -0.35, 1.95), 12, 0.03))
        P.add("white", cyl(0.2, 0.3, (x, -0.35, 1.75), 16, 0.05))
    P.add("brass", ball(0.12, (0.75, -0.47, 3.0)))
    P.add("pink", wedge_ear(-0.6, 0.15, 3.7, 0.45, 0.2), wedge_ear(0.6, 0.15, 3.7, 0.45, 0.2))


@item("teacup_seat")
def teacup_seat(P):
    P.add("white", cyl(1.6, 1.6, (0, 0, 1.0), 40, 0.25, r2=1.2))
    P.add("pink", torus(1.55, 0.12, (0, 0, 1.8)))
    P.add("cushion", cyl(1.35, 0.3, (0, 0, 1.2), 32, 0.12))
    P.add("white", torus(0.55, 0.14, (1.65, 0, 1.2), rot=(math.pi / 2, 0, 0)))
    P.add("white", cyl(1.2, 0.2, (0, 0, 0.1), 32, 0.06))
    for i in range(6):
        a = i * 1.047
        P.add("hotpink", ball(0.18, (math.cos(a) * 1.45, math.sin(a) * 1.45, 1.1), (1, 1, 0.4)))


@item("pastry_case")
def pastry_case(P):
    P.add("pink", box(5.4, 1.6, 1.6, (0, 0.1, 0.8), 0.12))
    P.add("glass", box(5.2, 1.4, 1.4, (0, 0.1, 2.3), 0.1))
    P.add("white", box(5.3, 1.5, 0.12, (0, 0.1, 3.05), 0.05))
    for row, z in enumerate((1.75, 2.35)):
        for i in range(6):
            x = -2.1 + i * 0.84
            key = ("peach", "pink", "butter", "lavender", "mint", "white")[(i + row) % 6]
            P.add(key, cyl(0.25, 0.25, (x, 0.1, z), 16, 0.08))
            P.add("hotpink", ball(0.08, (x, 0.1, z + 0.18)))
    P.add("white", paw(0, -0.72, 0.8, 1.0))


@item("gumball_stand")
def gumball_stand(P):
    P.add("red", box(1.2, 1.2, 1.8, (0, 0, 0.9), 0.15))
    P.add("glass", ball(1.0, (0, 0, 2.6)))
    for i in range(18):
        a = i * 2.4
        r = 0.55 + (i % 3) * 0.1
        P.add(("pink", "butter", "mint", "sky", "lavender")[i % 5],
              ball(0.16, (math.cos(a) * r * 0.8, math.sin(a) * r * 0.8, 2.2 + (i % 5) * 0.15)))
    P.add("red", cyl(0.35, 0.3, (0, 0, 3.6), 16, 0.08))
    P.add("brass", cyl(0.2, 0.1, (0, -0.62, 1.1), 16, 0.03, rot=(math.pi / 2, 0, 0)))


@item("claw_machine")
def claw_machine(P):
    P.add("lavender", box(3.2, 3.2, 1.8, (0, 0, 0.9), 0.15))
    P.add("glass", box(3.0, 3.0, 2.6, (0, 0, 3.1), 0.06))
    P.add("lavender", box(3.2, 3.2, 0.6, (0, 0, 4.7), 0.15))
    P.add("neon", box(2.4, 0.1, 0.35, (0, -1.62, 4.7), 0.05))
    P.add("brass", cyl(0.04, 1.0, (0, 0, 3.9), 8, 0))
    for a in (0, 2.1, 4.2):
        P.add("brass", cyl(0.03, 0.5, (math.cos(a) * 0.15, math.sin(a) * 0.15, 3.3), 6, 0, rot=(0.4 * math.sin(a), 0.4 * math.cos(a), 0)))
    for (x, y, key) in ((-0.7, 0.4, "pink"), (0.5, -0.3, "mint"), (0.2, 0.7, "butter"), (-0.3, -0.6, "sky")):
        P.add(key, ball(0.35, (x, y, 2.15)))
    P.add("red", ball(0.15, (0.8, -1.65, 1.5)))


@item("telescope")
def telescope(P):
    for a in (0.4, 2.5, 4.6):
        P.add("brass", cyl(0.06, 2.6, (math.cos(a) * 0.55, math.sin(a) * 0.55, 1.2), 8, 0,
                           rot=(0.35 * math.sin(a), -0.35 * math.cos(a), 0)))
    P.add("lavender", cyl(0.35, 3.2, (0, -0.2, 2.9), 24, 0.06, rot=(-0.9, 0, 0), r2=0.25))
    P.add("brass", torus(0.37, 0.05, (0, -1.43, 3.9), rot=(-0.9, 0, 0)))
    P.add("butter", ball(0.2, (0.8, 0.8, 0.2)))
    for i in range(5):
        a = i * 1.256 + 0.3
        P.add("butter", ball(0.08, (0.8 + math.cos(a) * 0.25, 0.8 + math.sin(a) * 0.25, 0.2)))


@item("photo_booth")
def photo_booth(P):
    P.add("pink", box(3.4, 3.2, 7.0, (0, 0.1, 3.5), 0.2))
    P.add("dark", box(2.2, 0.2, 5.0, (0, -1.5, 3.0), 0.08))
    P.add("curtain", box(1.1, 0.12, 4.8, (-0.55, -1.55, 3.1), 0.05))
    P.add("curtain", box(1.1, 0.12, 4.8, (0.55, -1.55, 3.1), 0.05, rot=(0, 0, 0.05)))
    P.add("neon", box(2.4, 0.12, 0.6, (0, -1.6, 6.4), 0.05))
    P.add("pink", wedge_ear(-1.1, 0.1, 7.0, 0.9, 0.35), wedge_ear(1.1, 0.1, 7.0, 0.9, 0.35))


@item("swing_seat")
def swing_seat(P):
    for x in (-2.5, 2.5):
        P.add("white", cyl(0.14, 6.2, (x, 0, 3.1), 12, 0.04))
        P.add("white", cyl(0.6, 0.12, (x, 0, 0.06), 20, 0.04))
    P.add("white", cyl(0.14, 5.2, (0, 0, 6.2), 12, 0.04, rot=(0, math.pi / 2, 0)))
    for x in (-1.3, 1.3):
        P.add("rope", cyl(0.05, 4.2, (x, 0, 4.1), 8, 0))
    P.add("cushion", box(3.0, 1.4, 0.3, (0, 0, 1.9), 0.12))
    P.add("cushionAlt", box(3.0, 0.3, 1.2, (0, 0.6, 2.5), 0.12))
    for i in range(7):
        a = -0.9 + i * 0.3
        P.add(("pink", "white", "butter")[i % 3], ball(0.2, (math.sin(a) * 2.6, 0, 6.2 + math.cos(a) * 0.3 - 0.3)))


# duvar eşyaları: arkası +Y (duvar), önü −Y; taban z = 0 (asılı: DecorModels ortaya hizalar)
@item("painting_cat")
def painting_cat(P):
    P.add("wood", box(3.4, 0.2, 2.6, (0, 0, 1.3), 0.06))
    P.add("canvas", box(3.0, 0.05, 2.2, (0, -0.12, 1.3), 0.01))
    P.add("wood", wedge_ear(-0.9, 0, 2.55, 0.5, 0.18), wedge_ear(0.9, 0, 2.55, 0.5, 0.18))


@item("painting_small")
def painting_small(P):
    P.add("brass", box(1.6, 0.18, 1.9, (0, 0, 0.95), 0.06))
    P.add("canvas", box(1.3, 0.05, 1.6, (0, -0.1, 0.95), 0.01))


@item("wall_clock")
def wall_clock(P):
    P.add("pink", cyl(0.8, 0.25, (0, 0, 0.8), 40, 0.08, rot=(math.pi / 2, 0, 0)))
    P.add("white", cyl(0.68, 0.05, (0, -0.14, 0.8), 40, 0, rot=(math.pi / 2, 0, 0)))
    for i in range(12):
        a = i * math.pi / 6
        P.add("dark", box(0.05, 0.03, 0.12, (math.sin(a) * 0.55, -0.17, 0.8 + math.cos(a) * 0.55), 0, rot=(0, -a, 0)))
    P.add("dark", box(0.06, 0.03, 0.4, (0.1, -0.19, 0.95), 0, rot=(0, -0.5, 0)))
    P.add("dark", box(0.05, 0.03, 0.55, (-0.18, -0.2, 0.95), 0, rot=(0, 0.6, 0)))
    P.add("pink", wedge_ear(-0.45, 0, 1.35, 0.4, 0.2), wedge_ear(0.45, 0, 1.35, 0.4, 0.2))


@item("wall_shelf")
def wall_shelf(P):
    P.add("wood", box(3.4, 1.0, 0.18, (0, -0.3, 1.0), 0.06))
    for x in (-1.3, 1.3):
        P.add("woodDark", box(0.15, 0.8, 0.6, (x, -0.2, 0.7), 0.04))
    P.add("pink", cyl(0.25, 0.5, (-1.0, -0.3, 1.34), 16, 0.05))
    P.add("leaf", ball(0.28, (-1.0, -0.3, 1.7)))
    for i, key in enumerate(("mint", "lavender", "butter")):
        P.add(key, box(0.2, 0.6, 0.7, (0.2 + i * 0.24, -0.3, 1.44), 0.03))
    P.add("white", cyl(0.2, 0.3, (1.2, -0.3, 1.24), 16, 0.05))


@item("wall_plant")
def wall_plant(P):
    P.add("white", box(1.2, 0.2, 0.8, (0, 0, 0.8), 0.06))
    P.add("pot", cyl(0.45, 0.6, (0, -0.35, 0.8), 20, 0.08, r2=0.35))
    for i in range(6):
        a = i * 1.05
        P.add("leaf" if i % 2 else "leafDark",
              ball(0.25, (math.cos(a) * 0.3, -0.35 + math.sin(a) * 0.15, 0.9 - (i % 3) * 0.3), (0.7, 0.5, 1.6)))


@item("mirror")
def mirror(P):
    P.add("brass", cyl(0.8, 0.18, (0, 0, 1.0), 40, 0.06, rot=(math.pi / 2, 0, 0)))
    P.add("brass", wedge_ear(-0.45, 0, 1.6, 0.45, 0.16), wedge_ear(0.45, 0, 1.6, 0.45, 0.16))
    P.add("mirror", cyl(0.66, 0.04, (0, -0.1, 1.0), 40, 0, rot=(math.pi / 2, 0, 0)))


@item("garland")
def garland(P):
    pts = [(-2.8, 0, 1.2), (-1.4, 0, 0.6), (0, 0, 0.4), (1.4, 0, 0.6), (2.8, 0, 1.2)]
    P.add("white", tube(pts, 0.03))
    for i in range(9):
        u = i / 8
        x = -2.6 + 5.2 * u
        z = 1.2 - math.sin(u * math.pi) * 0.75
        key = ("pink", "mint", "butter", "lavender", "sky")[i % 5]
        me = bpy.data.meshes.new("bayrak")
        bm = bmesh.new()
        a = bm.verts.new((x - 0.22, -0.02, z - 0.02))
        b = bm.verts.new((x + 0.22, -0.02, z - 0.02))
        c = bm.verts.new((x, -0.02, z - 0.5))
        bm.faces.new((a, b, c))
        bm.to_mesh(me)
        bm.free()
        o = bpy.data.objects.new("bayrak", me)
        bpy.context.collection.objects.link(o)
        s = o.modifiers.new("kal", "SOLIDIFY")
        s.thickness = 0.04
        P.add(key, _finish(o, 0))


@item("window_round")
def window_round(P):
    P.add("white", torus(1.3, 0.16, (0, 0, 1.4), rot=(math.pi / 2, 0, 0), seg=48, minor=12))
    P.add("skyglow", cyl(1.25, 0.05, (0, 0.02, 1.4), 48, 0, rot=(math.pi / 2, 0, 0)))
    P.add("white", box(0.12, 0.1, 2.5, (0, -0.05, 1.4), 0.03), box(2.5, 0.1, 0.12, (0, -0.05, 1.4), 0.03))
    P.add("white", box(2.2, 0.35, 0.18, (0, -0.2, 0.05), 0.06))
    P.add("pink", cyl(0.2, 0.3, (-0.6, -0.25, 0.3), 12, 0.05), cyl(0.2, 0.3, (0.6, -0.25, 0.3), 12, 0.05))
    P.add("leaf", ball(0.2, (-0.6, -0.25, 0.55)), ball(0.2, (0.6, -0.25, 0.55)))


@item("window_tall")
def window_tall(P):
    P.add("white", box(2.6, 0.25, 4.6, (0, 0, 2.3), 0.08))
    P.add("skyglow", box(2.1, 0.05, 4.1, (0, -0.1, 2.3), 0))
    P.add("white", box(0.1, 0.1, 4.1, (0, -0.15, 2.3), 0.02), box(2.1, 0.1, 0.1, (0, -0.15, 2.8), 0.02))
    P.add("white", box(2.9, 0.5, 0.2, (0, -0.3, 0.05), 0.06))
    P.add("curtain", box(0.6, 0.12, 4.5, (-1.4, -0.35, 2.4), 0.05), box(0.6, 0.12, 4.5, (1.4, -0.35, 2.4), 0.05))


@item("neon_sign")
def neon_sign(P):
    P.add("dark", box(5.2, 0.15, 2.4, (0, 0.05, 1.2), 0.1))
    # neon kedi başı ve kalp
    head = [(-1.8 + math.cos(t) * 0.8, -0.1, 1.2 + math.sin(t) * 0.7) for t in [i * 0.35 for i in range(19)]]
    P.add("neon", tube(head, 0.06))
    P.add("neon", tube([(-2.4, -0.1, 1.6), (-2.3, -0.1, 2.15), (-1.95, -0.1, 1.85)], 0.06))
    P.add("neon", tube([(-1.65, -0.1, 1.85), (-1.3, -0.1, 2.15), (-1.2, -0.1, 1.6)], 0.06))
    heart = []
    for i in range(33):
        t = i / 32 * 2 * math.pi
        x = 16 * math.sin(t) ** 3
        z = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        heart.append((0.9 + x * 0.045, -0.1, 1.2 + z * 0.045))
    P.add("neonAlt", tube(heart, 0.06, closed=True))


# kafe parçaları (CafeShell): tezgâh, sarkıt lamba
@item("shell_counter")
def shell_counter(P):
    P.add("cream", box(11.4, 3.4, 3.2, (0, 0, 1.6), 0.15))
    P.add("pink", box(11.8, 3.8, 0.35, (0, 0, 3.35), 0.12))
    for i in range(6):
        P.add("mint", box(1.6, 0.1, 2.3, (-4.7 + i * 1.88, -1.72, 1.55), 0.08))
    P.add("white", paw(0, -1.8, 1.6, 1.3))
    P.add("silver", box(2.0, 1.2, 1.8, (-3.6, 0.6, 4.4), 0.18))
    P.add("pink", box(2.1, 1.25, 0.35, (-3.6, 0.6, 5.45), 0.12))
    P.add("glass", box(3.2, 1.6, 1.2, (2.8, 0.2, 4.1), 0.08))
    for i in range(4):
        P.add(("peach", "pink", "butter", "lavender")[i], cyl(0.25, 0.25, (1.8 + i * 0.65, 0.2, 3.8), 16, 0.08))
    P.add("butter", box(0.9, 0.7, 0.8, (0.2, 0.4, 3.9), 0.1))


@item("shell_sign")
def shell_sign(P):
    # kafe tabelası: kedi kulaklı yuvarlak levha, iki yanda patili rozet; yazı "signPlate" ön yüzünde (SurfaceGui)
    zc = 1.9
    P.add("signBack", box(16.6, 0.6, 3.7, (0, 0.25, zc), 0.25, seg=4))
    P.add("signPlate", box(15.6, 0.2, 2.8, (0, -0.08, zc), 0.08))
    P.add("signFrame", tube(round_rect(15.9, 3.1, 0.5, -0.12, zc), 0.16, closed=True))
    for sx in (-1, 1):
        P.add("signEar", wedge_ear(sx * 5.0, 0.18, zc + 1.45, 2.5, 0.5, tilt=-sx * 0.12))
        P.add("signInner", wedge_ear(sx * 5.0, -0.1, zc + 1.75, 1.4, 0.12, tilt=-sx * 0.1))
        P.add("signEar", cyl(1.35, 0.42, (sx * 9.1, 0.12, zc), 40, 0.14, rot=(math.pi / 2, 0, 0)))
        P.add("signFrame", torus(1.35, 0.13, (sx * 9.1, -0.12, zc), rot=(math.pi / 2, 0, 0), seg=40))
        P.add("white", paw(sx * 9.1, -0.14, zc - 0.05, 1.9))
        for k in range(3):
            P.add("butter", ball(0.13, (sx * (3.2 + k * 1.3), -0.3, zc - 1.72)))
    P.add("signInner", ball(0.2, (0, -0.3, zc - 1.72)))


@item("shell_menu")
def shell_menu(P):
    # tebeşir menü panosu: ahşap çerçeve, kedi kulakları, altta tebeşir rafı; yazı "chalk" ön yüzünde
    P.add("wood", box(9.8, 0.35, 4.8, (0, 0.05, 2.4), 0.14))
    P.add("chalk", box(9.0, 0.1, 4.0, (0, -0.16, 2.4), 0.03))
    P.add("wood", wedge_ear(-3.4, 0.05, 4.6, 1.1, 0.3), wedge_ear(3.4, 0.05, 4.6, 1.1, 0.3))
    P.add("pink", wedge_ear(-3.4, -0.12, 4.75, 0.6, 0.08), wedge_ear(3.4, -0.12, 4.75, 0.6, 0.08))
    P.add("woodDark", box(8.4, 0.6, 0.18, (0, -0.4, 0.3), 0.06))
    P.add("white", cyl(0.07, 0.8, (-2.5, -0.45, 0.46), 10, 0.02, rot=(0, math.pi / 2, 0.2)))
    P.add("pink", cyl(0.07, 0.6, (-1.5, -0.45, 0.46), 10, 0.02, rot=(0, math.pi / 2, -0.3)))
    P.add("mint", cyl(0.07, 0.6, (-0.8, -0.42, 0.46), 10, 0.02, rot=(0, math.pi / 2, 0.1)))
    P.add("cream", cyl(0.28, 0.5, (2.6, -0.45, 0.64), 20, 0.05, r2=0.22))
    P.add("cream", torus(0.16, 0.05, (2.9, -0.45, 0.66), rot=(math.pi / 2, 0, 0), seg=16, minor=6))


@item("shell_door")
def shell_door(P):
    # çift kanatlı kapı (8 × 10 açıklık, taban z = 0): çerçeve ve kulaklar, yuvarlak camlar, pati kulplar,
    # üstte "Exit" levhası (yazı "exitPlate" ön yüzünde)
    for sx in (-1, 1):
        P.add("doorFrame", box(1.0, 1.2, 11.0, (sx * 4.0, 0, 5.5), 0.14))
    P.add("doorFrame", box(9.0, 1.2, 1.0, (0, 0, 10.5), 0.14))
    for sx in (-1, 1):
        x = sx * 1.9
        P.add("doorLeaf", box(3.7, 0.3, 9.9, (x, 0.1, 4.97), 0.08))
        P.add("doorPanel", box(2.7, 0.12, 3.2, (x, -0.08, 2.4), 0.12))
        P.add("doorPanel", box(2.7, 0.12, 1.3, (x, -0.08, 5.0), 0.12))
        P.add("brass", torus(1.0, 0.14, (x, -0.1, 7.6), rot=(math.pi / 2, 0, 0), seg=40))
        P.add("skyglow", cyl(0.95, 0.06, (x, -0.07, 7.6), 40, 0, rot=(math.pi / 2, 0, 0)))  # kanadın önünde (z-fighting yok)
        P.add("white", box(0.08, 0.1, 1.9, (x, -0.1, 7.6), 0.02), box(1.9, 0.1, 0.08, (x, -0.1, 7.6), 0.02))
        P.add("brass", ball(0.28, (-sx * 0.55, -0.35, 4.6)))
        P.add("brass", cyl(0.12, 0.3, (-sx * 0.55, -0.15, 4.6), 12, 0.02, rot=(math.pi / 2, 0, 0)))
    P.add("doorFrame", wedge_ear(-3.0, 0, 11.0, 1.4, 0.5, tilt=0.12), wedge_ear(3.0, 0, 11.0, 1.4, 0.5, tilt=-0.12))
    P.add("signInner", wedge_ear(-3.0, -0.28, 11.15, 0.8, 0.1, tilt=0.1), wedge_ear(3.0, -0.28, 11.15, 0.8, 0.1, tilt=-0.1))
    P.add("doorFrame", box(6.2, 0.4, 1.8, (0, -0.3, 12.4), 0.2))
    P.add("exitPlate", box(5.6, 0.1, 1.3, (0, -0.52, 12.4), 0.05))
    P.add("doorMat", box(7.0, 3.4, 0.06, (0, -3.0, 0.03), 0.03))
    P.add("white", paw(0, -3.0, 0.07, 2.2, face="+z"))


@item("shell_window")
def shell_window(P):
    # kemerli pencere (7.2 × 9, orijin: pencerenin alt ortası, duvarın oda yüzünde; ön −Y oda): çerçeve, kayıtlar,
    # iki tonlu cam (alt açık, kemer mavi), eşik ve saksı, korniş, kıvrımlı bağlı perdeler, fırfırlı üst saçak
    Wd, Hs, R = 7.2, 5.4, 3.6
    arch = [(-Wd / 2, -0.1, 0.0), (Wd / 2, -0.1, 0.0), (Wd / 2, -0.1, Hs)]
    arch += [(math.cos(a) * R, -0.1, Hs + math.sin(a) * R) for a in [i / 16 * math.pi for i in range(1, 16)]]
    arch += [(-Wd / 2, -0.1, Hs)]
    P.add("frame", tube(arch, 0.24, closed=True, poly=True))
    # cam: alt dikdörtgen + kemer yarım daire (düz levhalar)
    me = bpy.data.meshes.new("cam")
    bm = bmesh.new()
    vs = [bm.verts.new((x, 0.0, z)) for x, z in ((-Wd / 2, 0), (Wd / 2, 0), (Wd / 2, Hs), (-Wd / 2, Hs))]
    bm.faces.new(vs)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("cam", me)
    bpy.context.collection.objects.link(o)
    P.add("glassLow", _finish(o, 0, smooth=False))
    me = bpy.data.meshes.new("kemer")
    bm = bmesh.new()
    c = bm.verts.new((0, 0.0, Hs))
    ring = [bm.verts.new((math.cos(a) * R, 0.0, Hs + math.sin(a) * R)) for a in [i / 24 * math.pi for i in range(25)]]
    for i in range(24):
        bm.faces.new((c, ring[i + 1], ring[i]))
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("kemer", me)
    bpy.context.collection.objects.link(o)
    P.add("glass", _finish(o, 0, smooth=False))
    # kayıtlar
    P.add("frame", box(0.2, 0.2, Hs + R - 0.2, (0, -0.12, (Hs + R) / 2), 0.05))
    P.add("frame", box(Wd - 0.2, 0.2, 0.2, (0, -0.12, Hs), 0.05), box(Wd - 0.2, 0.16, 0.16, (0, -0.12, Hs / 2), 0.05))
    for a in (math.pi / 4, 3 * math.pi / 4):
        P.add("frame", box(0.16, 0.16, R - 0.2, (math.cos(a) * R / 2, -0.12, Hs + math.sin(a) * R / 2), 0.04,
                           rot=(0, math.pi / 2 - a, 0)))
    # parıltı çizgileri
    for x, z, L in ((-2.2, 3.6, 2.2), (-1.5, 3.2, 1.3), (2.0, 7.2, 1.4)):
        P.add("glare", box(0.14, 0.02, L, (x, -0.03, z), 0, rot=(0, 0.6, 0)))
    # eşik ve saksı
    P.add("sill", box(8.2, 0.9, 0.32, (0, -0.42, -0.1), 0.1))
    P.add("sill", box(7.4, 0.3, 0.5, (0, -0.2, -0.5), 0.08))
    P.add("pot", cyl(0.42, 0.62, (2.6, -0.45, 0.37), 20, 0.08, r2=0.32))
    P.add("potRim", torus(0.42, 0.07, (2.6, -0.45, 0.66), seg=24, minor=8))
    for dx, dz, r in ((0, 1.0, 0.42), (-0.3, 0.85, 0.3), (0.32, 0.9, 0.32), (0.05, 1.3, 0.26)):
        P.add("leaf" if r > 0.3 else "leafDark", ball(r, (2.6 + dx, -0.45, 0.66 + dz * 0.7)))
    P.add("pink", ball(0.12, (2.45, -0.8, 1.35)), ball(0.1, (2.85, -0.75, 1.15)))
    # korniş
    rz = Hs + R + 0.55
    P.add("rod", cyl(0.12, Wd + 3.4, (0, -0.6, rz), 16, 0.02, rot=(0, math.pi / 2, 0)))
    for sx in (-1, 1):
        P.add("rod", ball(0.26, (sx * (Wd / 2 + 1.8), -0.6, rz)))
        P.add("rod", box(0.12, 0.6, 0.12, (sx * (Wd / 2 + 0.9), -0.3, rz), 0.03))
    # perdeler: kornişten sarkan dalgalı kumaş, bağla toplanmış
    for sx in (-1, 1):
        me = bpy.data.meshes.new("perde")
        bm = bmesh.new()
        nu, nv = 14, 20
        top, bottom, tie = rz - 0.1, -0.2, 3.4
        rows = []
        for j in range(nv + 1):
            v = j / nv
            z = top + (bottom - top) * v
            if z > tie:
                w = 2.6 - 1.7 * ((top - z) / (top - tie)) ** 1.4
            else:
                w = 0.9 + 1.2 * ((tie - z) / (tie - bottom)) ** 0.8
            row = []
            for i in range(nu + 1):
                u = i / nu
                outer = Wd / 2 + 1.5
                x = sx * (outer - w * u)
                y = -0.75 + 0.16 * math.sin(u * math.pi * 5) * (0.6 + 0.4 * (1 - abs(z - tie) / 6))
                row.append(bm.verts.new((x, y, z)))
            rows.append(row)
        for j in range(nv):
            for i in range(nu):
                f = (rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i])
                bm.faces.new(f if sx > 0 else tuple(reversed(f)))
        bm.to_mesh(me)
        bm.free()
        o = bpy.data.objects.new("perde", me)
        bpy.context.collection.objects.link(o)
        sm = o.modifiers.new("kal", "SOLIDIFY")
        sm.thickness = 0.06
        P.add("curtain", _finish(o, 0))
        P.add("rod", torus(0.5, 0.07, (sx * (Wd / 2 + 1.05), -0.78, 3.4), rot=(math.pi / 2, 0, 0), seg=20, minor=6))
        P.add("curtainLight", ball(0.2, (sx * (Wd / 2 + 1.05), -1.0, 3.4)))
    # fırfırlı saçak
    for k in range(13):
        x = -Wd / 2 - 1.2 + k * (Wd + 2.4) / 12
        P.add("curtainLight", ball(0.42, (x, -0.72, rz - 0.3), (1.0, 0.45, 0.8), seg=14))


@item("shell_lamp")
def shell_lamp(P):
    P.add("brass", cyl(0.04, 3.0, (0, 0, 1.7), 8, 0))
    P.add("shade", ball(0.95, (0, 0, 0.0), (1, 1, 0.7)))
    P.add("glow", ball(0.45, (0, 0, -0.45)))
    P.add("shade", wedge_ear(-0.45, 0, 0.45, 0.45, 0.15), wedge_ear(0.45, 0, 0.45, 0.45, 0.15))


# ── dışa aktarma ─────────────────────────────────────────────────────────────────────────────────────────


def build_all(out_dir, names=None):
    reset()
    layout = {}
    col = 0
    for name, fn in ITEMS.items():
        if names and name not in names:
            continue
        P = Parts()
        fn(P)
        gx, gy = (col % 8) * 16.0, (col // 8) * 16.0
        col += 1
        layout[name] = {"offset": [gx, gy, 0]}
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
            j.name = f"{name}__{key}"
            j.data.name = j.name
            j.location = (j.location[0] + gx, j.location[1] + gy, j.location[2])
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    out = os.path.join(out_dir, "Dekor.obj")
    bpy.ops.wm.obj_export(filepath=out, export_selected_objects=True, export_materials=False, export_uv=False,
                          export_normals=False, forward_axis="NEGATIVE_Z", up_axis="Y", apply_modifiers=True,
                          export_triangulated_mesh=True)
    # OBJ'de ofset: Blender (x, y, z) → (x, z, −y)
    for name, info in layout.items():
        gx, gy, _ = info["offset"]
        info["objOffset"] = [gx, 0, -gy]
    json.dump(layout, open(os.path.join(out_dir, "layout.json"), "w"), indent=1)
    tris = sum(len(o.data.polygons) for o in bpy.context.scene.objects if o.type == "MESH")
    print("DEKOR", out, len(layout), "eşya", tris, "üçgen")


PALETTE = {
    "wood": (236, 206, 170), "woodDark": (190, 146, 104), "cream": (255, 248, 236), "white": (255, 255, 255),
    "cushion": (255, 176, 196), "cushionAlt": (206, 190, 240), "pink": (255, 176, 196), "hotpink": (255, 120, 160),
    "mint": (176, 226, 200), "lavender": (206, 190, 240), "butter": (255, 226, 150), "peach": (255, 205, 178),
    "sky": (186, 222, 250), "brass": (240, 196, 110), "silver": (225, 228, 235), "glass": (200, 230, 250),
    "glassWarm": (255, 236, 190), "water": (150, 210, 255), "leaf": (150, 210, 130), "leafDark": (104, 170, 110),
    "pot": (232, 160, 130), "potRim": (214, 140, 110), "soil": (120, 90, 70), "dark": (70, 58, 82),
    "black": (48, 40, 56), "neon": (255, 130, 200), "neonAlt": (130, 220, 255), "neonWarm": (255, 170, 90),
    "glow": (255, 240, 200), "red": (255, 110, 130), "brown": (150, 105, 75), "kraft": (232, 184, 136),
    "kraftDark": (205, 150, 105), "rope": (220, 190, 140), "shade": (255, 214, 226), "sand": (240, 220, 170),
    "fishOrange": (255, 160, 80), "fishPink": (255, 150, 190), "brick": (240, 170, 150), "fire": (255, 150, 60),
    "donut": (230, 170, 110), "frosting": (255, 160, 200), "curtain": (255, 190, 210), "canvas": (255, 250, 240),
    "mirror": (220, 235, 245), "skyglow": (200, 228, 255),
    "flameCore": (255, 236, 130), "pianoBody": (214, 200, 246), "chalk": (62, 82, 76),
    "signBack": (255, 250, 240), "signPlate": (255, 176, 190), "signFrame": (92, 58, 82), "signEar": (255, 176, 190),
    "signInner": (255, 140, 170), "doorFrame": (92, 58, 82), "doorLeaf": (176, 214, 196), "doorPanel": (200, 230, 214),
    "exitPlate": (255, 250, 240), "doorMat": (255, 176, 190),
    "frame": (255, 255, 250), "glassLow": (232, 242, 255), "glare": (255, 255, 255), "sill": (255, 255, 250),
    "rod": (92, 58, 82), "curtainLight": (255, 214, 226),
}


def preview(path):
    """Workbench önizlemesi (renkler paletten): tüm eşyalar ızgarada."""
    for o in bpy.context.scene.objects:
        if o.type != "MESH":
            continue
        key = o.name.split("__")[-1]
        c = PALETTE.get(key, (200, 200, 200))
        o.color = (c[0] / 255, c[1] / 255, c[2] / 255, 1)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sh = sc.display.shading
    sh.light = "STUDIO"
    sh.color_type = "OBJECT"
    sh.show_cavity = True
    sh.show_shadows = True
    sh.show_object_outline = True
    sc.render.resolution_x, sc.render.resolution_y = 2400, 2800
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 150
    center = Vector((56, 64, 0))
    d = Vector((0.0, -1.0, 0.75)).normalized()
    cam.location = center + d * 200
    cam.rotation_euler = (center - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.collection.objects.link(cam)
    sc.camera = cam
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("ONIZLEME", path)


def sheet(out_dir):
    """Her eşyayı kendi kadrajında çizer (Workbench, Standard renk) → out_dir/onizleme/<ad>.png."""
    prev = os.path.join(out_dir, "onizleme")
    os.makedirs(prev, exist_ok=True)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.view_settings.view_transform = "Standard"
    sh = sc.display.shading
    sh.light = "STUDIO"
    sh.color_type = "OBJECT"
    sh.show_cavity = True
    sh.cavity_type = "BOTH"
    sh.show_shadows = True
    sh.shadow_intensity = 0.35
    sh.show_object_outline = True
    sh.object_outline_color = (0.36, 0.23, 0.32)
    sc.render.resolution_x = sc.render.resolution_y = 360
    sc.render.film_transparent = False
    world = bpy.data.worlds.new("w")
    sc.world = world
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    sc.collection.objects.link(cam)
    sc.camera = cam
    groups = {}
    for o in sc.objects:
        if o.type == "MESH" and "__" in o.name:
            key = o.name.split("__")[-1]
            c = PALETTE.get(key, (200, 200, 200))
            o.color = (c[0] / 255, c[1] / 255, c[2] / 255, 1)
            groups.setdefault(o.name.split("__")[0], []).append(o)
    for name, objs in groups.items():
        lo = Vector((1e9, 1e9, 1e9))
        hi = Vector((-1e9, -1e9, -1e9))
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
        d = Vector((0.55, -1.0, 0.6)).normalized()
        cam.location = center + d * (radius * 4 + 5)
        cam.rotation_euler = (center - cam.location).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(prev, name + ".png")
        bpy.ops.render.render(write_still=True)
    print("SAYFA", prev, len(groups))


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if len(argv) > 1 and argv[1] == "sheet":
        out_dir = os.path.abspath(argv[0])
        build_all(out_dir, argv[2:] or None)
        sheet(out_dir)
        sys.exit(0)
    out_dir = os.path.abspath(argv[0] if argv else "build/decor")
    os.makedirs(out_dir, exist_ok=True)
    only = argv[2:] if len(argv) > 2 else None
    build_all(out_dir, only)
    if len(argv) > 1 and argv[1].endswith(".png"):
        preview(os.path.abspath(argv[1]))
