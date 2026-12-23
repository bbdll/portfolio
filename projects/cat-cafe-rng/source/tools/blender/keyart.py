"""Tanıtım görselleri (Blender Cycles, ekransız): oyun ikonu, thumbnail'ler, game pass ve ürün görselleri.
Roblox'taki popüler oyunların thumbnail tarzı: ortada büyük sevimli karakterler, arkada ışık patlaması, parıltılar,
3B yuvarlak başlık yazısı ("CAT CAFÉ RNG"), anime dış çizgi. Karakterler oyunun kendi Blender modelleri: kediler
(cats.py), yaratıklar (creatures.py), eşyalar (decor.py), ikon nesneleri (icons.py).

  /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python tools/blender/keyart.py -- OUT_DIR [sahne ...] [--preview]
Sahneler: icon, icon_title, thumb_main, thumb_rarity, thumb_hatch, thumb_cafe, pass_<id>, product_<id>. --preview düşük
çözünürlük (hızlı deneme).
Son parlama (bloom) ve boyutlandırma: tools/keyart_post.py.
"""
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import accessories as A  # noqa: E402
import cats as K  # noqa: E402
import creatures as CR  # noqa: E402
import decor as D  # noqa: E402
import icons as I  # noqa: E402

PI = math.pi
FONT = "/System/Library/Fonts/Supplemental/Arial Rounded Bold.ttf"
TITLE = "CAT CAFÉ RNG"
PREVIEW = False
GLOW_KEYS = {"foxfire", "flame", "flameHot", "flameCore", "halo", "glow", "star", "neon", "sun", "ray", "bolt", "lava",
             "sparkle", "wisp", "auroraA", "auroraB", "auroraC", "moon", "orb", "shine"}

# ── temel ─────────────────────────────────────────────────────────────────────────────────────────────


def lin(c):
    return K.lin(c)


_m = {}


def mat_color(c, rough=0.35, emit=0.0, coat=0.5, alpha=1.0):
    key = (tuple(int(x) for x in c[:3]), rough, emit, coat, alpha)
    if key in _m:
        return _m[key]
    m = bpy.data.materials.new("m%d" % len(_m))
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    col = lin(c)
    b.inputs["Base Color"].default_value = col
    b.inputs["Roughness"].default_value = rough
    if "Coat Weight" in b.inputs:
        b.inputs["Coat Weight"].default_value = coat
    if emit > 0:
        b.inputs["Emission Color"].default_value = col
        b.inputs["Emission Strength"].default_value = emit
    if alpha < 1:
        b.inputs["Alpha"].default_value = alpha
    _m[key] = m
    return m


def emission_mat(c, strength=1.0, alpha=None):
    """Işıktan etkilenmeyen düz renk (arka plan, parıltı). alpha: (merkez, kenar) saydamlık için küresel geçiş."""
    key = ("E", tuple(c), strength, alpha)
    if key in _m:
        return _m[key]
    m = bpy.data.materials.new("e%d" % len(_m))
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = lin(c)
    em.inputs["Strength"].default_value = strength
    if alpha is None:
        nt.links.new(em.outputs[0], out.inputs["Surface"])
    else:
        tc = nt.nodes.new("ShaderNodeTexCoord")
        grad = nt.nodes.new("ShaderNodeTexGradient")
        grad.gradient_type = "SPHERICAL"
        ramp = nt.nodes.new("ShaderNodeValToRGB")
        ramp.color_ramp.elements[0].position = 0.0
        ramp.color_ramp.elements[0].color = (0, 0, 0, 1)
        ramp.color_ramp.elements[1].position = 1.0
        ramp.color_ramp.elements[1].color = (alpha, alpha, alpha, 1)
        tr = nt.nodes.new("ShaderNodeBsdfTransparent")
        mix = nt.nodes.new("ShaderNodeMixShader")
        nt.links.new(tc.outputs["Object"], grad.inputs["Vector"])
        nt.links.new(grad.outputs["Fac"], ramp.inputs["Fac"])
        nt.links.new(ramp.outputs["Color"], mix.inputs["Fac"])
        nt.links.new(tr.outputs[0], mix.inputs[1])
        nt.links.new(em.outputs[0], mix.inputs[2])
        nt.links.new(mix.outputs[0], out.inputs["Surface"])
    _m[key] = m
    return m


def outline_mat(c=(92, 58, 82)):
    key = ("O", tuple(c))
    if key in _m:
        return _m[key]
    m = bpy.data.materials.new("outline%d" % len(_m))
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    mix = nt.nodes.new("ShaderNodeMixShader")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = lin(c)
    tr = nt.nodes.new("ShaderNodeBsdfTransparent")
    nt.links.new(geo.outputs["Backfacing"], mix.inputs["Fac"])
    nt.links.new(em.outputs[0], mix.inputs[1])
    nt.links.new(tr.outputs[0], mix.inputs[2])
    nt.links.new(mix.outputs[0], out.inputs["Surface"])
    _m[key] = m
    return m


def setmat(o, m):
    if o.type != "MESH":
        return o
    o.data.materials.clear()
    o.data.materials.append(m)
    return o


def hull(o, width=0.04, color=(92, 58, 82)):
    """Anime dış çizgi: ters kabuk, yalnızca kameraya görünür."""
    h = CR.outline(o, width)
    setmat(h, outline_mat(color))
    for attr in ("visible_diffuse", "visible_glossy", "visible_shadow", "visible_transmission", "visible_volume_scatter"):
        setattr(h, attr, False)
    return h


def new_objects(fn, *args, **kw):
    before = set(bpy.context.scene.objects)
    fn(*args, **kw)
    return [o for o in bpy.context.scene.objects if o not in before]


def bake(objs):
    """Değiştiricileri uygula, dönüşümü yerleştir (gruplamadan önce)."""
    for o in objs:
        if o.type != "MESH":
            continue
        bpy.ops.object.select_all(action="DESELECT")
        bpy.context.view_layer.objects.active = o
        o.select_set(True)
        for md in list(o.modifiers):
            try:
                bpy.ops.object.modifier_apply(modifier=md.name)
            except Exception:
                pass
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)


def group(objs, loc=(0, 0, 0), yaw=0.0, scale=1.0, tilt=(0.0, 0.0)):
    e = bpy.data.objects.new("grp", None)
    bpy.context.scene.collection.objects.link(e)
    for o in objs:
        if o.parent is None:
            o.parent = e
    e.location = loc
    e.rotation_euler = (math.radians(tilt[0]), math.radians(tilt[1]), math.radians(yaw))
    e.scale = (scale, scale, scale)
    return e


def bounds(objs):
    bpy.context.view_layer.update()
    lo = Vector((1e9, 1e9, 1e9))
    hi = -lo
    for o in objs:
        if o.type != "MESH":
            continue
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            lo = Vector((min(lo[i], w[i]) for i in range(3)))
            hi = Vector((max(hi[i], w[i]) for i in range(3)))
    return lo, hi


def fit(objs, height):
    """Nesneleri tabanı z = 0, ortası x = y = 0 ve boyu `height` olacak şekilde gruplar (oranlı)."""
    lo, hi = bounds(objs)
    s = height / max(hi.z - lo.z, 1e-3)
    e = bpy.data.objects.new("fit", None)
    bpy.context.scene.collection.objects.link(e)
    for o in objs:
        if o.parent is None:
            o.parent = e
    e.location = (-(lo.x + hi.x) / 2 * s, -(lo.y + hi.y) / 2 * s, -lo.z * s)
    e.scale = (s, s, s)
    return e


# ── karakterler ve eşyalar ────────────────────────────────────────────────────────────────────────────
_catkit = {}
EXTRA_POSES = {
    # oturup sağ patiyi kaldırır (selam / sevinç), gözler açık
    "cheer": dict(K.POSES["sit"], fr=128, headPitch=-16, headRoll=10),
    "cheer2": dict(K.POSES["sit"], fl=128, fr=128, headPitch=-12, headRoll=-6),
    "look": dict(K.POSES["sit"], headPitch=-8, headRoll=-12),
}


def cat_kit():
    if _catkit:
        return _catkit["meshes"], _catkit["anchors"]
    names = ["cat_torso", "cat_head", "cat_leg_front", "cat_leg_hind", "cat_ear_normal", "cat_tail_seg", "cat_tail_tip",
             "cat_ear_normal_inner"]
    names += [n + "_hull" for n in names if n in K.PARTS]
    for b in K.BREEDS.values():
        names += [s for s, _ in b["shells"]]
    names = sorted(set(names))
    raw = {}
    for n in names:
        sdf, lo, hi, res, _ = K.spec(n)
        raw[n] = K.surface_nets(sdf, lo, hi, res)
    counts = {n: len(raw[n][1]) for n in raw}
    for base in K.PARTS:
        if base not in counts:
            sdf, lo, hi, res, _ = K.spec(base)
            counts[base] = len(K.surface_nets(sdf, lo, hi, res)[1])
    meshes = {n: K.build_mesh(n, counts, raw) for n in names}
    _catkit["meshes"] = meshes
    _catkit["anchors"] = K.face_anchors()
    return meshes, _catkit["anchors"]


