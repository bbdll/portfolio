"""Kedi temalı HUD ikonları (Blender, ekransız) → saydam PNG.

Kullanım:
  /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python tools/blender/icons.py -- OUT_DIR [ad ...]

Stil: yumuşak, parlak oyuncak görünümü, mürdüm dış çizgi (ters kabuk), pastel palet (UiKit.C ile aynı).
Hiçbir ikon emoji değil; hepsi kedi motifli: pati coin, kedi kulaklı/yüzlü kutular, kulaklı bulut,
kulaklı kilit, kulaklı yıldız ve kalp, pati mühürlü görev kâğıdı, pati hediye.
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

RES = 512
OUTLINE = (92, 58, 82)


def lin(c):
    def ch(v):
        v = v / 255.0
        return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4
    return (ch(c[0]), ch(c[1]), ch(c[2]), 1.0)


# Palet (UiKit.C)
P = {
    "cream": (255, 248, 236), "plum": (92, 58, 82), "pink": (255, 170, 190), "hot": (255, 120, 160),
    "lav": (206, 190, 240), "mint": (176, 226, 200), "baby": (186, 222, 250), "butter": (255, 226, 150),
    "peach": (255, 205, 178), "white": (255, 255, 255), "gold": (255, 200, 80), "goldlight": (255, 232, 150),
    "kraft": (232, 184, 136), "kraftdark": (205, 150, 105), "black": (40, 30, 40), "blush": (255, 150, 170),
    "indigo": (96, 78, 180), "indigodark": (70, 56, 140), "grey": (200, 196, 214), "red": (255, 110, 130),
    "paper": (255, 244, 220), "sky": (150, 200, 255),
}

_mats = {}


def mat(key, rough=0.42, metal=0.0, emit=0.0, coat=0.25):
    name = f"{key}_{rough}_{metal}_{emit}"
    if name in _mats:
        return _mats[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    col = lin(P[key]) if isinstance(key, str) else lin(key)
    b.inputs["Base Color"].default_value = col
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if "Coat Weight" in b.inputs:
        b.inputs["Coat Weight"].default_value = coat
    if emit > 0:
        b.inputs["Emission Color"].default_value = col
        b.inputs["Emission Strength"].default_value = emit
    _mats[name] = m
    return m


def outline_mat():
    if "OUTLINE" in _mats:
        return _mats["OUTLINE"]
    m = bpy.data.materials.new("OUTLINE")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    mix = nt.nodes.new("ShaderNodeMixShader")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = lin(OUTLINE)
    em.inputs["Strength"].default_value = 1.0
    tr = nt.nodes.new("ShaderNodeBsdfTransparent")
    nt.links.new(geo.outputs["Backfacing"], mix.inputs["Fac"])
    nt.links.new(em.outputs[0], mix.inputs[1])
    nt.links.new(tr.outputs[0], mix.inputs[2])
    nt.links.new(mix.outputs[0], out.inputs["Surface"])
    m.use_backface_culling = True
    _mats["OUTLINE"] = m
    return m


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _mats.clear()


def assign(obj, m):
    obj.data.materials.clear()
    obj.data.materials.append(m)
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def last():
    return bpy.context.active_object


def sphere(loc, scale, m, seg=40):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=seg // 2, location=loc)
    o = last()
    o.scale = scale
    return assign(o, m)


def rbox(loc, size, m, bevel=0.12, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(location=loc, rotation=rot)
    o = last()
    o.scale = (size[0] / 2, size[1] / 2, size[2] / 2)
    bpy.ops.object.transform_apply(scale=True)
    md = o.modifiers.new("bev", "BEVEL")
    md.width = bevel
    md.segments = 6
    md.limit_method = "NONE"
    return assign(o, m)


def cyl(loc, r, depth, m, rot=(0, 0, 0), bevel=0.06, verts=64):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=depth, location=loc, rotation=rot)
    o = last()
    if bevel > 0:
        md = o.modifiers.new("bev", "BEVEL")
        md.width = bevel
        md.segments = 5
        md.limit_method = "ANGLE"
    return assign(o, m)


def torus(loc, R, r, m, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, location=loc, rotation=rot,
                                     major_segments=64, minor_segments=20)
    return assign(last(), m)


def prism(points2d, depth, loc, m, rot=(math.pi / 2, 0, 0), bevel=0.08, scale=1.0):
    """2B çokgeni (x, y) kalınlaştırır; varsayılan dönüşle yüzü kameraya (−Y) bakar."""
    me = bpy.data.meshes.new("prism")
    bm = bmesh.new()
    verts = [bm.verts.new((x * scale, y * scale, -depth / 2)) for x, y in points2d]
    face = bm.faces.new(verts)
    ext = bmesh.ops.extrude_face_region(bm, geom=[face])
    for v in ext["geom"]:
        if isinstance(v, bmesh.types.BMVert):
            v.co.z += depth
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("prism", me)
    bpy.context.collection.objects.link(o)
    o.location = loc
    o.rotation_euler = rot
    md = o.modifiers.new("bev", "BEVEL")
    md.width = bevel
    md.segments = 6
    md.limit_method = "ANGLE"
    return assign(o, m)


def ear(loc, size, m, inner, tilt, face_rot=0.0):
    """Kedi kulağı: yuvarlatılmış üçgen prizma + pembe iç."""
    pts = [(-1.0, 0.0), (1.0, 0.0), (0.12, 1.5), (-0.12, 1.5)]
    o = prism(pts, 0.34 * size, loc, m, rot=(math.pi / 2, tilt, face_rot), bevel=0.14 * size, scale=size)
    pts_in = [(-0.55, 0.18), (0.55, 0.18), (0.06, 1.05), (-0.06, 1.05)]
    fx = Vector(loc) + Vector((0, -0.2 * size, 0))
    i = prism(pts_in, 0.1 * size, fx, inner, rot=(math.pi / 2, tilt, face_rot), bevel=0.05 * size, scale=size)
    return o, i


def cat_face(cx, fy, cz, s, eye=None):
    """Kedi yüzü: parlak gözler, pembe burun, allık. fy: ön yüzün y'si (kameraya doğru −Y)."""
    black = mat("black", rough=0.2)
    white = mat("white", rough=0.3, emit=0.4)
    blush = mat("blush", rough=0.6)
    hot = mat("hot", rough=0.35)
    for sx in (-1, 1):
        sphere((cx + sx * 0.36 * s, fy - 0.02, cz + 0.05 * s), (0.15 * s, 0.08 * s, 0.2 * s), black)
        sphere((cx + sx * 0.36 * s - 0.05 * s, fy - 0.09, cz + 0.12 * s), (0.055 * s, 0.03 * s, 0.055 * s), white)
        sphere((cx + sx * 0.64 * s, fy - 0.01, cz - 0.2 * s), (0.14 * s, 0.03 * s, 0.08 * s), blush)
    sphere((cx, fy - 0.03, cz - 0.12 * s), (0.08 * s, 0.05 * s, 0.06 * s), hot)


