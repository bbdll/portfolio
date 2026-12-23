"""Cutscene sahne eşyaları (Blender, ekransız) → OBJ → meshpack (SahneBlender paketi).
  Kaide: üç kademeli yuvarlak kaide (yivli gövde, geniş eğimli üst tabla), altın kornişler ve halkalar,
         çevresinde dört mücevher kristali.
  Kutu:  yuvarlatılmış hediye kutusu (gövde + ayrı kapak: patlamada fırlar), kapakta kedi kulakları,
         kurdele, önde sevimli yüz (göz, parıltı, allık) — renkler Roblox'ta nesne adına göre verilir.
1 birim = 1 stud; OBJ ekseni Roblox'a uygun (Y yukarı, önü −Z).

  /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python tools/blender/cutscene_props.py -- build/props/SahneBlender.obj
  python3 tools/blender/meshpack.py obj build/props/SahneBlender.obj SahneBlender
"""
import math
import os
import sys

import bmesh
import bpy


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def finish(o, name, bevel=0.0, segments=4, smooth=True):
    o.name = name
    if bevel > 0:
        m = o.modifiers.new("bev", "BEVEL")
        m.width = bevel
        m.segments = segments
        m.limit_method = "ANGLE"
    if smooth:
        for p in o.data.polygons:
            p.use_smooth = True
    return o


def join(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    for o in objs:
        bpy.context.view_layer.objects.active = o
        for m in list(o.modifiers):
            bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    objs[0].name = name
    return objs[0]


def cyl(r, h, z, verts=96, name="c", bevel=0.0):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=h, location=(0, 0, z + h / 2))
    return finish(bpy.context.active_object, name, bevel)


def torus(R, r, z, name="t"):
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, location=(0, 0, z), major_segments=72, minor_segments=10)
    return finish(bpy.context.active_object, name)


def fluted(r, h, z, flutes=28, depth=0.07, name="yiv"):
    """Yivli sütun kademesi: yarıçap θ ile dalgalanır."""
    bpy.ops.mesh.primitive_cylinder_add(vertices=flutes * 8, radius=r, depth=h, location=(0, 0, z + h / 2))
    o = bpy.context.active_object
    for v in o.data.vertices:
        x, y = v.co.x, v.co.y
        th = math.atan2(y, x)
        rr = r - depth * abs(math.cos(flutes * th / 2)) ** 0.6
        v.co.x, v.co.y = math.cos(th) * rr, math.sin(th) * rr
    return finish(o, name, 0.02)


def gem(x, y, z, s, name="gem"):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=4, radius=s, location=(x, y, z))
    o = bpy.context.active_object
    o.scale = (1, 1, 1.7)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    for p in o.data.polygons:
        p.use_smooth = False
    o.name = name
    return o


def pedestal():
    stone = []
    stone.append(cyl(4.9, 0.55, 0.0, name="taban", bevel=0.12))
    stone.append(fluted(4.35, 0.95, 0.55, name="govde"))
    stone.append(cyl(4.75, 0.4, 1.5, name="ust", bevel=0.14))
    body = join(stone, "Kaide_Tas")
    gold = [torus(4.86, 0.09, 0.55, "k1"), torus(4.62, 0.08, 1.5, "k2"), torus(4.7, 0.06, 1.9, "k3"), torus(3.6, 0.05, 1.905, "k4")]
    goldo = join(gold, "Kaide_Altin")
    gems = [gem(math.cos(a) * 5.3, math.sin(a) * 5.3, 0.9, 0.42, f"g{i}") for i, a in enumerate([math.pi / 4 + k * math.pi / 2 for k in range(4)])]
    gemo = join(gems, "Kaide_Mucevher")
    return [body, goldo, gemo]


def rounded_box(sx, sy, sz, loc, name, bevel):
    bpy.ops.mesh.primitive_cube_add(location=loc)
    o = bpy.context.active_object
    o.scale = (sx / 2, sy / 2, sz / 2)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish(o, name, bevel, 4)


