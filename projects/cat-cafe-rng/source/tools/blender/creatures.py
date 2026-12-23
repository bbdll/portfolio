"""Mythic+ yaratıklar (Blender, ekransız): nadir kediler kendine özgü yaratıklara dönüşür (kitsune gerçek bir kitsune,
ejderha gerçek bir ejderha…). Metaball ile organik, dikişsiz chibi gövdeler; her parça bir kemiğe bağlı, kedi
iskeletinin kemik adlarıyla aynı (CatRig "yaratık" türü aynı pozları oynatır): body, head, earL/earR, legFL/legFR/
legHL/legHR, tail1, wingL/wingR. Anime dış çizgi: her kemiğin ters yüzlü kabuğu ("outline").
Eksen: x sağ, +y ÖN (yüz), z yukarı, ayaklar z = 0. Nesne adı "cr_<kedi>__<kemik>__<renk>".

  /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python tools/blender/creatures.py -- build/creatures [sheet|preview OUT.png id]
Çıktı: build/creatures/Yaratik.obj + skeleton.json (eklemler Roblox ekseninde: (x, z, −y), paletler, ofsetler).
"""
import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import decor as D  # noqa: E402
import accessories as A  # noqa: E402
import cats as K  # noqa: E402

PI = math.pi
VISIBLE = 0.67  # metaball: tek topun görünen yarıçapı ≈ 0.67 × etki yarıçapı (eşik 0.6, sertlik 2)
NO_OUTLINE = {"mouth", "noseTip", "iris", "whisker", "eye", "shine", "neon", "foxfire", "flame", "flameHot", "flameCore", "glow", "star", "halo", "blush",
              "glass", "sun", "ray", "orb", "auroraA", "auroraB", "auroraC", "moon", "lava", "bolt", "sparkle", "wisp"}
CREATURES = {}
_uid = [0]


def creature(cid, palette, joints):
    def deco(fn):
        CREATURES[cid] = (fn, palette, joints)
        return fn
    return deco


class Rig:
    def __init__(self):
        self.parts = {}  # (kemik, renk) → [nesne]
        self.fixed = set()  # son uzayda çizilen nesnelerin adları: catify taşımaz
        self.face = None  # (baş x, göz y, göz z, göz r): burun ve ağız buradan bulunur (kedi kafası yoksa)
        self.base = {}  # oyundaki kedinin parçaları: body/head/ears/legs/tail → renk anahtarları
        self.pending = []  # kedi kafası yoksa sonradan çizilecek eski yüz (gözler, allık)
        self.head_ref = None  # eski uzayda baş merkezi ve yarıçapı (ekler kedinin kafasına bu oranla taşınır)

    def add_fixed(self, bone, key, *objs):
        self.add(bone, key, *objs)
        for o in objs:
            self.fixed.add(o.name)

    def add(self, bone, key, *objs):
        for o in objs:
            if isinstance(o, (list, tuple)):
                self.add(bone, key, *o)
            elif o is not None:
                self.parts.setdefault((bone, key), []).append(o)


def blob(elems, res=0.045):
    """Metaball gövde: elems = [(tür, merkez, görünen yarıçap, ek)] tür: ball | ell (ek: ölçek xyz) | cap (ek: yarı boy,
    döndürme euler). Görünen ölçü verilir, etki yarıçapı içeride hesaplanır."""
    _uid[0] += 1
    mb = bpy.data.metaballs.new(f"mb{_uid[0]}")
    mb.resolution = res
    mb.render_resolution = res
    mb.threshold = 0.6
    for e in elems:
        kind, co, r = e[0], e[1], e[2]
        if kind == "ball":
            el = mb.elements.new(type="BALL")
        elif kind == "ell":
            el = mb.elements.new(type="ELLIPSOID")
            sx, sy, sz = e[3]
            el.size_x, el.size_y, el.size_z = sx, sy, sz
        else:
            el = mb.elements.new(type="CAPSULE")
            el.size_x = e[3]
            if len(e) > 4:
                el.rotation = Euler(e[4]).to_quaternion()
        el.co = co
        el.radius = r / VISIBLE
        el.stiffness = 2.0
    o = bpy.data.objects.new(f"mbo{_uid[0]}", mb)
    bpy.context.collection.objects.link(o)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.convert(target="MESH")
    m = bpy.context.active_object
    for p in m.data.polygons:
        p.use_smooth = True
    dec = m.modifiers.new("dec", "DECIMATE")
    dec.ratio = 0.22
    bpy.ops.object.modifier_apply(modifier="dec")
    return m


def cap_between(a, b, r):
    """a→b kapsülü (blob elemanı): merkez, yarı boy, döndürme."""
    va, vb = Vector(a), Vector(b)
    d = vb - va
    rot = d.to_track_quat("X", "Z").to_euler()
    return ("cap", tuple((va + vb) / 2), r, d.length / 2, tuple(rot))


EYE_BOOST = 1.22  # oyundaki mochi kediler gibi kocaman gözler


def eyes(R, *args, **kw):
    """Gözler: kedi kafası varsa oyundaki kedinin gözleri kullanılır; yoksa (kristal kediler) eski çizim."""
    R.pending.append((_draw_eyes, args, kw))


def _draw_eyes(R, head_c, spread, y, z, r=0.16, slant=0.0, iris=None, boost=EYE_BOOST):
    """İri anime gözler: siyah göz, iki parıltı; iris rengi verilirse alt yarıda renkli halka."""
    hx, hy, hz = head_c
    r *= boost
    spread *= 1.0 + (boost - 1.0) * 0.4
    if R.face is None:
        R.face = (hx, y, z, r)
    for s in (-1, 1):
        x = hx + s * spread
        R.add("head", "eye", D.ball(r, (x, y, z), (0.85, 0.45, 1.1), seg=16))
        if iris:
            R.add("head", "iris", D.ball(r * 0.62, (x, y + r * 0.28, z - r * 0.35), (0.9, 0.4, 0.7), seg=12))
        R.add("head", "shine", D.ball(r * 0.34, (x - s * r * 0.3 + r * 0.1, y + r * 0.42, z + r * 0.42), (1, 0.5, 1), seg=10))
        R.add("head", "shine", D.ball(r * 0.15, (x + s * r * 0.25, y + r * 0.42, z - r * 0.4), (1, 0.5, 1), seg=8))


def outline(obj, width=0.035):
    """Ters yüzlü kabuk (anime dış çizgi): normaller boyunca şişirilmiş, yüzleri ters çevrilmiş kopya."""
    dup = obj.copy()
    dup.data = obj.data.copy()
    bpy.context.collection.objects.link(dup)
    bm = bmesh.new()
    bm.from_mesh(dup.data)
    bm.normal_update()
    for v in bm.verts:
        v.co += v.normal * width
    bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bm.to_mesh(dup.data)
    bm.free()
    if len(dup.data.polygons) > 600:  # kabuk ince ayrıntı istemez
        bpy.context.view_layer.objects.active = dup
        dec = dup.modifiers.new("dec", "DECIMATE")
        dec.ratio = 0.5
    return dup


def curve_tube(points, radius, taper=None, res=8):
    """Değişken kalınlıklı eğri boru (alev, boynuz, kuyruk): taper = uçtaki yarıçap oranı."""
    cu = bpy.data.curves.new("kt", "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = radius
    cu.bevel_resolution = 3
    cu.resolution_u = res
    cu.use_fill_caps = True
    sp = cu.splines.new("BEZIER")
    sp.bezier_points.add(len(points) - 1)
    n = len(points)
    for i, (bp, p) in enumerate(zip(sp.bezier_points, points)):
        bp.co = p
        bp.handle_left_type = bp.handle_right_type = "AUTO"
        if taper is not None:
            bp.radius = 1 - (1 - taper) * (i / (n - 1))
    o = bpy.data.objects.new("kt", cu)
    bpy.context.collection.objects.link(o)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.convert(target="MESH")
    return D._finish(bpy.context.active_object, 0)


def feather_wing(R, bone, s, root, rows, key_cycle):
    """Yassı tüylü kanat: rows = [(tüy sayısı, uzunluk, genişlik, başlangıç açısı, adım, z kayması)]; tüyler
    kökten yelpaze gibi açılır, her sıra bir öncekinin önünde."""
    rx, ry, rz = root
    for r_i, (n, length, width, a0, step, dz) in enumerate(rows):
        for k in range(n):
            a = math.radians(a0 + k * step)
            L = length * (1 - k * 0.05)
            cx = rx + s * math.cos(a) * L * 0.55
            cz = rz + dz + math.sin(a) * L * 0.55
            o = D.ball(width, (cx, ry - 0.06 * r_i - 0.02 * k, cz), (L / width / 2, 0.28, 1.0), seg=14)
            o.rotation_euler = (0, -s * a, 0)
            R.add(bone, key_cycle[(r_i + k) % len(key_cycle)], o)


def cape(R, bone, key, top_y=0.55, top_z=1.72, w0=0.6, w1=0.72, drop=1.25, back=0.55, thick=0.06):
    """Omuzlardan dökülen pelerin: üst kenar boynun arkasında yarım halka, gövdeyi yanlardan sarar ve arkaya,
    yere doğru dökülür; etek kıvrımlı."""
    me = bpy.data.meshes.new("pelerin")
    bm = bmesh.new()
    rows = []
    nu, nv = 16, 10
    for j in range(nv + 1):
        v = j / nv
        row = []
        for i in range(nu + 1):
            u = i / nu  # 0..1 sol→sağ, yarım halka
            ang = PI * (0.05 + 0.9 * u)
            r = w0 * 0.75 + (w1 - w0 * 0.75) * v
            x = -math.cos(ang) * r
            y = top_y - math.sin(ang) * r * 0.9 - v * back * 1.4
            z = top_z - v * drop + 0.07 * math.sin(u * PI * 6) * v
            row.append(bm.verts.new((x, y, z)))
        rows.append(row)
    for j in range(nv):
        for i in range(nu):
            bm.faces.new((rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i]))
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("pelerin", me)
    bpy.context.collection.objects.link(o)
    sm = o.modifiers.new("kal", "SOLIDIFY")
    sm.thickness = thick
    sub = o.modifiers.new("yum", "SUBSURF")
    sub.levels = 1
    R.add(bone, key, D._finish(o, 0))

def band(r, h, t, x, y, z):
    """Taç bandı (açık halka) verilen merkezde."""
    o = A.ring_band(r, h, t, z)
    o.location = (x, y, z)
    return o


QUAD = {  # standart dört ayak eklemleri (Blender, ön +y)
    "body": (0, 0, 1.0), "head": (0, 1.05, 1.75), "earL": (-0.4, 1.05, 2.45), "earR": (0.4, 1.05, 2.45),
    "legFL": (-0.38, 0.62, 0.85), "legFR": (0.38, 0.62, 0.85), "legHL": (-0.42, -0.62, 0.85), "legHR": (0.42, -0.62, 0.85),
    "tail1": (0, -0.95, 1.15), "wingL": (-0.35, -0.05, 1.55), "wingR": (0.35, -0.05, 1.55),
}


def legs(R, key="fur", paw="furLight", thick=0.19, front_y=0.62, hind_y=-0.62, spread=0.38, hind_spread=0.42):
    """Oyundaki kedinin bacakları ve patileri (pati = eldiven kabuğu `paw` renginde)."""
    for bone in ("legFL", "legFR", "legHL", "legHR"):
        stub_leg(R, bone, 0, 0, key, paw, thick)


def stub_leg(R, bone, x, y, key, paw, thick=0.19):
    R.base.setdefault("legs", {})[bone] = (key, paw or key)


def _affine(anchor_old, anchor_new, scale):
    sx, sy, sz = scale if isinstance(scale, tuple) else (scale, scale, scale)
    return (Matrix.Translation(Vector(anchor_new)) @ Matrix.Diagonal((sx, sy, sz, 1.0))
            @ Matrix.Translation(-Vector(anchor_old)))


def face_details(R):
    """Oyundaki kediler gibi pembe burun ve ":3" ağız: baş yüzeyine önden ışın atılarak yerleştirilir."""
    if R.face is None:
        return
    keys = {k for (_, k) in R.parts}
    hx, ey, ez, er = R.face
    heads = [o for (b, k), lst in R.parts.items() if b == "head" and k not in NO_OUTLINE for o in lst if o.type == "MESH"]
    if not heads:
        return
    bpy.context.view_layer.update()

    def surface(x, z):
        best = None
        for o in heads:
            inv = o.matrix_world.inverted()
            org = inv @ Vector((x, ey + 3.0, z))
            d = (inv.to_3x3() @ Vector((0, -1, 0))).normalized()
            ok, loc, _n, _i = o.ray_cast(org, d)
            if ok:
                w = o.matrix_world @ loc
                if best is None or w.y > best.y:
                    best = w
        return best
    if "nose" not in keys:
        p = surface(hx, ez - er * 1.25)
        if p:
            R.add("head", "noseTip", D.ball(er * 0.26, (p.x, p.y + 0.02, p.z), (1.25, 0.7, 0.85), seg=12))
    if not keys & {"fang", "beak", "mouth"}:
        pts = []
        for i, u in enumerate((-1.0, -0.5, 0.0, 0.5, 1.0)):
            p = surface(hx + u * er * 0.62, ez - er * (1.66 if i % 2 else 1.5))
            if p is None:
                pts = []
                break
            pts.append((p.x, p.y + 0.012, p.z))
        if pts:
            R.add("head", "mouth", D.tube(pts, er * 0.06))


CHIBI_SKIP = set()  # (2026-09-30: Paw da oyundaki kedinin parçalarıyla kurulur)
CR_BREED = "_yaratik"
K.BREEDS[CR_BREED] = {"fur": (200, 200, 200), "accent": (150, 150, 150), "chest": (255, 255, 255), "iris": (90, 90, 90),
                      "shells": [("cat_head_muzzle", "chest"), ("cat_torso_bib", "chest"), ("cat_torso_belly", "chest"),
                                 ("cat_leg_front_mitt", "chest"), ("cat_leg_hind_mitt", "chest")]}
OLD_BODY = (Vector((-0.5, -1.05, 0.5)), Vector((0.5, 1.04, 1.64)))  # eski standart gövdenin kutusu (ekler buna göre)
_KIT = {}
_LAYOUT = {}


def cat_kit():
    if not _KIT:
        names = ["cat_torso", "cat_head", "cat_leg_front", "cat_leg_hind", "cat_ear_normal", "cat_tail_seg", "cat_tail_tip",
                 "cat_ear_normal_inner"]
        names += [n + "_hull" for n in names if n in K.PARTS]
        names += [sh for sh, _ in K.BREEDS[CR_BREED]["shells"]]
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
        _KIT["meshes"] = {n: K.build_mesh(n, counts, raw) for n in names}
        _KIT["anchors"] = K.face_anchors()
    return _KIT["meshes"], _KIT["anchors"]


FACE_ROLES = {"eye": "eye", "iris": "iris", "shine": "shine", "spark": "shine", "blush": "blush", "whisker": "whisker",
              "mouth": "mouth", "nose": "noseTip"}


def real_cat():
    """Oyundaki Blender kedisi, ayakta, orijinde, önü +y: [(rol, kemik, nesne)] (dış çizgi kabukları yok)."""
    meshes, anchors = cat_kit()
    prev = os.environ.get("KK_HULL")
    os.environ["KK_HULL"] = "0"
    before = set(bpy.context.scene.objects)
    K.assemble(meshes, anchors, dict(K.POSES["stand"]), CR_BREED)
    if prev is None:
        os.environ.pop("KK_HULL")
    else:
        os.environ["KK_HULL"] = prev
    out = []
    for o in [o for o in bpy.context.scene.objects if o not in before]:
        n = o.name.split(".")[0]
        side = "L" if o.matrix_world.translation.x < 0 else "R"
        if n == "cat_torso":
            out.append(("body", "body", o))
        elif n in ("cat_torso_bib", "cat_torso_belly"):
            out.append(("bodyLight", "body", o))
        elif n == "cat_head":
            out.append(("head", "head", o))
        elif n == "cat_head_muzzle":
            out.append(("headLight", "head", o))
        elif n == "cat_ear_normal":
            out.append(("ear", "ear" + side, o))
        elif n == "inner":
            out.append(("earInner", "ear" + side, o))
        elif n in ("cat_leg_front", "cat_leg_hind"):
            out.append(("leg", ("legF" if "front" in n else "legH") + side, o))
        elif n in ("cat_leg_front_mitt", "cat_leg_hind_mitt"):
            out.append(("paw", ("legF" if "front" in n else "legH") + side, o))
        elif n == "cat_tail_seg":
            out.append(("tail", "tail1", o))
        elif n == "cat_tail_tip":
            out.append(("tailTip", "tail1", o))
        elif n in FACE_ROLES:
            out.append((FACE_ROLES[n], "head", o))
        else:
            bpy.data.objects.remove(o, do_unlink=True)
    return out