def paw(cx, fy, cz, s, m, rot=(math.pi / 2, 0, 0)):
    """Pati izi: ana yastık + 4 parmak (kameraya bakan düz)."""
    sphere((cx, fy, cz - 0.18 * s), (0.42 * s, 0.1 * s, 0.34 * s), m)
    for ang, rr, sc in ((-52, 0.62, 0.17), (-18, 0.7, 0.19), (18, 0.7, 0.19), (52, 0.62, 0.17)):
        a = math.radians(ang)
        sphere((cx + math.sin(a) * rr * s, fy, cz + (math.cos(a) * rr - 0.05) * s), (sc * s, 0.09 * s, sc * 1.15 * s), m)


def outline_all(thickness=0.055):
    """Ters kabuk dış çizgi: her nesnenin dünya uzayında normal boyunca şişirilmiş, yüzleri ters
    çevrilmiş ayrı bir kopyası (asıl nesneye dokunulmaz)."""
    om = outline_mat()
    dg = bpy.context.evaluated_depsgraph_get()
    for o in [o for o in bpy.context.scene.objects if o.type == "MESH"]:
        ev = o.evaluated_get(dg)
        me = bpy.data.meshes.new_from_object(ev)
        me.transform(o.matrix_world)
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
        bm.normal_update()
        for v in bm.verts:
            v.co += v.normal * thickness
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
        bm.to_mesh(me)
        bm.free()
        me.materials.clear()
        me.materials.append(om)
        for poly in me.polygons:
            poly.use_smooth = True
        hull = bpy.data.objects.new(o.name + "_cizgi", me)
        # yalnızca kamera görür: ışığı ve yansımayı kesmesin
        hull.visible_diffuse = False
        hull.visible_glossy = False
        hull.visible_transmission = False
        hull.visible_volume_scatter = False
        hull.visible_shadow = False
        bpy.context.collection.objects.link(hull)