def accessory(style, origin, main=(240, 120, 160), scale=1.0, tilt=0.0):
    """accessories.py stili, takma noktası `origin` (kedi yerel uzayı, önü +y). main: eşyanın kendi rengi."""
    P = A.Parts()
    A.STYLES[style][0](P)
    light = tuple(min(255, int(c * 0.6 + 255 * 0.4)) for c in main)
    dark = tuple(int(c * 0.72) for c in main)
    tones = {"main": main, "mainLight": light, "mainDark": dark, "mainGlass": light}
    objs = []
    for key, lst in P.d.items():
        for o in lst:
            bake([o])
            c = tones.get(key) or A.PALETTE.get(key, (230, 220, 235))
            if key in ("star", "flame", "flameCore", "halo"):
                setmat(o, mat_color(c, rough=0.3, emit=2.0))
            elif key in ("glass",):
                setmat(o, mat_color(c, rough=0.05, alpha=0.35))
            else:
                setmat(o, mat_color(c, rough=0.3, coat=0.8))
            objs.append(o)
            if max(o.dimensions) > 0.25:
                objs.append(hull(o, 0.025))
    e = bpy.data.objects.new("acc", None)
    bpy.context.scene.collection.objects.link(e)
    for o in objs:
        o.parent = e
    e.location = origin
    e.rotation_euler = (math.radians(tilt), 0, 0)
    e.scale = (scale, scale, scale)
    return e, objs


def cat(breed="tabby", pose="sit", loc=(0, 0, 0), yaw=180.0, scale=1.0, head_yaw=0.0, acc=(), no_torso_stripes=False):
    """Oyunun Blender kedisi (yüzü +y); yaw 180 → kameraya (−y) bakar. acc: [(stil, renk), ...]."""
    meshes, anchors = cat_kit()
    P = dict(EXTRA_POSES.get(pose) or K.POSES[pose]) if isinstance(pose, str) else dict(pose)
    if head_yaw:
        P["headYaw"] = P.get("headYaw", 0) + head_yaw
    objs = new_objects(K.assemble, meshes, anchors, P, breed)
    if no_torso_stripes:  # yakın plan: gövde çizgileri göbekte leke gibi görünmesin
        for o in [o for o in objs if o.name.startswith("cat_torso_stripes")]:
            objs.remove(o)
            bpy.data.objects.remove(o, do_unlink=True)
    # göğüs/göbek kabukları çizgilerin üstünde kalsın (yakın planda z-fighting lekesi olmasın)
    for o in objs:
        if o.type == "MESH" and any(o.name.startswith(n) for n in ("cat_torso_belly", "cat_torso_bib", "cat_head_muzzle")) \
                and "hull" not in o.name:
            bm = bmesh.new()
            bm.from_mesh(o.data)
            bm.normal_update()
            push = 0.012 if o.name.startswith("cat_head") else 0.04
            for v in bm.verts:
                v.co += v.normal * push
            bm.to_mesh(o.data)
            bm.free()
    if acc:
        heads = [o for o in objs if o.type == "MESH" and o.name.startswith("cat_head") and "hull" not in o.name]
        lo, hi = bounds(heads)
        c = (lo + hi) / 2
        k = (hi.x - lo.x) / 2.0  # kafa genişliği / vekil kafa (2.0)
        for item in acc:
            style, color = item[0], item[1]
            mult = item[2] if len(item) > 2 else 1.0
            slot = A.STYLES[style][1]
            if slot == "head":
                origin = (c.x, c.y, hi.z - 0.08 * k * mult)
            elif slot == "neck":
                origin = (c.x, c.y - 0.05 * k, lo.z + 0.3 * k)
            elif slot == "face":
                origin = (c.x, c.y + 0.741 * k, c.z - 0.024 * k)
            else:  # back
                origin = (c.x, c.y - 1.1 * k, c.z - 1.3 * k)
            e, aobjs = accessory(style, origin, color, k * mult)
            objs += [e] + aobjs
    return group(objs, loc, yaw, scale), objs


def head_top(objs):
    heads = [o for o in objs if o.name.startswith("cat_head") and "hull" not in o.name]
    lo, hi = bounds(heads)
    return Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, hi.z)), hi.x - lo.x


FOLLOW_BONE = {"earL": "head", "earR": "head"}


def pose_parts(R, J, pose):
    """Yaratığa poz: kemik başına (x, y, z) derece dönüş, eklemi etrafında (yaratık uzayı: önü +y, yukarısı +z).
    Kulaklar kafayla döner. Örn. {"head": (8, 12, 0), "legFR": (125, -15, 0)} kafa eğik, sağ pati havada."""
    for (bone, _key), lst in R.parts.items():
        b = bone if bone in pose else FOLLOW_BONE.get(bone)
        if b not in pose or b not in J:
            continue
        rx, ry, rz = pose[b]
        piv = Vector(J[b])
        M = Matrix.Translation(piv) @ Euler((math.radians(rx), math.radians(ry), math.radians(rz))).to_matrix().to_4x4() \
            @ Matrix.Translation(-piv)
        for o in lst:
            o.matrix_world = M @ o.matrix_world


def creature(cid, loc=(0, 0, 0), yaw=180.0, scale=1.4, pose=None):
    fn, pal, joints = CR.CREATURES[cid]
    R = CR.Rig()
    fn(R)
    J = CR.catify(R, joints, cid)
    if pose:
        pose_parts(R, J, pose)
    objs = []
    for (_bone, key), lst in R.parts.items():
        for o in lst:
            bake([o])
            c = pal.get(key) or D.PALETTE.get(key) or A.PALETTE.get(key) or (220, 210, 230)
            if key in GLOW_KEYS:
                setmat(o, mat_color(c, rough=0.3, emit=2.2 if key != "shine" else 4.0))
            elif key == "eye":
                setmat(o, mat_color(c, rough=0.12, coat=1.0))
            elif key == "glass":
                setmat(o, mat_color(c, rough=0.05, alpha=0.35))
            else:
                setmat(o, mat_color(c))
            objs.append(o)
            if key not in CR.NO_OUTLINE and max(o.dimensions) > 0.2:
                objs.append(hull(o, 0.035, pal.get("outline", (92, 58, 82))))
    if cid not in CR.CHIBI_SKIP:
        scale *= CREATURE_K
    return group(objs, loc, yaw, scale), objs


CREATURE_K = 0.72  # yaratıklar artık oyundaki kedi boyunda (catify): sahnelerdeki ölçekler eski küçük gövdeye göre


def decor_item(name, loc=(0, 0, 0), yaw=0.0, scale=1.0):
    """decor.py eşyası: önü −y (kameraya), yaw 0 kameraya bakar."""
    P = D.Parts()
    D.ITEMS[name](P)
    objs = []
    for key, lst in P.d.items():
        for o in lst:
            bake([o])
            c = D.PALETTE.get(key, (220, 210, 230))
            if key in ("glass", "glassWarm"):
                setmat(o, mat_color(c, rough=0.05, coat=0.0, alpha=0.25))
            else:
                setmat(o, mat_color(c, emit=2.0 if key in ("neon", "neonAlt", "neonWarm", "fire", "glow", "skyglow", "flameCore") else 0.0))
            objs.append(o)
            if max(o.dimensions) > 0.3 and key not in ("glass", "glassWarm", "water"):
                objs.append(hull(o, 0.045))
    return group(objs, loc, yaw, scale), objs


def icon_obj(fn_name, loc=(0, 0, 0), height=2.0, yaw=0.0, tilt=(0.0, 0.0)):
    """icons.py nesnesi (pati coin, kutu, hediye…), boyu `height`, dış çizgili."""
    I._mats.clear()
    objs = new_objects(getattr(I, fn_name))
    bake(objs)
    for o in list(objs):
        if o.type == "MESH" and max(o.dimensions) > 0.15:
            objs.append(hull(o, 0.045))
    f = fit(objs, height)
    return group([f], loc, yaw, 1.0, tilt), objs


def aura_ring(loc, radius, color, z=0.05):
    o = D.torus(radius, 0.06, (loc[0], loc[1], z))
    setmat(o, emission_mat(color, 3.0))
    return o


def pillar(loc, radius, height, color, strength=2.5, start=0.75):
    bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=radius, depth=height, location=(loc[0], loc[1], height / 2))
    o = bpy.context.active_object
    m = bpy.data.materials.new("pillar")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = lin(color)
    em.inputs["Strength"].default_value = strength
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = (start, start, start, 1)
    ramp.color_ramp.elements[1].color = (0, 0, 0, 1)
    tr = nt.nodes.new("ShaderNodeBsdfTransparent")
    mix = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(tc.outputs["Generated"], sep.inputs[0])
    nt.links.new(sep.outputs["Z"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], mix.inputs["Fac"])
    nt.links.new(tr.outputs[0], mix.inputs[1])
    nt.links.new(em.outputs[0], mix.inputs[2])
    nt.links.new(mix.outputs[0], out.inputs["Surface"])
    o.data.materials.append(m)
    for attr in ("visible_diffuse", "visible_glossy", "visible_shadow"):
        setattr(o, attr, False)
    return o


