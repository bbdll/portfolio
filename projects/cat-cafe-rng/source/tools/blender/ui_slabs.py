"""HUD yüzeyleri (Blender, ekransız) → saydam PNG, 9-slice ile esneyen: panel (kulaklı), düğme, kurdele,
plaka, kart. Önden dik (ortografik) render; piksel ölçüsü kesin (1 birim = 100 px). Nötr açık renk: Roblox'ta
ImageColor3 ile boyanır. Dış çizgi mürdüm (ters kabuk), üst yüzde yumuşak parlaklık.

Kullanım:
  /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python tools/blender/ui_slabs.py -- OUT_DIR
Çıktı ölçüleri ve SliceCenter değerleri UiKit.SLICES ile aynı olmalı (dosya sonunda yazdırılır).
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import icons as I  # noqa: E402  (mat, outline_all, reset, P, lin, prism, ear)

PX = 0.01  # 1 px = 0.01 birim


def rounded_rect(w, h, r, n=12):
    """Merkezli yuvarlak dikdörtgen (px) → nokta listesi (x, z) birim."""
    pts = []
    cx = w / 2 - r
    cz = h / 2 - r
    for corner, (sx, sz, a0) in enumerate(((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270))):
        for i in range(n + 1):
            a = math.radians(a0 + 90 * i / n)
            pts.append(((sx * cx + math.cos(a) * r) * PX, (sz * cz + math.sin(a) * r) * PX))
    return pts


def slab(w, h, r, depth, loc_px, mat_, bevel_px=18):
    """Önden bakan yuvarlak levha (ön yüz −Y)."""
    pts = rounded_rect(w, h, r)
    me = bpy.data.meshes.new("slab")
    bm = bmesh.new()
    verts = [bm.verts.new((x, 0, z)) for x, z in pts]
    face = bm.faces.new(verts)
    ext = bmesh.ops.extrude_face_region(bm, geom=[face])
    for v in ext["geom"]:
        if isinstance(v, bmesh.types.BMVert):
            v.co.y += depth * PX
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("slab", me)
    bpy.context.collection.objects.link(o)
    o.location = (loc_px[0] * PX, 0, loc_px[1] * PX)
    md = o.modifiers.new("bev", "BEVEL")
    md.width = bevel_px * PX
    md.segments = 8
    md.limit_method = "ANGLE"
    return I.assign(o, mat_)


OUTLINE_PX = 5


def backing(w, h, r, loc_px, t=OUTLINE_PX):
    """Dış çizgi: levhanın arkasında t px büyük mürdüm levha (önden dik görünümde kesin çizgi)."""
    em = bpy.data.materials.get("CIZGI")
    if em is None:
        em = bpy.data.materials.new("CIZGI")
        em.use_nodes = True
        nt = em.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        e = nt.nodes.new("ShaderNodeEmission")
        e.inputs["Color"].default_value = I.lin(I.OUTLINE)
        nt.links.new(e.outputs[0], out.inputs["Surface"])
    o = slab(w + 2 * t, h + 2 * t, r + t, 4, loc_px, em, bevel_px=1)
    o.location.y = 0.6  # arkada
    o.visible_diffuse = False
    o.visible_glossy = False
    o.visible_shadow = False
    return o


def back_copy(obj, t_px=OUTLINE_PX):
    """Levha olmayan parçalar (kulak, kurdele ucu) için arka çizgi: büyütülmüş mürdüm kopya, arkada."""
    backing_mat = bpy.data.materials.get("CIZGI")
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(obj.evaluated_get(dg))
    me.transform(obj.matrix_world)
    xs = [v.co.x for v in me.vertices]
    zs = [v.co.z for v in me.vertices]
    cx, cz = (min(xs) + max(xs)) / 2, (min(zs) + max(zs)) / 2
    sx = 1 + 2 * t_px * PX / max(max(xs) - min(xs), 1e-3)
    sz = 1 + 2 * t_px * PX / max(max(zs) - min(zs), 1e-3)
    for v in me.vertices:
        v.co.x = cx + (v.co.x - cx) * sx
        v.co.z = cz + (v.co.z - cz) * sz
        v.co.y += 0.5
    me.materials.clear()
    me.materials.append(backing_mat)
    o = bpy.data.objects.new(obj.name + "_cizgi", me)
    o.visible_diffuse = False
    o.visible_glossy = False
    o.visible_shadow = False
    bpy.context.collection.objects.link(o)
    return o


def render_exact(out_dir, name, W, H):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 48
    sc.cycles.device = "CPU"
    sc.render.resolution_x = W
    sc.render.resolution_y = H
    sc.render.film_transparent = True
    sc.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("w")
    sc.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (1, 0.98, 1, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.75
    key = bpy.data.objects.new("key", bpy.data.lights.new("key", "AREA"))
    key.data.energy = 380
    key.data.size = 8
    key.location = (-1.5, -6, 6)
    key.rotation_euler = (Vector((0, 0, 0)) - key.location).to_track_quat("-Z", "Y").to_euler()
    sc.collection.objects.link(key)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = max(W, H) * PX
    cam.location = (0, -20, 0)
    cam.rotation_euler = (math.radians(90), 0, 0)
    sc.collection.objects.link(cam)
    sc.camera = cam
    sc.render.filepath = os.path.join(out_dir, name + ".png")
    bpy.ops.render.render(write_still=True)
    print("YUZEY", name, W, H)


NEUTRAL = (236, 232, 240)
NEUTRAL_DARK = (196, 188, 204)


def outlined(w, h, r, depth, loc_px, mat_, bevel_px=18, back=0.0):
    """back: levhayı geriye iter (üst üste binen levhaların ön yüzleri aynı düzlemde çakışmasın)."""
    o = slab(w, h, r, depth, loc_px, mat_, bevel_px)
    o.location.y = back
    b = backing(w, h, r, loc_px)
    b.location.y = 0.6 + back
    return o


def make_button(out):
    """Şeker düğme: üst levha + altta koyu kalınlık (basılabilir his). 384×200, levha 352×150."""
    I.reset()
    top = I.mat(NEUTRAL, rough=0.3, coat=0.6)
    base = I.mat(NEUTRAL_DARK, rough=0.4)
    outlined(352, 150, 60, 30, (0, 12), top, bevel_px=22)
    outlined(352, 150, 60, 20, (0, -8), base, bevel_px=18, back=0.2)
    render_exact(out, "ui_btn", 384, 200)


def make_card(out):
    """Kart: yumuşak levha + alt kalınlık. 320×320, levha 296×282."""
    I.reset()
    top = I.mat(NEUTRAL, rough=0.45, coat=0.3)
    base = I.mat(NEUTRAL_DARK, rough=0.5)
    outlined(296, 282, 56, 24, (0, 8), top, bevel_px=16)
    outlined(296, 282, 56, 16, (0, -6), base, bevel_px=14, back=0.2)
    render_exact(out, "ui_card", 320, 320)


def make_plate(out):
    """Yazı plakası (sayaçlar): 420×150, levha 396×112 (tam yuvarlak uçlu)."""
    I.reset()
    top = I.mat(NEUTRAL, rough=0.35, coat=0.5)
    base = I.mat(NEUTRAL_DARK, rough=0.4)
    outlined(396, 112, 56, 26, (0, 10), top, bevel_px=20)
    outlined(396, 112, 56, 18, (0, -8), base, bevel_px=16, back=0.2)
    render_exact(out, "ui_plate", 420, 150)


def make_ribbon(out):
    """Başlık kurdelesi: 480×150, uçları çentikli, ortası esner."""
    I.reset()
    top = I.mat(NEUTRAL, rough=0.35, coat=0.5)
    fold = I.mat(NEUTRAL_DARK, rough=0.45)
    outlined(400, 104, 30, 26, (0, 8), top, bevel_px=16)
    for sx in (-1, 1):
        # arka kıvrım uçları (çentikli)
        pts = [(-0.55, -0.42), (0.55, -0.42), (0.55, 0.42), (-0.55, 0.42), (-0.2, 0.0)]
        if sx > 0:
            pts = [(-x, z) for x, z in pts]
        me_pts = [(x * 100 * PX, z * 100 * PX) for x, z in pts]
        o = I.prism(list(reversed(me_pts)) if sx < 0 else me_pts, 0.16, (sx * 1.82, 0.14, -0.02), fold,
                    rot=(math.pi / 2, 0, 0), bevel=0.04)
        backing(1, 1, 0.5, (0, 0), t=0)  # CIZGI malzemesini hazırla
        back_copy(o)
    render_exact(out, "ui_ribbon", 480, 150)


def make_panel(out):
    """Kulaklı panel: 600×700; levha 560×560 (merkez z −50), üst köşelerde kedi kulakları (9-slice köşesinde
    kalır, esnemez). SliceCenter = Rect(190, 260, 410, 560)."""
    I.reset()
    top = I.mat((255, 250, 244), rough=0.5, coat=0.25)
    rim = I.mat((255, 196, 214), rough=0.4)
    base = I.mat((222, 196, 212), rough=0.5)
    pink = I.mat("pink", rough=0.5)
    backing(1, 1, 0.5, (0, 0), t=0)  # CIZGI malzemesini hazırla
    for sx in (-1, 1):
        outer, _inner = I.ear((sx * 1.9, 0.3, 2.2), 0.62, rim, pink, tilt=-sx * 0.22)
        back_copy(outer)
    outlined(560, 560, 70, 20, (0, -50), rim, bevel_px=18, back=0.12)
    outlined(520, 520, 54, 26, (0, -50), top, bevel_px=14)
    outlined(560, 560, 70, 14, (0, -66), base, bevel_px=14, back=0.3)
    render_exact(out, "ui_panel", 600, 700)


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = os.path.abspath(argv[0] if argv else "build/icons")
    os.makedirs(out, exist_ok=True)
    make_button(out)
    make_card(out)
    make_plate(out)
    make_ribbon(out)
    make_panel(out)