def render(out_dir, name, cam_dir=(0.55, -1.0, 0.55), fit=1.0):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 64
    sc.cycles.device = "CPU"
    try:
        sc.cycles.use_denoising = True
    except Exception:
        pass
    sc.render.resolution_x = sc.render.resolution_y = RES
    sc.render.film_transparent = True
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    world = bpy.data.worlds.new("w")
    sc.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (1, 0.97, 0.99, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    key = bpy.data.objects.new("key", bpy.data.lights.new("key", "AREA"))
    key.data.energy = 900
    key.data.size = 6
    key.location = (-4, -6, 7)
    key.rotation_euler = (Vector((0, 0, 0)) - key.location).to_track_quat("-Z", "Y").to_euler()
    sc.collection.objects.link(key)
    rim = bpy.data.objects.new("rim", bpy.data.lights.new("rim", "AREA"))
    rim.data.energy = 350
    rim.data.size = 5
    rim.location = (5, 3, 5)
    rim.rotation_euler = (Vector((0, 0, 0)) - rim.location).to_track_quat("-Z", "Y").to_euler()
    sc.collection.objects.link(rim)
    # çerçeve: sahne sınırlarını ortala
    objs = [o for o in sc.objects if o.type == "MESH"]
    bpy.context.view_layer.update()
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    for o in objs:
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            lo = Vector((min(lo[i], w[i]) for i in range(3)))
            hi = Vector((max(hi[i], w[i]) for i in range(3)))
    center = (lo + hi) / 2
    radius = (hi - lo).length / 2
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = radius * 2.05 * fit
    d = Vector(cam_dir).normalized()
    cam.location = center + d * (radius * 4)
    cam.rotation_euler = (center - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.collection.objects.link(cam)
    sc.camera = cam
    sc.render.filepath = os.path.join(out_dir, name + ".png")
    bpy.ops.render.render(write_still=True)
    print("IKON", sc.render.filepath)


# İkonlar ---------------------------------------------------------------------------------------------

def icon_coin():
    gold = mat("gold", rough=0.3, metal=0.35)
    light = mat("goldlight", rough=0.35, metal=0.2)
    cyl((0, 0, 0), 1.0, 0.3, gold, rot=(math.pi / 2, 0, 0), bevel=0.1)
    torus((0, -0.16, 0), 0.84, 0.05, light, rot=(math.pi / 2, 0, 0))
    paw(0, -0.17, 0.02, 0.95, light)
    return (0.25, -1.0, 0.18), 1.0


def box_base(body, lid, front_extra=None, ears=True, face=True, earm=None):
    rbox((0, 0, -0.1), (1.9, 1.5, 1.35), body, bevel=0.16)
    rbox((0, 0, 0.66), (2.08, 1.66, 0.38), lid, bevel=0.14)
    if ears:
        em = earm or lid
        pink = mat("pink", rough=0.5)
        ear((-0.62, 0.05, 0.84), 0.36, em, pink, tilt=0.18)
        ear((0.62, 0.05, 0.84), 0.36, em, pink, tilt=-0.18)
    if face:
        cat_face(0, -0.76, -0.16, 0.95)


def icon_box_basic():
    body = mat("kraft", rough=0.6)
    lid = mat("kraftdark", rough=0.6)
    box_base(body, lid)
    tape = mat("butter", rough=0.5)
    rbox((0, 0, 0.86), (0.42, 1.7, 0.04), tape, bevel=0.02)
    return (0.55, -1.0, 0.55), 1.0


def ribbon(color_key, bow=True):
    """Kurdele soldan sağa (kedi yüzünü bölmez); fiyonk kapağın önünde, kulakların arasında."""
    rib = mat(color_key, rough=0.35)
    rbox((0, 0.1, -0.1), (1.94, 0.26, 1.38), rib, bevel=0.05)
    rbox((0, 0.1, 0.66), (2.12, 0.28, 0.42), rib, bevel=0.05)
    if bow:
        torus((-0.24, -0.35, 0.94), 0.2, 0.075, rib, rot=(math.pi / 2 - 0.4, 0.55, 0))
        torus((0.24, -0.35, 0.94), 0.2, 0.075, rib, rot=(math.pi / 2 - 0.4, -0.55, 0))
        sphere((0, -0.38, 0.9), (0.11, 0.1, 0.1), rib)


def icon_box_cozy():
    body = mat("pink", rough=0.45)
    lid = mat("hot", rough=0.45)
    box_base(body, lid, earm=lid)
    ribbon("white")
    return (0.55, -1.0, 0.55), 1.0


def heart_pts(n=48):
    pts = []
    for i in range(n):
        t = 2 * math.pi * i / n
        x = 16 * math.sin(t) ** 3
        y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        pts.append((x / 17.0, y / 17.0))
    return pts


def star_pts(outer=1.0, inner=0.5, n=5):
    pts = []
    for i in range(n * 2):
        r = outer if i % 2 == 0 else inner
        a = math.pi / 2 + math.pi * i / n
        pts.append((math.cos(a) * r, math.sin(a) * r))
    return list(reversed(pts))


def icon_box_fancy():
    body = mat("lav", rough=0.4)
    lid = mat((180, 160, 235), rough=0.4)
    box_base(body, lid)
    ribbon("gold")
    return (0.55, -1.0, 0.55), 1.0


def icon_box_royal():
    body = mat("cream", rough=0.4)
    lid = mat("butter", rough=0.35)
    box_base(body, lid, ears=True)
    gold = mat("gold", rough=0.25, metal=0.5)
    # taç (kulakların arasında)
    crown = [(-0.5, 0), (0.5, 0), (0.5, 0.35), (0.3, 0.2), (0.17, 0.5), (0, 0.25), (-0.17, 0.5), (-0.3, 0.2), (-0.5, 0.35)]
    prism(list(reversed(crown)), 0.22, (0, 0.0, 0.86), gold, bevel=0.04, scale=1.0)
    for x in (-0.17, 0.17):
        sphere((x, -0.1, 1.38), (0.07, 0.07, 0.07), mat("hot", rough=0.2))
    rbox((0, 0, 0.47), (2.1, 1.68, 0.1), gold, bevel=0.04)
    return (0.55, -1.0, 0.5), 1.0


def icon_box_cosmic():
    body = mat("indigo", rough=0.35)
    lid = mat("indigodark", rough=0.35)
    box_base(body, lid)
    starm = mat("goldlight", rough=0.3, emit=1.2)
    for (x, z, s) in ((-0.72, 0.25, 0.14), (0.75, -0.45, 0.12), (-0.55, -0.55, 0.09), (0.62, 0.3, 0.1), (0.05, 0.62, 0.08)):
        prism(star_pts(1, 0.45), 0.2, (x, -0.8, z), starm, bevel=0.03, scale=s)
    return (0.55, -1.0, 0.55), 1.0


def icon_wish():
    gold = mat("butter", rough=0.35)
    pink = mat("pink", rough=0.5)
    prism(star_pts(1.2, 0.62), 0.5, (0, 0, 0), gold, bevel=0.18)
    ear((-0.45, 0.02, 0.72), 0.26, gold, pink, tilt=0.35)
    ear((0.45, 0.02, 0.72), 0.26, gold, pink, tilt=-0.35)
    cat_face(0, -0.33, -0.08, 0.7)
    return (0.2, -1.0, 0.25), 1.0


def icon_gift():
    body = mat("mint", rough=0.45)
    lid = mat((140, 210, 175), rough=0.45)
    rbox((0, 0, -0.1), (1.8, 1.5, 1.3), body, bevel=0.16)
    rbox((0, 0, 0.64), (1.98, 1.64, 0.36), lid, bevel=0.14)
    ribbon("hot")
    paw(0, -0.78, -0.12, 0.8, mat("white", rough=0.4))
    return (0.55, -1.0, 0.55), 1.0


def icon_paw():
    base = mat("pink", rough=0.45)
    pads = mat("hot", rough=0.35)
    cyl((0, 0, 0), 1.0, 0.28, mat("cream", rough=0.5), rot=(math.pi / 2, 0, 0), bevel=0.1)
    paw(0, -0.16, 0.02, 1.0, pads)
    return (0.2, -1.0, 0.2), 1.0


def icon_cloud():
    white = mat("white", rough=0.5)
    pink = mat("pink", rough=0.5)
    for (x, z, r) in ((0, 0.1, 0.72), (-0.72, -0.12, 0.52), (0.74, -0.1, 0.55), (-0.35, -0.3, 0.5), (0.38, -0.32, 0.5)):
        sphere((x, 0, z), (r, r * 0.9, r), white)
    ear((-0.42, 0.05, 0.62), 0.28, white, pink, tilt=0.3)
    ear((0.42, 0.05, 0.62), 0.28, white, pink, tilt=-0.3)
    cat_face(0, -0.66, -0.02, 0.62)
    return (0.25, -1.0, 0.3), 1.0


def icon_lock():
    body = mat("lav", rough=0.4)
    metal = mat("grey", rough=0.25, metal=0.6)
    torus((0, 0.0, 0.55), 0.52, 0.13, metal, rot=(math.pi / 2, 0, 0))
    rbox((0, 0, -0.2), (1.6, 0.9, 1.2), body, bevel=0.22)
    pink = mat("pink", rough=0.5)
    ear((-0.52, 0.0, 0.36), 0.26, body, pink, tilt=0.25)
    ear((0.52, 0.0, 0.36), 0.26, body, pink, tilt=-0.25)
    cat_face(0, -0.46, -0.2, 0.7)
    return (0.3, -1.0, 0.3), 1.0


def icon_heart():
    red = mat("hot", rough=0.3)
    pink = mat("pink", rough=0.5)
    prism(heart_pts(), 0.55, (0, 0, 0), red, bevel=0.2, scale=1.1)
    ear((-0.55, 0.02, 0.62), 0.26, red, pink, tilt=0.3)
    ear((0.55, 0.02, 0.62), 0.26, red, pink, tilt=-0.3)
    return (0.2, -1.0, 0.25), 1.0


def icon_scroll():
    paper = mat("paper", rough=0.6)
    roll = mat((240, 220, 180), rough=0.6)
    rbox((0, 0, 0), (1.5, 0.12, 1.8), paper, bevel=0.05)
    cyl((0, 0, 0.95), 0.18, 1.8, roll, rot=(0, math.pi / 2, 0), bevel=0.03)
    cyl((0, 0, -0.95), 0.18, 1.8, roll, rot=(0, math.pi / 2, 0), bevel=0.03)
    line = mat((220, 190, 170), rough=0.6)
    for z in (0.5, 0.25, 0.0):
        rbox((0, -0.08, z), (1.0, 0.02, 0.07), line, bevel=0.01)
    paw(0.28, -0.1, -0.45, 0.42, mat("hot", rough=0.4))
    return (0.2, -1.0, 0.15), 1.0


def icon_catface():
    fur = mat("cream", rough=0.5)
    pink = mat("pink", rough=0.5)
    sphere((0, 0, 0), (1.1, 0.9, 0.9), fur)
    ear((-0.6, 0.0, 0.55), 0.38, fur, pink, tilt=0.35)
    ear((0.6, 0.0, 0.55), 0.38, fur, pink, tilt=-0.35)
    cat_face(0, -0.86, -0.05, 1.0)
    return (0.2, -1.0, 0.2), 1.0


def icon_star():
    gold = mat("gold", rough=0.3, metal=0.3)
    prism(star_pts(1.2, 0.6), 0.45, (0, 0, 0), gold, bevel=0.16)
    return (0.2, -1.0, 0.2), 1.0


def icon_fish():
    body = mat("baby", rough=0.4)
    tail = mat("sky", rough=0.4)
    sphere((0, 0, 0), (1.0, 0.35, 0.6), body)
    tail_pts = [(0, 0), (0.7, 0.55), (0.55, 0), (0.7, -0.55)]
    prism(list(reversed(tail_pts)), 0.18, (0.85, 0, 0), tail, bevel=0.06)
    sphere((-0.55, -0.3, 0.12), (0.1, 0.05, 0.12), mat("black", rough=0.2))
    return (0.2, -1.0, 0.25), 1.0


def icon_arrow():
    """AUTO: dönen ok halkası ortasında pati."""
    mint = mat("mint", rough=0.4)
    pads = mat("white", rough=0.4)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.9, minor_radius=0.14, rotation=(math.pi / 2, 0, 0),
                                     major_segments=64, minor_segments=16)
    t = assign(last(), mat((110, 200, 160), rough=0.4))
    # halkanın bir kısmını kes (ok boşluğu)
    bm = bmesh.new()
    bm.from_mesh(t.data)
    gone = [v for v in bm.verts if v.co.x > 0.2 and v.co.y > 0.3]
    bmesh.ops.delete(bm, geom=gone, context="VERTS")
    bm.to_mesh(t.data)
    bm.free()
    prism([(-0.35, 0), (0.35, 0), (0, 0.45)], 0.28, (0.62, 0, 0.8), mat((110, 200, 160), rough=0.4),
          rot=(math.pi / 2, math.radians(-120), 0), bevel=0.05)
    cyl((0, 0.05, 0), 0.72, 0.2, mint, rot=(math.pi / 2, 0, 0), bevel=0.06)
    paw(0, -0.1, 0.02, 0.62, pads)
    return (0.15, -1.0, 0.15), 1.0


ICONS = {
    "coin": icon_coin, "box_basic": icon_box_basic, "box_cozy": icon_box_cozy, "box_fancy": icon_box_fancy,
    "box_royal": icon_box_royal, "box_cosmic": icon_box_cosmic, "box_wish": icon_wish, "gift": icon_gift,
    "paw": icon_paw, "cloud": icon_cloud, "lock": icon_lock, "heart": icon_heart, "scroll": icon_scroll,
    "catface": icon_catface, "star": icon_star, "fish": icon_fish, "auto": icon_arrow,
}


def icon_book():
    """Index: kedi kulaklı kitap."""
    cover = mat("lav", rough=0.45)
    pages = mat("paper", rough=0.6)
    pink = mat("pink", rough=0.5)
    rbox((0, 0.05, 0), (1.7, 0.5, 2.0), cover, bevel=0.12)
    rbox((0.06, -0.02, 0), (1.5, 0.44, 1.8), pages, bevel=0.05)
    rbox((0, -0.22, 0), (1.72, 0.08, 2.02), cover, bevel=0.06)
    ear((-0.45, 0.0, 0.98), 0.28, cover, pink, tilt=0.2)
    ear((0.45, 0.0, 0.98), 0.28, cover, pink, tilt=-0.2)
    paw(0, -0.28, 0.0, 0.62, mat("white", rough=0.4))
    return (0.3, -1.0, 0.2), 1.0


def icon_arrow_up():
    """Upgrades: pembe yukarı ok + pati."""
    body = mat("hot", rough=0.35)
    pts = [(-0.45, -1.0), (0.45, -1.0), (0.45, 0.1), (0.95, 0.1), (0.0, 1.1), (-0.95, 0.1), (-0.45, 0.1)]
    prism(list(reversed(pts)), 0.5, (0, 0, 0), body, bevel=0.14)
    paw(0, -0.3, -0.35, 0.42, mat("white", rough=0.4))
    return (0.25, -1.0, 0.2), 1.0


def icon_bag():
    """Shop: kedi kulaklı alışveriş çantası."""
    bag = mat("pink", rough=0.45)
    handle = mat("hot", rough=0.4)
    rbox((0, 0, -0.15), (1.8, 1.0, 1.6), bag, bevel=0.2)
    torus((0, 0, 0.7), 0.45, 0.08, handle, rot=(math.pi / 2, 0, 0))
    pink = mat("blush", rough=0.5)
    ear((-0.62, 0.0, 0.6), 0.3, bag, pink, tilt=0.2)
    ear((0.62, 0.0, 0.6), 0.3, bag, pink, tilt=-0.2)
    cat_face(0, -0.52, -0.2, 0.8)
    return (0.35, -1.0, 0.3), 1.0


def icon_rebirth():
    """Rebirth: gökkuşağı halka içinde parlayan yıldız."""
    for i, (col, r) in enumerate((((255, 150, 170), 1.0), ((255, 210, 140), 0.86), ((170, 225, 190), 0.72), ((170, 200, 255), 0.58))):
        torus((0, 0.02 * i, 0), r, 0.075, mat(col, rough=0.35), rot=(math.pi / 2, 0, 0))
    prism(star_pts(0.45, 0.22), 0.3, (0, -0.1, 0), mat("goldlight", rough=0.3, emit=0.8), bevel=0.06)
    return (0.15, -1.0, 0.15), 1.0


def icon_house():
    """Café: kedi kulaklı kulübe."""
    wall = mat("cream", rough=0.5)
    roof = mat("hot", rough=0.4)
    door = mat("kraftdark", rough=0.5)
    rbox((0, 0, -0.35), (1.8, 1.4, 1.3), wall, bevel=0.12)
    roof_pts = [(-1.15, 0), (1.15, 0), (0, 0.95)]
    prism(list(reversed(roof_pts)), 1.6, (0, 0, 0.3), roof, bevel=0.1)
    pink = mat("pink", rough=0.5)
    ear((-0.55, 0.0, 0.85), 0.26, roof, pink, tilt=0.35)
    ear((0.55, 0.0, 0.85), 0.26, roof, pink, tilt=-0.35)
    rbox((0, -0.72, -0.55), (0.5, 0.06, 0.8), door, bevel=0.08)
    for x in (-0.55, 0.55):
        rbox((x, -0.72, -0.25), (0.38, 0.05, 0.38), mat("baby", rough=0.3), bevel=0.06)
    return (0.4, -1.0, 0.3), 1.0


def cup_icon(liquid, sleeve, topping=None):
    cup = mat("white", rough=0.35)
    cyl((0, 0, -0.2), 0.75, 1.2, cup, bevel=0.1)
    cyl((0, 0, 0.38), 0.66, 0.06, mat(liquid, rough=0.25), bevel=0.0)
    cyl((0, 0, -0.25), 0.77, 0.5, mat(sleeve, rough=0.5), bevel=0.04)
    torus((0.82, 0, -0.15), 0.3, 0.08, cup, rot=(math.pi / 2, 0, 0))
    if topping == "cream":
        for (x, z, r) in ((0, 0.52, 0.42), (-0.25, 0.46, 0.3), (0.25, 0.46, 0.3), (0, 0.75, 0.25)):
            sphere((x, 0, z), (r, r, r * 0.8), mat("cream", rough=0.6))
    elif topping == "heart":
        prism(heart_pts(), 0.1, (0, 0.0, 0.43), mat("white", rough=0.4), rot=(0, 0, 0), bevel=0.03, scale=0.3)
    elif topping == "berry":
        for x in (-0.2, 0.18):
            sphere((x, 0, 0.5), (0.16, 0.16, 0.16), mat("red", rough=0.3))
    elif topping == "honey":
        sphere((0, 0, 0.5), (0.3, 0.3, 0.14), mat("gold", rough=0.2))
    elif topping == "caramel":
        torus((0, 0, 0.47), 0.3, 0.06, mat((200, 130, 70), rough=0.25))
    paw(0, -0.77, -0.25, 0.32, mat("white", rough=0.4))
    return (0.25, -1.0, 0.5), 1.0


def icon_drink_latte():
    return cup_icon((200, 150, 110), "pink", "heart")


def icon_drink_cocoa():
    return cup_icon((120, 75, 55), "lav", "cream")


def icon_drink_matcha():
    return cup_icon((150, 200, 120), "mint", "heart")


def icon_drink_berry_tea():
    return cup_icon((230, 110, 150), "pink", "berry")


def icon_drink_honey_milk():
    return cup_icon((255, 240, 210), "butter", "honey")


def icon_drink_caramel():
    return cup_icon((215, 150, 90), "peach", "caramel")


ICONS.update({
    "book": icon_book, "arrow_up": icon_arrow_up, "bag": icon_bag, "rebirth": icon_rebirth, "house": icon_house,
    "drink_latte": icon_drink_latte, "drink_cocoa": icon_drink_cocoa, "drink_matcha": icon_drink_matcha,
    "drink_berry_tea": icon_drink_berry_tea, "drink_honey_milk": icon_drink_honey_milk, "drink_caramel": icon_drink_caramel,
})


def icon_music():
    """Müzik: kedi kulaklı pembe nota."""
    pink = mat("hot", rough=0.35)
    inner = mat("pink", rough=0.5)
    sphere((-0.35, 0, -0.55), (0.55, 0.4, 0.42), pink)
    rbox((0.12, 0, 0.25), (0.16, 0.3, 1.7), pink, bevel=0.06)
    flag = [(0, 0), (0.7, -0.35), (0.7, -0.05), (0, 0.3)]
    prism(list(reversed(flag)), 0.26, (0.2, 0, 0.95), pink, bevel=0.06)
    ear((-0.62, 0.02, -0.25), 0.2, pink, inner, tilt=0.35)
    ear((-0.12, 0.02, -0.2), 0.2, pink, inner, tilt=-0.35)
    paw(-0.35, -0.4, -0.58, 0.32, mat("white", rough=0.4))
    return (0.2, -1.0, 0.2), 1.0


ICONS["music"] = icon_music


def icon_phone():
    """Telefon (cihaz seçimi): kedi kulaklı pembe telefon, ekranda kedi yüzü."""
    body = mat("hot", rough=0.35)
    rbox((0, 0, 0), (1.05, 0.26, 1.85), body, bevel=0.2)
    rbox((0, -0.11, 0.04), (0.86, 0.08, 1.46), mat("baby", rough=0.2, emit=0.25), bevel=0.1)
    pink = mat("pink", rough=0.5)
    ear((-0.32, 0.0, 0.88), 0.22, body, pink, tilt=0.3)
    ear((0.32, 0.0, 0.88), 0.22, body, pink, tilt=-0.3)
    cat_face(0, -0.16, 0.1, 0.62)
    cyl((0, -0.12, -0.8), 0.07, 0.06, mat("white", rough=0.3), rot=(math.pi / 2, 0, 0), bevel=0.02)
    return (0.3, -1.0, 0.2), 1.0


def icon_pc():
    """Bilgisayar (cihaz seçimi): kedi kulaklı lila ekran, ekranda pati, ayak ve tabla."""
    body = mat("lav", rough=0.35)
    rbox((0, 0, 0.25), (2.0, 0.24, 1.35), body, bevel=0.16)
    rbox((0, -0.1, 0.27), (1.76, 0.08, 1.08), mat("baby", rough=0.2, emit=0.25), bevel=0.08)
    pink = mat("pink", rough=0.5)
    ear((-0.62, 0.0, 0.92), 0.24, body, pink, tilt=0.3)
    ear((0.62, 0.0, 0.92), 0.24, body, pink, tilt=-0.3)
    paw(0, -0.15, 0.24, 0.58, mat("white", rough=0.4))
    rbox((0, 0.02, -0.62), (0.3, 0.2, 0.5), body, bevel=0.08)
    rbox((0, -0.05, -0.9), (1.0, 0.55, 0.14), body, bevel=0.07)
    return (0.3, -1.0, 0.25), 1.0


ICONS["phone"] = icon_phone
ICONS["pc"] = icon_pc


def icon_sofa():
    """Decorate: kedi kulaklı pembe kanepe, pati yastık."""
    body = mat("pink", rough=0.45)
    dark = mat("hot", rough=0.4)
    cream = mat("cream", rough=0.5)
    rbox((0, 0.05, -0.45), (2.1, 0.95, 0.55), body, bevel=0.2)          # oturak
    rbox((0, 0.42, 0.12), (2.1, 0.32, 1.1), body, bevel=0.16)           # sırt
    for x in (-1.08, 1.08):
        rbox((x, 0.02, -0.25), (0.34, 1.0, 0.85), dark, bevel=0.15)     # kollar
    for x in (-0.5, 0.5):
        rbox((x, -0.1, -0.1), (0.85, 0.5, 0.2), cream, bevel=0.09)      # minderler
    pink = mat("blush", rough=0.5)
    ear((-0.75, 0.42, 0.62), 0.26, body, pink, tilt=0.3)
    ear((0.75, 0.42, 0.62), 0.26, body, pink, tilt=-0.3)
    paw(0.0, -0.22, 0.05, 0.42, mat("white", rough=0.5))
    for x in (-0.85, 0.85):
        cyl((x, 0.05, -0.82), 0.1, 0.16, mat("kraftdark", rough=0.5), bevel=0.03)
    return (0.3, -1.0, 0.35), 1.0


ICONS["sofa"] = icon_sofa


def icon_diamond():
    """Elmas: kedi kulaklı pembe-lila kristal, parlak yüzeyler."""
    import bmesh as _bm
    top = mat((150, 220, 255), rough=0.08, metal=0.1, emit=0.25, coat=1.0)
    side = mat((190, 160, 255), rough=0.08, metal=0.1, emit=0.2, coat=1.0)
    me = bpy.data.meshes.new("gem")
    bm = _bm.new()
    n = 8
    crown = [bm.verts.new((math.cos(a) * 0.62, math.sin(a) * 0.62, 0.45)) for a in [i * 2 * math.pi / n for i in range(n)]]
    girdle = [bm.verts.new((math.cos(a) * 1.0, math.sin(a) * 1.0, 0.15)) for a in [(i + 0.5) * 2 * math.pi / n for i in range(n)]]
    tip = bm.verts.new((0, 0, -1.05))
    bm.faces.new(crown)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new([crown[i], girdle[i], crown[j]])
        bm.faces.new([crown[j], girdle[i], girdle[j]])
        bm.faces.new([girdle[i], tip, girdle[j]])
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new("gem", me)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(top)
    obj.data.materials.append(side)
    for poly in me.polygons:
        poly.material_index = 0 if poly.center.z > 0.3 else 1
    obj.rotation_euler = (math.radians(-12), 0, math.radians(8))
    pink = mat("pink", rough=0.4)
    ear((-0.55, 0.0, 0.5), 0.22, side, pink, tilt=0.25)
    ear((0.55, 0.0, 0.5), 0.22, side, pink, tilt=-0.25)
    return (0.2, -1.0, 0.25), 1.05


def icon_petpaw():
    """Pets: tombul pembe tavşan-kedi ruhu (Mochi) başı, kalp yanak."""
    body = mat((255, 214, 232), rough=0.35, coat=0.6)
    sphere((0, 0, -0.1), (1.0, 0.85, 0.85), body)
    pink = mat("blush", rough=0.5)
    for x in (-0.45, 0.45):
        rbox((x, 0.0, 0.85), (0.3, 0.2, 0.75), body, bevel=0.14, rot=(0, 0.3 if x > 0 else -0.3, 0))
        rbox((x, -0.06, 0.85), (0.14, 0.1, 0.5), pink, bevel=0.06, rot=(0, 0.3 if x > 0 else -0.3, 0))
    cat_face(0, -0.8, -0.1, 0.8)
    return (0.3, -1.0, 0.2), 1.0


def icon_bow():
    """Aksesuarlar: pembe fiyonk ve küçük altın zil."""
    pink = mat("hot", rough=0.35, coat=0.6)
    light = mat("pink", rough=0.4)
    for s in (-1, 1):
        sphere((s * 0.62, 0, 0.1), (0.62, 0.35, 0.45), pink)
        sphere((s * 0.55, -0.1, 0.1), (0.32, 0.25, 0.22), light)
        rbox((s * 0.35, 0, -0.55), (0.28, 0.22, 0.75), pink, bevel=0.1, rot=(0, s * 0.35, 0))
    sphere((0, -0.05, 0.1), (0.3, 0.3, 0.3), pink)
    sphere((0, -0.2, -0.35), (0.26, 0.26, 0.26), mat("gold", rough=0.25, metal=0.4))
    return (0.2, -1.0, 0.2), 1.0


def icon_tree():
    """Pati Ağacı: parlayan düğümlerden yıldız ağı (PoE2 esintisi), ortada pati."""
    gold = mat("goldlight", rough=0.3, emit=0.6)
    lav = mat("lav", rough=0.35, emit=0.3)
    mint = mat("mint", rough=0.35, emit=0.3)
    pts = [(0, 0), (0.9, 0.4), (-0.9, 0.4), (0.6, -0.8), (-0.6, -0.8), (0, 1.0)]
    for i, (x, z) in enumerate(pts[1:]):
        a = Vector((0, 0, 0))
        b = Vector((x, 0, z))
        d = b - a
        cyl(((a + b) / 2)[:], 0.06, d.length, mat("plum", rough=0.5), rot=(0, math.atan2(d.x, d.z), 0), bevel=0.0)
    for i, (x, z) in enumerate(pts):
        sphere((x, -0.05, z), (0.32, 0.32, 0.32) if i == 0 else (0.22, 0.22, 0.22), gold if i == 0 else (lav if i % 2 else mint))
    paw(0, -0.36, 0.02, 0.35, mat("white", rough=0.5))
    return (0.15, -1.0, 0.1), 1.0


ICONS.update({"diamond": icon_diamond, "petpaw": icon_petpaw, "bow": icon_bow, "tree": icon_tree})

if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = os.path.abspath(argv[0] if argv else "build/icons")
    names = argv[1:] or list(ICONS)
    os.makedirs(out, exist_ok=True)
    for n in names:
        reset()
        cam_dir, fit = ICONS[n]()
        outline_all(0.05)
        render(out, n, cam_dir, fit)
