"""Blender preview renderer for the Skip and Summon world build (headless, script-first).

blender -b --factory-startup -P tools/world/preview/render.py -- --parts .pondjobs/preview/parts.json --out DIR --prefix NAME [--views a,b] [--res 1600x900] [--samples 48]

Reads the part dump from tools/world/preview/dump.luau. Views: topdown_day, topdown_night, spawn_day, spawn_night, overview_day, overview_night.
Night views reveal night-only parts the way NightController does (Moon, Eyes, Silhouettes, Rift; the Howl rises 150 studs),
plus any part with attribute NightOnly=true. Roblox (x, y, z) maps to Blender (x, -z, y); 1 stud = 1 unit.
"""
import bpy, bmesh, json, math, sys
from mathutils import Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
def arg(name, default=None):
    return argv[argv.index(name) + 1] if name in argv else default

PARTS = arg("--parts", ".pondjobs/preview/parts.json")
OUT = arg("--out", ".pondjobs/preview")
PREFIX = arg("--prefix", "map")
VIEWS = arg("--views", "topdown_day,topdown_night,spawn_day,spawn_night").split(",")
# Optional named cameras: --cams cams.json -> {"hub_day": {"eye": [x,y,z], "at": [x,y,z], "fov": 55}} in Roblox axes.
CAMS = json.load(open(arg("--cams"))) if arg("--cams") else {}
STUD_TEX = arg("--stud", "art/textures/stud_albedo.png")
_stud_img = []
def stud_image():
    if not _stud_img:
        try:
            _stud_img.append(bpy.data.images.load(STUD_TEX, check_existing=True))
        except Exception as e:
            print("stud texture missing", e)
            _stud_img.append(None)
    return _stud_img[0]
RES = [int(v) for v in arg("--res", "1600x900").split("x")]
SAMPLES = int(arg("--samples", "48"))

data = json.load(open(PARTS))
parts = data["parts"]

C = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
NIGHT_KEYS = ("Night.Moon", "Night.Eyes", "Night.Silhouettes", "Night.Rift", "Night.Howl", "Night.Horror", "NightHorror")

def rbx_matrix(cf):
    x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf
    return Matrix(((r00, r01, r02, x), (r10, r11, r12, y), (r20, r21, r22, z), (0, 0, 0, 1)))

def unit_mesh(shape):
    bm = bmesh.new()
    if shape == "Ball":
        bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=12, radius=0.5)
    elif shape == "Cylinder":
        bmesh.ops.create_cone(bm, cap_ends=True, segments=24, radius1=0.5, radius2=0.5, depth=1.0)
        bmesh.ops.rotate(bm, verts=bm.verts, matrix=Matrix.Rotation(math.radians(90), 3, "Y"))
    elif shape == "Wedge":
        v = [bm.verts.new(p) for p in ((-.5, -.5, -.5), (.5, -.5, -.5), (.5, -.5, .5), (-.5, -.5, .5), (-.5, .5, .5), (.5, .5, .5))]
        for f in ((0, 1, 2, 3), (3, 2, 5, 4), (0, 3, 4), (1, 5, 2), (0, 4, 5, 1)):
            bm.faces.new([v[i] for i in f])
    elif shape == "CornerWedge":
        v = [bm.verts.new(p) for p in ((-.5, -.5, -.5), (.5, -.5, -.5), (.5, -.5, .5), (-.5, -.5, .5), (.5, .5, -.5))]
        for f in ((0, 3, 2, 1), (0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)):
            bm.faces.new([v[i] for i in f])
    else:
        bmesh.ops.create_cube(bm, size=1.0)
        try:
            bmesh.ops.bevel(bm, geom=bm.edges[:] + bm.verts[:], offset=0.04, segments=1, affect="EDGES", clamp_overlap=True)
        except Exception:
            pass
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("unit_" + shape)
    bm.to_mesh(me)
    bm.free()
    for poly in me.polygons:
        poly.use_smooth = shape in ("Ball", "Cylinder")
    return me

def srgb(c):
    def f(v):
        v /= 255.0
        return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4
    return (f(c[0]), f(c[1]), f(c[2]), 1.0)