# ── sahne öğeleri ─────────────────────────────────────────────────────────────────────────────────────


def sunburst(center, radius, c1, c2, rays=24, glow=(255, 255, 255), glow_r=0.3, glow_a=0.85):
    """Kameraya bakan ışık patlaması (−y yönüne bakar) + ortada yumuşak beyaz parlama."""
    me = bpy.data.meshes.new("burst")
    bm = bmesh.new()
    ctr = bm.verts.new((0, 0, 0))
    ring = [bm.verts.new((math.cos(a) * radius, 0, math.sin(a) * radius)) for a in [i / rays * 2 * PI for i in range(rays)]]
    faces = []
    for i in range(rays):
        f = bm.faces.new((ctr, ring[(i + 1) % rays], ring[i]))
        faces.append(f)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("burst", me)
    bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(emission_mat(c1, 1.0))
    o.data.materials.append(emission_mat(c2, 1.0))
    for i, p in enumerate(o.data.polygons):
        p.material_index = i % 2
    o.location = center
    bpy.ops.mesh.primitive_circle_add(vertices=64, radius=1.0, fill_type="TRIFAN", location=(0, 0, 0))
    g = bpy.context.active_object
    g.rotation_euler = (PI / 2, 0, 0)
    g.scale = (radius * glow_r,) * 3
    g.location = (center[0], center[1] - 0.2, center[2])
    setmat(g, emission_mat(glow, 1.0, alpha=glow_a))
    for obj in (o, g):
        for attr in ("visible_diffuse", "visible_glossy", "visible_shadow"):
            setattr(obj, attr, False)
    return o


def sparkles(n, box, colors=((255, 250, 220), (255, 255, 255), (255, 210, 235)), size=(0.12, 0.35), seed=1, avoid=None):
    rnd = random.Random(seed)
    (x0, y0, z0), (x1, y1, z1) = box
    out = []
    for _ in range(n):
        p = (rnd.uniform(x0, x1), rnd.uniform(y0, y1), rnd.uniform(z0, z1))
        if avoid and all(abs(p[i] - avoid[0][i]) < avoid[1][i] for i in range(3)):
            continue
        s = rnd.uniform(*size)
        if rnd.random() < 0.8:
            o = A.flat_mesh("isilti", A.star_outline(s, s * 0.28, 4), 0.02, loc=p, rot=(0, rnd.uniform(-0.3, 0.3), 0))
        else:
            o = D.ball(s * 0.25, p, seg=10)
        bake([o])
        setmat(o, emission_mat(rnd.choice(colors), 3.0))
        out.append(o)
    return out


def cloud_floor(center, width, depth, color=(255, 236, 246), seed=2):
    rnd = random.Random(seed)
    elems = []
    for _ in range(int(width * depth / 5)):
        x = rnd.uniform(-width / 2, width / 2)
        y = rnd.uniform(-depth / 2, depth / 2)
        r = rnd.uniform(0.9, 1.8)
        elems.append(("ball", (center[0] + x, center[1] + y, center[2] - r * 0.55), r))
    o = CR.blob(elems, res=0.25)
    setmat(o, mat_color(color, rough=0.6, coat=0.2))
    return o


SHOW_TITLE = False  # kullanıcı (2026-09-29): görsellerde oyun adı yazısı olmasın


def game_title(loc, size):
    if SHOW_TITLE:
        title(TITLE, loc, size)


def text_mesh(text, size, offset=0.0, extrude=0.0, bevel=0.0):
    bpy.ops.object.text_add(location=(0, 0, 0))
    t = bpy.context.active_object
    t.data.body = text
    t.data.font = bpy.data.fonts.load(FONT, check_existing=True)
    t.data.size = size
    t.data.offset = offset
    t.data.extrude = extrude
    t.data.bevel_depth = bevel
    t.data.bevel_resolution = 3
    t.data.align_x = "CENTER"
    t.data.align_y = "CENTER"
    t.data.space_character = 0.95 + offset / size * 0.5
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = t
    t.select_set(True)
    bpy.ops.object.convert(target="MESH")
    t = bpy.context.active_object
    for p in t.data.polygons:
        p.use_smooth = True
    return t