def _bbox(objs):
    lo = Vector((1e9, 1e9, 1e9))
    hi = -lo
    for o in objs:
        for v in o.data.vertices:
            w = o.matrix_world @ v.co
            lo = Vector((min(lo[i], w[i]) for i in range(3)))
            hi = Vector((max(hi[i], w[i]) for i in range(3)))
    return lo, hi


def layout():
    """Oyundaki kedinin ölçüleri: baş kutusu, gövde kutusu, eklemler (nesne konumları = kemikler)."""
    if not _LAYOUT:
        parts = real_cat()
        lo, hi = _bbox([o for r, _, o in parts if r == "head"])
        _LAYOUT["head_c"], _LAYOUT["head_hw"] = (lo + hi) / 2, (hi.x - lo.x) / 2
        _LAYOUT["head_half"] = (hi - lo) / 2
        _LAYOUT["torso"] = _bbox([o for r, _, o in parts if r == "body"])
        J = {}
        tc = (_LAYOUT["torso"][0] + _LAYOUT["torso"][1]) / 2
        for r, bone, o in parts:
            loc = o.matrix_world.translation.copy()
            if r in ("body", "head", "ear", "leg"):
                J[bone] = loc
            elif r == "tail" and ("tail1" not in J or (loc - tc).length < (J["tail1"] - tc).length):
                J["tail1"] = loc
        _LAYOUT["J"] = J
        for _, _, o in parts:
            bpy.data.objects.remove(o, do_unlink=True)
    return _LAYOUT


def catify(R, joints, cid=None):
    """Yaratığı oyundaki kediye benzetir: kafa, yüz, gövde, bacak, kulak ve kuyruk oyundaki Blender kedisinin
    parçalarıdır (R.base); yaratığa özgü ekler (kanat, boynuz, taç, kuyruklar, alevler) eski uzaydan kedinin gerçek
    baş/gövde/bacak/kuyruk ölçülerine taşınır. Eklemler kedinin kemikleridir; "bodyLow" oturma zemini."""
    real = "head" in R.base and cid not in CHIBI_SKIP
    if not real:
        for fn, args, kw in R.pending:
            fn(R, *args, **kw)
        face_details(R)
    J = {b: Vector(p) for b, p in joints.items()}
    if cid in CHIBI_SKIP:
        out = {b: tuple(v) for b, v in J.items()}
    else:
        L = layout()
        c_old, r_old = R.head_ref or (Vector((0, 1.12, 1.95)), 0.64)
        s_h = L["head_hw"] / (r_old * 1.08)
        lo_t, hi_t = L["torso"]
        olo, ohi = OLD_BODY
        TB = _affine(olo, lo_t, tuple((hi_t[i] - lo_t[i]) / (ohi[i] - olo[i]) for i in range(3)))
        TH = _affine(c_old, L["head_c"], s_h)
        M = {"body": TB, "head": TH, "earL": TH, "earR": TH}
        jt = J.get("tail1", Vector((0, -0.95, 1.15)))
        M["tail1"] = _affine(jt, L["J"]["tail1"], s_h)
        for w in ("wingL", "wingR"):
            jw = J.get(w, Vector((0.35 if w == "wingR" else -0.35, -0.05, 1.55)))
            M[w] = _affine(jw, TB @ jw, s_h)
        for b in ("legFL", "legFR", "legHL", "legHR"):
            jo = J.get(b, Vector((0.4 if b.endswith("R") else -0.4, 0.62 if "F" in b else -0.62, 0.85)))
            jn = L["J"][b]
            sz = jn.z / max(jo.z, 0.1)
            M[b] = _affine(jo, jn, (max(sz, s_h * 0.9), max(sz, s_h * 0.9), sz))
        if real:  # eski yüz parçaları (elle eklenmiş allık, burun) yerine kedinin yüzü gelir
            for (bone, key) in [k for k in R.parts if k[0] == "head" and k[1] in ("blush", "nose", "noseTip", "eye", "iris")]:
                for o in R.parts.pop((bone, key)):
                    bpy.data.objects.remove(o, do_unlink=True)
        for (bone, key), lst in R.parts.items():
            m = M.get(bone, TB)
            for o in lst:
                if o.name in R.fixed:
                    continue
                bake_obj(o)
                o.data.transform(m)
                o.data.update()
        if real:
            ears = R.base.get("ears")
            lg = R.base.get("legs", {})
            for role, bone, o in real_cat():
                key = None
                if role in ("body", "bodyLight") and "body" in R.base:
                    key = R.base["body"][0 if role == "body" else 1]
                elif role in ("head", "headLight"):
                    key = R.base["head"][0 if role == "head" else 1]
                elif role in ("ear", "earInner") and ears:
                    key = ears[0 if role == "ear" else 1]
                    if ears[2] != 1.0:
                        j = L["J"][bone]
                        o.matrix_world = _affine(j, j, ears[2]) @ o.matrix_world
                elif role in ("leg", "paw") and bone in lg:
                    key = lg[bone][0 if role == "leg" else 1]
                elif role in ("tail", "tailTip") and "tail" in R.base:
                    key = R.base["tail"][0 if role == "tail" else 1]
                elif role in ("eye", "iris", "shine", "blush", "whisker", "mouth", "noseTip"):
                    key = role
                if key is None:
                    bpy.data.objects.remove(o, do_unlink=True)
                    continue
                bake_obj(o)
                o.data.materials.clear()  # renk anahtardan (paletten) gelir
                R.add(bone, key, o)
        out = {b: tuple(M.get(b, TB) @ j) for b, j in J.items()}
        for b in ("body", "head", "earL", "earR", "legFL", "legFR", "legHL", "legHR", "tail1"):
            if b in L["J"]:
                out[b] = tuple(L["J"][b])
    # gövdenin en alt noktası (CatRig.lowestPoint: otururken zemin)
    low = None
    for (bone, key), lst in R.parts.items():
        if bone != "body" or key in NO_OUTLINE:
            continue
        for o in lst:
            if o.type != "MESH":
                continue
            bake_obj(o)
            for v in o.data.vertices:
                w = o.matrix_world @ v.co
                if abs(w.x) < 0.35 and (low is None or w.z < low.z):
                    low = w.copy()
    b = out["body"]
    out["bodyLow"] = (b[0], b[1], low.z if low is not None else b[2] - 0.5)
    return out


def bake_obj(o):
    """Değiştiricileri ve dönüşümü ağa işler (tombullaştırma doğrudan köşelere uygulanır)."""
    if o.type != "MESH":
        return
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    for md in list(o.modifiers):
        try:
            bpy.ops.object.modifier_apply(modifier=md.name)
        except RuntimeError:
            o.modifiers.remove(md)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)


# ═════════════════════════════ DIVINE ═════════════════════════════════════════════════════════════════
@creature("myth_kitsune", {
    "fur": (255, 250, 245), "furLight": (255, 255, 255), "furShade": (255, 232, 222), "marking": (230, 45, 70),
    "earInner": (255, 185, 200), "foxfire": (110, 200, 255), "gold": (255, 205, 90), "eye": (40, 28, 48),
    "iris": (255, 190, 60), "shine": (255, 255, 255), "blush": (255, 150, 175), "nose": (60, 40, 50),
    "mask": (255, 252, 248), "rope": (230, 50, 70), "outline": (92, 58, 82),
}, QUAD)
def kitsune(R):
    # tombul kedi gövdesi, kabarık göğüs tüyü
    cat_body(R, "fur", "furShade", girth=0.52)
    # kedi başı (tilki burnu yok), kabarık yanak tüyleri
    cat_head(R, (0, 1.12, 1.95), 0.64, "fur", "furShade")
    eyes(R, (0, 1.12, 1.95), 0.27, 1.66, 2.0, r=0.14, iris=True)
    for s in (-1, 1):
        # kırmızı kitsune işaretleri: göz üstü çizgiler ve yanak
        R.add("head", "marking", D.ball(0.14, (s * 0.3, 1.6, 2.24), (1.4, 0.3, 0.32), seg=12))
        R.add("head", "marking", D.ball(0.1, (s * 0.5, 1.5, 1.86), (1.2, 0.3, 0.3), seg=10))
        R.add("head", "blush", D.ball(0.1, (s * 0.42, 1.58, 1.72), (1.1, 0.35, 0.6), seg=10))
    R.add("head", "marking", A.flat_mesh("isaret", [(0, 0.18), (0.08, 0), (0, -0.1), (-0.08, 0)], 0.03, loc=(0, 1.7, 2.36),
                                        rot=(-0.4, 0, 0)))
    # tilki maskesi (başın yanında)
    R.add("head", "mask", D.ball(0.24, (0.66, 1.0, 2.1), (0.35, 1.0, 1.15), seg=16))
    R.add("head", "marking", D.ball(0.05, (0.75, 1.12, 2.2), (0.3, 1.0, 1.0), seg=8))
    R.add("head", "marking", D.ball(0.05, (0.75, 0.9, 2.2), (0.3, 1.0, 1.0), seg=8))
    # uzun sivri kulaklar, kırmızı uçlu
    for s, bone in ((-1, "earL"), (1, "earR")):
        tilt = (0.1, s * -0.25, 0)
        R.add(bone, "fur", D.cyl(0.24, 0.85, (s * 0.4, 1.05, 2.72), 20, 0.04, r2=0.02, rot=tilt))
        R.add(bone, "earInner", D.cyl(0.14, 0.62, (s * 0.4, 1.12, 2.66), 16, 0.02, r2=0.01, rot=tilt))
        R.add(bone, "marking", D.cyl(0.09, 0.22, (s * (0.4 + 0.1), 1.07, 3.08), 12, 0.01, r2=0.01, rot=tilt))
    legs(R, paw="furShade", thick=0.17)
    # dokuz kuyruk: her biri ayrı kıvrılır (3B yelpaze), kökte ince, uçta kabarık; uçlarda mavi tilki ateşi
    for k in range(9):
        a = math.radians(-64 + k * 16)
        dx, dz = math.sin(a), math.cos(a)
        depth = (-0.25, 0.1, -0.1)[k % 3]
        base = (0, -0.95, 1.15)
        p1 = (dx * 0.45, -1.35 + depth * 0.3, 1.3 + dz * 0.35)
        p2 = (dx * 0.95, -1.7 + depth, 1.55 + dz * 0.8)
        p3 = (dx * 1.15 + dx * 0.15, -1.55 + depth, 2.05 + dz * 1.0)
        R.add("tail1", "fur", blob([cap_between(base, p1, 0.09), cap_between(p1, p2, 0.15), cap_between(p2, p3, 0.2),
                                    ("ball", p3, 0.21)], res=0.04))
        tip = (p3[0] + dx * 0.12, p3[1] + 0.05, p3[2] + 0.2)
        R.add("tail1", "furLight", D.ball(0.18, tip, (1, 1, 1.3), seg=14))
        R.add("tail1", "foxfire", D.ball(0.1, (tip[0] + dx * 0.08, tip[1], tip[2] + 0.2), (0.8, 0.8, 1.4), seg=10))
    # altın çıngıraklı ip tasma, omuzlarda süzülen tilki ateşleri
    R.add("body", "rope", D.torus(0.42, 0.05, (0, 0.72, 1.45), rot=(1.2, 0, 0), seg=36, minor=8))
    R.add("body", "gold", D.ball(0.12, (0, 1.12, 1.26), seg=14))
    for s in (-1, 1):
        R.add("body", "foxfire", D.ball(0.13, (s * 0.95, 0.3, 1.9), (0.9, 0.9, 1.3), seg=12))


@creature("myth_dragon", {
    "scale": (200, 62, 92), "belly": (255, 214, 170), "horn": (255, 238, 205), "membrane": (255, 150, 130),
    "spike": (255, 205, 120), "eye": (40, 28, 48), "iris": (255, 200, 60), "shine": (255, 255, 255),
    "blush": (255, 150, 175), "claw": (255, 240, 220), "flame": (255, 140, 50), "dark": (70, 30, 40),
    "outline": (92, 40, 60),
}, dict(QUAD, head=(0, 1.0, 1.8), tail1=(0, -1.0, 0.95), wingL=(-0.4, -0.1, 1.55), wingR=(0.4, -0.1, 1.55)))
def dragon(R):
    R.add("body", "scale", blob([("ell", (0, -0.05, 1.0), 0.72, (1.0, 1.3, 0.95)), ("ball", (0, 0.55, 1.25), 0.5)]))
    R.add("body", "belly", blob([("ell", (0, 0.45, 0.95), 0.5, (0.8, 0.55, 1.1))]))
    for k in range(4):
        R.add("body", "belly", D.torus(0.3 - k * 0.03, 0.02, (0, 0.72, 1.3 - k * 0.22), rot=(1.35, 0, 0), seg=20, minor=5))
    # sırt dikenleri
    for k in range(5):
        y = 0.45 - k * 0.32
        R.add("body", "spike", D.cyl(0.11, 0.3, (0, y, 1.72 - k * 0.1), 4, 0.0, r2=0.0, rot=(-0.3, 0, 0)))
    cat_head(R, (0, 1.05, 1.95), 0.62, "scale", "belly")
    for s in (-1, 1):
        R.add("head", "blush", D.ball(0.1, (s * 0.42, 1.52, 1.72), (1.1, 0.35, 0.6), seg=10))
    eyes(R, (0, 1.05, 1.95), 0.27, 1.6, 2.0, r=0.15, iris=True)
    for s, bone in ((-1, "earL"), (1, "earR")):
        R.add(bone, "horn", curve_tube([(s * 0.35, 0.95, 2.3), (s * 0.5, 0.7, 2.6), (s * 0.45, 0.35, 2.75), (s * 0.3, 0.15, 2.7)], 0.12, taper=0.1))
        R.add(bone, "membrane", A.flat_mesh("yuzgec", [(0, 0), (0.35, 0.18), (0.45, -0.12), (0.2, -0.3)], 0.04,
                                           loc=(s * 0.6, 0.95, 2.05), rot=(0, 0, s * 0.3)))
    legs(R, key="scale", paw="belly", thick=0.21)
    for bone, x, y in (("legFL", -0.38, 0.62), ("legFR", 0.38, 0.62), ("legHL", -0.42, -0.62), ("legHR", 0.42, -0.62)):
        for c in (-0.1, 0.0, 0.1):
            R.add(bone, "claw", D.cyl(0.04, 0.12, (x + c, y + 0.3, 0.1), 8, 0.0, r2=0.0, rot=(PI / 2, 0, 0)))
    tail = [(0, -0.95, 0.95), (0, -1.5, 0.75), (0, -2.1, 0.6), (0, -2.6, 0.7)]
    R.add("tail1", "scale", blob([cap_between(tail[0], tail[1], 0.3), cap_between(tail[1], tail[2], 0.22),
                                  cap_between(tail[2], tail[3], 0.14)]))
    R.add("tail1", "spike", A.flat_mesh("maca", [(0, 0.4), (0.25, 0.05), (0.08, 0.0), (0, -0.12), (-0.08, 0.0), (-0.25, 0.05)],
                                        0.07, loc=(0, -2.75, 0.75), rot=(PI / 2, 0, 0)))
    for k in range(4):
        y = -1.2 - k * 0.38
        R.add("tail1", "spike", D.cyl(0.08, 0.22, (0, y, 0.98 - k * 0.1), 4, 0.0, r2=0.0, rot=(-0.4, 0, 0)))
    for s, bone in ((-1, "wingL"), (1, "wingR")):
        root = (s * 0.35, -0.1, 1.55)
        hub = (s * 1.35, -0.4, 2.55)
        tips = [(s * 2.15, -0.7, 2.7), (s * 2.35, -0.95, 1.9), (s * 2.0, -1.05, 1.25), (s * 1.3, -0.8, 0.95)]
        R.add(bone, "scale", blob([cap_between(root, hub, 0.1), cap_between(hub, tips[0], 0.07)]))
        for t in tips[1:]:
            R.add(bone, "scale", blob([cap_between(hub, t, 0.05)]))
        me = bpy.data.meshes.new("zar")
        bm = bmesh.new()
        h = bm.verts.new(hub)
        edge = [bm.verts.new(root)] + [bm.verts.new(t) for t in tips]
        for i in range(len(edge) - 1):
            mid = (Vector(edge[i].co) + Vector(edge[i + 1].co)) / 2
            sag = bm.verts.new(tuple(mid + (Vector(h.co) - mid) * 0.22))
            for tri in ((h, edge[i], sag), (h, sag, edge[i + 1])):
                bm.faces.new(tri if s > 0 else tuple(reversed(tri)))
        bm.to_mesh(me)
        bm.free()
        o = bpy.data.objects.new("zar", me)
        bpy.context.collection.objects.link(o)
        sm = o.modifiers.new("kal", "SOLIDIFY")
        sm.thickness = 0.05
        R.add(bone, "membrane", D._finish(o, 0))
        R.add(bone, "claw", D.cyl(0.05, 0.22, (s * 1.35, -0.4, 2.72), 8, 0.0, r2=0.0))