mats = {}
def material(p, night):
    studded = bool(p.get("variant")) and p["material"] == "Plastic"
    key = (tuple(p["color"]), p["material"], round(p["transparency"], 2), night, studded)
    if key in mats:
        return mats[key]
    m = bpy.data.materials.new("m%d" % len(mats))
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    col = srgb(p["color"])
    bsdf.inputs["Base Color"].default_value = col
    mat = p["material"]
    img = stud_image() if studded else None
    if img is not None:
        # Stud MaterialVariants tile 1 stud per tile; box-project the shared stud tile in world space and tint by part colour.
        geo = nt.nodes.new("ShaderNodeNewGeometry")
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = img
        tex.projection = "BOX"
        tex.projection_blend = 0.2
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs["Factor"].default_value = 1.0
        mix.inputs[6].default_value = col
        nt.links.new(geo.outputs["Position"], tex.inputs["Vector"])
        nt.links.new(tex.outputs["Color"], mix.inputs[7])
        nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.32 if mat in ("Plastic", "SmoothPlastic") else 0.5
    # Roblox plastics have weak specular; Blender's default 0.5 level washes grazing water with sky.
    try:
        bsdf.inputs["Specular IOR Level"].default_value = 0.18
    except Exception:
        pass
    if mat == "Neon":
        bsdf.inputs["Emission Color"].default_value = col
        bsdf.inputs["Emission Strength"].default_value = 9.0 if night else 2.2
    if mat == "Glass":
        bsdf.inputs["Roughness"].default_value = 0.05
    if mat == "Foil" or mat == "Metal":
        bsdf.inputs["Metallic"].default_value = 0.8
    t = p["transparency"]
    if t > 0.01:
        bsdf.inputs["Alpha"].default_value = max(0.0, 1.0 - t)
        try:
            m.surface_render_method = arg("--alpha-mode", "DITHERED")
        except Exception:
            pass
    mats[key] = m
    return m

def visible(p, night):
    path = p["path"]
    if "WaterProps.Night." in path:
        return night
    if "WaterProps.Day." in path:
        return not night
    if p.get("attrs", {}).get("NightOnly"):
        return night
    if p.get("attrs", {}).get("DayOnly"):
        return not night
    if p["transparency"] < 0.98:
        return True
    if not night:
        return False
    return any(k in path for k in NIGHT_KEYS) and p["name"] not in ("Hit", "Pivot")

def lift(p, night):
    return 150 if night and "Night.Howl" in p["path"] else 0

def reveal_alpha(p, night):
    # Night-only parts are authored at Transparency 1; NightController shows them near opaque.
    # WaterSurface parts carry DayColor / NightColor attributes for day/night swap.
    attrs = p.get("attrs", {})
    q = p
    if p["transparency"] >= 0.98:
        q = dict(q)
        q["transparency"] = float(attrs.get("NightTransparency", 0.05))
    if night and "NightColor" in attrs:
        q = dict(q)
        q["color"] = attrs["NightColor"]
    elif not night and "DayColor" in attrs:
        q = dict(q)
        q["color"] = attrs["DayColor"]
    return q

DAY_GLOW = float(arg("--day-glow", "0.6"))

def build(night):
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    col = bpy.context.scene.collection
    units = {}
    for p in parts:
        if not visible(p, night):
            continue
        q = reveal_alpha(p, night)
        if not night and "NightGlow" in (p.get("tags") or []):
            q = dict(q)
            q["transparency"] = min(1.0, q["transparency"] + DAY_GLOW)
            if q["transparency"] >= 0.97:
                continue
        shape = p["shape"]
        if shape not in units:
            units[shape] = unit_mesh(shape)
        ob = bpy.data.objects.new(p["name"], units[shape])
        ob.material_slots  # ensure
        col.objects.link(ob)
        ob.active_material_index = 0
        if not ob.material_slots:
            ob.data.materials.clear() if False else None
        sx, sy, sz = p["size"]
        M = rbx_matrix(p["cf"])
        M[1][3] += lift(p, night)
        ob.matrix_world = C @ M @ Matrix.Diagonal((sx, sy, sz, 1))
        if len(ob.data.materials) == 0:
            ob.data.materials.append(None)
        ob.material_slots[0].link = "OBJECT"
        ob.material_slots[0].material = material(q, night)
        if q["material"] == "Neon" and night:
            pass

def preset(path):
    return data.get("presets", {}).get(path, {})

DAY = data.get("presets", {}).get("LightingContent.Presets.PebblePond.Clear", {})
NL = data.get("presets", {}).get("NightLook", {})

def lin(c, k=1.0):
    v = srgb(c)
    return (v[0] * k, v[1] * k, v[2] * k, 1.0)

def fog_params(night):
    if night:
        return (NL.get("colorR", 118), NL.get("colorG", 86), NL.get("colorB", 168)), float(NL.get("density", 0.42))
    c = DAY.get("Atmosphere_Color", [205, 230, 245])
    return tuple(c), float(DAY.get("Atmosphere_Density", 0.28))

