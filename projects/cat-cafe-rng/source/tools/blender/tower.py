"""Kedi ağacı kulesinin bütün yapısı (Blender, ekransız): gövde, platformlar, dallar, yan direkler, teras,
taban, merdiven, trabzan, köprüler. Hepsi DÜNYA konumunda tek sahnede → tek .glb (bir kez Import 3D).

Kullanım: Blender -b --factory-startup --python tools/blender/tower.py -- OUT_DIR
Ölçüler CatTreeMap.luau sabitleriyle aynı (stud). Roblox (X, Y, Z) → Blender (X, -Z, Y); glTF dışa
aktarıcı Y-yukarı çevirir. Çarpışma oyunda kodun görünmez parçalarıyla; bunlar yalnızca görsel.
Her mesh < 20k üçgen (Roblox sınırı). Renkler vertex color → AO ile birlikte dokuya pişirilir.
"""
import math
import os
import sys

import bmesh
import bpy
import numpy as np

# --- CatTreeMap sabitleri (değişirse burayı da güncelle) ---
R0 = 56.0
RAMP_IN, RAMP_OUT = 56.0, 72.0
START, STEP = -90.0, 90.0
FIRST, RISE = 36.0, 0.4
N = 8
PC, PR = 132.0, 30.0
TY, TR = 520.0, 96.0
POSTS = [(45, 170, 13), (120, 240, 12), (135, 300, 15), (245, 120, 12), (315, 395, 16)]  # (açı ofseti, yükseklik, yarıçap)
POST_R = R0 + 46
BANDS = (120.0, 264.0, 408.0)


def cafe_angle(i):
    return START + (i - 1) * STEP


def cafe_height(i):
    return FIRST + (i - 1) * STEP * RISE


RAMP_START = cafe_angle(1) - FIRST / RISE
RAMP_END = RAMP_START + TY / RISE


def ramp_height(a):
    return min(TY, max(0.0, (a - RAMP_START) * RISE))


def W(X, Y, Z):
    """Roblox dünya → Blender."""
    return (X, -Z, Y)


def polar(a_deg, r, y):
    a = math.radians(a_deg)
    return (math.cos(a) * r, y, math.sin(a) * r)


def rgb(r, g, b):
    return (r / 255, g / 255, b / 255)


PINK = rgb(255, 196, 212)
PINK_D = rgb(244, 168, 196)
CREAM = rgb(255, 246, 238)
WHITE = rgb(255, 255, 252)
LAV = rgb(214, 196, 246)
MINT = rgb(186, 232, 210)
BUTTER = rgb(255, 232, 170)
BOARD = rgb(246, 224, 200)
CARPETS = [PINK, LAV, MINT, BUTTER]


# ---------------------------------------------------------------------------------------------------
# Yardımcılar

