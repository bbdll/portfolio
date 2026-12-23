"""Üretilen .glb'lerin önizleme render'ı (pastel fon, yumuşak ışık). Kullanım: ... --python preview.py -- DIR ad1 ad2"""
import math, os, sys
import bpy
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
d, names = argv[0], argv[1:]
for n in names:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"; sc.cycles.samples = 24; sc.cycles.device = "CPU"
    sc.render.resolution_x = sc.render.resolution_y = 420
    sc.view_settings.view_transform = "Standard"
    bpy.ops.import_scene.gltf(filepath=os.path.join(d, n + ".glb"))
    objs = [o for o in sc.objects if o.type == "MESH"]
    lo = Vector((min(min((o.matrix_world @ Vector(c))[i] for c in o.bound_box) for o in objs) for i in range(3)))
    hi = Vector((max(max((o.matrix_world @ Vector(c))[i] for c in o.bound_box) for o in objs) for i in range(3)))
    center, size = (lo + hi) / 2, max(hi - lo)
    world = bpy.data.worlds.new("w"); sc.world = world; world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.93, 0.9, 0.97, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 1.0
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sc.collection.objects.link(sun)
    sun.data.energy = 3; sun.rotation_euler = (math.radians(50), 0, math.radians(35))
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
    cam.location = center + Vector((size * 1.2, -size * 1.5, size * 0.7))
    cam.rotation_euler = (center - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = os.path.join(d, n + "_onizleme.png")
    bpy.ops.render.render(write_still=True)
    print("ONIZLEME", sc.render.filepath)