def world(night):
    w = bpy.data.worlds.get("W") or bpy.data.worlds.new("W")
    bpy.context.scene.world = w
    w.use_nodes = True
    nt = w.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    nt.links.new(bg.outputs[0], out.inputs["Surface"])
    vol = nt.nodes.new("ShaderNodeVolumeScatter")
    if night:
        amb = (NL.get("outdoorR", 88), NL.get("outdoorG", 66), NL.get("outdoorB", 132))
        bg.inputs["Color"].default_value = lin(amb, 0.42)
        bg.inputs["Strength"].default_value = 1.0
        vol.inputs["Color"].default_value = (0.30, 0.16, 0.55, 1)
        vol.inputs["Density"].default_value = float(arg("--night-fog", "0.0035"))
    else:
        sky = nt.nodes.new("ShaderNodeTexSky")
        for t in ("MULTIPLE_SCATTERING", "SINGLE_SCATTERING", "HOSEK_WILKIE"):
            try:
                sky.sky_type = t
                break
            except Exception:
                pass
        try:
            sky.sun_elevation = math.radians(52)
            sky.sun_rotation = math.radians(200)
        except Exception:
            pass
        nt.links.new(sky.outputs[0], bg.inputs["Color"])
        bg.inputs["Strength"].default_value = float(arg("--sky", "0.16"))
        vol.inputs["Color"].default_value = (0.80, 0.90, 1.0, 1)
        vol.inputs["Density"].default_value = float(arg("--day-fog", "0.0006"))
    # Eevee world volumes render black headless on this Mac; fog is applied in post.py from a depth pass.

def lights(night):
    sun = bpy.data.lights.new("Sun", "SUN")
    if night:
        tint = (NL.get("tintR", 214), NL.get("tintG", 190), NL.get("tintB", 255))
        sun.color = lin(tint)[:3]
        sun.energy = float(arg("--moon", "0.85"))
        rot = (math.radians(55), 0, math.radians(140))
    else:
        sun.color = lin(DAY.get("ColorShift_Top", [255, 244, 220]))[:3]
        sun.energy = float(arg("--sun", "1.05")) * float(DAY.get("Brightness", 2.5))
        clock = float(DAY.get("ClockTime", 14))
        elev = max(8.0, 90 - abs(clock - 12.5) * 13)
        rot = (math.radians(90 - elev), 0, math.radians(200))
    sun.angle = math.radians(3)
    ob = bpy.data.objects.new("Sun", sun)
    ob.rotation_euler = rot
    bpy.context.scene.collection.objects.link(ob)
    if not night:
        fill = bpy.data.lights.new("Fill", "SUN")
        oa = DAY.get("OutdoorAmbient", [143, 163, 184])
        fill.color = lin(oa)[:3]
        fill.energy = 0.35 + (sum(oa) / 765.0) * 0.5
        fill.energy = 0.6
        fob = bpy.data.objects.new("Fill", fill)
        fob.rotation_euler = (math.radians(60), 0, math.radians(20))
        bpy.context.scene.collection.objects.link(fob)

def bounds():
    xs, zs = [], []
    for p in parts:
        if p["transparency"] < 0.98 and "Collision" not in p["path"] and p["size"][0] < 900 and p["size"][2] < 900:
            xs.append(p["cf"][0]); zs.append(p["cf"][2])
    return min(xs), max(xs), min(zs), max(zs)

def camera(view):
    cam = bpy.data.cameras.new("Cam")
    ob = bpy.data.objects.new("Cam", cam)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.scene.camera = ob
    cam.clip_end = 6000
    def look(eye_rbx, at_rbx, fov=62):
        eye = Vector((eye_rbx[0], -eye_rbx[2], eye_rbx[1]))
        at = Vector((at_rbx[0], -at_rbx[2], at_rbx[1]))
        ob.location = eye
        ob.rotation_euler = (at - eye).to_track_quat("-Z", "Y").to_euler()
        cam.angle = math.radians(fov)
    spawn = [float(v) for v in arg("--spawn", "16,17,-34").split(",")]
    target = [float(v) for v in arg("--target", "0,4,170").split(",")]
    if view in CAMS:
        c = CAMS[view]
        look(c["eye"], c["at"], c.get("fov", 58))
        return
    if view.startswith("topdown"):
        x0, x1, z0, z1 = bounds()
        cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
        cam.type = "ORTHO"
        cam.ortho_scale = max(x1 - x0, (z1 - z0) * RES[0] / RES[1]) * 1.06
        ob.location = (cx, -cz, 1500)
        ob.rotation_euler = (0, 0, math.radians(-90))
    elif view.startswith("spawn"):
        look(spawn, target, 64)
    else:
        x0, x1, z0, z1 = bounds()
        look(((x0 + x1) / 2 - 260, 330, z0 - 220), ((x0 + x1) / 2, 0, (z0 + z1) / 2), 50)