def title(text, loc, size, top=(255, 150, 200), bottom=(255, 225, 120), outline=(92, 58, 82), yaw=0.0):
    """3B başlık: yuvarlak yazı, dikey renk geçişi, kalın mürdüm dış çizgi (yazının 2B genişletilmiş kopyası, arkada)
    ve alt gölge. Ters kabuk iç köşelerde diken yaptığı için kullanılmaz."""
    t = text_mesh(text, size, 0.0, size * 0.12, size * 0.04)
    m = bpy.data.materials.new("title")
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = lin(bottom)
    ramp.color_ramp.elements[1].color = lin(top)
    ramp.color_ramp.elements[0].position = 0.2
    ramp.color_ramp.elements[1].position = 0.8
    nt.links.new(tc.outputs["Generated"], sep.inputs[0])
    nt.links.new(sep.outputs["Y"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.25
    if "Coat Weight" in b.inputs:
        b.inputs["Coat Weight"].default_value = 1.0
    nt.links.new(ramp.outputs["Color"], b.inputs["Emission Color"])
    b.inputs["Emission Strength"].default_value = 0.35
    t.data.materials.clear()
    t.data.materials.append(m)
    ring = text_mesh(text, size, size * 0.11, size * 0.1, 0.0)
    ring.location = (0, 0, -size * 0.06)
    setmat(ring, emission_mat(outline, 1.0))
    shadow = text_mesh(text, size, size * 0.11, size * 0.1, 0.0)
    shadow.location = (size * 0.03, -size * 0.09, -size * 0.12)
    setmat(shadow, emission_mat(tuple(int(c * 0.6) for c in outline), 1.0))
    for o in (ring, shadow):
        for attr in ("visible_diffuse", "visible_glossy", "visible_shadow"):
            setattr(o, attr, False)
    return group([t, ring, shadow], loc, yaw, 1.0, (90, 0))


# ── kamera, ışık, çıktı ───────────────────────────────────────────────────────────────────────────────


def setup_render(w, h, samples=96):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    try:
        prefs = bpy.context.preferences.addons["cycles"].preferences
        prefs.compute_device_type = "METAL"
        prefs.get_devices()
        for d in prefs.devices:
            d.use = True
        sc.cycles.device = "GPU"
    except Exception:
        sc.cycles.device = "CPU"
    sc.cycles.samples = 16 if PREVIEW else samples
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 6
    sc.cycles.transparent_max_bounces = 24
    scale = 0.35 if PREVIEW else 1.0
    sc.render.resolution_x = int(w * scale)
    sc.render.resolution_y = int(h * scale)
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    sc.render.film_transparent = False
    world = bpy.data.worlds.new("w")
    sc.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = lin((250, 235, 250))
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.45


def lights(target=(0, 0, 2), key=1500, rim=(255, 190, 230), rim_power=1400):
    for name, energy, loc, color, size in (("key", key, (-9, -14, 16), (255, 246, 236), 12),
                                           ("rim", rim_power, (10, 12, 10), rim, 10),
                                           ("fill", key * 0.35, (12, -10, 4), (220, 230, 255), 12)):
        L = bpy.data.objects.new(name, bpy.data.lights.new(name, "AREA"))
        L.data.energy = energy
        L.data.size = size
        L.data.color = tuple(x / 255 for x in color)
        L.location = loc
        L.rotation_euler = (Vector(target) - L.location).to_track_quat("-Z", "Y").to_euler()
        bpy.context.scene.collection.objects.link(L)


def camera(loc, target, lens=40.0):
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.lens = lens
    cam.location = loc
    cam.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(cam)
    bpy.context.scene.camera = cam
    return cam


def render(out_dir, name):
    sc = bpy.context.scene
    sc.render.filepath = os.path.join(out_dir, name + ".png")
    bpy.ops.render.render(write_still=True)
    print("KEYART", sc.render.filepath)


def clear_scene():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for coll in (bpy.data.meshes, bpy.data.curves, bpy.data.lights, bpy.data.cameras, bpy.data.metaballs):
        for d in list(coll):
            if d.users == 0:
                coll.remove(d)


# ── sahneler ─────────────────────────────────────────────────────────────────────────────────────────
SCENES = {}


def scene(name, w, h):
    def deco(fn):
        SCENES[name] = (fn, w, h)
        return fn
    return deco


def coins(n, box, seed=3, height=(0.9, 1.4)):
    rnd = random.Random(seed)
    (x0, y0, z0), (x1, y1, z1) = box
    for _ in range(n):
        icon_obj("icon_coin", (rnd.uniform(x0, x1), rnd.uniform(y0, y1), rnd.uniform(z0, z1)), rnd.uniform(*height),
                 yaw=rnd.uniform(-40, 40), tilt=(rnd.uniform(-30, 30), rnd.uniform(-25, 25)))


def coin_at(points, seed=5, height=(1.0, 1.4)):
    rnd = random.Random(seed)
    for p in points:
        icon_obj("icon_coin", p, rnd.uniform(*height), yaw=rnd.uniform(-35, 35), tilt=(rnd.uniform(-25, 25), rnd.uniform(-25, 25)))


@scene("thumb_main", 1920, 1080)
def thumb_main():
    sunburst((0, 30, 6), 70, (255, 160, 205), (200, 170, 255), rays=26, glow_r=0.22)
    cloud_floor((0, 3, -0.4), 40, 8, color=(255, 226, 242))
    # ortada kraliyet kutusu, arkasında ışık sütunu, üstünde kitsune
    pillar((0, 3.2), 1.5, 22, (255, 225, 150), strength=1.6, start=0.45)
    icon_obj("icon_box_royal", (0, 0, 0), 3.4, yaw=0)
    creature("myth_kitsune", (0, 0.2, 3.1), 198, 2.1)
    # solda kediler
    cat("tabby", "cheer", (-5.0, -2.4, 0), 200, 1.55)
    cat("calico", "stand", (-8.8, 0.6, 0), 212, 1.4)
    cat("tuxedo", "look", (-2.6, -5.2, 0), 188, 1.0)
    # sağda yaratıklar
    creature("myth_dragon", (5.9, -1.0, 0), 168, 1.9)
    creature("unique_pawsocks", (2.9, -4.8, 0), 172, 1.25)
    creature("myth_phoenix", (10.3, -0.6, 0), 150, 1.45)
    coin_at([(-11.0, -1, 6.4), (-7.0, -3, 7.4), (-3.6, -4, 8.6), (3.8, -4, 8.8), (8.2, -3, 7.6), (11.6, -1, 6.2),
             (-11.8, -3, 1.4), (11.0, -4, 2.0), (-1.6, -6, 1.2), (-9.0, 0, 9.4), (9.4, 0, 9.6)])
    sparkles(60, ((-15, -6, 0.5), (15, 3, 11)))
    game_title((0, -3.5, 9.55), 2.5)
    lights((0, 0, 3))
    camera((0, -23, 5.0), (0, 0, 4.4), 34)


def night_sky(top=(28, 22, 70), bottom=(150, 80, 170), moon=True, seed=11):
    """Gece gökyüzü: dikey renk geçişli arka perde, küçük yıldızlar, büyük dolunay."""
    bpy.ops.mesh.primitive_plane_add(size=1, location=(0, 40, 8))
    o = bpy.context.active_object
    o.rotation_euler = (PI / 2, 0, 0)
    o.scale = (160, 90, 1)
    m = bpy.data.materials.new("sky")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.3
    ramp.color_ramp.elements[0].color = lin(bottom)
    ramp.color_ramp.elements[1].position = 0.62
    ramp.color_ramp.elements[1].color = lin(top)
    nt.links.new(tc.outputs["Generated"], sep.inputs[0])
    nt.links.new(sep.outputs["Y"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], em.inputs["Color"])
    nt.links.new(em.outputs[0], out.inputs["Surface"])
    o.data.materials.append(m)
    rnd = random.Random(seed)
    for _ in range(160):
        p = (rnd.uniform(-45, 45), 38, rnd.uniform(0, 40))
        b = D.ball(rnd.uniform(0.05, 0.16), p, seg=6)
        setmat(b, emission_mat((255, 250, 230) if rnd.random() < 0.7 else (255, 200, 240), rnd.uniform(1.5, 4)))
    if moon:
        mo = D.ball(4.2, (-21, 37, 19), seg=48)
        setmat(mo, emission_mat((255, 246, 222), 1.6))
        bpy.ops.mesh.primitive_circle_add(vertices=64, radius=1.0, fill_type="TRIFAN", location=(-21, 36.5, 19))
        g = bpy.context.active_object
        g.rotation_euler = (PI / 2, 0, 0)
        g.scale = (11, 11, 11)
        setmat(g, emission_mat((255, 225, 245), 1.0, alpha=0.55))
    for obj in bpy.context.scene.objects:
        if obj.type == "MESH" and obj.location.y > 30:
            for attr in ("visible_diffuse", "visible_glossy", "visible_shadow"):
                setattr(obj, attr, False)


def pedestal(x, y, h, r, color):
    bpy.ops.mesh.primitive_cylinder_add(vertices=64, radius=r, depth=h + 0.6, location=(x, y, (h - 0.6) / 2))
    o = bpy.context.active_object
    bev = o.modifiers.new("b", "BEVEL")
    bev.width = 0.18
    bev.segments = 5
    bake([o])
    for pl in o.data.polygons:
        pl.use_smooth = True
    setmat(o, mat_color(color, rough=0.3, coat=0.8))
    top = D.torus(r * 0.98, 0.1, (x, y, h))
    setmat(top, mat_color((255, 244, 214), rough=0.25, coat=1.0))
    hull(o, 0.05)
    return o


def label(text, x, y, z, color, size=0.42):
    hi = tuple(min(255, int(c * 0.45 + 255 * 0.55)) for c in color)
    return title(text, (x, y, z), size, top=hi, bottom=color, outline=(60, 34, 70))


RARITY = {
    "COMMON": (200, 196, 204), "RARE": (120, 180, 255), "EPIC": (190, 130, 255), "LEGENDARY": (255, 196, 70),
    "MYTHIC": (255, 110, 150), "SECRET": (150, 110, 230), "DIVINE": (255, 226, 130), "CELESTIAL": (130, 220, 255),
    "UNIQUE": (255, 150, 230),
}


@scene("thumb_rarity", 1920, 1080)
def thumb_rarity():
    night_sky()
    cloud_floor((0, 6, -1.2), 44, 8, color=(210, 190, 245), seed=5)
    lineup = [("COMMON", "cat", "tabby", "sit", 1.05), ("EPIC", "cat", "siamese", "cheer", 1.1),
              ("MYTHIC", "cr", "gem_ruby", None, 1.45), ("SECRET", "cr", "myth_unicorn", None, 1.5),
              ("DIVINE", "cr", "myth_kitsune", None, 1.6), ("CELESTIAL", "cr", "celestial_cosmos_emperor", None, 1.65),
              ("UNIQUE", "cr", "unique_pawsocks", None, 1.6)]
    n = len(lineup)
    for i, (tier, kind, what, pose, sc) in enumerate(lineup):
        x = (i - (n - 1) / 2) * 3.3 - 0.3
        h = 0.2 + i * 0.5
        y = 0.0
        col = RARITY[tier]
        pedestal(x, y, h, 1.4, col)
        pillar((x, y + 1.2), 0.75, 26, col, strength=1.8, start=0.32)
        aura_ring((x, y), 1.8, col, z=h + 0.05)
        yaw = 180 + (x * 1.4)
        if kind == "cat":
            cat(what, pose, (x, y, h), yaw, sc)
        else:
            creature(what, (x, y, h), yaw, sc)
        label(tier, x, y - 1.75, h - 0.5, col, 0.4 if len(tier) > 7 else 0.5)
    sparkles(60, ((-15, -4, 0.5), (15, 4, 12)), colors=((255, 250, 220), (200, 230, 255), (255, 200, 240)),
             seed=9)
    game_title((0, -3.5, 9.55), 2.5)
    lights((0, 0, 3), key=1300, rim=(190, 150, 255), rim_power=1800)
    camera((0, -22.5, 4.8), (0, 0, 4.1), 34)


def room(wall=(255, 208, 222), wainscot=(255, 238, 226), floor_a=(255, 232, 214), floor_b=(250, 214, 196), wall_y=8.0):
    """Kafe iç mekânı: dama zemin, arka duvar, lambri bandı ve tavan pervazı."""
    bpy.ops.mesh.primitive_plane_add(size=1, location=(0, 0, 0))
    f = bpy.context.active_object
    f.scale = (70, 40, 1)
    m = bpy.data.materials.new("floor")
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    ch = nt.nodes.new("ShaderNodeTexChecker")
    ch.inputs["Color1"].default_value = lin(floor_a)
    ch.inputs["Color2"].default_value = lin(floor_b)
    ch.inputs["Scale"].default_value = 18
    nt.links.new(ch.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.35
    if "Coat Weight" in b.inputs:
        b.inputs["Coat Weight"].default_value = 0.6
    f.data.materials.append(m)
    bpy.ops.mesh.primitive_plane_add(size=1, location=(0, wall_y, 12))
    w = bpy.context.active_object
    w.rotation_euler = (PI / 2, 0, 0)
    w.scale = (70, 24, 1)
    setmat(w, mat_color(wall, rough=0.7, coat=0.0))
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, wall_y - 0.25, 1.4))
    band = bpy.context.active_object
    band.scale = (70, 0.5, 2.8)
    setmat(band, mat_color(wainscot, rough=0.5))
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, wall_y - 0.2, 2.9))
    rail = bpy.context.active_object
    rail.scale = (70, 0.7, 0.3)
    setmat(rail, mat_color((255, 255, 250), rough=0.4))
    return f


