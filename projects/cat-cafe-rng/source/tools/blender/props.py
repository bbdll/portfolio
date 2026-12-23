"""Kedi Kafe çevre objeleri: Blender'da ekransız üretim (yumuşak şekiller + pişmiş doku) → .glb.

Kullanım:
  /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python tools/blender/props.py -- OUT_DIR [ad ...]

Stil: pastel, yuvarlak, "plush değil" ama yumuşak; üstten açık renk geçişi, ortam gölgesi (AO) dokuya
pişirilir (Roblox'ta gerçek zamanlı gölge olmadan da dolgun görünür). Her obje tek MeshPart'a iner.
"""
import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector

TEX = 512


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 256
    scene.render.bake.margin = 8


def metaball_mesh(name, balls, resolution=None, threshold=None):
    """balls: [(x, y, z, r, (sx, sy, sz))] → küre birleşimi. Her küre ayrı tümsek olarak kalır; birleşim
    smooth_and_reduce'taki voxel remesh ile tek yüzeye döner (kıvrımlar yumuşar ama kaybolmaz)."""
    parts = []
    for x, y, z, r, scale in balls:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=r, location=(x, y, z))
        o = bpy.context.active_object
        o.scale = scale
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        parts.append(o)
    obj = join(parts, name)
    return obj


def smooth_and_reduce(obj, target_tris):
    bpy.context.view_layer.objects.active = obj
    remesh = obj.modifiers.new("remesh", "REMESH")
    remesh.mode = "VOXEL"
    dims = max(obj.dimensions)
    remesh.voxel_size = dims / 120
    bpy.ops.object.modifier_apply(modifier=remesh.name)
    sm = obj.modifiers.new("smooth", "CORRECTIVE_SMOOTH")
    sm.factor = 0.6
    sm.iterations = 6
    sm.use_only_smooth = False
    bpy.ops.object.modifier_apply(modifier=sm.name)
    tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
    if tris > target_tris:
        dec = obj.modifiers.new("dec", "DECIMATE")
        dec.ratio = target_tris / tris
        bpy.ops.object.modifier_apply(modifier=dec.name)
    for p in obj.data.polygons:
        p.use_smooth = True


def paint_gradient(obj, bottom, top, lo=None, hi=None, noise=0.0):
    """Yüksekliğe göre renk geçişi (vertex color). Renkler 0..1 RGB."""
    me = obj.data
    attr = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    zs = [v.co.z for v in me.vertices]
    lo = min(zs) if lo is None else lo
    hi = max(zs) if hi is None else hi
    for i, v in enumerate(me.vertices):
        t = min(1.0, max(0.0, (v.co.z - lo) / max(hi - lo, 1e-6)))
        t = t * t * (3 - 2 * t)
        n = (math.sin(v.co.x * 3.1) * math.cos(v.co.y * 2.7)) * noise
        c = [min(1.0, max(0.0, bottom[k] + (top[k] - bottom[k]) * t + n)) for k in range(3)]
        attr.data[i].color = (c[0], c[1], c[2], 1.0)
    me.color_attributes.active_color = attr
    return attr


def join(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    obj = bpy.context.active_object
    obj.name = name
    return obj


def bake_and_export(obj, out_dir, ao_strength=0.55):
    """Vertex rengini + AO'yu tek dokuya pişirir, sonra .glb olarak dışa aktarır."""
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.02)
    bpy.ops.object.mode_set(mode="OBJECT")

    mat = bpy.data.materials.new(obj.name + "_Mat")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    vc = nt.nodes.new("ShaderNodeVertexColor")
    vc.layer_name = "Col"
    nt.links.new(vc.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.8
    obj.data.materials.clear()
    obj.data.materials.append(mat)

    images = {}
    for kind in ("DIFFUSE", "AO"):
        img = bpy.data.images.new(f"{obj.name}_{kind}", TEX, TEX, alpha=False, float_buffer=False)
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = img
        nt.nodes.active = tex
        if kind == "DIFFUSE":
            bpy.ops.object.bake(type="DIFFUSE", pass_filter={"COLOR"}, margin=8)
        else:
            bpy.ops.object.bake(type="AO", margin=8)
        images[kind] = img
        nt.nodes.remove(tex)

    w = h = TEX
    diffuse = np.array(images["DIFFUSE"].pixels[:]).reshape(h, w, 4)
    ao = np.array(images["AO"].pixels[:]).reshape(h, w, 4)[:, :, :1]
    shade = 1.0 - ao_strength * (1.0 - ao)
    final = diffuse.copy()
    final[:, :, :3] = np.clip(diffuse[:, :, :3] * shade, 0, 1)
    out = bpy.data.images.new(obj.name + "_Tex", w, h, alpha=False)
    out.pixels = final.flatten().tolist()
    png = os.path.join(out_dir, obj.name + ".png")
    out.filepath_raw = png
    out.file_format = "PNG"
    out.save()

    # son malzeme: yalnızca pişmiş doku
    nt.nodes.remove(vc)
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = out
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])

    # Roblox: Y yukarı; glTF dışa aktarıcı dönüştürür. Ölçek: 1 Blender birimi = 1 stud.
    path = os.path.join(out_dir, obj.name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True)
    tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
    print(f"PROP_OK {obj.name} tris={tris} size={tuple(round(d, 1) for d in obj.dimensions)} -> {path}")


# ---------------------------------------------------------------------------------------------------
# Objeler

def rgb(r, g, b):
    return (r / 255, g / 255, b / 255)