class Builder:
    """bmesh + köşe renkleri; bitince Blender objesine dönüşür."""

    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.col = self.bm.loops.layers.float_color.new("Col")

    def face(self, pts, color):
        vs = [self.bm.verts.new(W(*p)) for p in pts]
        f = self.bm.faces.new(vs)
        for loop in f.loops:
            loop[self.col] = (*color, 1.0)
        return f

    def box(self, cf_center, right, up, fwd, sx, sy, sz, color):
        """Yönlü kutu: merkez + eksenler (Roblox uzayında birim vektörler)."""
        c = cf_center
        pts = []
        for dx in (-1, 1):
            for dy in (-1, 1):
                for dz in (-1, 1):
                    pts.append(tuple(c[k] + right[k] * dx * sx / 2 + up[k] * dy * sy / 2 + fwd[k] * dz * sz / 2 for k in range(3)))
        # köşe indeksleri: (dx,dy,dz) → i = ((dx+1)/2)*4 + ((dy+1)/2)*2 + (dz+1)/2
        def P(dx, dy, dz):
            return pts[(dx + 1) // 2 * 4 + (dy + 1) // 2 * 2 + (dz + 1) // 2]
        quads = [
            (P(-1, 1, -1), P(1, 1, -1), P(1, 1, 1), P(-1, 1, 1)),  # üst
            (P(-1, -1, 1), P(1, -1, 1), P(1, -1, -1), P(-1, -1, -1)),  # alt
            (P(-1, -1, -1), P(1, -1, -1), P(1, 1, -1), P(-1, 1, -1)),
            (P(1, -1, 1), P(-1, -1, 1), P(-1, 1, 1), P(1, 1, 1)),
            (P(-1, -1, 1), P(-1, -1, -1), P(-1, 1, -1), P(-1, 1, 1)),
            (P(1, -1, -1), P(1, -1, 1), P(1, 1, 1), P(1, 1, -1)),
        ]
        for q in quads:
            self.face(q, color)

    def tube(self, a, b, r0, r1, color, sides=10, caps=True):
        ax = np.array(b) - np.array(a)
        L = np.linalg.norm(ax)
        d = ax / L
        up = np.array([0, 1, 0]) if abs(d[1]) < 0.95 else np.array([1, 0, 0])
        u = np.cross(d, up)
        u /= np.linalg.norm(u)
        v = np.cross(d, u)
        ring0, ring1 = [], []
        for k in range(sides):
            t = 2 * math.pi * k / sides
            off = u * math.cos(t) + v * math.sin(t)
            ring0.append(tuple(np.array(a) + off * r0))
            ring1.append(tuple(np.array(b) + off * r1))
        for k in range(sides):
            k2 = (k + 1) % sides
            self.face((ring0[k], ring0[k2], ring1[k2], ring1[k]), color)
        if caps:
            self.face(tuple(reversed(ring0)), color)
            self.face(tuple(ring1), color)

    def lathe(self, center, profile, colors, segments=64, a0=0.0, a1=360.0, closed=True):
        """profile: [(r, y)] yukarıdan aşağı; colors: her profil noktası için renk. Merkez Roblox (x, z)."""
        cx, cz = center
        n = segments if closed else segments + 1
        rings = []
        for i in range(n):
            ang = math.radians(a0 + (a1 - a0) * i / segments)
            rings.append([(cx + math.cos(ang) * r, y, cz + math.sin(ang) * r) for r, y in profile])
        for i in range(segments):
            i2 = (i + 1) % n if closed else i + 1
            for j in range(len(profile) - 1):
                c = colors[j]
                self.face((rings[i][j], rings[i2][j], rings[i2][j + 1], rings[i][j + 1]), c)

    def sphere(self, center, radius, color, seg=8, ring=5):
        pts = []
        for i in range(ring + 1):
            th = math.pi * i / ring
            row = []
            for j in range(seg):
                ph = 2 * math.pi * j / seg
                row.append((center[0] + radius * math.sin(th) * math.cos(ph), center[1] + radius * math.cos(th), center[2] + radius * math.sin(th) * math.sin(ph)))
            pts.append(row)
        for i in range(ring):
            for j in range(seg):
                j2 = (j + 1) % seg
                if i == 0:
                    self.face((pts[0][j], pts[1][j2], pts[1][j]), color)
                elif i == ring - 1:
                    self.face((pts[i][j], pts[i][j2], pts[i + 1][j]), color)
                else:
                    self.face((pts[i][j], pts[i][j2], pts[i + 1][j2], pts[i + 1][j]), color)

    def finish(self):
        me = bpy.data.meshes.new(self.name)
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=1e-4)
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        self.bm.to_mesh(me)
        self.bm.free()
        obj = bpy.data.objects.new(self.name, me)
        bpy.context.collection.objects.link(obj)
        for p in me.polygons:
            p.use_smooth = True
        me.color_attributes.active_color = me.color_attributes["Col"]
        return obj