@creature("myth_phoenix", {
    "body": (255, 140, 60), "bodyLight": (255, 205, 120), "flame": (255, 110, 40), "flameHot": (255, 175, 60),
    "flameCore": (255, 240, 150), "beak": (255, 215, 90), "eye": (40, 28, 48), "shine": (255, 255, 255),
    "blush": (255, 150, 150), "leg": (255, 190, 80), "outline": (110, 40, 30),
    "earInner": (255, 200, 150),
}, dict(QUAD, wingL=(-0.45, -0.05, 1.5), wingR=(0.45, -0.05, 1.5)))
def phoenix(R):
    # tombul alev kedisi: sıcak turuncu tüy, sarı göğüs, alev tepe, alev kanatlar ve alev kuyruk
    cat_body(R, "body", "bodyLight", girth=0.54)
    cat_head(R, (0, 1.1, 1.95), 0.64, "body", "bodyLight")
    eyes(R, (0, 1.1, 1.95), 0.28, 1.66, 2.0, r=0.14)
    blushes(R, (0, 1.1, 1.95), 0.64)
    cat_ears(R, (0, 1.1, 1.95), 0.64, "body", "earInner")
    # alev tepe tüyleri (kulakların arasında)
    for k, (x, lean) in enumerate(((-0.14, -0.3), (0.0, 0.0), (0.14, 0.3))):
        bone = "earL" if x < 0 else "earR"
        pts = [(x, 1.05, 2.5), (x + lean * 0.3, 0.9, 2.85), (x + lean * 0.6, 0.65, 3.12)]
        R.add(bone, "flame", curve_tube(pts, 0.12, taper=0.1))
        R.add(bone, "flameCore", curve_tube([(x, 1.05, 2.5), (x + lean * 0.2, 0.95, 2.75)], 0.06, taper=0.1))
    legs(R, key="body", paw="bodyLight", thick=0.18)
    for s, bone in ((-1, "wingL"), (1, "wingR")):
        for k in range(9):
            a = math.radians(-15 + k * 13)
            L = 1.7 * (1 - k * 0.05)
            base = (s * 0.45, -0.05 - 0.02 * k, 1.5)
            tip = (s * (0.45 + math.cos(a) * L), -0.35 - 0.04 * k, 1.5 + math.sin(a) * L + 0.4)
            mid = (s * (0.45 + math.cos(a) * L * 0.5), -0.2, 1.5 + math.sin(a) * L * 0.5 + 0.3)
            R.add(bone, ("flame", "flameHot")[k % 2], curve_tube([base, mid, tip], 0.15, taper=0.05))
        for k in range(4):
            a = math.radians(5 + k * 18)
            R.add(bone, "flameCore", curve_tube([(s * 0.45, 0.0, 1.5), (s * (0.45 + math.cos(a) * 0.5), -0.1, 1.75 + math.sin(a) * 0.5),
                                                   (s * (0.45 + math.cos(a) * 0.9), -0.15, 1.95 + math.sin(a) * 0.9)], 0.08, taper=0.05))
    for k in range(5):
        a = math.radians(-40 + k * 20)
        pts = [(0, -0.95, 1.15), (math.sin(a) * 0.5, -1.5, 0.95), (math.sin(a) * 0.9, -2.0, 0.8 + 0.1 * k), (math.sin(a) * 1.1, -2.4, 1.0)]
        R.add("tail1", ("flame", "flameHot", "flameCore")[k % 3], curve_tube(pts, 0.13, taper=0.1))


@creature("myth_seraph", {
    "fur": (255, 252, 245), "furShade": (255, 238, 215), "wing": (255, 255, 255), "wing2": (255, 246, 220),
    "gold": (255, 205, 90), "halo": (255, 225, 120), "glow": (255, 235, 160), "eye": (40, 28, 48),
    "iris": (255, 200, 80), "shine": (255, 255, 255), "blush": (255, 170, 190), "earInner": (255, 200, 215),
    "sash": (150, 200, 255), "outline": (120, 90, 70),
}, dict(QUAD, wingL=(-0.35, -0.05, 1.6), wingR=(0.35, -0.05, 1.6)))
def seraph(R):
    cat_body(R, "fur", "furShade")
    R.add("body", "sash", D.torus(0.55, 0.06, (0, 0.0, 1.05), rot=(0.1, 0.6, 0), seg=40, minor=8))
    cat_head(R, (0, 1.1, 1.95), 0.66, "fur", "furShade")
    eyes(R, (0, 1.1, 1.95), 0.3, 1.66, 1.98, r=0.16, iris=True)
    for s in (-1, 1):
        R.add("head", "blush", D.ball(0.1, (s * 0.46, 1.62, 1.75), (1.1, 0.35, 0.6), seg=10))
    R.add("head", "gold", A.flat_mesh("yildiz", A.star_outline(0.1, 0.04), 0.03, loc=(0, 1.72, 2.3)))
    R.add("head", "halo", D.torus(0.48, 0.07, (0, 0.95, 3.0), rot=(0.25, 0, 0), seg=48, minor=10))
    cat_ears(R, (0, 1.1, 1.95), 0.66, "fur", "earInner")
    legs(R, paw="furShade", thick=0.17)
    cat_tail(R, "fur", "furShade")
    # üç çift kanat (seraf): üst, orta, alt; yassı tüyler
    for s_, bone in ((-1, "wingL"), (1, "wingR")):
        feather_wing(R, bone, s_, (s_ * 0.35, -0.08, 1.95), [(6, 1.4, 0.16, 25, 12, 0.0)], ("wing", "wing2"))
        feather_wing(R, bone, s_, (s_ * 0.35, -0.14, 1.6), [(7, 1.75, 0.18, 0, 11, 0.0)], ("wing", "wing2"))
        feather_wing(R, bone, s_, (s_ * 0.35, -0.2, 1.3), [(5, 1.15, 0.15, -28, 12, 0.0)], ("wing2", "wing"))
        for z in (1.95, 1.6, 1.3):
            R.add(bone, "gold", D.ball(0.07, (s_ * 0.38, -0.1, z), seg=10))


@creature("myth_royal_emperor", {
    "fur": (250, 243, 230), "furShade": (240, 225, 200), "mane": (255, 195, 110), "maneDark": (230, 150, 70),
    "gold": (255, 205, 90), "gem": (255, 70, 110), "gem2": (100, 190, 255), "velvet": (180, 30, 60),
    "ermine": (255, 255, 255), "dark": (40, 30, 40), "eye": (40, 28, 48), "iris": (140, 90, 40),
    "shine": (255, 255, 255), "blush": (255, 160, 170), "nose": (180, 110, 110), "outline": (100, 70, 50),
}, QUAD)
def emperor(R):
    cat_body(R, "fur", "furShade")
    # kraliyet pelerini + hermin yaka
    cape(R, "body", "velvet")
    R.add("body", "ermine", blob([("ell", (0, 0.6, 1.72), 0.3, (2.4, 1.0, 0.7))]))
    # yele: başın çevresinde kabarık halka
    mane = []
    for i in range(18):
        a = i / 18 * 2 * PI
        mane.append(("ball", (math.cos(a) * 0.72, 1.0 + math.sin(a) * 0.1 - 0.05, 1.95 + math.sin(a) * 0.72), 0.3))
    R.add("head", "mane", blob(mane, res=0.05))
    R.add("head", "maneDark", blob([("ball", (math.cos(a) * 0.8, 0.85, 1.95 + math.sin(a) * 0.8), 0.2)
                                    for a in [i / 12 * 2 * PI + 0.2 for i in range(12)]], res=0.05))
    cat_head(R, (0, 1.15, 1.95), 0.58, "fur", "furShade")
    eyes(R, (0, 1.15, 1.95), 0.26, 1.64, 2.02, r=0.14, iris=True)
    for s in (-1, 1):
        R.add("head", "blush", D.ball(0.09, (s * 0.42, 1.62, 1.75), (1.1, 0.35, 0.6), seg=10))
    # taç
    R.add("head", "gold", band(0.36, 0.26, 0.05, 0, 1.05, 2.62))
    R.add("head", "velvet", D.ball(0.32, (0, 1.05, 2.72), (1, 1, 0.55), seg=16))
    for i in range(6):
        a = i / 6 * 2 * PI + PI / 2
        x, y = math.cos(a) * 0.36, 1.05 + math.sin(a) * 0.36
        R.add("head", "gold", D.cyl(0.08, 0.24, (x, y, 2.85), 10, 0.0, r2=0.02))
        R.add("head", "gem" if i % 2 else "gem2", D.ball(0.05, (x * 1.08, 1.05 + (y - 1.05) * 1.08, 2.62), seg=10))
    for s, bone in ((-1, "earL"), (1, "earR")):
        R.add(bone, "fur", D.ball(0.2, (s * 0.52, 1.05, 2.45), (1, 0.6, 1), seg=14))
    legs(R, paw="furShade", thick=0.2)
    cat_tail(R, "fur", "mane")


# ═════════════════════════════ CELESTIAL ══════════════════════════════════════════════════════════════
@creature("celestial_starlight", {
    "body": (225, 215, 255), "bodyLight": (245, 240, 255), "star": (255, 240, 150), "neon": (200, 170, 255),
    "glow": (255, 250, 220), "eye": (40, 28, 70), "iris": (170, 130, 255), "shine": (255, 255, 255),
    "blush": (255, 170, 210), "earInner": (255, 200, 240), "outline": (90, 60, 140),
}, QUAD)
def starlight(R):
    cat_body(R, "body", "bodyLight")
    for (x, y, z, s) in ((0.45, -0.1, 1.35, 0.12), (-0.4, -0.4, 1.3, 0.1), (0.2, 0.2, 1.55, 0.08), (-0.3, 0.3, 1.45, 0.09)):
        R.add("body", "star", A.flat_mesh("yildiz", A.star_outline(s, s * 0.4), 0.03, loc=(x, y, z), rot=(0, x * 1.4, 0)))
    cat_head(R, (0, 1.1, 1.95), 0.64, "body", "bodyLight")
    eyes(R, (0, 1.1, 1.95), 0.3, 1.65, 1.98, r=0.17, iris=True)
    for s in (-1, 1):
        R.add("head", "blush", D.ball(0.1, (s * 0.46, 1.6, 1.74), (1.1, 0.35, 0.6), seg=10))
    # yıldız tacı
    for k in range(5):
        a = math.radians(-50 + k * 25)
        R.add("head", "star", A.flat_mesh("yildiz", A.star_outline(0.16 if k == 2 else 0.11, 0.06 if k == 2 else 0.045), 0.05,
                                          loc=(math.sin(a) * 0.55, 1.0, 2.55 + math.cos(a) * 0.35), rot=(0, -a, 0)))
    cat_ears(R, (0, 1.1, 1.95), 0.64, "body", "earInner")
    legs(R, key="body", paw="bodyLight", thick=0.16)
    # üç kuyruklu yıldız kuyruğu
    for k, a in enumerate((-0.45, 0.0, 0.45)):
        pts = [(0, -0.95, 1.15), (math.sin(a) * 0.4, -1.5, 1.5), (math.sin(a) * 0.8, -2.1, 1.75), (math.sin(a) * 1.0, -2.7, 1.9)]
        R.add("tail1", "neon", curve_tube(pts, 0.14, taper=0.05))
        R.add("tail1", "star", A.flat_mesh("yildiz", A.star_outline(0.14, 0.06), 0.05, loc=pts[1], rot=(0, a, 0)))
    for (x, y, z) in ((0.95, 0.4, 2.3), (-1.0, 0.0, 2.1), (0.8, -0.7, 2.6)):
        R.add("body", "glow", D.ball(0.1, (x, y, z), seg=12))


@creature("celestial_cosmos_emperor", {
    "body": (70, 45, 140), "bodyLight": (120, 90, 200), "nebula": (230, 120, 255), "nebula2": (120, 180, 255),
    "star": (255, 240, 160), "gold": (255, 205, 90), "planet": (255, 170, 120), "ring": (255, 220, 160),
    "eye": (20, 10, 40), "iris": (120, 220, 255), "shine": (255, 255, 255), "blush": (255, 140, 200),
    "cape": (40, 25, 90), "capeInner": (130, 80, 220), "outline": (30, 15, 60),
}, QUAD)
def cosmos(R):
    cat_body(R, "body", "bodyLight")
    # nebula yele
    mane = []
    for i in range(16):
        a = i / 16 * 2 * PI
        mane.append(("ball", (math.cos(a) * 0.74, 0.98, 1.95 + math.sin(a) * 0.74), 0.3))
    R.add("head", "nebula", blob(mane, res=0.05))
    R.add("head", "nebula2", blob([("ball", (math.cos(a) * 0.86, 0.85, 1.95 + math.sin(a) * 0.86), 0.2)
                                   for a in [i / 10 * 2 * PI + 0.3 for i in range(10)]], res=0.05))
    cat_head(R, (0, 1.15, 1.95), 0.6, "body", "bodyLight")
    eyes(R, (0, 1.15, 1.95), 0.27, 1.64, 2.02, r=0.16, iris=True)
    # gezegen tacı
    R.add("head", "gold", band(0.34, 0.2, 0.05, 0, 1.05, 2.62))
    for i in range(5):
        a = i / 5 * 2 * PI + PI / 2
        x, y = math.cos(a) * 0.36, 1.05 + math.sin(a) * 0.36
        R.add("head", "planet" if i % 2 else "nebula2", D.ball(0.09, (x, y, 2.86), seg=12))
        R.add("head", "ring", D.torus(0.14, 0.015, (x, y, 2.86), rot=(1.1, 0, a), seg=20, minor=4))
    for s, bone in ((-1, "earL"), (1, "earR")):
        R.add(bone, "body", D.ball(0.2, (s * 0.54, 1.05, 2.45), (1, 0.6, 1), seg=14))
    legs(R, key="body", paw="bodyLight", thick=0.2)
    # yıldızlı pelerin
    cape(R, "body", "cape", w1=0.8)
    for (x, y, z) in ((-0.5, -0.4, 1.35), (0.4, -0.7, 1.05), (-0.2, -1.0, 0.85), (0.6, -0.2, 1.45), (0.0, -0.55, 1.3)):
        R.add("body", "star", A.flat_mesh("yildiz", A.star_outline(0.08, 0.03), 0.03, loc=(x, y + 0.02, z + 0.08)))
    R.add("body", "planet", D.ball(0.18, (1.1, 0.2, 2.3), seg=16))
    R.add("body", "ring", D.torus(0.3, 0.025, (1.1, 0.2, 2.3), rot=(1.15, 0, 0.4), seg=28, minor=5))
    cat_tail(R, "body", "nebula")


@creature("celestial_eternal_sun", {
    "body": (255, 215, 120), "bodyLight": (255, 240, 190), "sun": (255, 200, 70), "ray": (255, 150, 40),
    "flame": (255, 120, 40), "flameCore": (255, 245, 170), "gold": (255, 205, 90), "eye": (60, 30, 20),
    "iris": (255, 120, 40), "shine": (255, 255, 255), "blush": (255, 150, 120), "wing": (255, 245, 200),
    "outline": (140, 70, 30),
}, dict(QUAD, wingL=(-0.35, -0.05, 1.6), wingR=(0.35, -0.05, 1.6)))
def eternal_sun(R):
    cat_body(R, "body", "bodyLight")
    # güneş diski ve ışınları (başın arkasında)
    R.add("head", "sun", D.cyl(0.95, 0.08, (0, 0.55, 2.05), 48, 0.03, rot=(PI / 2, 0, 0)))
    for i in range(16):
        a = i / 16 * 2 * PI
        L = 0.5 if i % 2 == 0 else 0.32
        R.add("head", "ray", A.flat_mesh("isin", [(-0.1, 0), (0.1, 0), (0, L)], 0.05,
                                        loc=(math.cos(a) * 0.95, 0.5, 2.05 + math.sin(a) * 0.95), rot=(0, a - PI / 2, 0)))
    # alev yele
    for i in range(12):
        a = i / 12 * 2 * PI
        pts = [(math.cos(a) * 0.6, 0.95, 1.95 + math.sin(a) * 0.6), (math.cos(a) * 0.85, 0.85, 1.95 + math.sin(a) * 0.85 + 0.1),
               (math.cos(a) * 1.0, 0.8, 1.95 + math.sin(a) * 1.0 + 0.25)]
        R.add("head", "flame" if i % 2 else "flameCore", curve_tube(pts, 0.14, taper=0.1))
    cat_head(R, (0, 1.15, 1.95), 0.6, "body", "bodyLight")
    eyes(R, (0, 1.15, 1.95), 0.27, 1.64, 2.02, r=0.16, iris=True)
    cat_ears(R, (0, 1.15, 1.95), 0.6, "body", "earInner", size=0.9)
    legs(R, key="body", paw="bodyLight", thick=0.19)
    for s, bone in ((-1, "wingL"), (1, "wingR")):
        feather_wing(R, bone, s, (s * 0.35, -0.08, 1.6), [(7, 1.7, 0.17, -5, 13, 0.0), (5, 1.05, 0.14, 5, 15, 0.05)],
                     ("wing", "sun"))
    cat_tail(R, "body", "flame")


