"""Kafe iç mekânı dokuları (Blender, ekransız, Cycles): kullanıcı 2026-09-27 "kafe içlerini Blender ile yeniden
tasarla, sahte cam: ışık çıksın ama cam olsun". Gerçek geometri (tahta, oluk, pervaz, kıvrım) render edilir,
AO ve yumuşak ışık dokuya pişer. Döşenen dokular dikişsiz (3×3 kopya, dik güneş). Renkler nötr açık: Roblox'ta
Texture/Decal Color3 ile her kafe basamağının paletine boyanır (CafeShell.THEMES).

Kullanım:
  /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python tools/blender/interior.py -- OUT_DIR [ad ...]
Çıktılar (1 birim = 1 stud):
  floor_wood 8×8, floor_tile 8×8, wallpaper 6×6, wainscot 4×4.4, ceiling 6×6  (dikişsiz, opak)
  window 7×8.75 (kemerli, saydam dış), curtain_l / curtain_r 2.4×9.6 (saydam), lightray (huzme, saydam)
"""
import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector


def lin(c):
    def ch(v):
        v = v / 255.0
        return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4

    return (ch(c[0]), ch(c[1]), ch(c[2]), 1.0)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def principled(name, color, rough=0.5, coat=0.0, sheen=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = lin(color)
    b.inputs["Roughness"].default_value = rough
    if coat and "Coat Weight" in b.inputs:
        b.inputs["Coat Weight"].default_value = coat
    if sheen and "Sheen Weight" in b.inputs:
        b.inputs["Sheen Weight"].default_value = sheen
    return m


def grain_material(name, color, tone, scale=2.4, strength=0.16, marble=False):
    """Nesne koordinatlı damar (kopyalar aynı desen → dikişsiz)."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value = 0.38 if marble else 0.55
    if "Coat Weight" in b.inputs:
        b.inputs["Coat Weight"].default_value = 0.35 if marble else 0.15
    tc = nt.nodes.new("ShaderNodeTexCoord")
    if marble:
        tex = nt.nodes.new("ShaderNodeTexNoise")
        tex.inputs["Scale"].default_value = scale
        tex.inputs["Detail"].default_value = 8
        tex.inputs["Distortion"].default_value = 4.5
        nt.links.new(tc.outputs["Object"], tex.inputs["Vector"])
        src = tex.outputs["Fac"]
    else:
        tex = nt.nodes.new("ShaderNodeTexWave")
        tex.wave_type = "BANDS"
        tex.bands_direction = "X"
        tex.inputs["Scale"].default_value = scale
        tex.inputs["Distortion"].default_value = 7
        tex.inputs["Detail"].default_value = 3
        tex.inputs["Detail Scale"].default_value = 1.4
        nt.links.new(tc.outputs["Object"], tex.inputs["Vector"])
        src = tex.outputs["Fac"]
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    c0 = [v * tone for v in lin(color)[:3]] + [1]
    c1 = [v * tone * (1 - strength) for v in lin(color)[:3]] + [1]
    ramp.color_ramp.elements[0].color = c0
    ramp.color_ramp.elements[1].color = c1
    if marble:
        ramp.color_ramp.elements[0].position = 0.45
        ramp.color_ramp.elements[1].position = 0.62
    nt.links.new(src, ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], b.inputs["Base Color"])
    return m


def emission(name, color, strength=1.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    e = nt.nodes.new("ShaderNodeEmission")
    e.inputs["Color"].default_value = lin(color)
    e.inputs["Strength"].default_value = strength
    nt.links.new(e.outputs[0], out.inputs["Surface"])
    return m


def link(o, m):
    o.data.materials.clear()
    o.data.materials.append(m)
    for p in o.data.polygons:
        p.use_smooth = True
    return o


def rbox(center, size, m, bevel=0.03, rot_z=0.0):
    bpy.ops.mesh.primitive_cube_add(location=center, rotation=(0, 0, rot_z))
    o = bpy.context.active_object
    o.scale = (size[0] / 2, size[1] / 2, size[2] / 2)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0:
        md = o.modifiers.new("bev", "BEVEL")
        md.width = bevel
        md.segments = 4
        md.limit_method = "NONE"
    return link(o, m)


def disc(center, r, depth, m, verts=40, axis="Z", scale=(1, 1)):
    rot = (0, 0, 0) if axis == "Z" else (math.pi / 2, 0, 0)
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=depth, location=center, rotation=rot)
    o = bpy.context.active_object
    o.scale = (scale[0], scale[1] if axis == "Z" else 1, 1 if axis == "Z" else scale[1])
    md = o.modifiers.new("bev", "BEVEL")
    md.width = min(depth * 0.45, r * 0.3)
    md.segments = 4
    return link(o, m)


def world(strength=0.7, color=(255, 252, 248)):
    sc = bpy.context.scene
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = lin(color)
    w.node_tree.nodes["Background"].inputs[1].default_value = strength


def sun(direction, strength=2.2, angle=8.0):
    s = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    s.data.energy = strength
    s.data.angle = math.radians(angle)
    s.rotation_euler = Vector(direction).normalized().to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(s)


def area(loc, target, energy, size):
    a = bpy.data.objects.new("area", bpy.data.lights.new("area", "AREA"))
    a.data.energy = energy
    a.data.size = size
    a.location = loc
    a.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(a)


def render(out_dir, name, center, width, height, px, view="top", transparent=False, samples=96):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = samples
    sc.cycles.device = "CPU"
    try:
        sc.cycles.use_denoising = True
    except Exception:
        pass
    sc.render.resolution_x = px[0]
    sc.render.resolution_y = px[1]
    sc.render.film_transparent = transparent
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = max(width, height)
    cam.data.sensor_fit = "AUTO"
    c = Vector(center)
    if view == "top":
        cam.location = c + Vector((0, 0, 20))
        cam.rotation_euler = (0, 0, 0)
    else:  # önden: kamera −Y'de, +Y'ye bakar; görüntü x → sağ, z → yukarı
        cam.location = c + Vector((0, -20, 0))
        cam.rotation_euler = (math.pi / 2, 0, 0)
    cam.data.clip_end = 100
    sc.collection.objects.link(cam)
    sc.camera = cam
    sc.render.filepath = os.path.join(out_dir, name + ".png")
    bpy.ops.render.render(write_still=True)
    print("DOKU", sc.render.filepath)


def tiled(fn, period_x, period_y):
    """fn(ox, oy): bir karo çizer; 3×3 kopya (kenarlar ve gölgeler dikişsiz)."""
    for ix in (-1, 0, 1):
        for iy in (-1, 0, 1):
            fn(ix * period_x, iy * period_y)


# Zemin: tahta ------------------------------------------------------------------------------------------------


def floor_wood(out):
    reset()
    T = 8.0
    base = principled("oluk", (120, 92, 72), rough=0.9)
    rbox((T / 2, T / 2, -0.12), (T * 3, T * 3, 0.1), base, bevel=0)
    tones = [1.0, 0.94, 1.04, 0.9, 0.98, 1.06, 0.92, 1.02]
    mats = [grain_material(f"tahta{i}", (244, 232, 218), t, scale=1.6 + (i % 3) * 0.4) for i, t in enumerate(tones)]
    offsets = [0, 2, 1, 3, 0.5, 2.5, 1.5, 3.5]
    L, Wd, gap = 4.0, 1.0, 0.045

    def draw(ox, oy):
        for r in range(8):
            y = oy + r * Wd + Wd / 2
            for k in range(-1, 3):
                x0 = ox + offsets[r] + k * L
                if x0 < ox or x0 >= ox + T:  # her tahta tek kopyada (üst üste binen kopya siyah çıkar)
                    continue
                pid = (r * 2 + (k % 2)) % len(mats)
                rbox((x0 + L / 2, y, 0), (L - gap, Wd - gap, 0.14), mats[pid], bevel=0.035)

    tiled(draw, T, T)
    world(0.5)
    sun((0.25, 0.35, -1), 1.7, 10)
    render(out, "floor_wood", (T / 2, T / 2, 0), T, T, (1024, 1024))


# Zemin: mermer karo --------------------------------------------------------------------------------------------


def floor_tile(out):
    reset()
    T = 8.0
    base = principled("derz", (205, 200, 205), rough=0.8)
    rbox((T / 2, T / 2, -0.12), (T * 3, T * 3, 0.1), base, bevel=0)
    mats = [
        grain_material("mermer0", (250, 248, 250), 1.0, scale=0.9, strength=0.12, marble=True),
        grain_material("mermer1", (244, 242, 246), 1.0, scale=1.1, strength=0.1, marble=True),
    ]
    S, gap = 2.0, 0.06

    def draw(ox, oy):
        for i in range(4):
            for j in range(4):
                tid = (i + j) % 2
                rot = ((i * 3 + j * 5) % 4) * math.pi / 2
                rbox(
                    (ox + i * S + S / 2, oy + j * S + S / 2, 0),
                    (S - gap, S - gap, 0.12),
                    mats[tid],
                    bevel=0.04,
                    rot_z=rot,
                )

    tiled(draw, T, T)
    world(0.8)
    sun((0.2, 0.3, -1), 2.2, 10)
    render(out, "floor_tile", (T / 2, T / 2, 0), T, T, (1024, 1024))


# Duvar kâğıdı: çizgili, pati ve çiçek motifli (önden) ------------------------------------------------------


def paw_print(x, z, s, m):
    disc((x, -0.03, z - 0.08 * s), 0.2 * s, 0.03, m, axis="Y", scale=(1.15, 0.95))
    for dx, dz in ((-0.2, 0.14), (-0.07, 0.25), (0.07, 0.25), (0.2, 0.14)):
        disc((x + dx * s, -0.03, z + dz * s), 0.075 * s, 0.03, m, axis="Y", verts=24)


def flower(x, z, s, petal, middle):
    for i in range(5):
        a = i * 2 * math.pi / 5 + math.pi / 2
        disc((x + math.cos(a) * 0.11 * s, -0.03, z + math.sin(a) * 0.11 * s), 0.085 * s, 0.03, petal, axis="Y", verts=24)
    disc((x, -0.045, z), 0.06 * s, 0.035, middle, axis="Y", verts=24)


def wallpaper(out):
    reset()
    T = 6.0
    paper = principled("kagit", (255, 255, 255), rough=0.75)
    stripe = principled("serit", (243, 241, 244), rough=0.7)
    motif = principled("motif", (226, 222, 230), rough=0.6)
    middle = principled("orta", (236, 232, 238), rough=0.5)
    rbox((T / 2, 0.05, T / 2), (T * 3, 0.1, T * 3), paper, bevel=0)

    def draw(ox, oz):
        for i in range(4):  # 1.5 stud aralık, 0.7 genişlik şerit
            x = ox + i * 1.5 + 0.75
            rbox((x, -0.005, oz + T / 2), (0.7, 0.02, T), stripe, bevel=0.004)
            # şerit kenarında ince çizgi
            for e in (-0.38, 0.38):
                rbox((x + e, -0.008, oz + T / 2), (0.035, 0.02, T), motif, bevel=0)
        for i in range(4):
            for j in range(3):
                x = ox + i * 1.5 + 0.75
                z = oz + j * 2.0 + (1.0 if i % 2 else 0.0) + 0.5
                if (i + j) % 2 == 0:
                    paw_print(x, z, 0.9, motif)
                else:
                    flower(x, z, 0.9, motif, middle)

    for ix in (-1, 0, 1):
        for iz in (-1, 0, 1):
            draw(ix * T, iz * T)
    world(0.85)
    sun((0.2, 1, -0.35), 1.6, 12)
    render(out, "wallpaper", (T / 2, 0, T / 2), T, T, (1024, 1024), view="front")


# Lambri: çerçeveli yükseltilmiş pano (önden) --------------------------------------------------------------


def wainscot(out):
    reset()
    Wt, H = 4.0, 4.4
    wood = principled("lambri", (255, 255, 255), rough=0.45, coat=0.2)
    rbox((Wt / 2, 0.1, H / 2), (Wt * 3, 0.2, H * 3), wood, bevel=0)

    def draw(ox, _):
        # çerçeveli pano: dört çıta (yükseltilmiş, yuvarlak) ve ortada kenarları eğimli göbek
        x0, x1, z0, z1 = ox + 0.3, ox + Wt - 0.3, 0.9, H - 0.35
        cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
        w, h = x1 - x0, z1 - z0
        t = 0.2
        for (px, pz, sx, sz) in (
            (cx, z1 - t / 2, w - 2 * t - 0.01, t),  # yatay çıtalar dikeylerin arasında (kesişme siyah çıkar)
            (cx, z0 + t / 2, w - 2 * t - 0.01, t),
            (x0 + t / 2, cz, t, h),
            (x1 - t / 2, cz, t, h),
        ):
            rbox((px, -0.08, pz), (sx, 0.2, sz), wood, bevel=0.07)
        g = rbox((cx, 0.0, cz), (w - 2 * t - 0.3, 0.3, h - 2 * t - 0.3), wood, bevel=0.13)
        g.modifiers["bev"].segments = 5

    for ix in (-1, 0, 1):
        draw(ix * Wt, 0)
    world(0.45)
    sun((0.35, 1, -0.75), 2.0, 6)
    render(out, "wainscot", (Wt / 2, 0, H / 2), Wt, H, (512, 564), view="front")


# Tavan: dil-oluk tahta ----------------------------------------------------------------------------------------


def ceiling(out):
    reset()
    T = 6.0
    base = principled("tavanoluk", (200, 196, 200), rough=0.9)
    rbox((T / 2, T / 2, -0.12), (T * 3, T * 3, 0.1), base, bevel=0)
    wood = grain_material("tavan", (255, 252, 248), 1.0, scale=1.2, strength=0.05)

    def draw(ox, oy):
        for r in range(10):
            rbox((ox + T / 2, oy + r * 0.6 + 0.3, 0), (T + 0.01, 0.56, 0.12), wood, bevel=0.03)

    tiled(draw, T, T)
    world(0.9)
    sun((0.1, 0.4, -1), 1.6, 12)
    render(out, "ceiling", (T / 2, T / 2, 0), T, T, (1024, 1024))


# Sahte cam pencere: kemerli çerçeve, kayıtlar, içten aydınlık buzlu cam ------------------------------------


def arch_points(w, h, n=48, inset=0.0):
    """Kemerli pencere dış hattı (x, z): alt köşeler kare, üst yarım daire. Taban z = 0."""
    r = w / 2 - inset
    zs = h - w / 2  # yarım dairenin merkezi
    pts = [(-r, inset), (r, inset), (r, zs)]
    for i in range(1, n):
        a = math.pi * i / n
        pts.append((math.cos(a) * r, zs + math.sin(a) * r))
    pts.append((-r, zs))
    return pts


def extrude_outline(outer, inner, y0, depth, m, name, bevel=0.05):
    """Önden bakan halka (dış − iç), −Y yüzü önde."""
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    vo = [bm.verts.new((x, y0, z)) for x, z in outer]
    vi = [bm.verts.new((x, y0, z)) for x, z in inner] if inner else None
    if vi:
        n = len(vo)
        assert len(vi) == n
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((vo[i], vo[j], vi[j], vi[i]))
    else:
        bm.faces.new(vo)
    faces = list(bm.faces)
    ext = bmesh.ops.extrude_face_region(bm, geom=faces)
    for v in ext["geom"]:
        if isinstance(v, bmesh.types.BMVert):
            v.co.y += depth
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    if bevel > 0:
        md = o.modifiers.new("bev", "BEVEL")
        md.width = bevel
        md.segments = 5
        md.limit_method = "ANGLE"
    return link(o, m)


def glass_material():
    """Buzlu cam: yukarıdan gökyüzü mavisi → alta sıcak krem, ortada parlama, çapraz yansıma çizgileri."""
    m = bpy.data.materials.new("cam")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Strength"].default_value = 1.0
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Object"], sep.inputs["Vector"])
    # dikey geçiş (z 0..8.75)
    mz = nt.nodes.new("ShaderNodeMapRange")
    mz.inputs["From Min"].default_value = 0.2
    mz.inputs["From Max"].default_value = 8.4
    nt.links.new(sep.outputs["Z"], mz.inputs["Value"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    els = ramp.color_ramp.elements
    els[0].position, els[0].color = 0.0, lin((255, 240, 226))
    els[1].position, els[1].color = 1.0, lin((168, 212, 250))
    mid = els.new(0.55)
    mid.color = lin((222, 238, 252))
    nt.links.new(mz.outputs["Result"], ramp.inputs["Fac"])
    # çapraz parlama çizgileri: (x + z) boyunca bantlar
    add = nt.nodes.new("ShaderNodeMath")
    add.operation = "ADD"
    nt.links.new(sep.outputs["X"], add.inputs[0])
    mulz = nt.nodes.new("ShaderNodeMath")
    mulz.operation = "MULTIPLY"
    mulz.inputs[1].default_value = 0.8
    nt.links.new(sep.outputs["Z"], mulz.inputs[0])
    nt.links.new(mulz.outputs[0], add.inputs[1])
    streak = nt.nodes.new("ShaderNodeValToRGB")
    se = streak.color_ramp.elements
    se[0].position, se[0].color = 0.0, (0, 0, 0, 1)
    se[1].position, se[1].color = 1.0, (0, 0, 0, 1)
    for p0, p1, v in ((0.33, 0.43, 0.55), (0.49, 0.53, 0.4), (0.7, 0.74, 0.22)):
        a = streak.color_ramp.elements.new(p0)
        a.color = (0, 0, 0, 1)
        b = streak.color_ramp.elements.new((p0 + p1) / 2)
        b.color = (v, v, v, 1)
        c = streak.color_ramp.elements.new(p1)
        c.color = (0, 0, 0, 1)
    mr = nt.nodes.new("ShaderNodeMapRange")
    mr.inputs["From Min"].default_value = -4.0
    mr.inputs["From Max"].default_value = 10.0
    nt.links.new(add.outputs[0], mr.inputs["Value"])
    nt.links.new(mr.outputs["Result"], streak.inputs["Fac"])
    # buzlu doku: hafif gürültü
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 3.0
    noise.inputs["Detail"].default_value = 6
    nt.links.new(tc.outputs["Object"], noise.inputs["Vector"])
    frost = nt.nodes.new("ShaderNodeMixRGB")
    frost.blend_type = "OVERLAY"
    frost.inputs["Fac"].default_value = 0.12
    nt.links.new(ramp.outputs["Color"], frost.inputs[1])
    nt.links.new(noise.outputs["Color"], frost.inputs[2])
    screen = nt.nodes.new("ShaderNodeMixRGB")
    screen.blend_type = "SCREEN"
    screen.inputs["Fac"].default_value = 1.0
    nt.links.new(frost.outputs["Color"], screen.inputs[1])
    nt.links.new(streak.outputs["Color"], screen.inputs[2])
    nt.links.new(screen.outputs["Color"], em.inputs["Color"])
    nt.links.new(em.outputs[0], out.inputs["Surface"])
    return m


def bar(p0, p1, width, y, depth, m):
    """İki nokta (x, z) arasında önden bakan yuvarlak kenarlı çıta."""
    (x0, z0), (x1, z1) = p0, p1
    L = math.hypot(x1 - x0, z1 - z0)
    o = rbox(((x0 + x1) / 2, y, (z0 + z1) / 2), (L, depth, width), m, bevel=min(width, depth) * 0.3)
    o.rotation_euler = (0, -math.atan2(z1 - z0, x1 - x0), 0)
    return o


def window(out):
    reset()
    W, H = 7.0, 8.75
    frame = principled("cerceve", (252, 249, 246), rough=0.35, coat=0.35)
    outer = arch_points(W, H)
    inner = arch_points(W, H, inset=0.42)
    extrude_outline(outer, inner, -0.4, 0.4, frame, "kasa", bevel=0.12)
    # iç pervaz (kasadan içeri bir kademe)
    inner2 = arch_points(W, H, inset=0.56)
    extrude_outline(inner, inner2, -0.24, 0.24, frame, "pervaz", bevel=0.05)
    # cam
    glass = glass_material()
    extrude_outline(arch_points(W, H, inset=0.5), None, 0.0, 0.05, glass, "cam", bevel=0)
    # kayıtlar: dikey orta (kemerin tepesine kadar), kemer başlangıcında ve altta yatay, kemerde ışınsal
    r = W / 2 - 0.5
    zs = H - W / 2
    bar((0, 0.45), (0, H - 0.45), 0.17, -0.12, 0.2, frame)
    bar((-r - 0.05, zs), (r + 0.05, zs), 0.17, -0.13, 0.22, frame)
    bar((-r - 0.05, zs * 0.5), (r + 0.05, zs * 0.5), 0.15, -0.125, 0.21, frame)
    for a in (math.pi / 6, math.pi * 5 / 6):
        bar((0, zs), (math.cos(a) * (r + 0.05), zs + math.sin(a) * (r + 0.05)), 0.14, -0.11, 0.19, frame)
    # ışık: soldan yukarıdan yumuşak (kasada gölge ve AO), önden hafif dolgu
    world(0.32)
    area((-5, -8, 11), (0, 0, 4), 1500, 7)
    area((5, -7, 3), (0, 0, 4), 260, 6)
    render(out, "window", (0, 0, H / 2), W + 0.2, H + 0.25, (512, 640), view="front", transparent=True, samples=160)


# Perde: kıvrımlı kumaş, bağlı bel (önden, saydam) -----------------------------------------------------------


def curtain(out, mirror=False):
    reset()
    Wd, H = 2.4, 9.6
    nu, nv = 90, 160
    me = bpy.data.meshes.new("perde")
    bm = bmesh.new()
    grid = []
    for j in range(nv + 1):
        v = j / nv  # 0 alt, 1 üst
        # genişlik profili: üstte tam, bağda (v=0.38) dar, altta açılır
        tie = 0.38
        if v >= tie:
            k = (v - tie) / (1 - tie)
            width = 0.42 + 0.58 * (k ** 0.8)
        else:
            k = (tie - v) / tie
            width = 0.42 + 0.33 * (k ** 0.7)
        amp = 0.2 + 0.12 * (1 - abs(v - tie))
        row = []
        for i in range(nu + 1):
            u = i / nu
            x = (u - 0.0) * Wd * width
            # duvar tarafı sabit (u=0), serbest kenar içe toplanır
            y = -math.sin(u * math.pi * 5 + v * 1.1) * amp * (0.45 + 0.55 * u)
            z = v * H
            row.append(bm.verts.new((x, y, z)))
        grid.append(row)
    for j in range(nv):
        for i in range(nu):
            bm.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("perde", me)
    bpy.context.collection.objects.link(o)
    sol = o.modifiers.new("kalinlik", "SOLIDIFY")
    sol.thickness = 0.05
    sub = o.modifiers.new("yumusat", "SUBSURF")
    sub.levels = 1
    fabric = principled("kumas", (255, 255, 255), rough=0.8, sheen=0.6)
    link(o, fabric)
    # bağ: bel hizasında kurdele
    tie_z = 0.38 * H
    band = principled("bag", (236, 232, 240), rough=0.5, coat=0.2)
    rbox((Wd * 0.21, -0.28, tie_z), (Wd * 0.5, 0.18, 0.28), band, bevel=0.08)
    disc((Wd * 0.44, -0.4, tie_z), 0.2, 0.14, band, axis="Y")
    if mirror:
        for ob in bpy.context.scene.objects:
            ob.scale.x *= -1
            ob.location.x *= -1
    world(0.35)
    area((-9 if not mirror else 9, -4, 8), (0, 0, 4.5), 1300, 5)
    area((4 if not mirror else -4, -7, 3), (0, 0, 4), 220, 6)
    cx = Wd / 2 * (-1 if mirror else 1)
    render(out, "curtain_r" if mirror else "curtain_l", (cx, 0, H / 2), Wd, H, (256, 1024), view="front",
           transparent=True, samples=96)


# Işık huzmesi: yumuşak kenarlı, hafif çizgili (Beam dokusu; U boyuna, V enine) --------------------------------


def lightray(out):
    w, h = 256, 128
    x = np.linspace(0, 1, w)[None, :]
    y = np.linspace(-1, 1, h)[:, None]
    edge = np.clip(1 - np.abs(y) ** 2.2, 0, 1)
    along = np.clip(1 - x, 0, 1) ** 0.7
    rng = np.random.default_rng(7)
    streaks = np.ones((h, 1))
    for _ in range(9):
        c = rng.uniform(-0.8, 0.8)
        s = rng.uniform(0.03, 0.09)
        streaks += rng.uniform(0.2, 0.5) * np.exp(-((y - c) ** 2) / (2 * s * s))
    alpha = np.clip(edge * along * streaks / streaks.max() * 1.1, 0, 1)
    img = bpy.data.images.new("lightray", w, h, alpha=True)
    px = np.zeros((h, w, 4), dtype=np.float32)
    px[..., 0:3] = 1.0
    px[..., 3] = alpha
    img.pixels = px.ravel()
    img.filepath_raw = os.path.join(out, "lightray.png")
    img.file_format = "PNG"
    img.save()
    print("DOKU", img.filepath_raw)


JOBS = {
    "floor_wood": floor_wood,
    "floor_tile": floor_tile,
    "wallpaper": wallpaper,
    "wainscot": wainscot,
    "ceiling": ceiling,
    "window": window,
    "curtain_l": lambda o: curtain(o, False),
    "curtain_r": lambda o: curtain(o, True),
    "lightray": lightray,
}

if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out_dir = os.path.abspath(argv[0] if argv else "build/interior")
    os.makedirs(out_dir, exist_ok=True)
    names = argv[1:] or list(JOBS)
    for n in names:
        JOBS[n](out_dir)