def make_tree(out_dir, name="KK_PamukAgac", blossom=True):
    """Pamuk şeker ağacı: kıvrık, yuvarlak uçlu gövde + pofuduk tek parça taç."""
    # gövde: hafif S kıvrımlı, alta doğru genişleyen
    pts = []
    for k in range(23):
        t = k / 22
        pts.append((math.sin(t * 2.2) * 0.7, math.cos(t * 1.7) * 0.3, t * 8.5, 1.9 - t * 0.7))
    trunk_balls = [(x, y, z, r, (1, 1, 1.25)) for x, y, z, r in pts]
    trunk_balls.append((0, 0, 0.3, 2.8, (1.1, 1.1, 0.32)))  # kök yayılması
    trunk = metaball_mesh(name + "_Govde", trunk_balls, resolution=0.14)
    smooth_and_reduce(trunk, 1400)
    paint_gradient(trunk, rgb(150, 98, 78), rgb(196, 140, 110))

    top = Vector((math.sin(2.2) * 0.7, math.cos(1.7) * 0.3, 8.5))
    puffs = [
        (0, 0, 3.6, 4.6, (1.2, 1.2, 0.9)),
        (3.6, 0.8, 2.4, 3.4, (1, 1, 0.9)),
        (-3.4, -1.0, 2.5, 3.5, (1, 1, 0.9)),
        (0.7, 3.5, 2.2, 3.3, (1, 1, 0.9)),
        (-0.5, -3.6, 2.3, 3.3, (1, 1, 0.9)),
        (1.5, -1.1, 6.4, 3.2, (1, 1, 0.95)),
        (-1.7, 1.3, 6.1, 3.1, (1, 1, 0.95)),
        (2.8, 2.7, 4.6, 2.6, (1, 1, 1)),
        (-2.9, 2.5, 4.3, 2.5, (1, 1, 1)),
        (2.6, -2.9, 4.2, 2.5, (1, 1, 1)),
        (-2.7, -2.6, 4.7, 2.5, (1, 1, 1)),
        (0, 0, 1.0, 4.4, (1.3, 1.3, 0.5)),
    ]
    crown_balls = [(top.x + x, top.y + y, top.z + z, r, s) for x, y, z, r, s in puffs]
    crown = metaball_mesh(name + "_Tac", crown_balls, resolution=0.2)
    smooth_and_reduce(crown, 3200)
    if blossom:
        paint_gradient(crown, rgb(236, 120, 162), rgb(255, 196, 216), noise=0.03)
    else:
        paint_gradient(crown, rgb(120, 190, 150), rgb(206, 240, 206), noise=0.03)
    obj = join([crown, trunk], name)
    bake_and_export(obj, out_dir)


def make_cloud(out_dir, name="KK_Bulut"):
    balls = [
        (0, 0, 1.2, 5.0, (1, 1, 0.95)),
        (6.0, 0.4, -0.2, 3.9, (1, 1, 0.9)),
        (-5.8, -0.3, -0.3, 4.1, (1, 1, 0.9)),
        (2.8, 1.0, 3.9, 3.2, (1, 1, 1)),
        (-2.9, -0.7, 3.6, 3.0, (1, 1, 1)),
        (10.0, 0.2, -1.2, 2.7, (1, 1, 0.85)),
        (-9.8, 0.3, -1.3, 2.8, (1, 1, 0.85)),
        (0, 0, -2.2, 6.2, (1.9, 0.8, 0.35)),
    ]
    obj = metaball_mesh(name, balls, resolution=0.3)
    smooth_and_reduce(obj, 2400)
    paint_gradient(obj, rgb(206, 190, 244), rgb(255, 255, 255))
    bake_and_export(obj, out_dir, ao_strength=0.35)


def make_table(out_dir, name="KK_KafeMasa"):
    """Yuvarlak kafe masası: pahlı tabla + tornalanmış ayak (profil döndürme)."""
    bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=2.4, depth=0.28, location=(0, 0, 3.0))
    top = bpy.context.active_object
    bev = top.modifiers.new("bevel", "BEVEL")
    bev.width = 0.1
    bev.segments = 4
    bpy.ops.object.modifier_apply(modifier=bev.name)
    paint_gradient(top, rgb(250, 214, 178), rgb(255, 236, 214))

    # ayak: profil eğrisi etrafında döndürme (screw)
    profile = [(0.18, 0.1), (0.95, 0.1), (1.05, 0.22), (0.55, 0.36), (0.26, 0.6), (0.2, 1.6), (0.28, 2.4), (0.5, 2.75), (0.5, 2.86)]
    me = bpy.data.meshes.new("ayak")
    bm = bmesh.new()
    verts = [bm.verts.new((r, 0, z)) for r, z in profile]
    for a, b in zip(verts, verts[1:]):
        bm.edges.new((a, b))
    bm.to_mesh(me)
    leg = bpy.data.objects.new("ayak", me)
    bpy.context.collection.objects.link(leg)
    bpy.context.view_layer.objects.active = leg
    screw = leg.modifiers.new("screw", "SCREW")
    screw.steps = 40
    screw.render_steps = 40
    screw.use_merge_vertices = True
    bpy.ops.object.modifier_apply(modifier=screw.name)
    for p in leg.data.polygons:
        p.use_smooth = True
    paint_gradient(leg, rgb(190, 150, 226), rgb(222, 196, 246))
    obj = join([top, leg], name)
    bake_and_export(obj, out_dir, ao_strength=0.25)


BUILDERS = {"agac": make_tree, "bulut": make_cloud, "masa": make_table}

if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out_dir = os.path.abspath(argv[0] if argv else "build/blender")
    os.makedirs(out_dir, exist_ok=True)
    names = argv[1:] or list(BUILDERS)
    for n in names:
        reset()
        BUILDERS[n](out_dir)