def tris(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def bake(obj, out_dir, tex=1024, ao=0.3, samples=48, lightmap=False):
    """Köşe rengi + AO → tek doku; malzeme yalnız dokuyu kullanır."""
    sc = bpy.context.scene
    sc.cycles.samples = samples
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    if lightmap:
        # binlerce küçük düz yüz (basamak, trabzan): her yüze eşit alan, koyu kenar sızması olmasın
        bpy.ops.uv.lightmap_pack(PREF_CONTEXT="ALL_FACES", PREF_PACK_IN_ONE=True, PREF_MARGIN_DIV=0.3)
    else:
        bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.004)
    bpy.ops.object.mode_set(mode="OBJECT")
    mat = bpy.data.materials.new(obj.name + "_Mat")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    vc = nt.nodes.new("ShaderNodeVertexColor")
    vc.layer_name = "Col"
    nt.links.new(vc.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.85
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    imgs = {}
    for kind in ("DIFFUSE", "AO"):
        img = bpy.data.images.new(f"{obj.name}_{kind}", tex, tex, alpha=False)
        node = nt.nodes.new("ShaderNodeTexImage")
        node.image = img
        nt.nodes.active = node
        if kind == "DIFFUSE":
            bpy.ops.object.bake(type="DIFFUSE", pass_filter={"COLOR"}, margin=4)
        else:
            bpy.ops.object.bake(type="AO", margin=4)
        imgs[kind] = img
        nt.nodes.remove(node)
    d = np.array(imgs["DIFFUSE"].pixels[:]).reshape(tex, tex, 4)
    a = np.array(imgs["AO"].pixels[:]).reshape(tex, tex, 4)[:, :, :1]
    d[:, :, :3] = np.clip(d[:, :, :3] * (1 - ao * (1 - a)), 0, 1)
    out = bpy.data.images.new(obj.name + "_Tex", tex, tex, alpha=False)
    out.pixels = d.flatten().tolist()
    out.filepath_raw = os.path.join(out_dir, obj.name + ".png")
    out.file_format = "PNG"
    out.save()
    out.pack()
    nt.nodes.remove(vc)
    node = nt.nodes.new("ShaderNodeTexImage")
    node.image = out
    nt.links.new(node.outputs["Color"], bsdf.inputs["Base Color"])
    print(f"PISTI {obj.name} tris={tris(obj)}")


# ---------------------------------------------------------------------------------------------------
# Parçalar

def trunk():
    b = Builder("KK_Govde")
    segs, row = 64, 4.0
    rows = int(TY / row)
    prof, cols = [], []
    for i in range(rows, -1, -1):
        y = min(TY - 0.4, i * row)
        r = R0 + 9.0 * math.exp(-y / 7.0)
        band = 0.0
        for bb in BANDS:
            d = (y - bb) / 3.2
            r += 3.4 * math.exp(-d * d)
            band = max(band, math.exp(-((y - bb) / 3.0) ** 2))
        t = y / TY
        base = [PINK_D[k] + (PINK[k] - PINK_D[k]) * t for k in range(3)]
        prof.append((r, y))
        cols.append(tuple(base[k] + (CREAM[k] - base[k]) * band for k in range(3)))
    prof.insert(0, (0.0, TY - 0.4))
    cols.insert(0, cols[0])
    b.lathe((0, 0), prof, cols, segments=segs)
    # sarmal pastel şerit: dar, açık renkli bantlar (renk köşe ile; ayrı geometri yok)
    obj = b.finish()
    me = obj.data
    col = me.color_attributes["Col"]
    for poly in me.polygons:
        for li in poly.loop_indices:
            v = me.vertices[me.loops[li].vertex_index].co
            X, Y, Z = v.x, v.z, -v.y
            ang = math.degrees(math.atan2(Z, X))
            phase = (Y / RISE - ang) / 360.0 * 6.0
            s = (0.5 + 0.5 * math.cos(2 * math.pi * phase)) ** 6
            c = col.data[li].color
            col.data[li].color = (c[0] + (1 - c[0]) * 0.3 * s, c[1] + (1 - c[1]) * 0.3 * s, c[2] + (1 - c[2]) * 0.3 * s, 1)
    return obj


def platform(i):
    a, h = cafe_angle(i), cafe_height(i)
    cx, _, cz = polar(a, PC, 0)
    carpet = CARPETS[(i - 1) % len(CARPETS)]
    edge = tuple(carpet[k] * 0.9 for k in range(3))
    b = Builder(f"KK_Platform_{i}")
    prof = [(0, h + 0.3), (24, h + 0.2), (29.0, h - 0.1), (30.4, h - 0.8), (30.6, h - 1.7), (30.2, h - 2.6), (28.8, h - 3.3), (10, h - 3.5), (7.5, h - 4.4), (7.0, h - 6.0), (0, h - 6.0)]
    cols = [carpet, carpet, edge, edge, edge, BOARD, BOARD, BOARD, BOARD, BOARD]
    b.lathe((cx, cz), prof, cols, segments=64)
    for k in range(40):
        ang = math.radians(k * 9)
        b.sphere((cx + math.cos(ang) * 30.9, h - 1.5, cz + math.sin(ang) * 30.9), 1.25, WHITE)
    return b.finish()


def branch(i):
    a, h = cafe_angle(i), cafe_height(i)
    b = Builder(f"KK_Dal_{i}")
    p0 = np.array(polar(a, R0 - 1, h - 34))
    p2 = np.array(polar(a, PC - 4, h - 5))
    p1 = np.array(polar(a, (R0 + PC) / 2, h - 30))
    prev = None
    n = 14
    for k in range(n + 1):
        t = k / n
        p = (1 - t) ** 2 * p0 + 2 * (1 - t) * t * p1 + t * t * p2
        if prev is not None:
            r0 = 4.6 - 1.2 * (k - 1) / n
            r1 = 4.6 - 1.2 * k / n
            b.tube(tuple(prev), tuple(p), r0, r1, PINK if k % 3 else PINK_D, sides=14, caps=(k == 1 or k == n))
        prev = p
    b.sphere(tuple(p2), 3.6, PINK, seg=12, ring=7)
    return b.finish()


def terrace():
    b = Builder("KK_Teras")
    gap0 = (RAMP_END - 60) % 360
    a0, a1 = RAMP_END % 360, (RAMP_END % 360) + 300  # açıklık dışında kalan 300°
    prof = [(R0 - 1, TY + 0.1), (TR - 3, TY + 0.1), (TR - 0.5, TY - 0.4), (TR, TY - 1.6), (TR - 0.6, TY - 2.9), (TR - 3, TY - 3.4), (R0 - 1, TY - 3.4)]
    cols = [LAV, LAV, LAV, BOARD, BOARD, BOARD]
    b.lathe((0, 0), prof, cols, segments=100, a0=a0, a1=a1, closed=False)
    # merkez disk
    b.lathe((0, 0), [(0, TY + 0.15), (R0, TY + 0.15), (R0, TY - 1.0)], [LAV, LAV], segments=64)
    # kabarık kenar ve trabzan
    k = 0
    ang = a0 + 3
    while ang < a1 - 2:
        p = polar(ang, TR + 1.5, TY - 1.2)
        b.sphere(p, 3.6, PINK if k % 2 == 0 else WHITE, seg=10, ring=6)
        k += 1
        ang += 6
    ang = a0
    k = 0
    while ang <= a1 + 0.01:
        post = polar(ang, TR - 0.8, TY)
        top = polar(ang, TR - 0.8, TY + 3.2)
        b.tube(post, top, 0.3, 0.3, WHITE, sides=6)
        if ang + 10 <= a1 + 0.01:
            nxt = polar(ang + 10, TR - 0.8, TY + 3.2)
            b.tube(top, nxt, 0.32, 0.32, PINK if k % 2 == 0 else WHITE, sides=8, caps=False)
        ang += 10
        k += 1
    _ = gap0
    return b.finish()


def base_bed():
    b = Builder("KK_Taban")
    prof = [(R0 + 6, 1.3), (106, 1.2), (108.5, 0.6), (108.5, -0.4), (R0 + 6, -0.4)]
    b.lathe((0, 0), prof, [LAV, LAV, BOARD, BOARD], segments=96)
    for k in range(72):
        b.sphere(polar(k * 5, 110, 1.0), 3.0, PINK if k % 2 == 0 else WHITE, seg=10, ring=6)
    return b.finish()


def side_post(n, off, height, radius):
    a = cafe_angle(1) + off
    cx, _, cz = polar(a, POST_R, 0)
    b = Builder(f"KK_YanDirek_{n}")
    prof = [(0, height + 2.2), (21, height + 2.1), (22.4, height + 1.4), (22.6, height + 0.4), (22, height - 0.6), (radius + 1.5, height - 1.0)]
    cols = [CARPETS[(n + 1) % 4], CARPETS[(n + 1) % 4], BOARD, BOARD, BOARD]
    y = height - 1.0
    while y > 8:
        y2 = max(8, y - 4)
        prof.append((radius, y2))
        cols.append(PINK if int(y2 / 4) % 2 else PINK_D)
        y = y2
    prof += [(radius + 2, 6), (radius + 6, 4), (radius + 6.4, 1.5), (radius + 5, 0), (0, 0)]
    cols += [PINK, CARPETS[n % 4], CARPETS[n % 4], BOARD, BOARD]
    b.lathe((cx, cz), prof, cols[: len(prof) - 1], segments=48)
    for k in range(30):
        ang = math.radians(k * 12)
        b.sphere((cx + math.cos(ang) * 22.9, height + 0.9, cz + math.sin(ang) * 22.9), 1.2, WHITE)
    # gövdeye kol
    p0 = polar(a, R0 - 1, height * 0.55)
    p1 = polar(a, POST_R - 10, height * 0.55 + 10)
    b.tube(p0, p1, 4.0, 4.0, PINK_D, sides=14)
    return b.finish()


def stairs():
    b = Builder("KK_Merdiven")
    width = RAMP_OUT - RAMP_IN
    r_mid = (RAMP_IN + RAMP_OUT) / 2
    a = RAMP_START
    k = 0
    while a < RAMP_END - 0.01:
        sm = a + 1.25
        top = ramp_height(sm) + 0.5
        c = polar(sm, r_mid, top - 0.6)
        rad = math.radians(sm)
        out = (math.cos(rad), 0, math.sin(rad))
        tan = (-math.sin(rad), 0, math.cos(rad))
        tread = 2 * RAMP_OUT * math.sin(math.radians(1.25)) * 1.08
        b.box(c, out, (0, 1, 0), tan, width, 1.2, tread, WHITE if k % 2 == 0 else PINK)
        if k % 2 == 0:
            # alt kiriş (5°): basamakların altında eğimli tahta
            p0 = polar(a, r_mid, ramp_height(a) - 1.4)
            p1 = polar(a + 5, r_mid, ramp_height(a + 5) - 1.4)
            mid = tuple((p0[j] + p1[j]) / 2 for j in range(3))
            d = np.array(p1) - np.array(p0)
            L = float(np.linalg.norm(d))
            fwd = tuple(d / L)
            upv = np.cross(np.array(fwd), np.array(out))
            upv /= np.linalg.norm(upv)
            if upv[1] < 0:
                upv = -upv
            b.box(mid, out, tuple(upv), fwd, width, 1.0, L + 0.3, BOARD)
        if k % 8 == 0 and ramp_height(sm) > 8:
            b.tube(polar(sm, RAMP_IN - 1, ramp_height(sm) - 9), polar(sm, RAMP_OUT - 1.5, ramp_height(sm) - 1.6), 0.7, 0.7, BOARD, sides=8)
        a += 2.5
        k += 1
    return b.finish()


def near_cafe(ang):
    return any(abs(ang - cafe_angle(i)) <= 7 for i in range(1, N + 1))


def railing():
    b = Builder("KK_Korkuluk")
    a = RAMP_START + 8
    k = 0
    while a < RAMP_END - 0.01:
        if not near_cafe(a):
            base = polar(a, RAMP_OUT - 0.5, ramp_height(a) + 0.5)
            top = polar(a, RAMP_OUT - 0.5, ramp_height(a) + 3.2)
            b.tube(base, top, 0.25, 0.25, WHITE, sides=6)
            b.sphere(polar(a, RAMP_OUT - 0.5, ramp_height(a) + 3.5), 0.45, PINK, seg=6, ring=3)
            a2 = a + 5
            if not near_cafe(a2) and a2 < RAMP_END:
                top2 = polar(a2, RAMP_OUT - 0.5, ramp_height(a2) + 3.2)
                b.tube(top, top2, 0.28, 0.28, PINK if k % 2 == 0 else WHITE, sides=8, caps=False)
        a += 5
        k += 1
    return b.finish()


def bridges():
    b = Builder("KK_Kopru")
    for i in range(1, N + 1):
        a, h = cafe_angle(i), cafe_height(i)
        p0, p1 = polar(a, RAMP_OUT - 0.5, h - 0.5), polar(a, PC - PR + 1.5, h - 0.5)
        rad = math.radians(a)
        out = (math.cos(rad), 0, math.sin(rad))
        tan = (-math.sin(rad), 0, math.cos(rad))
        L = PC - PR + 1.5 - (RAMP_OUT - 0.5)
        mid = tuple((p0[j] + p1[j]) / 2 for j in range(3))
        planks = 8
        for p in range(planks):
            t0 = -L / 2 + L * (p + 0.5) / planks
            c = tuple(mid[j] + out[j] * t0 for j in range(3))
            b.box(c, tan, (0, 1, 0), out, 12, 1.0, L / planks - 0.25, WHITE if p % 2 == 0 else PINK)
        for side in (-1, 1):
            for q in range(5):
                t0 = -L / 2 + 0.6 + q * (L - 1.2) / 4
                base = tuple(mid[j] + out[j] * t0 + tan[j] * side * 5.7 for j in range(3))
                top = (base[0], base[1] + 3.0, base[2])
                b.tube(base, top, 0.25, 0.25, WHITE, sides=6)
            e0 = tuple(mid[j] + out[j] * (-L / 2) + tan[j] * side * 5.7 for j in range(3))
            e1 = tuple(mid[j] + out[j] * (L / 2) + tan[j] * side * 5.7 for j in range(3))
            b.tube((e0[0], e0[1] + 3, e0[2]), (e1[0], e1[1] + 3, e1[2]), 0.28, 0.28, PINK, sides=8)
    return b.finish()


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out_dir = os.path.abspath(argv[0] if argv else "build/blender")
    os.makedirs(out_dir, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.render.bake.margin = 4
    objs = [trunk(), base_bed(), terrace(), stairs(), railing(), bridges()]
    objs += [platform(i) for i in range(1, N + 1)]
    objs += [branch(i) for i in range(1, N + 1)]
    objs += [side_post(n + 1, *POSTS[n]) for n in range(len(POSTS))]
    for o in objs:
        t = tris(o)
        assert t < 20000, f"{o.name}: {t} üçgen (> 20k)"
    for o in objs:
        big = o.name in ("KK_Govde", "KK_Merdiven", "KK_Korkuluk", "KK_Teras", "KK_Taban", "KK_Kopru")
        thin = o.name in ("KK_Merdiven", "KK_Korkuluk", "KK_Kopru")
        bake(o, out_dir, tex=2048 if thin else (1024 if big else 512), ao=0.0 if thin else 0.25, lightmap=thin)
    bpy.ops.object.select_all(action="SELECT")
    path = os.path.join(out_dir, "KK_Kule.glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True)
    print("KULE_OK", path, len(objs), "obje")