def ear(x, z, s, flip):
    """Kapakta kedi kulağı: yuvarlatılmış üçgen prizma."""
    me = bpy.data.meshes.new("kulak")
    bm = bmesh.new()
    pts = [(-0.55, 0.0), (0.55, 0.0), (0.05 * flip, 0.95)]
    top = [bm.verts.new((x + p[0] * s, -0.22 * s, z + p[1] * s)) for p in pts]
    bot = [bm.verts.new((x + p[0] * s, 0.22 * s, z + p[1] * s)) for p in pts]
    bm.faces.new(top)
    bm.faces.new(list(reversed(bot)))
    for i in range(3):
        j = (i + 1) % 3
        bm.faces.new((top[i], top[j], bot[j], bot[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("kulak", me)
    bpy.context.collection.objects.link(o)
    return finish(o, "kulak", 0.09, 5)


def sphere(x, y, z, r, name, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=r, location=(x, y, z))
    o = bpy.context.active_object
    o.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish(o, name)


def box():
    # Blender: Z yukarı, −Y ön (OBJ dışa aktarımı Y yukarı, −Z ön yapar)
    body = rounded_box(3.0, 3.0, 2.5, (0, 0, 1.25), "Kutu_Govde", 0.32)
    lid_parts = [rounded_box(3.35, 3.35, 0.75, (0, 0, 2.62), "kapak", 0.26), ear(-0.95, 2.95, 0.95, 1), ear(0.95, 2.95, 0.95, -1)]
    lid = join(lid_parts, "Kutu_Kapak")
    # gövde kurdelesi yalnız yanlarda (önden geçen şerit yüzü kapatıyordu)
    ribbon = rounded_box(3.06, 0.55, 2.52, (0, 0, 1.25), "Kutu_Kurdele", 0.08)
    lid_ribbon = join([
        rounded_box(0.6, 3.4, 0.78, (0, 0, 2.62), "r3", 0.08),
        rounded_box(3.4, 0.6, 0.78, (0, 0, 2.62), "r4", 0.08),
    ], "Kutu_KapakKurdele")
    eyes = join([sphere(-0.62, -1.52, 1.25, 0.3, "e1", (1, 0.45, 1.15)), sphere(0.62, -1.52, 1.25, 0.3, "e2", (1, 0.45, 1.15))], "Kutu_Goz")
    shine = join([sphere(-0.54, -1.66, 1.38, 0.1, "s1"), sphere(0.7, -1.66, 1.38, 0.1, "s2")], "Kutu_Parlak")
    blush = join([sphere(-1.05, -1.53, 0.9, 0.24, "b1", (1, 0.25, 0.6)), sphere(1.05, -1.53, 0.9, 0.24, "b2", (1, 0.25, 0.6))], "Kutu_Allik")
    nose = sphere(0, -1.54, 0.98, 0.12, "Kutu_Burun", (1, 0.5, 0.8))
    return [body, lid, ribbon, lid_ribbon, eyes, shine, blush, nose]


def preview(path):
    """Renklendirilmiş Cycles önizlemesi (Roblox'taki renklere yakın)."""
    colors = {
        "Kaide_Tas": (0.12, 0.09, 0.2), "Kaide_Altin": (1.0, 0.72, 0.25), "Kaide_Mucevher": (0.6, 0.35, 1.0),
        "Kutu_Govde": (1.0, 0.72, 0.8), "Kutu_Kapak": (1.0, 0.62, 0.75), "Kutu_Kurdele": (1.0, 0.85, 0.35),
        "Kutu_KapakKurdele": (1.0, 0.85, 0.35), "Kutu_Goz": (0.05, 0.03, 0.06), "Kutu_Parlak": (1, 1, 1),
        "Kutu_Allik": (1.0, 0.45, 0.6), "Kutu_Burun": (1.0, 0.45, 0.6),
    }
    for o in bpy.context.scene.objects:
        if o.type != "MESH":
            continue
        m = bpy.data.materials.new(o.name)
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        c = colors.get(o.name, (0.8, 0.8, 0.8))
        b.inputs["Base Color"].default_value = (*c, 1)
        b.inputs["Roughness"].default_value = 0.35
        if o.name == "Kaide_Altin":
            b.inputs["Metallic"].default_value = 1.0
        o.data.materials.clear()
        o.data.materials.append(m)
        if o.name.startswith("Kutu"):
            o.location.z += 1.9
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 48
    sc.render.resolution_x, sc.render.resolution_y = 640, 480
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.05, 0.04, 0.1, 1)
    from mathutils import Vector
    for loc, en in (((-6, -10, 9), 2500), ((8, -4, 5), 800)):
        l = bpy.data.objects.new("l", bpy.data.lights.new("l", "AREA"))
        l.data.energy = en
        l.data.size = 6
        l.location = loc
        l.rotation_euler = (Vector((0, 0, 2)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        sc.collection.objects.link(l)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.location = (0, -16, 7)
    cam.rotation_euler = (Vector((0, 0, 2.6)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.collection.objects.link(cam)
    sc.camera = cam
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = os.path.abspath(argv[0] if argv else "build/props/SahneBlender.obj")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    reset()
    objs = pedestal() + box()
    for o in objs:
        for m in list(o.modifiers):
            bpy.context.view_layer.objects.active = o
            bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.wm.obj_export(filepath=out, export_selected_objects=True, export_materials=False, export_uv=False,
                          export_normals=False, forward_axis="NEGATIVE_Z", up_axis="Y", apply_modifiers=True,
                          export_triangulated_mesh=True)
    print("OBJ", out, [o.name for o in objs])
    if len(argv) > 1:
        preview(os.path.abspath(argv[1]))