@scene("thumb_cafe", 1920, 1080)
def thumb_cafe():
    WY = 7.0
    room(wall=(255, 234, 200), wainscot=(186, 226, 206), floor_a=(250, 216, 180), floor_b=(236, 194, 156), wall_y=WY)
    # duvarda (duvar eşyalarının önü −y)
    for x in (-8.0, 8.0):
        decor_item("window_round", (x, WY - 0.1, 5.4), 0, 1.3)
    decor_item("painting_cat", (0.0, WY - 0.1, 7.0), 0, 1.1)
    for x in (-11.4, -5.7, 0.0, 5.7, 11.4):
        decor_item("garland", (x, WY - 0.15, 9.4), 0, 1.0)
    # arka sıra
    decor_item("bookshelf", (-11.8, WY - 0.9, 0), 0, 1.0)
    decor_item("fireplace", (-4.0, WY - 1.0, 0), 0, 1.0)
    decor_item("fish_tank", (4.2, WY - 0.9, 0), 0, 1.0)
    decor_item("plant_tall", (-8.0, WY - 1.2, 0), 0, 1.0)
    decor_item("floor_lamp", (8.2, WY - 1.3, 0), 0, 1.0)
    decor_item("cat_tree_tall", (11.8, WY - 3.0, 0), 20, 0.9)
    # orta
    decor_item("sofa", (-7.0, 1.2, 0), 0, 1.0)
    decor_item("rug_round", (0.2, -0.2, 0), 0, 1.3)
    decor_item("table_2", (6.8, 0.8, 0), 0, 1.0)
    decor_item("cake_stand", (6.8, 0.8, 2.45), 0, 0.8)
    decor_item("bean_bag", (-10.4, -4.0, 0), 20, 1.0)
    decor_item("cat_bed", (4.2, -4.6, 0), -10, 1.1)
    decor_item("yarn_ball", (-2.9, -3.0, 0), -30, 1.0)
    # kediler
    cat("calico", "loaf", (-6.4, 0.9, 1.62), 168, 0.72)
    cat("tabby", "cheer", (0.2, -0.4, 0.3), 188, 1.05)
    cat("siamese", "sleep", (4.2, -4.6, 0.55), 160, 0.7)
    cat("tuxedo", "look", (-10.3, -4.1, 1.7), 208, 0.72)
    creature("unique_pawsocks", (-4.6, -5.4, 0), 192, 1.15)
    sparkles(30, ((-15, -5, 3), (15, 3, 10)), seed=21)
    game_title((0, -3.0, 10.6), 2.2)
    lights((0, -2, 3), key=1500, rim=(255, 210, 170), rim_power=900)
    camera((0, -21, 10.2), (0, 1.0, 4.6), 30)


def frame(lo, hi, lens, fill=0.8, aspect=1.0, up=0.0, tilt=0.12):
    """Kutuyu (lo, hi) kadraja `fill` oranında sığdıran kamera (−y'den, hafif yukarıdan)."""
    c = (Vector(lo) + Vector(hi)) / 2
    size = max(hi[2] - lo[2], (hi[0] - lo[0]) / aspect)
    fov_h = 36.0 / lens  # yükseklik / uzaklık (sensör 36 mm)
    if aspect > 1:
        fov_h = 36.0 / aspect / lens
    dist = size / fill / fov_h
    target = c + Vector((0, 0, up))
    loc = target + Vector((0, -1, tilt)).normalized() * dist
    return camera(tuple(loc), tuple(target), lens)



def badge_bg(c1, c2, rays=16):
    sunburst((0, 14, 2.2), 30, c1, c2, rays=rays, glow_r=0.3, glow_a=0.9)


def clover(loc, size, color=(110, 205, 120), yaw=0.0, tilt=(0.0, 0.0)):
    objs = []
    for k in range(4):
        a = k / 4 * 2 * PI + PI / 4
        o = A.flat_mesh("yaprak", A.heart_outline(size), size * 0.35,
                        loc=(math.cos(a) * size * 1.0, 0, math.sin(a) * size * 1.0), rot=(0, PI / 2 - a, 0), bevel=size * 0.12)
        objs.append(o)
    stem = D.tube([(0, 0, 0), (size * 0.3, 0, -size * 1.4), (size * 0.8, 0, -size * 2.3)], size * 0.1)
    objs.append(stem)
    bake(objs)
    for o in list(objs):
        setmat(o, mat_color(color, rough=0.3, coat=0.9))
        back = o.copy()
        back.data = o.data.copy()
        bpy.context.scene.collection.objects.link(back)
        back.scale = (1.12, 1.0, 1.12)
        back.location = (0, size * 0.25, 0)
        bake([back])
        setmat(back, emission_mat((40, 110, 60), 1.0))
        objs.append(back)
    return group(objs, loc, yaw, 1.0, tilt)


def speed_lines(x0, z_list, length=2.2, color=(255, 255, 255), y=-0.5):
    for i, z in enumerate(z_list):
        L = length * (0.6 + 0.4 * ((i * 37) % 10) / 10)
        o = D.tube([(x0, y, z), (x0 + L, y, z)], 0.07 + 0.03 * (i % 2))
        bake([o])
        setmat(o, emission_mat(color, 1.6))


def potion(loc, height=3.0):
    objs = []
    body = D.ball(1.0, (0, 0, 1.0), seg=48)
    liquid = D.ball(0.86, (0, 0, 0.98), seg=48)
    neck = D.cyl(0.32, 0.6, (0, 0, 2.05), 32, 0.05)
    lip = D.torus(0.34, 0.08, (0, 0, 2.33))
    cork = D.cyl(0.26, 0.42, (0, 0, 2.5), 24, 0.08)
    ears = [D.cyl(0.26, 0.5, (x, 0, 1.78), 4, 0.04, r2=0.02) for x in (-0.55, 0.55)]
    for e, x in zip(ears, (-0.55, 0.55)):
        e.rotation_euler = (0, math.radians(-26 if x < 0 else 26), math.radians(45))
    stars = []
    rnd = random.Random(8)
    for _ in range(7):
        p = (rnd.uniform(-0.5, 0.5), rnd.uniform(-0.5, 0.2), rnd.uniform(0.5, 1.4))
        stars.append(A.flat_mesh("st", A.star_outline(0.14, 0.06, 5), 0.05, loc=p))
    objs = [body, liquid, neck, lip, cork] + ears + stars
    bake(objs)
    setmat(body, mat_color((235, 225, 255), rough=0.03, coat=0.0, alpha=0.22))
    setmat(neck, mat_color((235, 225, 255), rough=0.03, coat=0.0, alpha=0.3))
    setmat(liquid, mat_color((255, 110, 200), rough=0.2, emit=1.3))
    setmat(lip, mat_color((255, 205, 90), rough=0.25, coat=0.8))
    setmat(cork, mat_color((200, 150, 100), rough=0.6))
    for e in ears:
        setmat(e, mat_color((255, 150, 200), rough=0.3, coat=0.8))
    for st in stars:
        setmat(st, emission_mat((255, 245, 200), 3.0))
    for o in (body, cork, lip) + tuple(ears):
        objs.append(hull(o, 0.05))
    f = fit(objs, height)
    return group([f], loc)


def house_tint(fn_obj_group_objs, color):
    """icon_house'un çatısını (en üstteki büyük parça) yeniden boya."""
    meshes = [o for o in fn_obj_group_objs if o.type == "MESH" and "outline" not in [m.name[:7] for m in o.data.materials]]
    for o in meshes:
        if o.data.materials and o.data.materials[0].name.startswith("hot"):
            setmat(o, mat_color(color, rough=0.4, coat=0.6))


def pass_frame(lo_z=-0.1, hi_z=4.6, half_w=2.6, lens=80, fill=0.86):
    frame((-half_w, 0, lo_z), (half_w, 0, hi_z), lens, fill=fill)


def hero_frame(objs, crop=0.16, top=0.12, fill=0.97, widen=1.0, lens=80):
    """Kediyi daireye büyük sığdır: ayakların altı biraz kırpılır, kulak ucu dairenin tepesine yakın."""
    lo, hi = bounds([o for o in objs if o.type == "MESH"])
    H = hi.z - lo.z
    cx = (lo.x + hi.x) / 2
    half = max((hi.x - lo.x) / 2 * widen, H * 0.5)
    frame((cx - half, 0, lo.z + H * crop), (cx + half, 0, hi.z + H * top), lens, fill=fill)


@scene("pass_starter_paws", 1024, 1024)
def pass_starter_paws():
    badge_bg((255, 208, 110), (255, 236, 170))
    _, objs = cat("tabby", "cheer", (0, 0, 0), 190, 1.0, acc=[("scarf", (255, 95, 120), 1.35)])
    icon_obj("icon_gift", (-1.2, -1.6, 0.55), 1.3, yaw=16)
    icon_obj("icon_coin", (1.25, -1.6, 0.8), 0.9, yaw=-20, tilt=(0, -15))
    clover((1.3, -0.8, 3.0), 0.24, tilt=(0, -20))
    sparkles(10, ((-2.6, -1.5, 0.3), (2.6, 0, 4.6)), seed=31, avoid=((0, -1, 2.2), (1.4, 3, 2.4)))
    lights((0, 0, 1.8))
    hero_frame(objs)