# ═════════════════════════════ SECRET ═════════════════════════════════════════════════════════════════
def cat_head(R, c, r, key, light=None, snout=True):
    """Oyundaki kedinin başı (mochi kafa, ağız çıkıntısı, yüz). c, r: eski uzayda baş (ekler buna göre çizilmiş)."""
    R.base["head"] = (key, light or key)
    R.head_ref = (Vector(c), r)


def cat_ears(R, c, r, key, inner, size=1.0, spread=0.62, tilt=0.0):
    R.base["ears"] = (key, inner, size)


def cat_body(R, key, light, chest=True, girth=0.5):
    R.base["body"] = (key, light if chest else key)


def cat_tail(R, key, tip=None, curl=1.0, r=0.14):
    R.base["tail"] = (key, tip or key)


def blushes(R, *args, **kw):
    R.pending.append((_draw_blushes, args, kw))


def _draw_blushes(R, c, r):
    x, y, z = c
    for s_ in (-1, 1):
        R.add("head", "blush", D.ball(0.1, (x + s_ * r * 0.72, y + r * 0.72, z - r * 0.3), (1.1, 0.35, 0.6), seg=10))


def bat_wing(R, bone, s_, root, key, size=1.0, arm="dark"):
    pts = [(0, 0.08), (0.25, 0.32), (0.6, 0.38), (0.9, 0.22), (0.85, 0.0), (0.7, 0.07), (0.6, -0.1), (0.44, -0.03),
           (0.3, -0.18), (0.15, -0.05), (0, -0.1)]
    o = A.flat_mesh("kanat", [(s_ * x * 1.6 * size, z * 1.6 * size) for x, z in pts], 0.05, loc=root, rot=(0, -s_ * 0.3, -s_ * 0.3))
    R.add(bone, key, o)
    R.add(bone, arm, curve_tube([root, (root[0] + s_ * 0.6 * size, root[1] - 0.1, root[2] + 0.55 * size),
                                 (root[0] + s_ * 1.35 * size, root[1] - 0.25, root[2] + 0.45 * size)], 0.035, taper=0.4))


STD = dict(QUAD)
CAT_PAL = {"eye": (40, 28, 48), "shine": (255, 255, 255), "blush": (255, 150, 175), "dark": (60, 40, 55)}


@creature("myth_angel", dict(CAT_PAL, fur=(255, 253, 250), furLight=(255, 244, 232), earInner=(255, 200, 215), wing=(255, 255, 255),
                             wing2=(255, 245, 225), halo=(255, 225, 120), gold=(255, 205, 90), robe=(190, 225, 255), iris=(120, 190, 255),
                             outline=(120, 100, 110)), STD)
def angel(R):
    cat_body(R, "fur", "furLight")
    R.add("body", "robe", blob([("ell", (0, 0.05, 1.0), 0.62, (1.05, 1.2, 0.7))]))
    R.add("body", "gold", D.torus(0.5, 0.04, (0, 0.05, 1.3), rot=(0.1, 0, 0), seg=40, minor=6))
    cat_head(R, (0, 1.1, 1.95), 0.66, "fur", "furLight")
    eyes(R, (0, 1.1, 1.95), 0.3, 1.66, 1.98, r=0.16, iris=True)
    blushes(R, (0, 1.1, 1.95), 0.66)
    cat_ears(R, (0, 1.1, 1.95), 0.66, "fur", "earInner")
    R.add("head", "halo", D.torus(0.42, 0.06, (0, 1.0, 2.85), rot=(0.2, 0, 0), seg=48, minor=10))
    legs(R, paw="furLight", thick=0.16)
    cat_tail(R, "fur", "furLight", curl=0.8)
    for s_, bone in ((-1, "wingL"), (1, "wingR")):
        feather_wing(R, bone, s_, (s_ * 0.35, -0.08, 1.6), [(7, 1.6, 0.17, 0, 13, 0.0), (5, 0.95, 0.14, 8, 15, 0.08)], ("wing", "wing2"))


@creature("myth_devil", dict(CAT_PAL, fur=(150, 30, 55), furLight=(210, 70, 90), earInner=(255, 120, 130), horn=(40, 20, 30),
                             wing=(90, 20, 40), iris=(255, 210, 60), fang=(255, 255, 255), fork=(60, 40, 50), fire=(255, 110, 40),
                             outline=(40, 10, 20)), STD)
def devil(R):
    cat_body(R, "fur", "furLight", girth=0.46)
    cat_head(R, (0, 1.1, 1.95), 0.62, "fur", "furLight")
    eyes(R, (0, 1.1, 1.95), 0.28, 1.62, 1.98, r=0.15, iris=True)
    blushes(R, (0, 1.1, 1.95), 0.62)
    for s_ in (-1, 1):
        R.add("head", "fang", D.cyl(0.035, 0.1, (s_ * 0.08, 1.72, 1.58), 8, 0.0, r2=0.0, rot=(PI, 0, 0)))
    for s_, bone in ((-1, "earL"), (1, "earR")):
        R.add(bone, "fur", D.wedge_ear(s_ * 0.44, 1.05, 2.35, 0.62, 0.28, tilt=-s_ * 0.2))
        R.add(bone, "earInner", D.wedge_ear(s_ * 0.44, 1.18, 2.4, 0.36, 0.08, tilt=-s_ * 0.2))
        R.add(bone, "horn", curve_tube([(s_ * 0.25, 1.15, 2.4), (s_ * 0.3, 1.1, 2.72), (s_ * 0.2, 1.2, 2.95)], 0.09, taper=0.1))
    legs(R, paw="horn", thick=0.15)
    R.add("tail1", "fur", curve_tube([(0, -0.95, 1.15), (0.2, -1.5, 1.2), (-0.1, -1.9, 1.55), (0.1, -2.05, 1.95)], 0.07, taper=0.6))
    R.add("tail1", "horn", A.flat_mesh("maca", [(0, 0.35), (0.22, 0.05), (0.08, 0.0), (0.02, -0.12), (-0.02, -0.12), (-0.08, 0.0),
                                                (-0.22, 0.05)], 0.06, loc=(0.1, -2.08, 2.1)))
    for s_, bone in ((-1, "wingL"), (1, "wingR")):
        bat_wing(R, bone, s_, (s_ * 0.3, -0.1, 1.5), "wing", 0.9, arm="horn")
    # küçük üç çatallı mızrak (gövdede, sağ omuz)
    R.add("body", "fork", D.cyl(0.035, 1.6, (0.62, 0.3, 1.25), 8, 0.0, rot=(0.25, 0, 0)))
    for dx in (-0.12, 0.0, 0.12):
        R.add("body", "fork", D.cyl(0.03, 0.25, (0.62 + dx, 0.5, 2.05), 6, 0.0, r2=0.0))


@creature("myth_unicorn", dict(CAT_PAL, fur=(255, 250, 252), furLight=(255, 238, 245), earInner=(255, 200, 220), horn=(255, 236, 190),
                               gold=(255, 205, 90), maneA=(255, 170, 210), maneB=(180, 200, 255), maneC=(200, 245, 210), maneD=(255, 230, 150),
                               hoof=(210, 180, 230), iris=(200, 130, 255), outline=(120, 90, 130)),
          dict(QUAD, head=(0, 1.15, 1.85)))
def unicorn(R):
    cat_body(R, "fur", "furLight", girth=0.52)
    cat_head(R, (0, 1.1, 1.95), 0.6, "fur", "furLight")
    eyes(R, (0, 1.1, 1.95), 0.3, 1.58, 2.0, r=0.16, iris=True)
    blushes(R, (0, 1.1, 1.95), 0.6)
    cone, ridge = None, None
    cone = D.cyl(0.13, 0.85, (0, 1.4, 2.72), 24, 0.02, r2=0.02, rot=(0.45, 0, 0))
    R.add("head", "horn", cone)
    pts = []
    for i in range(41):
        t = i / 40
        a = t * 3 * 2 * PI
        r = 0.13 * (1 - t) + 0.02
        pts.append((math.cos(a) * r, 1.22 + math.sin(0.45) * t * 0.85 + math.sin(a) * r * 0.3, 2.35 + math.cos(0.45) * t * 0.85))
    R.add("head", "gold", D.tube(pts, 0.022))
    cat_ears(R, (0, 1.1, 1.95), 0.6, "fur", "earInner", size=0.9)
    # gökkuşağı yele (başın arkasından boyna) ve kuyruk
    keys = ("maneA", "maneB", "maneC", "maneD")
    for k in range(7):
        t = k / 6
        R.add("head", keys[k % 4], D.ball(0.2, (0.18 * (k % 2 * 2 - 1) * 0.3, 0.75 - t * 0.55, 2.45 - t * 0.95), (0.8, 1.2, 1.0), seg=12))
    for k in range(4):
        a = -0.5 + k * 0.33
        R.add("tail1", keys[k], curve_tube([(0, -0.95, 1.15), (math.sin(a) * 0.25, -1.35, 1.0), (math.sin(a) * 0.45, -1.6, 0.6)], 0.13, taper=0.3))
    legs(R, paw="hoof", thick=0.17)


@creature("myth_fairy", dict(CAT_PAL, fur=(235, 250, 238), furLight=(250, 255, 250), earInner=(255, 200, 220), wing=(210, 245, 255),
                             wingEdge=(255, 190, 230), petal=(255, 180, 210), petal2=(200, 240, 200), glow=(255, 245, 180), wand=(255, 220, 140),
                             iris=(110, 200, 140), outline=(80, 110, 90)), dict(QUAD, wingL=(-0.3, -0.1, 1.6), wingR=(0.3, -0.1, 1.6)))
def fairy(R):
    cat_body(R, "fur", "furLight", girth=0.44)
    for k in range(8):
        a = k / 8 * 2 * PI
        o = D.ball(0.28, (math.cos(a) * 0.45, math.sin(a) * 0.45 - 0.05, 0.9), (0.6, 1.2, 0.25), seg=12)
        o.rotation_euler = (0.6, 0, a + PI / 2)
        R.add("body", "petal" if k % 2 else "petal2", o)
    cat_head(R, (0, 1.05, 1.9), 0.64, "fur", "furLight")
    eyes(R, (0, 1.05, 1.9), 0.29, 1.6, 1.93, r=0.17, iris=True)
    blushes(R, (0, 1.05, 1.9), 0.64)
    cat_ears(R, (0, 1.05, 1.9), 0.64, "fur", "earInner", size=0.9)
    for s_ in (-1, 1):
        R.add("head", "fur", curve_tube([(s_ * 0.15, 1.05, 2.5), (s_ * 0.25, 1.15, 2.85), (s_ * 0.4, 1.3, 3.0)], 0.025, taper=0.8))
        R.add("head", "glow", D.ball(0.07, (s_ * 0.42, 1.32, 3.02), seg=10))
    legs(R, paw="furLight", thick=0.14)
    cat_tail(R, "fur", "petal", curl=0.9, r=0.12)
    for s_, bone in ((-1, "wingL"), (1, "wingR")):
        A_w = [(0, 0)] + [(math.sin(t) * 0.9, math.cos(t) * 0.75 + 0.35) for t in [i / 14 * PI for i in range(15)]]
        R.add(bone, "wing", A.flat_mesh("kanat", [(s_ * x, z) for x, z in A_w], 0.03, loc=(s_ * 0.3, -0.1, 1.6), rot=(0, -s_ * 0.25, -s_ * 0.35)))
        B_w = [(0, 0)] + [(math.sin(t) * 0.6, -math.cos(t) * 0.5 - 0.1) for t in [i / 12 * PI for i in range(13)]]
        R.add(bone, "wingEdge", A.flat_mesh("kanat", [(s_ * x, z) for x, z in B_w], 0.03, loc=(s_ * 0.3, -0.12, 1.55), rot=(0, -s_ * 0.25, s_ * 0.25)))
    R.add("body", "wand", D.cyl(0.03, 0.9, (0.55, 0.55, 1.4), 8, 0.0, rot=(0.5, 0.3, 0)))
    R.add("body", "glow", A.flat_mesh("yildiz", A.star_outline(0.16, 0.07), 0.05, loc=(0.7, 0.8, 1.82)))


@creature("myth_mermaid", dict(CAT_PAL, fur=(170, 225, 240), furLight=(225, 248, 255), earInner=(255, 200, 220), scale=(80, 200, 190),
                               scaleLight=(160, 240, 225), fin=(150, 215, 255), shell=(255, 200, 210), pearl=(255, 250, 245),
                               iris=(60, 170, 200), outline=(40, 90, 110)),
          dict(QUAD, tail1=(0, -0.55, 0.85)))
def mermaid(R):
    cat_body(R, "fur", "furLight")
    for i in range(12):
        a = i / 12 * 2 * PI
        R.add("body", "pearl", D.ball(0.05, (math.cos(a) * 0.36, 0.75 + math.sin(a) * 0.1, 1.5 + math.sin(a) * 0.02), seg=8))
    cat_head(R, (0, 1.1, 1.95), 0.64, "fur", "furLight")
    eyes(R, (0, 1.1, 1.95), 0.29, 1.65, 1.98, r=0.16, iris=True)
    blushes(R, (0, 1.1, 1.95), 0.64)
    cat_ears(R, (0, 1.1, 1.95), 0.64, "fur", "earInner")
    for k in range(5):  # deniz kabuğu taç
        a = math.radians(-40 + k * 20)
        R.add("head", "shell", A.flat_mesh("kabuk", [(0, 0)] + [(math.cos(t) * 0.14, math.sin(t) * 0.14 + 0.02) for t in [j / 8 * PI for j in range(9)]],
                                           0.04, loc=(math.sin(a) * 0.5, 1.2, 2.52 + math.cos(a) * 0.1), rot=(0.2, -a, 0)))
    R.add("head", "pearl", D.ball(0.07, (0, 1.34, 2.66), seg=10))
    for bone, x in (("legFL", -0.36), ("legFR", 0.36)):
        stub_leg(R, bone, x, 0.62, "fur", "furLight", 0.16)
    # balık kuyruğu (arka bacaklar yerine), pullu halkalar ve yüzgeç
    R.add("tail1", "scale", blob([cap_between((0, -0.5, 0.95), (0, -1.1, 0.55), 0.4), cap_between((0, -1.1, 0.55), (0, -1.6, 0.35), 0.28),
                                  cap_between((0, -1.6, 0.35), (0, -1.95, 0.5), 0.17)]))
    for k in range(5):
        R.add("tail1", "scaleLight", D.torus(0.38 - k * 0.05, 0.025, (0, -0.65 - k * 0.27, 0.85 - k * 0.12), rot=(PI / 2 + 0.5, 0, 0),
                                             seg=24, minor=6))
    for s_ in (-1, 1):
        fin = [(0, 0), (0.25, 0.12), (0.7, 0.55), (0.6, 0.12), (0.4, -0.08)]
        R.add("tail1", "fin", A.flat_mesh("yuzgec", [(s_ * x, z) for x, z in fin], 0.05, loc=(0, -2.0, 0.55), rot=(0.4, 0, 0)))
        R.add("body", "fin", A.flat_mesh("yuzgec", [(0, 0), (s_ * 0.35, 0.15), (s_ * 0.3, -0.12)], 0.04, loc=(s_ * 0.45, 0.1, 1.2)))