scene = bpy.context.scene
scene.render.engine = "BLENDER_EEVEE"
scene.render.film_transparent = False
try:
    scene.eevee.taa_render_samples = SAMPLES
    scene.eevee.use_shadows = True
    scene.eevee.use_raytracing = True
    scene.eevee.volumetric_end = 1400
    scene.eevee.volumetric_tile_size = "4"
except Exception as e:
    print("eevee opt", e)
try:
    scene.view_settings.view_transform = arg("--view", "Standard")
    scene.view_settings.look = "AgX - Medium High Contrast"
except Exception:
    try:
        scene.view_settings.look = "Medium High Contrast"
    except Exception:
        pass
scene.render.image_settings.file_format = "PNG"
scene.view_settings.exposure = float(arg("--exposure", "-0.6"))

last_night = None
for view in VIEWS:
    night = view.endswith("night")
    with open("%s/%s_%s_fog.json" % (OUT, PREFIX, view), "w") as fh:
        json.dump(dict(zip(("color", "density"), fog_params(night))), fh)
    if night != last_night:
        build(night)
        last_night = night
    for ob in list(bpy.data.objects):
        if ob.type in ("LIGHT", "CAMERA"):
            bpy.data.objects.remove(ob, do_unlink=True)
    world(night)
    lights(night)
    camera(view)
    w, h = (RES[1], RES[1]) if False else RES
    scene.render.resolution_x, scene.render.resolution_y = w, h
    scene.render.filepath = "%s/%s_%s.png" % (OUT, PREFIX, view)
    bpy.ops.render.render(write_still=True)
    print("WROTE", scene.render.filepath)
    # Depth pass: emission = view distance / FOG_FAR, written as <prefix>_<view>_depth.png for post.py fog.
    dm = bpy.data.materials.get("_depth") or bpy.data.materials.new("_depth")
    dnt = dm.node_tree
    dnt.nodes.clear()
    cd = dnt.nodes.new("ShaderNodeCameraData")
    mr = dnt.nodes.new("ShaderNodeMapRange")
    mr.inputs["From Min"].default_value = 0
    mr.inputs["From Max"].default_value = float(arg("--fog-far", "1400"))
    em = dnt.nodes.new("ShaderNodeEmission")
    mo = dnt.nodes.new("ShaderNodeOutputMaterial")
    dist = cd.outputs.get("View Distance") or cd.outputs[1]
    if view.startswith("topdown"):
        dist = cd.outputs.get("View Z Depth") or cd.outputs[1]
    dnt.links.new(dist, mr.inputs["Value"])
    dnt.links.new(mr.outputs["Result"], em.inputs["Color"])
    dnt.links.new(em.outputs[0], mo.inputs["Surface"])
    vl = bpy.context.view_layer
    wsave = scene.world
    dw = bpy.data.worlds.get("_dw") or bpy.data.worlds.new("_dw")
    dw.node_tree.nodes.clear() if dw.node_tree else None
    if dw.node_tree:
        o = dw.node_tree.nodes.new("ShaderNodeOutputWorld")
        bgn = dw.node_tree.nodes.new("ShaderNodeBackground")
        bgn.inputs["Color"].default_value = (1, 1, 1, 1)
        dw.node_tree.links.new(bgn.outputs[0], o.inputs["Surface"])
    scene.world = dw
    vl.material_override = dm
    vt, lk, ex = scene.view_settings.view_transform, scene.view_settings.look, scene.view_settings.exposure
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.exposure = 0
    samples = scene.eevee.taa_render_samples
    scene.eevee.taa_render_samples = 1
    scene.render.filepath = "%s/%s_%s_depth.png" % (OUT, PREFIX, view)
    bpy.ops.render.render(write_still=True)
    scene.eevee.taa_render_samples = samples
    vl.material_override = None
    scene.world = wsave
    scene.view_settings.view_transform = vt
    scene.view_settings.exposure = ex
    try:
        scene.view_settings.look = lk
    except Exception:
        pass