@scene("pass_lucky_paws", 1024, 1024)
def pass_lucky_paws():
    badge_bg((120, 215, 150), (200, 245, 205))
    _, objs = cat("calico", "cheer2", (0, 0, 0), 186, 1.0)
    lo, hi = bounds([o for o in objs if o.type == "MESH"])
    clover((0.05, 1.6, hi.z - 1.0), 1.0, tilt=(0, 8))
    for p, h in (((-1.5, -1.2, 1.2), 0.7), ((1.5, -1.2, 1.5), 0.6)):
        icon_obj("icon_star", p, h, yaw=10, tilt=(0, 15))
    sparkles(12, ((-2.6, -1.5, 0.3), (2.6, 0, 4.6)), colors=((255, 245, 170), (255, 255, 255)), seed=32,
             avoid=((0, -1, 2.2), (1.4, 3, 2.4)))
    lights((0, 0, 1.8))
    hero_frame(objs)


@scene("pass_fast_paws", 1024, 1024)
def pass_fast_paws():
    badge_bg((120, 180, 255), (190, 225, 255))
    _, objs = cat("siamese", "stand", (0, 0, 0), 128, 1.0)
    lo, hi = bounds([o for o in objs if o.type == "MESH"])
    speed_lines(hi.x - 0.4, [0.9, 1.5, 2.1, 2.7], 2.0, y=0.6)
    for x, z, r in ((hi.x - 0.2, 0.35, 0.42), (hi.x + 0.4, 0.3, 0.32), (hi.x + 0.9, 0.35, 0.22)):
        b = D.ball(r, (x, 0.3, z))
        setmat(b, mat_color((255, 255, 255), rough=0.8))
    sparkles(8, ((-2.6, -1.5, 0.3), (2.6, 0, 4.6)), seed=33, avoid=((0, -1, 2.2), (1.6, 3, 2.4)))
    lights((0, 0, 1.8))
    hero_frame(objs, crop=0.02, top=0.1, widen=1.2)


@scene("pass_big_storage", 1024, 1024)
def pass_big_storage():
    badge_bg((255, 170, 140), (255, 218, 190))
    icon_obj("icon_house", (0, 1.6, 0), 3.9)
    _, a = cat("tabby", "cheer", (-1.05, -0.4, 0), 200, 0.72)
    _, b = cat("tuxedo", "sit", (1.05, -0.4, 0), 165, 0.72)
    cat("siamese", "look", (0.0, 1.2, 3.5), 184, 0.5)
    sparkles(10, ((-2.6, -1.5, 0.3), (2.6, 0, 4.6)), seed=34, avoid=((0, -1, 2.0), (2.0, 3, 2.2)))
    lights((0, 0, 1.8))
    lo, hi = bounds([o for o in a + b if o.type == "MESH"])
    frame((lo.x - 0.2, 0, lo.z + 0.5), (hi.x + 0.2, 0, 5.75), 80, fill=0.96)


@scene("pass_vip", 1024, 1024)
def pass_vip():
    badge_bg((255, 110, 165), (255, 196, 220))
    _, objs = cat("siamese", dict(K.POSES["sit"], headPitch=-36, headRoll=0), (0, 0, 0), 182, 1.0,
                  acc=[("crown_royal", (255, 200, 70), 1.7), ("cape", (200, 40, 90))])
    lo, hi = bounds([o for o in objs if o.type == "MESH"])
    icon_obj("icon_heart", (0, 1.8, 0.6), 3.4)
    sparkles(14, ((-2.6, -1.5, 0.3), (2.6, 0, 4.8)), colors=((255, 225, 120), (255, 255, 255)), seed=35,
             avoid=((0, -1, 2.2), (1.4, 3, 2.6)))
    lights((0, 0, 1.8))
    hero_frame(objs, top=0.06)


@scene("pass_cafe_themes", 1024, 1024)
def pass_cafe_themes():
    badge_bg((180, 140, 255), (225, 205, 255))
    _, objs = cat("tabby", "cheer", (0, 0, 0), 186, 1.0)
    for x, y, h, col in ((-1.55, 1.4, 2.0, (150, 220, 190)), (1.55, 1.4, 2.0, (120, 150, 230))):
        g, hobjs = icon_obj("icon_house", (x, y, 0.3), h)
        house_tint(hobjs, col)
    for p, c in (((-1.5, -1.3, 0.6), (255, 120, 170)), ((1.55, -1.3, 0.8), (120, 200, 255)), ((1.3, -1.0, 3.3), (255, 220, 110))):
        b = D.ball(0.3, p)
        setmat(b, mat_color(c, rough=0.2, coat=1.0))
        hull(b, 0.03)
    sparkles(10, ((-2.6, -1.5, 0.3), (2.6, 0, 4.6)), seed=36, avoid=((0, -1, 2.0), (2.0, 3, 2.2)))
    lights((0, 0, 1.8))
    hero_frame(objs)


@scene("pass_double_cash", 1024, 1024)
def pass_double_cash():
    badge_bg((255, 190, 60), (255, 232, 150))
    rnd = random.Random(12)
    for i in range(22):
        x = rnd.uniform(-2.2, 2.2)
        y = rnd.uniform(0.2, 1.8)
        z = max(0.0, 1.0 - abs(x) * 0.45) * 0.6 + rnd.uniform(-0.1, 0.1)
        icon_obj("icon_coin", (x, y, z), rnd.uniform(0.7, 0.95), yaw=rnd.uniform(-35, 35),
                 tilt=(rnd.uniform(-5, 50), rnd.uniform(-35, 35)))
    _, objs = cat("tabby", "cheer", (-0.55, 0.6, 0.55), 194, 1.0)
    title("2x", (1.15, -0.9, 2.5), 1.3, top=(255, 250, 200), bottom=(255, 190, 60), outline=(120, 60, 30))
    icon_obj("icon_coin", (-1.55, -1.6, 1.0), 1.0, yaw=20, tilt=(0, 18))
    sparkles(12, ((-2.6, -1.5, 0.3), (2.6, 0, 4.6)), colors=((255, 240, 160), (255, 255, 255)), seed=37,
             avoid=((0, -1, 2.4), (1.2, 3, 2.0)))
    lights((0, 0, 1.8))
    lo, hi = bounds([o for o in objs if o.type == "MESH"])
    frame((-2.15, 0, lo.z + 0.5), (2.15, 0, hi.z + 0.45), 80, fill=0.97)


@scene("product_treat_snack", 1024, 1024)
def product_treat_snack():
    badge_bg((110, 185, 255), (190, 225, 255))
    icon_obj("icon_fish", (0, 0, 1.0), 1.9, yaw=0, tilt=(0, -18))
    clover((1.45, -1.0, 3.3), 0.3, tilt=(0, -15))
    sparkles(12, ((-2.6, -1.5, 0.3), (2.6, 0, 4.4)), seed=38, avoid=((0, -1, 2.0), (1.8, 3, 1.6)))
    lights((0, 0, 1.8))
    pass_frame(-0.1, 4.4)


@scene("product_treat_potion", 1024, 1024)
def product_treat_potion():
    badge_bg((230, 110, 210), (250, 190, 240))
    potion((0, 0, 0.1), 3.8)
    clover((1.6, -1.2, 3.6), 0.3, tilt=(0, -15))
    sparkles(14, ((-2.6, -1.5, 0.3), (2.6, 0, 4.6)), colors=((255, 240, 200), (255, 255, 255), (255, 200, 250)),
             seed=39, avoid=((0, -1, 2.0), (1.4, 3, 2.2)))
    lights((0, 0, 1.8))
    pass_frame(-0.1, 4.5)


def tint_all(objs, color):
    for o in objs:
        if o.type == "MESH" and o.data.materials and not o.data.materials[0].name.startswith("outline"):
            setmat(o, mat_color(color, rough=0.15, coat=1.0, emit=0.25))


@scene("thumb_hatch", 1920, 1080)
def thumb_hatch():
    night_sky(top=(46, 20, 96), bottom=(230, 100, 200), moon=False, seed=13)
    sunburst((0, 26, 4.5), 60, (255, 120, 200), (150, 110, 255), rays=30, glow_r=0.2, glow_a=0.9)
    cloud_floor((0, 3, -0.5), 40, 8, color=(235, 200, 250), seed=6)
    pillar((0, 2.4), 1.6, 24, (255, 235, 170), strength=1.8, start=0.4)
    icon_obj("icon_box_cosmic", (0, 0, 0), 3.2)
    aura_ring((0, 0), 2.8, (255, 220, 160), z=0.2)
    creature("myth_seraph", (0, 0.4, 2.9), 180, 2.6)
    cat("tabby", "cheer2", (-6.2, -2.8, 0), 160, 1.7)
    cat("tuxedo", "look", (6.4, -2.6, 0), 205, 1.6)
    rnd = random.Random(3)
    for p, c in (((-3.4, -3, 5.8), (255, 90, 150)), ((3.6, -3, 6.2), (120, 200, 255)), ((-10.5, -1, 5.5), (190, 130, 255)),
                 ((10.6, -1, 5.8), (130, 230, 170)), ((-2.6, -5, 1.2), (255, 205, 80)), ((2.8, -5, 1.0), (255, 150, 230))):
        g, objs = icon_obj("icon_diamond", p, rnd.uniform(1.0, 1.3), yaw=rnd.uniform(-25, 25), tilt=(0, rnd.uniform(-25, 25)))
        tint_all(objs, c)
    coin_at([(-11.5, -2, 2.0), (11.4, -3, 2.4), (-8.5, -3, 7.2), (8.8, -3, 7.4)], seed=9)
    sparkles(60, ((-15, -6, 0.5), (15, 3, 12)), colors=((255, 250, 220), (255, 255, 255), (255, 200, 240), (200, 230, 255)),
             seed=14)
    game_title((0, -3.5, 9.55), 2.5)
    lights((0, 0, 3), key=1500, rim=(210, 150, 255), rim_power=1800)
    camera((0, -23, 5.0), (0, 0, 4.5), 34)