@creature("myth_vampire", dict(CAT_PAL, fur=(235, 230, 240), furLight=(250, 248, 252), earInner=(200, 90, 120), cape=(35, 25, 45),
                               capeInner=(200, 25, 60), gold=(255, 205, 90), fang=(255, 255, 255), gem=(220, 30, 60), iris=(220, 40, 70),
                               bat=(60, 40, 70), outline=(40, 25, 45)), STD)
def vampire(R):
    cat_body(R, "fur", "furLight", girth=0.47)
    cat_head(R, (0, 1.1, 1.95), 0.63, "fur", "furLight")
    eyes(R, (0, 1.1, 1.95), 0.28, 1.62, 1.98, r=0.15, iris=True)
    blushes(R, (0, 1.1, 1.95), 0.63)
    for s_ in (-1, 1):
        R.add("head", "fang", D.cyl(0.04, 0.12, (s_ * 0.09, 1.73, 1.57), 8, 0.0, r2=0.0, rot=(PI, 0, 0)))
    # sivri yarasa kulakları
    for s_, bone in ((-1, "earL"), (1, "earR")):
        R.add(bone, "fur", D.wedge_ear(s_ * 0.48, 1.05, 2.3, 0.7, 0.24, tilt=-s_ * 0.3))
        R.add(bone, "earInner", D.wedge_ear(s_ * 0.48, 1.16, 2.36, 0.42, 0.07, tilt=-s_ * 0.3))
    # yüksek yakalı pelerin
    for s_ in (-1, 1):
        R.add("body", "capeInner", D.box(0.55, 0.06, 0.75, (s_ * 0.36, 0.55, 1.75), 0.03, rot=(0.25, 0, s_ * -0.5)))
        R.add("body", "cape", D.box(0.57, 0.05, 0.77, (s_ * 0.38, 0.5, 1.77), 0.03, rot=(0.25, 0, s_ * -0.5)))
    cape(R, "body", "cape", w0=0.58, w1=0.75, drop=1.35)
    R.add("body", "gem", D.ball(0.09, (0, 0.95, 1.5), (1, 0.6, 1), seg=12))
    legs(R, paw="furLight", thick=0.15)
    cat_tail(R, "fur", "cape", curl=0.7)
    for (x, y, z) in ((0.9, 0.4, 2.6), (-1.0, 0.1, 2.4)):
        R.add("body", "bat", A.flat_mesh("yarasa", [(-0.25, 0.05), (-0.12, 0.1), (0, 0.02), (0.12, 0.1), (0.25, 0.05), (0.12, -0.05), (0, 0.0),
                                                    (-0.12, -0.05)], 0.03, loc=(x, y, z)))


@creature("space_astro_king", dict(CAT_PAL, fur=(40, 36, 48), furLight=(245, 245, 250), suit=(245, 245, 250), suitTrim=(255, 140, 180),
                                   glass=(200, 235, 255), gold=(255, 205, 90), neon=(255, 120, 180), pack=(190, 200, 215), flame=(255, 150, 60),
                                   iris=(255, 210, 90), earInner=(255, 190, 210), outline=(40, 40, 60)), STD)
def astro(R):
    R.add("body", "suit", blob([cap_between((0, -0.55, 1.0), (0, 0.45, 1.1), 0.55), ("ball", (0, 0.6, 1.2), 0.48)]))
    R.add("body", "suitTrim", D.torus(0.56, 0.05, (0, 0.05, 1.05), rot=(PI / 2, 0, 0), seg=40, minor=8))
    R.add("body", "neon", D.box(0.3, 0.06, 0.22, (0, 1.05, 1.2), 0.04))
    R.add("body", "pack", D.box(0.75, 0.4, 0.7, (0, -0.35, 1.7), 0.12))
    for s_ in (-1, 1):
        R.add("body", "pack", D.cyl(0.14, 0.45, (s_ * 0.25, -0.5, 1.35), 16, 0.04))
        R.add("body", "flame", curve_tube([(s_ * 0.25, -0.5, 1.1), (s_ * 0.27, -0.55, 0.85), (s_ * 0.25, -0.5, 0.65)], 0.1, taper=0.05))
    cat_head(R, (0, 1.1, 1.95), 0.6, "fur", "furLight")
    eyes(R, (0, 1.1, 1.95), 0.27, 1.6, 1.98, r=0.15, iris=True)
    blushes(R, (0, 1.1, 1.95), 0.6)
    cat_ears(R, (0, 1.1, 1.95), 0.6, "fur", "earInner")
    R.add("head", "glass", D.ball(0.8, (0, 1.12, 2.0), (1.05, 1.0, 1.0), seg=28))
    R.add("head", "suitTrim", D.torus(0.62, 0.09, (0, 1.12, 1.35), seg=40, minor=10))
    R.add("head", "gold", band(0.3, 0.2, 0.04, 0, 1.12, 2.86))
    for i in range(5):
        a = i / 5 * 2 * PI + PI / 2
        R.add("head", "gold", D.cyl(0.05, 0.18, (math.cos(a) * 0.3, 1.12 + math.sin(a) * 0.3, 3.04), 8, 0.0, r2=0.01))
    legs(R, key="suit", paw="suitTrim", thick=0.18)
    cat_tail(R, "fur", curl=0.8)
    R.add("tail1", "gold", D.cyl(0.03, 0.9, (0.3, -1.2, 1.9), 8, 0.0))
    R.add("tail1", "suitTrim", A.flat_mesh("bayrak", [(0, 0), (0.45, 0.12), (0, 0.28)], 0.02, loc=(0.32, -1.2, 2.1)))


@creature("space_galaxy", dict(CAT_PAL, fur=(55, 35, 120), furLight=(95, 70, 180), nebula=(220, 110, 255), nebula2=(110, 190, 255),
                               star=(255, 240, 170), neon=(190, 150, 255), earInner=(220, 150, 255), iris=(255, 220, 120), outline=(20, 10, 50)), STD)
def galaxy(R):
    cat_body(R, "fur", "furLight", girth=0.5)
    for (x, y, z, r, k) in ((0.35, -0.2, 1.3, 0.2, "nebula"), (-0.3, 0.2, 1.4, 0.18, "nebula2"), (0.1, -0.6, 1.25, 0.16, "nebula2"),
                            (-0.2, -0.4, 1.35, 0.14, "nebula")):
        R.add("body", k, D.ball(r, (x, y, z), (1.4, 1.4, 0.3), seg=12))
    cat_head(R, (0, 1.1, 1.95), 0.64, "fur", "furLight")
    R.add("head", "nebula", D.ball(0.18, (0.25, 1.35, 2.35), (1.3, 0.5, 0.8), seg=12))
    eyes(R, (0, 1.1, 1.95), 0.29, 1.65, 1.98, r=0.16, iris=True)
    blushes(R, (0, 1.1, 1.95), 0.64)
    cat_ears(R, (0, 1.1, 1.95), 0.64, "fur", "earInner")
    legs(R, key="fur", paw="furLight", thick=0.16)
    # sarmal galaksi kolu (sırtın üstünde dönen yıldız yolu)
    for arm in range(2):
        pts = []
        for i in range(30):
            t = i / 29
            a = arm * PI + t * 3.2
            r = 0.2 + t * 1.1
            pts.append((math.cos(a) * r, -0.05 + math.sin(a) * r * 0.9, 2.1 + t * 0.2))
        R.add("body", "neon", curve_tube(pts, 0.04, taper=0.2))
        for j in range(0, 30, 5):
            R.add("body", "star", A.flat_mesh("yildiz", A.star_outline(0.07, 0.03), 0.02, loc=pts[j]))
    R.add("body", "star", D.ball(0.12, (0, -0.05, 2.1), seg=12))
    cat_tail(R, "fur", "nebula2", curl=1.0)


@creature("space_nebula", dict(CAT_PAL, fur=(215, 140, 230), furLight=(245, 205, 250), nebula=(150, 170, 255), glow=(255, 230, 250),
                               star=(255, 245, 190), earInner=(255, 200, 240), iris=(150, 110, 255), outline=(90, 50, 120)),
          STD)
def nebula(R):
    # denizanası kedi: başında yarı saydam denizanası şapkası, kenarında ışıklar, arkaya dökülen kurdele dokunaçlar
    cat_body(R, "fur", "furLight")
    cat_head(R, (0, 1.12, 1.95), 0.64, "fur", "furLight")
    cat_ears(R, (0, 1.12, 1.95), 0.64, "fur", "earInner", size=0.85)
    R.add("head", "nebula", blob([("ell", (0, 1.0, 2.5), 0.66, (1.12, 1.05, 0.55))]))
    for i in range(10):
        a = i / 10 * 2 * PI
        R.add("head", "glow", D.ball(0.07, (math.cos(a) * 0.72, 1.0 + math.sin(a) * 0.68, 2.3), seg=8))
    for k, x in enumerate((-0.55, -0.25, 0.25, 0.55)):
        pts = [(x, 0.75, 2.3), (x * 1.2, 0.4, 1.9), (x * 1.1, 0.2, 1.5), (x * 1.3, 0.1, 1.15)]
        R.add("head", "nebula" if k % 2 else "glow", curve_tube(pts, 0.06, taper=0.3))
    legs(R, paw="furLight")
    cat_tail(R, "fur", "nebula")
    for (x, y, z) in ((0.9, 0.5, 2.4), (-0.9, -0.3, 2.2), (0.5, -0.9, 2.6)):
        R.add("body", "star", A.flat_mesh("yildiz", A.star_outline(0.09, 0.035), 0.03, loc=(x, y, z)))


@creature("space_moon", dict(CAT_PAL, fur=(240, 242, 255), furLight=(255, 255, 255), earInner=(210, 200, 255), moon=(255, 235, 150),
                             star=(255, 245, 190), iris=(130, 150, 255), mochi=(255, 210, 230), outline=(90, 90, 140)),
          dict(QUAD, earL=(-0.25, 1.05, 2.5), earR=(0.25, 1.05, 2.5)))
def moon(R):
    cat_body(R, "fur", "furLight", girth=0.54)
    cat_head(R, (0, 1.1, 1.95), 0.66, "fur", "furLight")
    eyes(R, (0, 1.1, 1.95), 0.3, 1.67, 1.98, r=0.17, iris=True)
    blushes(R, (0, 1.1, 1.95), 0.66)
    # uzun ay tavşanı kulakları
    for s_, bone in ((-1, "earL"), (1, "earR")):
        R.add(bone, "fur", blob([cap_between((s_ * 0.25, 1.05, 2.45), (s_ * 0.42, 0.95, 3.35), 0.17)]))
        R.add(bone, "earInner", blob([cap_between((s_ * 0.26, 1.15, 2.55), (s_ * 0.41, 1.07, 3.25), 0.09)]))
    moon_pts = [(math.cos(t) * 0.2, math.sin(t) * 0.2) for t in [PI * 0.35 + i / 24 * PI * 1.3 for i in range(25)]]
    moon_pts += [(0.08 + math.cos(t) * 0.16, 0.03 + math.sin(t) * 0.16) for t in [PI * 1.65 - i / 24 * PI * 1.3 for i in range(25)]]
    R.add("head", "moon", A.flat_mesh("hilal", moon_pts, 0.05, loc=(0, 1.72, 2.35)))
    legs(R, paw="furLight", thick=0.17)
    R.add("tail1", "fur", blob([cap_between((0, -0.95, 1.1), (0, -1.15, 1.2), 0.14), ("ball", (0, -1.25, 1.25), 0.3)]))
    # sırtında süzülen ay ve mochi
    R.add("body", "moon", A.flat_mesh("hilal", [(x * 2.5, z * 2.5) for x, z in moon_pts], 0.12, loc=(0.9, -0.3, 2.5)))
    R.add("body", "mochi", D.ball(0.14, (-0.75, 0.6, 1.1), (1.1, 1.1, 0.8), seg=12))
    R.add("body", "star", A.flat_mesh("yildiz", A.star_outline(0.08, 0.03), 0.03, loc=(-0.9, -0.4, 2.6)))


@creature("space_sun", dict(CAT_PAL, fur=(255, 200, 80), furLight=(255, 235, 170), flame=(255, 130, 40), flameHot=(255, 185, 60),
                            flameCore=(255, 245, 170), earInner=(255, 160, 120), iris=(255, 110, 40), outline=(140, 70, 20)),
          STD)
def sun(R):
    # güneş kedisi: sıcak sarı tüy, başın çevresinde alev korona, alev uçlu kuyruk
    cat_body(R, "fur", "furLight")
    cat_head(R, (0, 1.12, 1.95), 0.64, "fur", "furLight")
    cat_ears(R, (0, 1.12, 1.95), 0.64, "fur", "earInner")
    for i in range(14):
        a = i / 14 * 2 * PI
        pts = [(math.cos(a) * 0.62, 0.9, 1.95 + math.sin(a) * 0.62), (math.cos(a) * 0.86, 0.82, 1.95 + math.sin(a) * 0.86 + 0.05),
               (math.cos(a) * 1.02, 0.78, 1.95 + math.sin(a) * 1.02 + 0.16)]
        R.add("head", ("flame", "flameHot", "flameCore")[i % 3], curve_tube(pts, 0.13, taper=0.1))
    legs(R, paw="furLight")
    cat_tail(R, "fur", "flame")


@creature("space_comet", dict(CAT_PAL, fur=(160, 215, 255), furLight=(225, 245, 255), glow=(200, 240, 255), star=(255, 245, 180),
                              neon=(140, 200, 255), earInner=(210, 230, 255), iris=(80, 150, 255), outline=(40, 80, 130)),
          dict(QUAD, head=(0, 1.35, 1.6), tail1=(0, -1.25, 1.0), legFL=(-0.3, 0.8, 0.75), legFR=(0.3, 0.8, 0.75),
               legHL=(-0.3, -0.8, 0.75), legHR=(0.3, -0.8, 0.75)))
def comet(R):
    # gelincik gibi uzun, akıcı gövde; ardında uzun parlak kuyruklu yıldız izi
    cat_body(R, "fur", "furLight")
    cat_head(R, (0, 1.12, 1.95), 0.62, "fur", "furLight")
    cat_ears(R, (0, 1.12, 1.95), 0.62, "fur", "earInner", size=0.9)
    R.add("head", "star", A.flat_mesh("yildiz", A.star_outline(0.14, 0.06), 0.05, loc=(0, 1.66, 2.3)))
    legs(R, paw="furLight")
    for k, (dx, r) in enumerate(((0.0, 0.2), (-0.25, 0.12), (0.25, 0.12))):
        pts = [(0, -1.25, 1.0), (dx * 0.5, -1.9, 1.25), (dx, -2.6, 1.5), (dx * 1.4, -3.3, 1.7)]
        R.add("tail1", "neon" if k == 0 else "glow", curve_tube(pts, r, taper=0.05))
    for (y, z) in ((-1.9, 1.5), (-2.6, 1.8)):
        R.add("tail1", "star", A.flat_mesh("yildiz", A.star_outline(0.09, 0.035), 0.03, loc=(0.2, y, z)))


@creature("space_aurora", dict(CAT_PAL, fur=(150, 235, 210), furLight=(220, 255, 240), auroraA=(120, 255, 190), auroraB=(255, 140, 220),
                               auroraC=(140, 190, 255), earInner=(255, 200, 230), iris=(90, 200, 160), star=(255, 245, 190), outline=(40, 100, 90)), STD)
def aurora(R):
    cat_body(R, "fur", "furLight", girth=0.5)
    cat_head(R, (0, 1.1, 1.95), 0.64, "fur", "furLight")
    eyes(R, (0, 1.1, 1.95), 0.29, 1.66, 1.98, r=0.16, iris=True)
    blushes(R, (0, 1.1, 1.95), 0.64)
    cat_ears(R, (0, 1.1, 1.95), 0.64, "fur", "earInner", size=0.85)
    # aurora şerit boynuzlar: dallanan ışıklı kurdeleler
    for s_ in (-1, 1):
        main = [(s_ * 0.3, 1.0, 2.45), (s_ * 0.5, 0.9, 2.85), (s_ * 0.55, 0.8, 3.3)]
        R.add("head", "auroraA", curve_tube(main, 0.06, taper=0.4))
        R.add("head", "auroraB", curve_tube([(s_ * 0.5, 0.9, 2.85), (s_ * 0.85, 0.85, 3.05), (s_ * 0.95, 0.75, 3.3)], 0.045, taper=0.4))
        R.add("head", "auroraC", curve_tube([(s_ * 0.53, 0.85, 3.1), (s_ * 0.3, 0.8, 3.4), (s_ * 0.25, 0.7, 3.6)], 0.04, taper=0.4))
    legs(R, paw="furLight", thick=0.15)
    # aurora kurdelesi sırtta dalgalanır
    for k, key in enumerate(("auroraA", "auroraB", "auroraC")):
        pts = [(math.sin(t * 2 + k) * 0.35, 0.5 - t * 2.4, 1.7 + k * 0.15 + math.sin(t * 3 + k) * 0.2) for t in [i / 10 for i in range(11)]]
        R.add("body", key, curve_tube(pts, 0.05, taper=0.3))
    cat_tail(R, "fur", "auroraA", curl=0.9)
    for (x, y, z) in ((0.8, 0.6, 2.7), (-0.9, -0.2, 2.9)):
        R.add("body", "star", A.flat_mesh("yildiz", A.star_outline(0.08, 0.03), 0.03, loc=(x, y, z)))


# ═════════════════════════════ MYTHIC: değerli taşlar ═══════════════════════════════════════════════
def facet(r, loc, scale=(1, 1, 1), sub=1, rot=(0, 0, 0)):
    """Faset kesimli kristal (düz gölgeli ikosfer)."""
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=r, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    for p in o.data.polygons:
        p.use_smooth = False
    return o


def gem_cut(loc, r, rot=(0, 0, 0), sides=8):
    """Parlak kesim taş: taç (kısa koni) + pavyon (sivri koni)."""
    x, y, z = loc
    crown = D.cyl(r, r * 0.45, (x, y, z + r * 0.22), sides, 0.0, r2=r * 0.6, rot=rot)
    pav = D.cyl(r, r * 0.9, (x, y, z - r * 0.45), sides, 0.0, r2=0.0, rot=(rot[0] + PI, rot[1], rot[2]))
    for o in (crown, pav):
        for p in o.data.polygons:
            p.use_smooth = False
    return [crown, pav]


def crystal_cat(R, key, light):
    """Kristal kedi gövdesi: faset gövde, göğüs, baş; prizma bacaklar; piramit kulaklar."""
    R.add("body", key, facet(0.62, (0, -0.05, 1.05), (0.85, 1.35, 0.85), sub=2))
    R.add("body", light, facet(0.45, (0, 0.62, 1.2), (0.95, 0.8, 1.0), sub=1))
    R.add("head", key, facet(0.66, (0, 1.12, 1.95), (1.08, 0.92, 0.88), sub=2))
    R.add("head", light, facet(0.26, (0, 1.68, 1.7), (1.3, 0.75, 0.75), sub=1))
    for s_, bone in ((-1, "earL"), (1, "earR")):
        R.add(bone, key, D.cyl(0.26, 0.55, (s_ * 0.42, 1.05, 2.5), 4, 0.0, r2=0.0, rot=(0.1, s_ * -0.2, PI / 4)))
    for bone, x, y in (("legFL", -0.38, 0.62), ("legFR", 0.38, 0.62), ("legHL", -0.42, -0.62), ("legHR", 0.42, -0.62)):
        o = D.cyl(0.17, 0.72, (x, y, 0.5), 6, 0.0)
        for p in o.data.polygons:
            p.use_smooth = False
        R.add(bone, key, o)
        R.add(bone, light, facet(0.19, (x, y + 0.06, 0.12), (1, 1.2, 0.7)))
    eyes(R, (0, 1.12, 1.95), 0.29, 1.66, 1.98, r=0.16, iris=True)
    blushes(R, (0, 1.12, 1.95), 0.66)


def crystal_spikes(R, bone, key, spots):
    for (x, y, z, r, h, rot) in spots:
        o = D.cyl(r, h * 0.7, (0, 0, h * 0.35), 6, 0.0)
        t = D.cyl(r, h * 0.3, (0, 0, h * 0.85), 6, 0.0, r2=0.0)
        for piece in (o, t):
            piece.rotation_euler = rot
            piece.location = Vector((x, y, z)) + Euler(rot).to_matrix() @ Vector(piece.location)
            for p in piece.data.polygons:
                p.use_smooth = False
            R.add(bone, key, piece)


BACK_SPIKES = [(0, 0.35, 1.55, 0.14, 0.55, (0.15, 0, 0)), (0.2, 0.0, 1.5, 0.12, 0.45, (0.3, 0.35, 0)), (-0.2, -0.1, 1.5, 0.12, 0.42, (0.25, -0.4, 0)),
               (0.05, -0.45, 1.45, 0.13, 0.5, (-0.25, 0.1, 0)), (-0.12, -0.8, 1.35, 0.1, 0.36, (-0.4, -0.2, 0))]
GEM_PAL = dict(CAT_PAL, sparkle=(255, 255, 255), gold=(255, 205, 90), earInner=(255, 220, 230), outline=(60, 50, 80))


def gem_creature(cid, main, light, iris, extra, joints=None):
    pal = dict(GEM_PAL, crystal=main, crystalLight=light, iris=iris)

    def build(R):
        crystal_cat(R, "crystal", "crystalLight")
        extra(R)
        R.add("tail1", "crystal", facet(0.16, (0, -1.15, 1.25), (1, 1.6, 1), sub=1))
        R.add("tail1", "crystalLight", facet(0.2, (0, -1.5, 1.55), (1, 1, 1.4), sub=1))
    CREATURES[cid] = (build, pal, joints or STD)


def _ruby(R):
    R.add("body", "gem", A.flat_mesh("kalp", A.heart_outline(0.26), 0.14, loc=(0, 0.98, 1.3)))
    crystal_spikes(R, "body", "crystalLight", BACK_SPIKES)
    for s_ in (-1, 1):  # yakut kalp kanatçıklar
        R.add("body", "gem", A.flat_mesh("kalp", A.heart_outline(0.32), 0.1, loc=(s_ * 0.6, -0.1, 1.75), rot=(0, s_ * 0.6, s_ * -0.4)))


gem_creature("gem_ruby", (225, 45, 80), (255, 140, 160), (255, 220, 120), _ruby)
CREATURES["gem_ruby"][1]["gem"] = (255, 30, 70)


def _sapphire(R):
    for k in range(5):
        a = math.radians(-50 + k * 25)
        R.add("head", "star", A.flat_mesh("yildiz", A.star_outline(0.14 if k == 2 else 0.1, 0.05), 0.05,
                                          loc=(math.sin(a) * 0.5, 1.02, 2.55 + math.cos(a) * 0.3), rot=(0, -a, 0)))
    R.add("head", "crystalLight", gem_cut((0, 1.7, 2.2), 0.12, rot=(PI / 2, 0, 0)))
    for s_ in (-1, 1):  # safir kristal kanatlar (faset yapraklar)
        for k in range(3):
            a = math.radians(20 + k * 25)
            R.add("body", "crystalLight" if k % 2 else "crystal", facet(0.3, (s_ * (0.55 + math.cos(a) * 0.45), -0.15, 1.7 + math.sin(a) * 0.45),
                                                                        (1.6, 0.25, 0.6), sub=1, rot=(0, -s_ * a, 0)))


gem_creature("gem_sapphire", (60, 100, 230), (150, 185, 255), (255, 230, 150), _sapphire)
CREATURES["gem_sapphire"][1]["star"] = (220, 235, 255)


def _emerald(R):
    R.add("head", "crystalLight", D.box(0.26, 0.08, 0.2, (0, 1.72, 2.2), 0.02))
    for k in range(6):
        y = 0.45 - k * 0.28
        o = D.ball(0.16, (0, y, 1.55 - k * 0.04), (0.45, 1.3, 0.9), seg=6)
        o.rotation_euler = (0.4, 0, 0)
        for p in o.data.polygons:
            p.use_smooth = False
        R.add("body", "crystalLight" if k % 2 else "crystal", o)
    R.add("body", "crystalLight", gem_cut((0, -0.15, 1.95), 0.32, sides=6))


gem_creature("gem_emerald", (40, 180, 110), (130, 235, 170), (255, 225, 120), _emerald)


def _amethyst(R):
    R.add("body", "rock", facet(0.5, (0, -0.1, 1.4), (1.1, 1.3, 0.55), sub=1))
    spots = []
    for i in range(10):
        a = i / 10 * 2 * PI
        spots.append((math.cos(a) * 0.32, -0.1 + math.sin(a) * 0.4, 1.55, 0.09, 0.35 + 0.12 * (i % 3), (math.sin(a) * 0.4, -math.cos(a) * 0.4, 0)))
    spots.append((0, -0.1, 1.55, 0.13, 0.6, (0, 0, 0)))
    crystal_spikes(R, "body", "crystalLight", spots)


gem_creature("gem_amethyst", (150, 80, 220), (205, 160, 255), (255, 220, 140), _amethyst)
CREATURES["gem_amethyst"][1]["rock"] = (90, 75, 95)


def _topaz(R):
    R.add("head", "gold", band(0.32, 0.18, 0.04, 0, 1.08, 2.6))
    for i in range(6):
        a = i / 6 * 2 * PI + PI / 2
        R.add("head", "crystalLight", gem_cut((math.cos(a) * 0.32, 1.08 + math.sin(a) * 0.32, 2.82), 0.07))
    R.add("tail1", "gold", D.ball(0.22, (0, -1.72, 1.9), (0.8, 0.8, 1.2), seg=16))
    crystal_spikes(R, "body", "crystalLight", BACK_SPIKES[:3])


gem_creature("gem_topaz", (255, 180, 60), (255, 225, 140), (200, 120, 40), _topaz)


def _diamond(R):
    R.add("head", "crystalLight", gem_cut((0, 1.05, 2.9), 0.3))
    crystal_spikes(R, "body", "crystalLight", [(x, y, z, r * 1.2, h * 1.3, rot) for (x, y, z, r, h, rot) in BACK_SPIKES])
    for (x, y, z) in ((0.7, 0.3, 2.3), (-0.75, 0.0, 2.1), (0.4, -0.6, 2.2), (-0.3, 0.7, 2.6)):
        R.add("body", "sparkle", A.flat_mesh("isilti", A.star_outline(0.1, 0.03, 4), 0.02, loc=(x, y, z)))


gem_creature("gem_diamond", (215, 240, 255), (250, 255, 255), (120, 170, 255), _diamond)


def _opal(R):
    for k, key in enumerate(("opalA", "opalB", "opalC", "opalD")):
        a = k / 4 * 2 * PI
        R.add("body", key, facet(0.18, (math.cos(a) * 0.35, -0.1 + math.sin(a) * 0.45, 1.45), (1, 1, 0.5), sub=1))
    R.add("body", "opalA", D.ball(0.18, (0, 0.98, 1.28), (1, 0.45, 1.2), seg=16))
    for k in range(8):
        a = math.radians(-70 + k * 20)
        R.add("head", ("opalA", "opalB", "opalC", "opalD")[k % 4], facet(0.16, (math.sin(a) * 0.62, 0.95, 2.2 + math.cos(a) * 0.45),
                                                                          (0.6, 0.6, 1.6), sub=1, rot=(math.cos(a) * -0.5, math.sin(a) * 0.5, 0)))


gem_creature("gem_opal", (240, 230, 255), (255, 250, 255), (150, 120, 255), _opal)
CREATURES["gem_opal"][1].update(opalA=(255, 170, 220), opalB=(160, 230, 255), opalC=(200, 255, 190), opalD=(255, 230, 150))


def _jade(R):
    for s_ in (-1, 1):
        R.add("head", "gold", curve_tube([(s_ * 0.2, 1.72, 1.72), (s_ * 0.6, 1.8, 1.8), (s_ * 0.95, 1.6, 1.95)], 0.02, taper=0.5))
    for k in range(3):
        R.add("body", "gold", D.cyl(0.14, 0.03, (0.35 - k * 0.35, 0.95, 1.05 + k * 0.08), 16, 0.01, rot=(PI / 2, 0, 0)))
    R.add("body", "crystalLight", curve_tube([(0, 0.4, 1.62), (0, -0.2, 1.68), (0, -0.8, 1.55)], 0.08, taper=0.6))
    R.add("body", "crystalLight", D.torus(0.28, 0.07, (0, -0.2, 1.75), rot=(PI / 2, 0, 0), seg=28, minor=8))
    R.add("body", "gold", D.ball(0.07, (0, -0.2, 1.75), seg=10))


gem_creature("gem_jade", (90, 185, 135), (170, 230, 190), (255, 210, 90), _jade)


def _onyx(R):
    for pts in ([(0.3, 0.5, 1.4), (0.1, 0.0, 1.55), (0.25, -0.5, 1.45)], [(-0.3, 0.3, 1.35), (-0.15, -0.3, 1.5), (-0.35, -0.8, 1.3)],
                [(0.2, 1.45, 2.3), (0.0, 1.2, 2.5), (-0.25, 0.95, 2.4)]):
        R.add("body" if pts[0][1] < 1 else "head", "gold", curve_tube(pts, 0.025, taper=0.5))
    crystal_spikes(R, "head", "crystalLight", [(0, 1.05, 2.5, 0.1, 0.6, (0.3, 0, 0))])
    crystal_spikes(R, "body", "crystal", BACK_SPIKES)


gem_creature("gem_onyx", (45, 40, 55), (90, 80, 105), (255, 205, 80), _onyx)
CREATURES["gem_onyx"][1]["outline"] = (20, 15, 25)


def _rose(R):
    for (x, y, z) in ((0.25, 0.1, 1.55), (-0.25, -0.3, 1.5), (0.1, -0.7, 1.4)):
        for k in range(6):
            a = k / 6 * 2 * PI
            o = D.ball(0.12, (x + math.cos(a) * 0.1, y + math.sin(a) * 0.1, z), (1, 0.5, 1.3), seg=6)
            for p in o.data.polygons:
                p.use_smooth = False
            R.add("body", "crystalLight", o)
        R.add("body", "crystal", facet(0.07, (x, y, z + 0.06)))
    for s_ in (-1, 1):
        R.add("head", "crystalLight", facet(0.14, (s_ * 0.5, 1.1, 2.45), (1, 0.5, 1.3), sub=1))


gem_creature("gem_rose_quartz", (255, 170, 200), (255, 215, 230), (200, 90, 140), _rose)


# İnci: faset değil, pürüzsüz inci gövde, sırtında istiridye kabuğu, inci dizileri ve tiara
@creature("gem_pearl", dict(CAT_PAL, fur=(255, 250, 245), furLight=(255, 255, 255), pearl=(250, 245, 240), shell=(255, 210, 220),
                            shellIn=(255, 240, 245), silver=(225, 228, 235), gem=(150, 200, 255), earInner=(255, 210, 225),
                            iris=(160, 140, 220), outline=(120, 100, 120)), STD)
def pearl(R):
    cat_body(R, "fur", "furLight", girth=0.54)
    # sırtta açık istiridye: yivli iki kapak, içinde iri inci
    for k, (tilt, key) in enumerate(((-0.35, "shell"), (1.1, "shellIn"))):
        shell_pts = [(0, 0)] + [(math.cos(t) * 0.75, math.sin(t) * 0.62 + 0.05) for t in [i / 16 * PI for i in range(17)]]
        R.add("body", key, A.flat_mesh("istiridye", shell_pts, 0.08, loc=(0, -0.3, 1.55), rot=(tilt, 0, 0)))
        for rib in range(5):
            t = PI * (0.15 + rib * 0.175)
            R.add("body", "shellIn" if key == "shell" else "shell",
                  D.tube([(0, -0.3, 1.55), (math.cos(t) * 0.7, -0.3 + math.sin(tilt) * math.sin(t) * 0.6, 1.55 + math.cos(tilt) * math.sin(t) * 0.6)], 0.025))
    for i in range(14):
        a = i / 14 * 2 * PI
        R.add("body", "pearl", D.ball(0.07, (math.cos(a) * 0.42, 0.72 + math.sin(a) * 0.12, 1.45 + math.sin(a) * 0.05), seg=10))
    R.add("body", "pearl", D.ball(0.26, (0, -0.25, 1.78), seg=18))
    cat_head(R, (0, 1.1, 1.95), 0.64, "fur", "furLight")
    eyes(R, (0, 1.1, 1.95), 0.29, 1.66, 1.98, r=0.16, iris=True)
    blushes(R, (0, 1.1, 1.95), 0.64)
    cat_ears(R, (0, 1.1, 1.95), 0.64, "fur", "earInner")
    pts = [(math.cos(a) * 0.5, 1.1 + math.sin(a) * 0.5, 2.48) for a in [PI * 0.2 + i / 20 * PI * 0.6 for i in range(21)]]
    R.add("head", "silver", D.tube(pts, 0.03))
    R.add("head", "gem", D.ball(0.08, (0, 1.6, 2.6), seg=12))
    legs(R, paw="furLight", thick=0.16)
    cat_tail(R, "fur", "pearl", curl=0.8)