@scene("icon", 1024, 1024)
def icon():
    sunburst((0, 16, 2.2), 30, (255, 150, 200), (255, 208, 130), rays=18)
    _, objs = cat("tabby", "cheer", (0, 0, 0), 196, 1.0)
    lo, hi = bounds(objs)
    print("KEDI", lo, hi)
    icon_obj("icon_box_fancy", (-1.35, -1.2, 0), 1.3, yaw=18)
    for p, h, tl in (((1.55, -1.3, 0.35), 0.95, (0, -20)), ((1.9, -0.6, 1.4), 0.8, (15, 25)), ((-1.8, -0.4, 2.3), 0.7, (-10, 30))):
        icon_obj("icon_coin", p, h, yaw=-15, tilt=tl)
    sparkles(16, ((-3, -2, 0.2), (3, 0, 4.5)), seed=4, avoid=((0, -1, (lo.z + hi.z) / 2), (1.7, 4, 2.4)))
    lights((0, 0, 1.5))
    frame((-2.1, 0, lo.z - 0.2), (2.1, 0, hi.z + 0.05), 80, fill=0.92, up=-0.05)


EXTRA_POSES["wave_blep"] = dict(K.POSES["sit"], fr=132, headPitch=-14, headRoll=14, headYaw=-8, tongue=True)


@scene("icon2", 1024, 1024)
def icon2():
    """Oyun ikonu v2: yakın plan dilini çıkarıp el sallayan tekir, ışık saçan kraliyet kutusu, latte, altınlar."""
    sunburst((0, 16, 3.0), 34, (255, 110, 185), (170, 120, 255), rays=22, glow=(255, 240, 250), glow_r=0.22, glow_a=0.6)
    # kedinin arkasında yumuşak ışık halesi
    bpy.ops.mesh.primitive_circle_add(vertices=64, radius=1.0, fill_type="TRIFAN", location=(0.1, 3.0, 3.1))
    halo = bpy.context.active_object
    halo.rotation_euler = (PI / 2, 0, 0)
    halo.scale = (2.6, 2.6, 2.6)
    setmat(halo, emission_mat((255, 236, 170), 1.0, alpha=0.45))
    _, objs = cat("tabby", "wave_blep", (0.15, 0.4, 0), 192, 1.12)
    lo, hi = bounds([o for o in objs if o.type == "MESH"])
    # sol alt: ışık saçan kraliyet kutusu
    H = hi.z - lo.z
    icon_obj("icon_box_royal", (-1.42, -1.3, lo.z + H * 0.23), 1.2, yaw=22, tilt=(0, 10))
    # sağ alt: latte
    icon_obj("icon_drink_latte", (1.5, -1.4, lo.z + H * 0.22), 1.05, yaw=-18, tilt=(0, -8))
    # uçan altınlar ve parıltılar
    for p, h, tl in (((-1.9, -0.6, hi.z - 0.9), 0.62, (10, 25)), ((1.95, -0.5, hi.z - 1.3), 0.7, (-10, -30)),
                     ((-1.4, -1.6, lo.z + 2.1), 0.5, (0, 35))):
        icon_obj("icon_coin", p, h, yaw=-15, tilt=tl)
    sparkles(18, ((-2.6, -2.2, lo.z + 0.5), (2.6, 0, hi.z + 0.3)), seed=41,
             colors=((255, 250, 210), (255, 255, 255), (255, 200, 240)), avoid=((0.1, -1, (lo.z + hi.z) / 2), (1.3, 4, 1.9)))
    lights((0, 0, 2.0), key=1600, rim=(255, 200, 240), rim_power=2200)
    frame((-2.15, 0, lo.z + H * 0.2), (2.15, 0, hi.z + H * 0.04), 85, fill=0.99)


EXTRA_POSES["cheer_up"] = dict(K.POSES["sit"], fl=126, fr=134, headPitch=-22, headRoll=-8, headYaw=6, tongue=True)


def soften_cat(objs, rough=0.55, coat=0.25, sss=0.18):
    """Tanıtım yakın planı: kedi tüyü plastik gibi parlamasın (yumuşak, hafif ışık geçirgen)."""
    skip = ("eye", "iris", "shine", "spark", "nose", "mouth", "whisker", "tongue", "blush", "lid")
    done = set()
    for o in objs:
        if o.type != "MESH" or "hull" in o.name or o.name.split(".")[0] in skip:
            continue
        for m in o.data.materials:
            if m is None or m.name in done or not m.use_nodes:
                continue
            b = m.node_tree.nodes.get("Principled BSDF")
            if not b:
                continue
            done.add(m.name)
            b.inputs["Roughness"].default_value = rough
            if "Coat Weight" in b.inputs:
                b.inputs["Coat Weight"].default_value = coat
            if "Subsurface Weight" in b.inputs:
                b.inputs["Subsurface Weight"].default_value = sss
                b.inputs["Subsurface Radius"].default_value = (0.25, 0.12, 0.08)


def open_box(w=2.7, d=2.2, h=1.55, body=(255, 150, 196), trim=(255, 205, 90)):
    """Açılmış, içi ışıldayan kedi kulaklı hediye kutusu (orijin tabanın ortası), önünde kedi yüzü."""
    objs = []
    t = 0.16
    for c, sz in (((0, -d / 2, h / 2), (w, t, h)), ((0, d / 2, h / 2), (w, t, h)), ((-w / 2, 0, h / 2), (t, d, h)),
                  ((w / 2, 0, h / 2), (t, d, h)), ((0, 0, t / 2), (w, d, t))):
        o = D.box(sz[0], sz[1], sz[2], c, 0.07)
        setmat(o, mat_color(body, rough=0.4, coat=0.6))
        objs.append(o)
    for c, sz in (((0, -d / 2, h), (w + 0.12, t + 0.12, 0.18)), ((0, d / 2, h), (w + 0.12, t + 0.12, 0.18)),
                  ((-w / 2, 0, h), (t + 0.12, d + 0.12, 0.18)), ((w / 2, 0, h), (t + 0.12, d + 0.12, 0.18))):
        o = D.box(sz[0], sz[1], sz[2], c, 0.07)
        setmat(o, mat_color(trim, rough=0.25, coat=1.0))
        objs.append(o)
    glow = D.box(w - 0.3, d - 0.3, 0.04, (0, 0, h * 0.72), 0.0)
    setmat(glow, emission_mat((255, 236, 180), 3.0))
    for sx in (-1, 1):  # ön köşelerde kedi kulakları (oyundaki kutular gibi)
        e = D.wedge_ear(sx * w * 0.3, -d / 2 + 0.05, h + 0.05, 0.62, 0.28, tilt=-sx * 0.12)
        setmat(e, mat_color(body, rough=0.4, coat=0.6))
        ie = D.wedge_ear(sx * w * 0.3, -d / 2 - 0.1, h + 0.1, 0.36, 0.06, tilt=-sx * 0.12)
        setmat(ie, mat_color((255, 205, 225), rough=0.5))
        objs.append(e)
    rib = D.box(0.36, t + 0.04, h + 0.02, (0, -d / 2 - 0.02, h / 2), 0.04)
    setmat(rib, mat_color(trim, rough=0.25, coat=1.0))
    objs += [rib]
    bake(objs + [glow])
    for o in objs:
        objs_h = hull(o, 0.045)
    I._mats.clear()
    face = new_objects(I.cat_face, 0, -d / 2 - 0.1, h * 0.46, 1.25)
    bake(face)
    L = bpy.data.objects.new("kutu_isik", bpy.data.lights.new("kutu_isik", "POINT"))
    L.data.energy = 220
    L.data.color = (1.0, 0.86, 0.6)
    L.data.shadow_soft_size = 0.6
    L.location = (0, 0, h * 0.9)
    bpy.context.scene.collection.objects.link(L)