# ═════════════════════════════ MYTHIC: elementler ════════════════════════════════════════════════════
@creature("element_lava", dict(CAT_PAL, rock=(55, 35, 35), rockLight=(95, 60, 55), lava=(255, 110, 40), flame=(255, 130, 40),
                               flameHot=(255, 190, 70), flameCore=(255, 245, 170), iris=(255, 170, 50), earInner=(255, 120, 60),
                               outline=(25, 10, 10)), STD)
def lava(R):
    # magma semenderi-kedi: taş zırh parçaları, arasından akan lav damarları, alev yele
    R.add("body", "lava", blob([cap_between((0, -0.55, 1.0), (0, 0.45, 1.1), 0.46), ("ball", (0, 0.6, 1.2), 0.4)]))
    for (x, y, z, r) in ((0.25, 0.2, 1.4, 0.3), (-0.28, -0.25, 1.35, 0.32), (0.1, -0.6, 1.3, 0.26), (-0.2, 0.55, 1.45, 0.26),
                         (0.4, -0.3, 1.05, 0.24), (-0.42, 0.2, 1.0, 0.24)):
        R.add("body", "rock", facet(r, (x, y, z), (1.1, 1.1, 0.7), sub=1))
    cat_head(R, (0, 1.1, 1.95), 0.62, "lava", "lava")
    for (x, y, z, r) in ((0.3, 1.0, 2.3, 0.3), (-0.32, 1.05, 2.25, 0.28), (0.0, 0.8, 2.45, 0.26), (0.45, 1.2, 1.8, 0.22), (-0.45, 1.2, 1.78, 0.22)):
        R.add("head", "rock", facet(r, (x, y, z), (1.1, 1.0, 0.8), sub=1))
    eyes(R, (0, 1.1, 1.95), 0.28, 1.62, 1.98, r=0.15, iris=True)
    for s_, bone in ((-1, "earL"), (1, "earR")):
        R.add(bone, "rock", D.cyl(0.24, 0.5, (s_ * 0.42, 1.0, 2.5), 4, 0.0, r2=0.0, rot=(0.1, s_ * -0.2, PI / 4)))
        R.add(bone, "flame", curve_tube([(s_ * 0.42, 1.0, 2.65), (s_ * 0.45, 0.95, 2.9), (s_ * 0.4, 0.9, 3.1)], 0.07, taper=0.05))
    for i in range(7):
        a = math.radians(-60 + i * 20)
        R.add("head", ("flame", "flameHot", "flameCore")[i % 3], curve_tube([(math.sin(a) * 0.4, 0.75, 2.35), (math.sin(a) * 0.55, 0.55, 2.65),
                                                                             (math.sin(a) * 0.6, 0.35, 2.95)], 0.1, taper=0.05))
    legs(R, key="rock", paw="lava", thick=0.17)
    R.add("tail1", "lava", curve_tube([(0, -0.95, 1.1), (0, -1.4, 1.0), (0, -1.8, 1.2), (0, -2.0, 1.55)], 0.13, taper=0.5))
    R.add("tail1", "flame", curve_tube([(0, -2.0, 1.55), (0.05, -2.05, 1.85), (0, -2.0, 2.1)], 0.12, taper=0.05))


@creature("element_frost", dict(CAT_PAL, fur=(215, 238, 255), furLight=(245, 252, 255), ice=(170, 220, 255), iceLight=(230, 248, 255),
                                snow=(255, 255, 255), iris=(90, 170, 255), earInner=(200, 225, 255), outline=(70, 110, 150)), STD)
def frost(R):
    cat_body(R, "fur", "furLight", girth=0.5)
    cat_head(R, (0, 1.1, 1.95), 0.64, "fur", "furLight")
    eyes(R, (0, 1.1, 1.95), 0.29, 1.66, 1.98, r=0.16, iris=True)
    blushes(R, (0, 1.1, 1.95), 0.64)
    cat_ears(R, (0, 1.1, 1.95), 0.64, "fur", "earInner", size=1.05)
    # buz dikenli yele ve sırt, kar tanesi alın
    spots = []
    for i in range(9):
        a = math.radians(-80 + i * 20)
        spots.append((math.sin(a) * 0.62, 0.9, 2.1 + math.cos(a) * 0.45, 0.09, 0.45 + 0.15 * (i % 2), (math.cos(a) * -0.5, math.sin(a) * 0.5, 0)))
    crystal_spikes(R, "head", "ice", spots)
    crystal_spikes(R, "body", "iceLight", BACK_SPIKES)
    R.add("head", "snow", A.flat_mesh("kar", A.star_outline(0.14, 0.05, 6), 0.03, loc=(0, 1.72, 2.25)))
    legs(R, paw="iceLight", thick=0.16)
    R.add("tail1", "fur", blob([cap_between((0, -0.95, 1.15), (0, -1.45, 1.55), 0.18), ("ball", (0, -1.55, 1.85), 0.3)]))
    crystal_spikes(R, "tail1", "ice", [(0, -1.55, 2.05, 0.08, 0.4, (0, 0, 0)), (0.12, -1.6, 1.95, 0.06, 0.3, (0, 0.5, 0))])


@creature("element_storm", dict(CAT_PAL, cloud=(185, 190, 215), cloudDark=(120, 125, 160), bolt=(255, 235, 90), rain=(150, 200, 255),
                                iris=(255, 235, 90), earInner=(210, 210, 240), outline=(60, 60, 90)), STD)
def storm(R):
    # gövdesi bulut kümeleri, kuyruğu şimşek
    R.add("body", "cloud", blob([("ball", (0, -0.4, 1.05), 0.48), ("ball", (0.25, 0.1, 1.15), 0.45), ("ball", (-0.25, 0.1, 1.15), 0.45),
                                 ("ball", (0, 0.55, 1.2), 0.45), ("ball", (0, -0.1, 1.45), 0.4)], res=0.05))
    R.add("body", "cloudDark", blob([("ball", (0.3, -0.45, 0.85), 0.3), ("ball", (-0.3, -0.45, 0.85), 0.3), ("ball", (0, 0.3, 0.8), 0.3)]))
    cat_head(R, (0, 1.1, 1.95), 0.6, "cloud", "cloud")
    R.add("head", "cloud", blob([("ball", (-0.25, 0.95, 2.5), 0.24), ("ball", (0.25, 0.95, 2.5), 0.24), ("ball", (0, 0.9, 2.62), 0.27)],
                                res=0.04))
    eyes(R, (0, 1.1, 1.95), 0.28, 1.62, 1.98, r=0.15, iris=True)
    blushes(R, (0, 1.1, 1.95), 0.62)
    cat_ears(R, (0, 1.1, 1.95), 0.62, "cloudDark", "earInner")
    bolt = [(0.0, 0.0), (0.14, 0.0), (0.03, -0.22), (0.17, -0.22), (-0.07, -0.58), (0.0, -0.3), (-0.14, -0.3)]
    R.add("head", "bolt", A.flat_mesh("simsek", [(x * 1.2, z * 1.2) for x, z in bolt], 0.06, loc=(0.1, 1.2, 2.85)))
    legs(R, key="cloudDark", paw="cloud", thick=0.15)
    big = [(0, 0.0), (0.3, 0.0), (0.05, -0.45), (0.35, -0.45), (-0.15, -1.2), (0.0, -0.6), (-0.3, -0.6)]
    R.add("tail1", "bolt", A.flat_mesh("simsek", [(x, -z) for x, z in big], 0.08, loc=(0, -1.0, 1.1), rot=(0, 0, 0)))
    for (x, y) in ((0.5, 0.3), (-0.4, -0.2), (0.1, -0.6)):
        R.add("body", "rain", D.ball(0.05, (x, y, 0.55), (0.7, 0.7, 1.6), seg=8))


@creature("element_forest", dict(CAT_PAL, fur=(130, 175, 105), furLight=(200, 230, 170), moss=(95, 150, 80), bark=(140, 100, 70),
                                 leaf=(150, 210, 110), leafDark=(90, 160, 80), shroom=(255, 120, 120), shroomDot=(255, 255, 255),
                                 flower=(255, 190, 215), butter=(255, 226, 150), iris=(120, 190, 90), earInner=(200, 230, 170),
                                 outline=(50, 80, 40)), STD)
def forest(R):
    cat_body(R, "fur", "furLight", girth=0.52)
    R.add("body", "moss", blob([("ell", (0, -0.1, 1.45), 0.4, (1.2, 1.6, 0.4))]))
    for (x, y) in ((0.2, -0.2), (-0.25, 0.2)):
        R.add("body", "bark", D.cyl(0.05, 0.2, (x, y, 1.62), 10, 0.01))
        R.add("body", "shroom", D.ball(0.16, (x, y, 1.73), (1, 1, 0.55), seg=14))
        R.add("body", "shroomDot", D.ball(0.04, (x + 0.05, y + 0.05, 1.8), seg=6))
    cat_head(R, (0, 1.1, 1.95), 0.64, "fur", "furLight")
    eyes(R, (0, 1.1, 1.95), 0.29, 1.66, 1.98, r=0.16, iris=True)
    blushes(R, (0, 1.1, 1.95), 0.64)
    # yaprak kulaklar ve dallı boynuzlar
    for s_, bone in ((-1, "earL"), (1, "earR")):
        o = D.ball(0.28, (s_ * 0.55, 1.05, 2.4), (0.55, 0.2, 1.3), seg=12)
        o.rotation_euler = (0, s_ * 0.5, 0)
        R.add(bone, "leaf", o)
        R.add("head", "bark", curve_tube([(s_ * 0.25, 1.0, 2.45), (s_ * 0.35, 0.95, 2.8), (s_ * 0.5, 0.9, 3.05)], 0.05, taper=0.5))
        R.add("head", "bark", curve_tube([(s_ * 0.33, 0.95, 2.75), (s_ * 0.6, 0.95, 2.85)], 0.035, taper=0.5))
        R.add("head", "leafDark", D.ball(0.1, (s_ * 0.52, 0.9, 3.1), (0.6, 0.3, 1.2), seg=10))
        R.add("head", "flower", D.ball(0.08, (s_ * 0.62, 0.95, 2.88), seg=10))
    legs(R, paw="bark", thick=0.16)
    R.add("tail1", "fur", blob([cap_between((0, -0.95, 1.15), (0, -1.4, 1.55), 0.15)]))
    for k in range(5):
        a = k / 5 * 2 * PI
        R.add("tail1", "flower", D.ball(0.1, (math.cos(a) * 0.12, -1.45, 1.7 + math.sin(a) * 0.12), (1, 0.4, 1), seg=10))
    R.add("tail1", "butter", D.ball(0.06, (0, -1.43, 1.7), seg=8))


@creature("element_ocean", dict(CAT_PAL, fur=(110, 200, 235), furLight=(200, 240, 255), wave=(160, 230, 255), foam=(255, 255, 255),
                                fin=(90, 170, 230), bubble=(220, 245, 255), iris=(40, 130, 200), earInner=(190, 230, 255), outline=(30, 80, 120)), STD)
def ocean(R):
    cat_body(R, "fur", "furLight", girth=0.52)
    cat_head(R, (0, 1.1, 1.95), 0.64, "fur", "furLight")
    eyes(R, (0, 1.1, 1.95), 0.29, 1.66, 1.98, r=0.16, iris=True)
    blushes(R, (0, 1.1, 1.95), 0.64)
    for s_, bone in ((-1, "earL"), (1, "earR")):
        R.add(bone, "fin", A.flat_mesh("yuzgec", [(0, 0), (s_ * 0.45, 0.35), (s_ * 0.5, 0.05), (s_ * 0.3, -0.15)], 0.05,
                                        loc=(s_ * 0.45, 1.05, 2.3)))
    # dalga yele: kıvrılan dalga tepeleri ve köpük
    for k in range(5):
        a = math.radians(-60 + k * 30)
        base = (math.sin(a) * 0.5, 0.85, 2.25 + math.cos(a) * 0.3)
        R.add("head", "wave", curve_tube([base, (base[0], 0.6, base[2] + 0.35), (base[0], 0.75, base[2] + 0.6), (base[0], 0.95, base[2] + 0.55)],
                                          0.1, taper=0.3))
        R.add("head", "foam", D.ball(0.08, (base[0], 0.98, base[2] + 0.55), seg=10))
    R.add("body", "fin", A.flat_mesh("sirt", [(0, 0), (0.35, 0.45), (0.7, 0.0)], 0.06, loc=(0, 0.2, 1.5), rot=(0, 0, PI / 2)))
    legs(R, paw="furLight", thick=0.16)
    R.add("tail1", "fur", curve_tube([(0, -0.95, 1.1), (0, -1.35, 1.0), (0, -1.7, 1.2)], 0.14, taper=0.5))
    for s_ in (-1, 1):
        R.add("tail1", "fin", A.flat_mesh("yuzgec", [(0, 0), (s_ * 0.3, 0.3), (s_ * 0.4, -0.05)], 0.05, loc=(0, -1.75, 1.25), rot=(0.5, 0, 0)))
    for (x, y, z, r) in ((0.8, 0.5, 2.2, 0.12), (-0.85, 0.2, 2.5, 0.09), (0.6, -0.7, 2.4, 0.1)):
        R.add("body", "bubble", D.ball(r, (x, y, z), seg=14))


@creature("element_sand", dict(CAT_PAL, fur=(235, 205, 150), furLight=(250, 230, 190), gold=(255, 200, 80), lapis=(60, 90, 200),
                               sand=(225, 190, 130), iris=(80, 150, 230), earInner=(245, 190, 160), outline=(110, 80, 40)), STD)
def sand(R):
    cat_body(R, "fur", "furLight", girth=0.5)
    cat_head(R, (0, 1.1, 1.95), 0.64, "fur", "furLight")
    eyes(R, (0, 1.1, 1.95), 0.29, 1.66, 1.98, r=0.16, iris=True)
    blushes(R, (0, 1.1, 1.95), 0.64)
    for s_ in (-1, 1):  # sürmeli göz çizgisi
        R.add("head", "lapis", curve_tube([(s_ * 0.18, 1.73, 2.0), (s_ * 0.42, 1.68, 1.98), (s_ * 0.6, 1.55, 1.92)], 0.02, taper=0.5))
    # firavun başlığı (nemes): çizgili kumaş, iki yana sarkan
    for s_ in (-1, 1):
        for k in range(4):
            o = D.box(0.28, 0.5, 0.12, (s_ * 0.58, 1.0 - k * 0.02, 1.9 - k * 0.2), 0.04, rot=(0.2, s_ * 0.2, 0))
            R.add("head", "gold" if k % 2 == 0 else "lapis", o)
    R.add("head", "gold", D.ball(0.68, (0, 1.05, 2.1), (1.02, 0.95, 0.65), seg=20))
    R.add("head", "lapis", D.cyl(0.07, 0.3, (0, 1.72, 2.4), 10, 0.02, rot=(-0.3, 0, 0)))
    for s_, bone in ((-1, "earL"), (1, "earR")):
        R.add(bone, "fur", D.wedge_ear(s_ * 0.45, 1.0, 2.5, 0.5, 0.24))
        R.add(bone, "earInner", D.wedge_ear(s_ * 0.45, 1.12, 2.54, 0.3, 0.07))
    legs(R, paw="furLight", thick=0.16)
    R.add("body", "gold", D.torus(0.42, 0.06, (0, 0.72, 1.45), rot=(1.2, 0, 0), seg=36, minor=8))
    cat_tail(R, "fur", "gold", curl=0.7)
    for k in range(3):
        pts = [(math.cos(a) * (1.2 + 0.1 * k), 0.05 + math.sin(a) * (1.5 + 0.1 * k), 0.4 + k * 0.25 + 0.1 * math.sin(a * 2))
               for a in [k * 2.1 + i / 20 * 1.5 * PI for i in range(21)]]
        R.add("body", "sand", D.tube(pts, 0.04 - k * 0.008))


@creature("element_shadow", dict(CAT_PAL, fur=(45, 35, 70), furLight=(80, 65, 120), wisp=(150, 110, 230), glow=(200, 150, 255),
                                 iris=(190, 140, 255), eye=(20, 10, 30), earInner=(120, 90, 180), outline=(15, 5, 25)), STD)
def shadow(R):
    cat_body(R, "fur", "furLight", girth=0.48)
    cat_head(R, (0, 1.1, 1.95), 0.63, "fur", "furLight")
    eyes(R, (0, 1.1, 1.95), 0.29, 1.64, 1.98, r=0.17, iris=True)
    cat_ears(R, (0, 1.1, 1.95), 0.63, "fur", "earInner", size=1.1, tilt=0.15)
    # bacakları dumana karışır: ince bacaklar + alt uçlarda duman topları
    for bone, x, y in (("legFL", -0.36, 0.6), ("legFR", 0.36, 0.6), ("legHL", -0.4, -0.6), ("legHR", 0.4, -0.6)):
        stub_leg(R, bone, x, y, "fur", None, 0.17)
        R.add(bone, "wisp", blob([("ball", (x, y + 0.08, 0.14), 0.22), ("ball", (x + 0.08, y - 0.06, 0.08), 0.15)]))
    for k in range(3):
        a = -0.5 + k * 0.5
        R.add("tail1", "wisp", curve_tube([(0, -0.95, 1.15), (math.sin(a) * 0.4, -1.4, 1.5), (math.sin(a) * 0.7, -1.7, 2.0),
                                           (math.sin(a) * 0.5, -1.9, 2.4)], 0.13, taper=0.05))
    for (x, y, z) in ((0.85, 0.3, 2.3), (-0.8, -0.3, 2.1), (0.3, -0.8, 2.5)):
        R.add("body", "glow", D.ball(0.09, (x, y, z), seg=12))


@creature("element_light", dict(CAT_PAL, fur=(255, 250, 225), furLight=(255, 255, 245), halo=(255, 230, 140), ray=(255, 240, 180),
                                glow=(255, 250, 210), iris=(255, 190, 60), earInner=(255, 220, 190), outline=(170, 140, 80)), STD)
def light(R):
    cat_body(R, "fur", "furLight", girth=0.5)
    cat_head(R, (0, 1.1, 1.95), 0.64, "fur", "furLight")
    eyes(R, (0, 1.1, 1.95), 0.29, 1.66, 1.98, r=0.16, iris=True)
    blushes(R, (0, 1.1, 1.95), 0.64)
    cat_ears(R, (0, 1.1, 1.95), 0.64, "fur", "earInner")
    R.add("head", "halo", D.torus(0.55, 0.06, (0, 0.75, 2.2), rot=(PI / 2, 0, 0), seg=48, minor=10))
    for i in range(12):
        a = i / 12 * 2 * PI
        R.add("head", "ray", A.flat_mesh("isin", [(-0.06, 0), (0.06, 0), (0, 0.35 if i % 2 == 0 else 0.22)], 0.03,
                                        loc=(math.cos(a) * 0.62, 0.72, 2.2 + math.sin(a) * 0.62), rot=(0, a - PI / 2, 0)))
    legs(R, paw="furLight", thick=0.16)
    cat_tail(R, "fur", "glow", curl=1.0)
    for s_, bone in ((-1, "wingL"), (1, "wingR")):
        feather_wing(R, bone, s_, (s_ * 0.35, -0.08, 1.55), [(6, 1.5, 0.17, 0, 14, 0.0), (4, 0.9, 0.13, 10, 16, 0.06)], ("halo", "ray"))
    for (x, y, z) in ((0.9, 0.5, 2.5), (-0.95, 0.0, 2.3), (0.4, -0.8, 2.7), (-0.3, 0.8, 2.9)):
        R.add("body", "glow", D.ball(0.08, (x, y, z), seg=12))


# ═════════════════════════════ UNIQUE ═════════════════════════════════════════════════════════════════
@creature("unique_pawsocks", {
    "fur": (255, 246, 240), "furShade": (255, 232, 236), "hood": (255, 150, 196), "hoodLight": (255, 206, 226),
    "hoodInner": (255, 226, 238), "sock": (255, 255, 255), "sockPad": (255, 150, 190), "sockStripe": (255, 120, 175),
    "heart": (255, 80, 140), "gold": (255, 205, 90), "gem": (130, 220, 255), "gem2": (255, 110, 170),
    "string": (255, 255, 255), "star": (255, 240, 170), "glow": (255, 190, 235),
    "eye": (40, 28, 48), "iris": (150, 100, 235), "shine": (255, 255, 255), "blush": (255, 180, 202),
    "earInner": (255, 185, 210), "outline": (120, 50, 95),
}, STD)
def pawsocks(R):
    """Unique "Paw": oyundaki kedinin kendisi, pembe kedi kulaklı kapüşonlu hoodie, patili çoraplar, minik taç,
    göğüste kalp, çevresinde süzülen yıldızlar. Kapüşon gerçek kafanın ölçüsüne göre çizilir (layout)."""
    c = Vector((0, 1.12, 1.95))
    r = 0.64
    cat_body(R, "hood", "hoodLight")
    cat_head(R, tuple(c), r, "fur", "furShade")
    legs(R, key="sock", paw="sockPad")
    cat_tail(R, "fur", "hood")
    L = layout()
    s_h = L["head_hw"] / (r * 1.08)
    hh = L["head_half"] / s_h  # gerçek kafanın yarı ölçüleri, eski uzayda (x, y derinlik, z)
    # kapüşon: kafayı saran kabuk, önü açık (yüz görünür), kenarında kabarık yaka
    bpy.ops.mesh.primitive_uv_sphere_add(segments=40, ring_count=20, radius=1.0, location=(0, 0, 0))
    hood = bpy.context.active_object
    bm = bmesh.new()
    bm.from_mesh(hood.data)
    kill = [f for f in bm.faces if f.calc_center_median().y > 0.1 and f.calc_center_median().z > -0.78]
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    bm.to_mesh(hood.data)
    bm.free()
    hood.scale = (hh.x * 1.1, hh.y * 1.12, hh.z * 1.12)
    hood.location = (c.x, c.y - hh.y * 0.08, c.z + hh.z * 0.07)
    sm = hood.modifiers.new("kal", "SOLIDIFY")
    sm.thickness = 0.06
    sm.offset = 1.0
    for p in hood.data.polygons:
        p.use_smooth = True
    R.add("head", "hood", hood)
    # yüz açıklığının kenarı (yumuşak yaka)
    rim_pts = []
    for k in range(33):
        t = k / 32 * 2 * PI
        rim_pts.append((c.x + math.cos(t) * hh.x * 1.06, c.y + hh.y * 0.02, c.z + hh.z * 0.07 + math.sin(t) * hh.z * 1.05))
    R.add("head", "hoodLight", D.tube(rim_pts, 0.05, closed=True, res=3))
    # kapüşon kulakları (iç pembe)
    for sx in (-1, 1):
        ex, ez = c.x + sx * hh.x * 0.66, c.z + hh.z * 0.92
        R.add("head", "hood", D.wedge_ear(ex, c.y - 0.1, ez, 0.46, 0.26, tilt=-sx * 0.16))
        R.add("head", "hoodInner", D.wedge_ear(ex, c.y + 0.02, ez + 0.05, 0.27, 0.07, tilt=-sx * 0.16))
    # minik taç: kapüşonun tepesinde, kulakların arasında
    crown_z = c.z + hh.z * 1.16
    R.add("head", "gold", band(0.26, 0.15, 0.04, c.x, c.y - 0.05, crown_z))
    for i in range(5):
        a = i / 5 * 2 * PI + PI / 2
        R.add("head", "gold", D.cyl(0.06, 0.18, (c.x + math.cos(a) * 0.26, c.y - 0.05 + math.sin(a) * 0.26, crown_z + 0.2), 8, 0.0, r2=0.012))
        R.add("head", "gold", D.ball(0.04, (c.x + math.cos(a) * 0.26, c.y - 0.05 + math.sin(a) * 0.26, crown_z + 0.3), seg=8))
    R.add("head", "gem", D.ball(0.07, (c.x, c.y + 0.22, crown_z + 0.06), (1, 0.6, 1.1), seg=10))
    for sx in (-1, 1):
        R.add("head", "gem2", D.ball(0.045, (c.x + sx * 0.19, c.y + 0.16, crown_z + 0.06), (1, 0.6, 1.1), seg=8))
    # göğüste kalp (hoodie baskısı)
    R.add("body", "heart", A.flat_mesh("kalp", A.heart_outline(0.2), 0.06, loc=(0, 1.12, 1.22)))
    # çevresinde süzülen yıldızlar ve kalpler (parıltı)
    for (x, y, z, sc, kind) in ((0.95, 0.6, 2.7, 0.14, "star"), (-0.95, 0.3, 2.45, 0.11, "star"), (0.8, -0.5, 1.9, 0.09, "glow"),
                                (-0.85, 0.9, 1.55, 0.08, "glow")):
        if kind == "star":
            R.add("body", "star", A.flat_mesh("yildiz", A.star_outline(sc, sc * 0.42), 0.04, loc=(x, y, z)))
        else:
            R.add("body", "glow", A.flat_mesh("kalp", A.heart_outline(sc), 0.04, loc=(x, y, z)))


for _cid, (_fn, _pal, _j) in CREATURES.items():
    _pal.setdefault("noseTip", (255, 140, 170))
    _pal.setdefault("mouth", (90, 50, 60))
    _pal.setdefault("iris", (120, 90, 70))
    _pal.setdefault("whisker", (255, 255, 255))
    _pal.setdefault("earInner", (255, 185, 200))


# ── dışa aktarma ─────────────────────────────────────────────────────────────────────────────────────
def build(out_dir, only=None):
    D.reset()
    info = {}
    col = 0
    for cid, (fn, palette, joints) in CREATURES.items():
        if only and cid not in only:
            continue
        R = Rig()
        fn(R)
        joints = catify(R, joints, cid)
        gx = (col % 5) * 9.0
        gy = (col // 5) * 9.0
        col += 1
        # kemik başına dış çizgi kabuğu
        hulls = {}
        for (bone, key), objs in R.parts.items():
            if key in NO_OUTLINE or key == "outline":
                continue
            for o in objs:
                bpy.context.view_layer.objects.active = o
                for m in list(o.modifiers):
                    bpy.ops.object.modifier_apply(modifier=m.name)
                bpy.ops.object.select_all(action="DESELECT")
                o.select_set(True)
                bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
                hulls.setdefault(bone, []).append(outline(o))
        for bone, objs in hulls.items():
            R.parts[(bone, "outline")] = objs
        for (bone, key), objs in R.parts.items():
            for o in objs:
                bpy.context.view_layer.objects.active = o
                for m in list(o.modifiers):
                    bpy.ops.object.modifier_apply(modifier=m.name)
            bpy.ops.object.select_all(action="DESELECT")
            for o in objs:
                o.select_set(True)
            bpy.context.view_layer.objects.active = objs[0]
            bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
            if len(objs) > 1:
                bpy.ops.object.join()
            j = bpy.context.active_object
            j.name = f"cr_{cid}__{bone}__{key}"
            j.data.name = j.name
            j.location = (j.location[0] + gx, j.location[1] + gy, j.location[2])
        # Roblox ekseni: Blender (x, y, z) → (x, z, −y); ofset OBJ'de (gx, 0, −gy)
        info[cid] = {
            "joints": {b: [p[0], p[2], -p[1]] for b, p in joints.items()},
            "palette": {k: list(v) for k, v in palette.items()},
            "obj": [gx, 0, -gy],
        }
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    out = os.path.join(out_dir, "Yaratik.obj")
    bpy.ops.wm.obj_export(filepath=out, export_selected_objects=True, export_materials=False, export_uv=False,
                          export_normals=False, forward_axis="NEGATIVE_Z", up_axis="Y", apply_modifiers=True,
                          export_triangulated_mesh=True)
    json.dump(info, open(os.path.join(out_dir, "skeleton.json"), "w"), indent=1)
    tris = sum(len(o.data.polygons) for o in bpy.context.scene.objects if o.type == "MESH")
    print("YARATIK", out, len(info), "yaratık", tris, "üçgen")
    return info


def render(out_path, cids):
    """Cycles önizleme: yaratıkları yan yana (dış çizgiler koyu)."""
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 48
    sc.cycles.use_denoising = True
    sc.render.resolution_x, sc.render.resolution_y = 1600, 900
    sc.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("w")
    sc.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (1.0, 0.86, 0.92, 1)
    info = json.load(open(os.path.join(os.path.dirname(out_path), "skeleton.json")))
    mats = {}
    for o in sc.objects:
        if o.type != "MESH":
            continue
        if o.name.endswith("__outline"):
            o.hide_render = True  # ters kabuk Cycles'ta arka yüz kırpılmadan gövdeyi örter; oyunda yalnız kenar
            continue
        cid, _, key = o.name[3:].partition("__")
        key = key.split("__")[-1]
        pal = info.get(cid, {}).get("palette", {})
        c = pal.get(key, (200, 200, 200))
        mk = (cid, key)
        if mk not in mats:
            m = bpy.data.materials.new(f"m_{cid}_{key}")
            m.use_nodes = True
            bsdf = m.node_tree.nodes["Principled BSDF"]
            lin = tuple((ch / 255) ** 2.2 for ch in c)
            bsdf.inputs["Base Color"].default_value = (*lin, 1)
            bsdf.inputs["Roughness"].default_value = 0.45
            if key in NO_OUTLINE and key not in ("eye", "blush", "shine"):
                bsdf.inputs["Emission Color"].default_value = (*lin, 1)
                bsdf.inputs["Emission Strength"].default_value = 1.5
            mats[mk] = m
        o.data.materials.append(mats[mk])
    bpy.ops.mesh.primitive_plane_add(size=200, location=(20, 20, 0))
    lo = Vector((1e9, 1e9, 1e9))
    hi = -lo
    for o in sc.objects:
        if o.type == "MESH" and o.name.startswith("cr_"):
            for c in o.bound_box:
                w = o.matrix_world @ Vector(c)
                lo = Vector((min(lo[i], w[i]) for i in range(3)))
                hi = Vector((max(hi[i], w[i]) for i in range(3)))
    center = (lo + hi) / 2
    radius = (hi - lo).length / 2
    for name, energy, loc in (("key", 3000, (center.x - 8, center.y + 14, 14)), ("rim", 1200, (center.x + 10, center.y - 10, 10))):
        L = bpy.data.objects.new(name, bpy.data.lights.new(name, "AREA"))
        L.data.energy = energy
        L.data.size = 10
        L.location = loc
        L.rotation_euler = (center - L.location).to_track_quat("-Z", "Y").to_euler()
        sc.collection.objects.link(L)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = max(hi.x - lo.x, (hi.y - lo.y) * 1.6) * 1.08
    d = Vector((0.0, 1.0, 0.55)).normalized()
    cam.location = center + d * radius * 3
    cam.rotation_euler = (center - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.collection.objects.link(cam)
    sc.camera = cam
    sc.render.filepath = out_path
    bpy.ops.render.render(write_still=True)
    print("ONIZLEME", out_path)


def closeups(out_dir, ids=None):
    """Her yaratık kendi kadrajında (Cycles, 3/4 önden): out_dir/yakin/<id>.png."""
    info = json.load(open(os.path.join(out_dir, "skeleton.json")))
    render(os.path.join(out_dir, "_hepsi.png"), None)  # malzemeler ve ışıklar kurulsun
    sc = bpy.context.scene
    sc.render.resolution_x, sc.render.resolution_y = 700, 700
    cam = sc.camera
    cam.data.type = "PERSP"
    cam.data.lens = 60
    os.makedirs(os.path.join(out_dir, "yakin"), exist_ok=True)
    for cid in info:
        if ids and cid not in ids:
            continue
        objs = [o for o in sc.objects if o.type == "MESH" and o.name.startswith("cr_" + cid + "__") and not o.name.endswith("__outline")]
        lo = Vector((1e9, 1e9, 1e9))
        hi = -lo
        for o in objs:
            for c in o.bound_box:
                w = o.matrix_world @ Vector(c)
                lo = Vector((min(lo[i], w[i]) for i in range(3)))
                hi = Vector((max(hi[i], w[i]) for i in range(3)))
        center = (lo + hi) / 2
        radius = (hi - lo).length / 2
        d = Vector((0.55, 1.0, 0.45)).normalized()
        cam.location = center + d * radius * 3.1
        cam.rotation_euler = (center - cam.location).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(out_dir, "yakin", cid + ".png")
        bpy.ops.render.render(write_still=True)
    print("YAKIN", out_dir)


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out_dir = os.path.abspath(argv[0] if argv else "build/creatures")
    os.makedirs(out_dir, exist_ok=True)
    if len(argv) > 1 and argv[1] == "closeups":
        ids = argv[2:] or None
        build(out_dir, ids)
        closeups(out_dir, ids)
    elif len(argv) > 1 and argv[1] == "preview":
        ids = argv[3:] or None
        build(out_dir, ids)
        render(os.path.abspath(argv[2]), ids)
    else:
        build(out_dir, argv[1:] or None)