def flying_lid(loc, w=2.9, d=2.4, body=(255, 150, 196), trim=(255, 205, 90), tilt=(0.0, -28.0), yaw=15.0):
    objs = [D.box(w, d, 0.32, (0, 0, 0), 0.1)]
    setmat(objs[0], mat_color(body, rough=0.4, coat=0.6))
    band = D.box(0.4, d + 0.04, 0.34, (0, 0, 0), 0.05)
    setmat(band, mat_color(trim, rough=0.25, coat=1.0))
    ears = [D.wedge_ear(-w * 0.3, 0.0, 0.16, 0.7, 0.3, tilt=0.15), D.wedge_ear(w * 0.3, 0.0, 0.16, 0.7, 0.3, tilt=-0.15)]
    for e in ears:
        setmat(e, mat_color(body, rough=0.4, coat=0.6))
    inner = [D.wedge_ear(-w * 0.3, -0.16, 0.2, 0.42, 0.08, tilt=0.15), D.wedge_ear(w * 0.3, -0.16, 0.2, 0.42, 0.08, tilt=-0.15)]
    for e in inner:
        setmat(e, mat_color((255, 205, 225), rough=0.5))
    allo = objs + [band] + ears + inner
    bake(allo)
    allo += [hull(o, 0.045) for o in objs + ears]
    return group(allo, loc, yaw, 1.0, tilt)


def ray_cone(base, direction, length, r0, r1, color, strength=1.4):
    bpy.ops.mesh.primitive_cone_add(vertices=32, radius1=r0, radius2=r1, depth=length, end_fill_type="NOTHING")
    o = bpy.context.active_object
    dv = Vector(direction).normalized()
    o.rotation_euler = dv.to_track_quat("Z", "Y").to_euler()
    o.location = Vector(base) + dv * (length / 2)
    m = bpy.data.materials.new("isin")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = lin(color)
    em.inputs["Strength"].default_value = strength
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = (0.55, 0.55, 0.55, 1)
    ramp.color_ramp.elements[1].color = (0, 0, 0, 1)
    tr = nt.nodes.new("ShaderNodeBsdfTransparent")
    mix = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(tc.outputs["Generated"], sep.inputs[0])
    nt.links.new(sep.outputs["Z"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], mix.inputs["Fac"])
    nt.links.new(tr.outputs[0], mix.inputs[1])
    nt.links.new(em.outputs[0], mix.inputs[2])
    nt.links.new(mix.outputs[0], out.inputs["Surface"])
    o.data.materials.append(m)
    for attr in ("visible_diffuse", "visible_glossy", "visible_shadow"):
        setattr(o, attr, False)
    return o


@scene("icon3", 1024, 1024)
def icon3():
    """Oyun ikonu v3: oyunun tek Unique kedisi Paw, açılan kutudan gökkuşağı ışıkla çıkıyor; mor-magenta patlama, bokeh."""
    sunburst((0, 22, 4.0), 60, (70, 55, 190), (125, 80, 225), rays=24, glow=(255, 225, 190), glow_r=0.2, glow_a=0.95)
    # arka planda bulanık parıltılar (alan derinliği bokeh)
    rnd = random.Random(52)
    for _ in range(26):
        p = (rnd.uniform(-9, 9), rnd.uniform(8, 14), rnd.uniform(-2, 10))
        b = D.ball(rnd.uniform(0.12, 0.3), p, seg=12)
        setmat(b, emission_mat(rnd.choice([(255, 220, 250), (255, 240, 200), (200, 220, 255)]), 3.0))
    cloud_floor((0, 1.6, -0.35), 9, 4)
    # Paw el sallıyor: kafa yana eğik, sağ pati havada, 3/4 duruş (düz, simetrik durmasın)
    g, objs = creature("unique_pawsocks", ICON3["cat"], ICON3["yaw"], ICON3["scale"], pose=ICON3["pose"])
    g.rotation_euler = (math.radians(ICON3["lean"][0]), math.radians(ICON3["lean"][1]), math.radians(ICON3["yaw"]))
    soften_cat(objs, rough=0.62, coat=0.12, sss=0.14)
    lo, hi = bounds([o for o in objs if o.type == "MESH"])
    print("PAW", tuple(lo), tuple(hi))
    # yanında açılmış, içinden gökkuşağı ışık fışkıran kutu
    before = set(bpy.context.scene.objects)
    open_box(w=2.3, d=1.9, h=1.05, body=(255, 198, 90), trim=(255, 246, 215))
    rainbow = [(255, 120, 150), (255, 185, 100), (255, 235, 130), (140, 235, 160), (130, 200, 255), (190, 150, 255)]
    for i in range(7):
        a = math.radians(-36 + i * 12)
        ray_cone((math.sin(a) * 0.3, 0.4, 0.9), (math.sin(a) * 0.7, 0.15, 1.0), 5.0, 0.08, 0.6 + (i % 3) * 0.25,
                 rainbow[i % len(rainbow)], 1.3)
    group([o for o in bpy.context.scene.objects if o not in before and o.parent is None], ICON3["box"],
          ICON3["box_yaw"], ICON3["box_scale"])
    # uçan altınlar ve nadirlik taşları
    for p, h, tl in ICON3["coins"]:
        icon_obj("icon_coin", p, h, yaw=-15, tilt=tl)
    for p, c in ICON3["gems"]:
        g, gobjs = icon_obj("icon_diamond", p, 0.55, yaw=rnd.uniform(-30, 30), tilt=(0, rnd.uniform(-25, 25)))
        tint_all(gobjs, c)
    mid = (lo + hi) / 2
    sparkles(14, ((-3.2, -2.4, 0.4), (3.2, -0.4, hi.z + 0.6)), seed=43, size=(0.1, 0.26),
             colors=((255, 250, 210), (255, 255, 255), (255, 200, 240)),
             avoid=((mid.x, -1.2, mid.z), ((hi.x - lo.x) / 2 + 0.3, 3, (hi.z - lo.z) / 2 + 0.2)))
    lights((mid.x, 0, 2.2), key=1400, rim=(255, 150, 230), rim_power=2600)
    R = bpy.data.objects.new("rim2", bpy.data.lights.new("rim2", "AREA"))
    R.data.energy = 1400
    R.data.size = 6
    R.data.color = (0.6, 0.75, 1.0)
    R.location = (-8, 9, 7)
    R.rotation_euler = (Vector((0, 0, 2.5)) - R.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(R)
    cam = camera(ICON3["cam"], ICON3["target"], ICON3["lens"])
    bpy.context.view_layer.update()
    cam.matrix_world =cam.matrix_world @ Matrix.Rotation(math.radians(ICON3["dutch"]), 4, "Z")  # eğik kadraj
    cam.data.dof.use_dof = True
    cam.data.dof.focus_distance = (Vector(ICON3["target"]) - cam.location).length
    cam.data.dof.aperture_fstop = 4.0


ICON3 = {
    # kutudan fırlayıp zıplıyor: ön patiler öne, arka patiler geriye, gövde hafif yukarı ve yana yatık
    "cat": (0.55, 0.0, 1.0), "yaw": 192, "scale": 1.55, "lean": (-14, 10),
    "pose": {"head": (10, -12, -6), "legFL": (62, 0, 8), "legFR": (74, 0, -8), "legHL": (-48, 0, 0), "legHR": (-40, 0, 0)},
    "box": (-1.9, 0.9, 0.0), "box_yaw": 28, "box_scale": 0.9,
    "coins": (((2.3, -1.0, 3.9), 0.72, (-10, -30)), ((2.45, -1.4, 1.2), 0.6, (15, 20)), ((-2.0, -1.4, 3.3), 0.6, (0, 35))),
    "gems": (((-1.3, -1.8, 4.6), (120, 200, 255)), ((2.2, -1.9, 2.6), (255, 95, 160)), ((-2.6, -1.6, 2.1), (255, 215, 90))),
    "cam": (1.4, -7.6, 3.9), "target": (0.15, 0.0, 2.6), "lens": 41, "dutch": -6,
}


@scene("icon_title", 1024, 1024)
def icon_title():
    sunburst((0, 16, 2.2), 30, (255, 150, 200), (255, 208, 130), rays=18)
    _, objs = cat("tabby", "cheer", (0, 0, 0.55), 196, 0.8)
    lo, hi = bounds(objs)
    icon_obj("icon_box_fancy", (-1.55, -1.0, 0.25), 1.1, yaw=18)
    icon_obj("icon_coin", (1.65, -1.1, 0.75), 0.85, yaw=-15, tilt=(0, -20))
    icon_obj("icon_coin", (-1.7, -0.5, 2.6), 0.6, yaw=10, tilt=(-10, 30))
    sparkles(14, ((-3, -2, 0.6), (3, 0, 4.5)), seed=4, avoid=((0, -1, 2.2), (1.6, 4, 2.0)))
    title("CAT CAFÉ", (0, -1.0, 0.1), 0.62)
    title("RNG", (0, -1.0, -0.72), 0.66, top=(255, 235, 130), bottom=(255, 160, 90))
    lights((0, 0, 1.5))
    frame((-2.2, 0, -1.25), (2.2, 0, hi.z + 0.05), 80, fill=0.94, up=0.0)


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    PREVIEW = "--preview" in argv
    argv = [a for a in argv if a != "--preview"]
    out_dir = os.path.abspath(argv[0] if argv else "build/keyart")
    os.makedirs(out_dir, exist_ok=True)
    names = argv[1:] or list(SCENES)
    D.reset()
    for name in names:
        fn, w, h = SCENES[name]
        clear_scene()
        _m.clear()
        setup_render(w, h)
        fn()
        render(out_dir, name)
