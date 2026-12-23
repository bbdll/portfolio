"""Sevimli kafe kedisi parçaları (Blender, ekransız) → OBJ + meta.json (CatRig iskeletiyle birebir).

Kullanıcı (2026-09-27): "önceki kedi modellerimizi Blender'dan yap, minnoş salak bir şey olsun, parlak
olsun, eski modele benzesin, yürüme fiziklerini taşısın". Yapay zekâ ırk modelleri fazla gerçekçi kaçtı.
Parça adları, eklem noktaları ve yüz bağlantıları eski kütüphaneyle aynı (CatRig, CatPoses, CatAppearance
değişmeden çalışır); şekiller daha yuvarlak ve bebeksi: iri, mochi yanaklı kafa, tombul gövde, top patiler,
yuvarlak uçlu kulaklar, kalın kuyruk.

Yöntem: Blender içinde numpy ile işaretli uzaklık alanları (SDF) → surface nets → Blender Decimate
(çökertme) → yüzeye geri oturtma, SDF normalleri (pürüzsüz gölgeleme). Dış çizgi = ters kabuk (_hull),
desenler = şişirilmiş taban ∩ bölge kabukları (renk MeshPart.Color ile; tek mesh her tüye boyanır).

Kullanım:
  Blender -b --factory-startup --python tools/blender/cats.py -- build
      → build/catmesh/KediKafe_Kedi.obj + build/catmesh/meta.json
  Blender -b --factory-startup --python tools/blender/cats.py -- preview OUT.png [poz] [ırk]
      → Cycles önizleme (poz: stand | sit | loaf | sleep | groomFace | stretch; ırk: tabby | tuxedo | calico | siamese)
Sonra Studio: File → Import 3D (OBJ, "KediKafe_Kedi"), ardından
  python3 tools/catmesh/build_obj.py ids KediKafe_Kedi   (MeshId'ler → src/visual/CatMeshData.luau)
"""
import json
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT_DIR = os.path.join(ROOT, "build", "catmesh")
GRID = 4.0
COLS = 8
MAX_TRIS = 20000

# ── SDF kütüphanesi (P: (N, 3) dizisi) ────────────────────────────────────────────────────────────


def V(*a):
    return np.array(a, dtype=np.float64)


def length(v):
    return np.sqrt((v * v).sum(-1))


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
    return b + (a - b) * h - k * h * (1 - h)


def ellipsoid(p, c, r):
    q = p - c
    k0 = length(q / r)
    k1 = np.maximum(length(q / (r * r)), 1e-9)
    return k0 * (k0 - 1) / k1


def capsule(p, a, b, r):
    pa, ba = p - a, b - a
    h = np.clip((pa @ ba) / (ba @ ba), 0.0, 1.0)
    return length(pa - np.outer(h, ba)) - r


def round_cone(p, a, b, r1, r2):
    ba = b - a
    l2 = ba @ ba
    rr = r1 - r2
    a2 = l2 - rr * rr
    il2 = 1.0 / l2
    pa = p - a
    y = pa @ ba
    z = y - l2
    xv = pa * l2 - np.outer(y, ba)
    x2 = (xv * xv).sum(-1)
    y2 = y * y * l2
    z2 = z * z * l2
    k = np.sign(rr) * rr * rr * x2
    d_top = np.sqrt(x2 + z2) * il2 - r2
    d_bot = np.sqrt(x2 + y2) * il2 - r1
    d_mid = (np.sqrt(x2 * a2 * il2) + y * rr) * il2 - r1
    return np.where(np.sign(z) * a2 * z2 > k, d_top, np.where(np.sign(y) * a2 * y2 < k, d_bot, d_mid))


def band(value, threshold, slope):
    return (threshold - value) * slope


def blobs(q, centers, r):
    d = np.full(len(q), np.inf)
    for c in centers:
        d = np.minimum(d, length(q - V(*c)) - r)
    return d


# ── Şekiller (birim uzay: boyu 1.0 olan kedi; ileri = -Z, yukarı = +Y) ─────────────────────────────

HS = 0.8  # kafa ölçeği (eski 0.7): iri, bebeksi kafa


def head_raw(q):
    ax = q.copy()
    ax[:, 0] = np.abs(ax[:, 0])
    d = ellipsoid(q, V(0, 0, 0), V(1.2, 0.98, 1.0))
    d = smin(d, ellipsoid(ax, V(0.6, -0.34, -0.2), V(0.62, 0.5, 0.6)), 0.3)  # mochi yanaklar
    d = smin(d, ellipsoid(q, V(0, -0.36, -0.8), V(0.36, 0.24, 0.24)), 0.2)  # küçük ağız
    return d


def head(p):
    return head_raw(p / HS) * HS


EAR_BASE = V(0.64, 0.6, 0.02) * HS
EAR_TILT = 24.0
EARS = {
    "normal": {"L": 0.5, "r1": 0.3, "r2": 0.1},
    "big": {"L": 0.66, "r1": 0.34, "r2": 0.1},
    "small": {"L": 0.38, "r1": 0.28, "r2": 0.12},
    "tuft": {"L": 0.5, "r1": 0.3, "r2": 0.1, "tuft": True},
}


def ear_shape(e):
    L, r1, r2 = e["L"], e["r1"], e["r2"]

    def f(p):
        q = p.copy()
        q[:, 2] /= 0.8
        d = round_cone(q, V(0, 0, 0), V(0, L, 0.04), r1, r2) * 0.8
        if e.get("tuft"):
            d = smin(d, capsule(p, V(0, L - 0.06, 0.03), V(0, L + 0.16, 0.05), 0.03), 0.03)
        return d

    return f


def torso(p):
    d = ellipsoid(p, V(0, 0, 0), V(0.82, 0.7, 1.06))
    d = smin(d, ellipsoid(p, V(0, 0.08, -0.58), V(0.74, 0.68, 0.6)), 0.3)
    d = smin(d, ellipsoid(p, V(0, 0.0, 0.58), V(0.78, 0.66, 0.56)), 0.3)
    d = smin(d, ellipsoid(p, V(0, -0.18, 0.0), V(0.72, 0.62, 0.8)), 0.3)  # tombul karın
    return d


def paw(p):
    return ellipsoid(p, V(0, -0.8, -0.08), V(0.27, 0.17, 0.32))


def front_leg(p):
    d = capsule(p, V(0, 0.05, 0), V(0, -0.72, 0), 0.22)
    return smin(d, paw(p), 0.1)


def hind_leg(p):
    d = ellipsoid(p, V(0, -0.08, 0.02), V(0.31, 0.44, 0.46))
    d = smin(d, capsule(p, V(0, -0.1, 0.08), V(0, -0.72, 0.02), 0.21), 0.15)
    return smin(d, paw(p), 0.1)


def tail_seg(p):
    return capsule(p, V(0, 0, 0), V(0, 0, 0.3), 0.16)


def tail_tip(p):
    return smin(capsule(p, V(0, 0, 0), V(0, 0, 0.22), 0.15), ellipsoid(p, V(0, 0, 0.3), V(0.19, 0.19, 0.22)), 0.1)


# ad → (sdf, min, max, çözünürlük, dış çizgi kalınlığı, hedef üçgen)
PARTS = {
    "cat_head": (head, (-1.15, -0.95, -1.0), (1.15, 0.92, 0.95), 0.025, 0.03, 3000),
    "cat_torso": (torso, (-1.0, -1.0, -1.35), (1.0, 0.95, 1.35), 0.035, 0.035, 2400),
    "cat_leg_front": (front_leg, (-0.36, -1.06, -0.5), (0.36, 0.34, 0.32), 0.022, 0.026, 700),
    "cat_leg_hind": (hind_leg, (-0.42, -1.06, -0.52), (0.42, 0.44, 0.56), 0.022, 0.026, 900),
    "cat_tail_seg": (tail_seg, (-0.22, -0.22, -0.22), (0.22, 0.22, 0.52), 0.02, 0.024, 260),
    "cat_tail_tip": (tail_tip, (-0.26, -0.26, -0.22), (0.26, 0.26, 0.58), 0.02, 0.024, 320),
}
EAR_TARGETS = {"normal": 520, "big": 620, "small": 440, "tuft": 720}
for _name, _e in EARS.items():
    _r = _e["r1"] + 0.08
    _L = _e["L"] + (0.22 if _e.get("tuft") else 0)
    PARTS["cat_ear_" + _name] = (
        ear_shape(_e), (-_r, -_r, -_r), (_r, _L + 0.12, _r + 0.04),
        0.015 if _e.get("tuft") else 0.018, 0.02, EAR_TARGETS[_name],
    )
HULL_RATIO = 0.55
SHELL_GROW = 0.012


def head_region(f):
    def g(p):
        return f(p / HS) * HS
    return g


def muzzle_region(q):
    return np.maximum(length(q - V(0, -0.38, -0.82)) - 0.5, q[:, 1] + 0.14)


def _blaze(q):
    x, y, z = q[:, 0], q[:, 1], q[:, 2]
    b = np.maximum(np.maximum(z + 0.55, y - 0.05), np.abs(x) - (0.16 + (0.05 - y) * 1.0))
    return np.minimum(b, muzzle_region(q))


def _tabby(q):
    x, y, z = q[:, 0], q[:, 1], q[:, 2]
    ax = np.abs(x)
    forehead = np.maximum.reduce([0.3 - y, z - 0.2, ax - 0.5, band(np.abs(np.sin(x * 11)), 0.78, 0.12)])
    cheeks = np.maximum.reduce([1.0 - ax, -0.35 - y, y - 0.1, band(np.sin(y * 16 + 1), 0.65, 0.06)])
    crown = np.maximum.reduce([0.45 - y, -z, band(np.sin(z * 9 + 0.5), 0.55, 0.1)])
    return np.minimum.reduce([forehead, cheeks, crown])


CALICO_A = [(-0.7, 0.35, -0.3), (-0.95, 0.0, 0.2), (-0.4, 0.7, 0.3)]
CALICO_B = [(0.75, 0.55, 0.35), (0.3, 0.85, 0.5)]


def _spots(p):
    d = np.full(len(p), np.inf)
    for i in range(6):
        for j in range(-2, 3):
            z = -0.95 + i * 0.38 + (j % 2) * 0.19
            a = j * 0.55
            c = V(math.sin(a) * 0.86, 0.05 + math.cos(a) * 0.74, z)
            d = np.minimum(d, length(p - c) - 0.14)
    return d


def _leg_stripes(p):
    y = p[:, 1]
    return np.maximum(-0.55 - y, band(np.sin(y * 11 + 1.2), 0.55, 0.08))


SHELLS = {
    "cat_head_muzzle": ("cat_head", head_region(muzzle_region)),
    "cat_head_blaze": ("cat_head", head_region(_blaze)),
    "cat_head_tabby": ("cat_head", head_region(_tabby)),
    "cat_head_mask": ("cat_head", head_region(lambda q: ellipsoid(q, V(0, -0.28, -0.85), V(0.78, 0.62, 0.5)))),
    "cat_head_patch_a": ("cat_head", head_region(lambda q: blobs(q, CALICO_A, 0.42))),
    "cat_head_patch_b": ("cat_head", head_region(lambda q: blobs(q, CALICO_B, 0.4))),
    "cat_head_cap": ("cat_head", head_region(lambda q: np.maximum(0.3 - q[:, 1], q[:, 2] - 0.1 - (q[:, 1] - 0.3) * 1.5))),
    "cat_torso_bib": ("cat_torso", lambda p: np.maximum(p[:, 2] + 0.42, p[:, 1] - 0.22)),
    "cat_torso_belly": ("cat_torso", lambda p: p[:, 1] + 0.42),
    "cat_torso_lower": ("cat_torso", lambda p: p[:, 1] + 0.08 + np.sin(p[:, 2] * 3) * 0.06),
    "cat_torso_stripes": ("cat_torso", lambda p: np.maximum(0.02 - p[:, 1], band(np.sin(p[:, 2] * 7.5), 0.4, 0.12))),
    "cat_torso_spots": ("cat_torso", _spots),
    "cat_torso_patch_a": ("cat_torso", lambda p: blobs(p, [(-0.6, 0.45, -0.3), (-0.7, 0.2, 0.25), (-0.3, 0.6, 0.55)], 0.42)),
    "cat_torso_patch_b": ("cat_torso", lambda p: blobs(p, [(0.55, 0.5, 0.6), (0.75, 0.1, 0.1), (0.3, 0.65, -0.55)], 0.38)),
    "cat_leg_front_mitt": ("cat_leg_front", lambda p: p[:, 1] + 0.62),
    "cat_leg_front_sock": ("cat_leg_front", lambda p: p[:, 1] + 0.32),
    "cat_leg_front_stripes": ("cat_leg_front", _leg_stripes),
    "cat_leg_hind_mitt": ("cat_leg_hind", lambda p: p[:, 1] + 0.62),
    "cat_leg_hind_sock": ("cat_leg_hind", lambda p: p[:, 1] + 0.32),
    "cat_leg_hind_stripes": ("cat_leg_hind", _leg_stripes),
    "cat_tail_seg_ring": ("cat_tail_seg", lambda p: np.abs(p[:, 2] - 0.15) - 0.075),
}


def _ear_inner(e):
    L, r1, r2 = e["L"], e["r1"], e["r2"]

    def f(p):
        x, y, z = p[:, 0], p[:, 1], p[:, 2]
        t = np.clip(y / L, 0, 1)
        half = (r1 + (r2 - r1) * t) * 0.62
        return np.maximum.reduce([z + 0.02, np.abs(x) - half, 0.12 - y, y - L * 0.86])

    return f


for _name, _e in EARS.items():
    SHELLS["cat_ear_" + _name + "_inner"] = ("cat_ear_" + _name, _ear_inner(_e))


def mesh_list():
    names = []
    for n in PARTS:
        names += [n, n + "_hull"]
    names += list(SHELLS)
    return sorted(names)


def spec(name):
    """(sdf, min, max, çözünürlük, içe dönük mü)"""
    if name.endswith("_hull") and name[:-5] in PARTS:
        sdf, lo, hi, res, w, _ = PARTS[name[:-5]]
        pad = w + 0.04
        return (lambda p: sdf(p) - w), np.array(lo) - pad, np.array(hi) + pad, res, True
    if name in PARTS:
        sdf, lo, hi, res, _, _ = PARTS[name]
        return sdf, np.array(lo), np.array(hi), res, False
    base, region = SHELLS[name]
    sdf, lo, hi, res, _, _ = PARTS[base]
    return (lambda p: np.maximum(sdf(p) - SHELL_GROW, region(p))), np.array(lo) - 0.03, np.array(hi) + 0.03, res, False


# ── Surface nets ─────────────────────────────────────────────────────────────────────────────────

def grad(sdf, p):
    e = 0.004
    g = np.stack([
        sdf(p + V(e, 0, 0)) - sdf(p - V(e, 0, 0)),
        sdf(p + V(0, e, 0)) - sdf(p - V(0, e, 0)),
        sdf(p + V(0, 0, e)) - sdf(p - V(0, 0, e)),
    ], -1)
    n = length(g)[:, None]
    return np.where(n > 1e-9, g / np.maximum(n, 1e-9), V(0, 1, 0))


def project(sdf, p, steps=3):
    for _ in range(steps):
        p = p - grad(sdf, p) * sdf(p)[:, None]
    return p


CORNERS = [(0, 0, 0), (1, 0, 0), (0, 1, 0), (1, 1, 0), (0, 0, 1), (1, 0, 1), (0, 1, 1), (1, 1, 1)]
EDGES = [(0, 1), (2, 3), (4, 5), (6, 7), (0, 2), (1, 3), (4, 6), (5, 7), (0, 4), (1, 5), (2, 6), (3, 7)]


def surface_nets(sdf, lo, hi, res):
    n = np.ceil((hi - lo) / res).astype(int)
    nx, ny, nz = n
    axes = [lo[i] + np.arange(n[i] + 1) * res for i in range(3)]
    X, Y, Z = np.meshgrid(*axes, indexing="ij")
    F = sdf(np.stack([X, Y, Z], -1).reshape(-1, 3)).reshape(nx + 1, ny + 1, nz + 1)
    C = [F[o[0]:o[0] + nx, o[1]:o[1] + ny, o[2]:o[2] + nz] for o in CORNERS]
    neg = np.zeros((nx, ny, nz), bool)
    pos = np.zeros((nx, ny, nz), bool)
    for c in C:
        neg |= c < 0
        pos |= c >= 0
    mixed = neg & pos
    s = np.zeros((nx, ny, nz, 3))
    cnt = np.zeros((nx, ny, nz))
    for a, b in EDGES:
        ca, cb = C[a], C[b]
        cross = (ca < 0) != (cb < 0)
        t = np.where(cross, ca / np.where(cross, ca - cb, 1.0), 0.0)
        oa, ob = np.array(CORNERS[a], float), np.array(CORNERS[b], float)
        s += (oa + (ob - oa) * t[..., None]) * cross[..., None]
        cnt += cross
    cells = np.argwhere(mixed)
    verts = lo + (cells + s[mixed] / cnt[mixed][:, None]) * res
    verts = project(sdf, verts, 2)
    vid = -np.ones((nx, ny, nz), int)
    vid[mixed] = np.arange(len(cells))
    quads = []
    sx = (F[:-1, :, :] < 0) != (F[1:, :, :] < 0)
    i, j, k = np.nonzero(sx[:, 1:ny, 1:nz])
    j, k = j + 1, k + 1
    quads.append(np.stack([vid[i, j - 1, k - 1], vid[i, j, k - 1], vid[i, j, k], vid[i, j - 1, k]], -1))
    sy = (F[:, :-1, :] < 0) != (F[:, 1:, :] < 0)
    i, j, k = np.nonzero(sy[1:nx, :, 1:nz])
    i, k = i + 1, k + 1
    quads.append(np.stack([vid[i - 1, j, k - 1], vid[i - 1, j, k], vid[i, j, k], vid[i, j, k - 1]], -1))
    sz = (F[:, :, :-1] < 0) != (F[:, :, 1:] < 0)
    i, j, k = np.nonzero(sz[1:nx, 1:ny, :])
    i, j = i + 1, j + 1
    quads.append(np.stack([vid[i - 1, j - 1, k], vid[i, j - 1, k], vid[i, j, k], vid[i - 1, j, k]], -1))
    Q = np.concatenate(quads)
    Q = Q[(Q >= 0).all(1)]
    tris = np.concatenate([Q[:, [0, 1, 2]], Q[:, [0, 2, 3]]])
    return verts, tris


def orient(verts, tris, normals, invert):
    pa, pb, pc = verts[tris[:, 0]], verts[tris[:, 1]], verts[tris[:, 2]]
    fn = np.cross(pb - pa, pc - pa)
    nsum = normals[tris[:, 0]] + normals[tris[:, 1]] + normals[tris[:, 2]]
    outward = (fn * nsum).sum(-1) >= 0
    flip = outward == invert
    tris = tris.copy()
    tris[flip, 1], tris[flip, 2] = tris[flip, 2], tris[flip, 1].copy()
    return tris


def decimate(verts, tris, target):
    if len(tris) <= target:
        return verts, tris
    me = bpy.data.meshes.new("tmp")
    me.from_pydata(verts.tolist(), [], tris.tolist())
    me.update()
    obj = bpy.data.objects.new("tmp", me)
    bpy.context.scene.collection.objects.link(obj)
    mod = obj.modifiers.new("dec", "DECIMATE")
    mod.decimate_type = "COLLAPSE"
    mod.ratio = target / len(tris)
    mod.use_collapse_triangulate = True
    deps = bpy.context.evaluated_depsgraph_get()
    ev = obj.evaluated_get(deps)
    m2 = ev.to_mesh()
    m2.calc_loop_triangles()
    v = np.array([vv.co[:] for vv in m2.vertices])
    t = np.array([lt.vertices[:] for lt in m2.loop_triangles], int)
    ev.to_mesh_clear()
    bpy.data.objects.remove(obj)
    bpy.data.meshes.remove(me)
    # kullanılmayan köşeleri at
    used = np.unique(t)
    remap = -np.ones(len(v), int)
    remap[used] = np.arange(len(used))
    return v[used], remap[t]


def target_for(name, raw_counts):
    if name in PARTS:
        return PARTS[name][5]
    if name.endswith("_hull"):
        return int(PARTS[name[:-5]][5] * HULL_RATIO)
    base = SHELLS[name][0]
    density = PARTS[base][5] / raw_counts[base]
    return max(48, int(raw_counts[name] * density * 1.3))


def build_mesh(name, raw_counts=None, raw=None):
    sdf, lo, hi, res, invert = spec(name)
    if raw is not None and name in raw:
        verts, tris = raw[name]
    else:
        verts, tris = surface_nets(sdf, lo, hi, res)
    target = target_for(name, raw_counts) if raw_counts else None
    if target:
        verts, tris = decimate(verts, tris, target)
    verts = project(sdf, verts, 3)
    normals = grad(sdf, verts)
    if invert:
        normals = -normals
    tris = orient(verts, tris, normals if not invert else -normals, invert)
    return verts, normals, tris


def all_meshes():
    names = mesh_list()
    raw = {}
    for n in names:
        sdf, lo, hi, res, _ = spec(n)
        raw[n] = surface_nets(sdf, lo, hi, res)
    raw_counts = {n: len(raw[n][1]) for n in names}
    out = {}
    for n in names:
        out[n] = build_mesh(n, raw_counts, raw)
        print(f"{n:32s} {raw_counts[n]:7d} → {len(out[n][2]):5d} üçgen", flush=True)
    return out


# ── Yüz bağlantıları (kafa yerel koordinatı) ─────────────────────────────────────────────────────

EYE_X, EYE_Y = 0.47, -0.03  # q uzayı: biraz aşağıda ve ayrık (bebek yüzü)


def anchor(x, y):
    p = V(x * HS, y * HS, -3.0)[None, :]
    for _ in range(120):
        d = head(p)[0]
        if d < 0.0003:
            break
        p[0, 2] += d
    n = grad(head, p)[0]
    return [float(p[0, 0]), float(p[0, 1]), float(p[0, 2]), float(n[0]), float(n[1]), float(n[2])]


def face_anchors():
    A = {}
    for s in (-1, 1):
        side = "R" if s > 0 else "L"
        A["eye" + side] = anchor(s * EYE_X, EYE_Y)
        A["lid" + side + "1"] = anchor(s * EYE_X - 0.17, EYE_Y + 0.03)
        A["lid" + side + "2"] = anchor(s * EYE_X, EYE_Y - 0.07)
        A["lid" + side + "3"] = anchor(s * EYE_X + 0.17, EYE_Y + 0.03)
        A["whisker" + side + "1"] = anchor(s * 0.44, -0.3)
        A["whisker" + side + "2"] = anchor(s * 0.44, -0.38)
        A["mouthLow" + side] = anchor(s * 0.09, -0.45)
        A["mouthUp" + side] = anchor(s * 0.19, -0.41)
        A["blush" + side] = anchor(s * 0.66, -0.24)
    A["mouthTop"] = anchor(0, -0.31)
    A["mouthMid"] = anchor(0, -0.41)
    A["nose"] = anchor(0, -0.23)
    return A


def meta():
    return {
        "anchors": face_anchors(),
        "earBase": [float(c) for c in EAR_BASE],
        "earTilt": EAR_TILT,
        "headScale": HS,
        "names": mesh_list(),
        "ears": {n: {"L": e["L"], "r1": e["r1"]} for n, e in EARS.items()},
    }


# ── OBJ + meta.json ──────────────────────────────────────────────────────────────────────────────

def build():
    os.makedirs(OUT_DIR, exist_ok=True)
    meshes = all_meshes()
    lines = ["# Kedi Kafe kedi parça kütüphanesi v2 (tools/blender/cats.py ile Blender'da üretildi)"]
    info = {}
    offset = 0
    for index, name in enumerate(sorted(meshes)):
        verts, normals, tris = meshes[name]
        if len(tris) > MAX_TRIS:
            raise SystemExit(f"{name}: {len(tris)} üçgen > {MAX_TRIS}")
        lo, hi = verts.min(0), verts.max(0)
        center = ((lo + hi) / 2).tolist()
        size = (hi - lo).tolist()
        grid = [(index % COLS) * GRID, 0.0, (index // COLS) * GRID]
        info[name] = {"center": center, "size": size, "tris": int(len(tris)), "grid": grid}
        lines.append(f"o {name}")
        lines.append(f"g {name}")
        for v in verts:
            lines.append("v %.4f %.4f %.4f" % (v[0] + grid[0], v[1] + grid[1], v[2] + grid[2]))
        for n in normals:
            lines.append("vn %.3f %.3f %.3f" % tuple(n))
        for t in tris:
            a, b, c = (int(i) + 1 + offset for i in t)
            lines.append(f"f {a}//{a} {b}//{b} {c}//{c}")
        offset += len(verts)
    with open(os.path.join(OUT_DIR, "KediKafe_Kedi.obj"), "w", encoding="utf-8") as h:
        h.write("\n".join(lines) + "\n")
    with open(os.path.join(OUT_DIR, "meta.json"), "w", encoding="utf-8") as h:
        json.dump({"meshes": info, "meta": meta()}, h, ensure_ascii=False, indent=1)
    total = sum(m["tris"] for m in info.values())
    print(f"OBJ: {len(info)} mesh, {total} üçgen → {OUT_DIR}")


# ── Önizleme (CatRig iskeletinin Python kopyası; yalnızca görsel kontrol) ─────────────────────────

NECK = Vector((0, 0.4, -0.88))
HEAD_FROM_NECK = Vector((0, 0.52, -0.22))
HIP_F = Vector((0.38, -0.22, -0.6))
HIP_H = Vector((0.44, -0.16, 0.66))
TAIL_ROOT = Vector((0, 0.22, 1.02))
TAIL_STEP = 0.27

TAIL_UP = [-55, -22, -8, 12, 28]
TAIL_SIT = [40, 35, 10, 0, 0]
TAIL_WRAP = [45, 30, 0, 0, 0]
POSES = {
    "stand": {"bodyY": 1.0, "tailPitch": TAIL_UP, "tailYaw": [0, 8, 10, 12, 14]},
    "sit": {"bodyY": 0.74, "bodyPitch": 36, "fl": -36, "fr": -36, "hl": 52, "hr": 52, "headPitch": -28,
            "headRoll": 8, "tailPitch": TAIL_SIT, "tailYaw": [0, 40, 40, 30, 20]},
    "loaf": {"bodyY": 0.52, "fl": -95, "fr": -95, "hl": 95, "hr": 95, "headPitch": -4, "tailPitch": TAIL_WRAP,
             "tailYaw": [0, 55, 45, 35, 25]},
    "sleep": {"bodyY": 0.48, "bodyRoll": 8, "fl": -95, "fr": -95, "hl": 95, "hr": 95, "headPitch": -12,
              "headYaw": 25, "headRoll": 18, "eyesClosed": True, "tailPitch": TAIL_WRAP, "tailYaw": [0, 60, 55, 45, 35]},
    "groomFace": {"bodyY": 0.74, "bodyPitch": 36, "fl": -36, "fr": 118, "hl": 52, "hr": 52, "headPitch": -42,
                  "headYaw": 16, "headRoll": -10, "tongue": True, "eyesClosed": True, "tailPitch": TAIL_SIT,
                  "tailYaw": [0, 40, 40, 30, 20]},
    "stretch": {"bodyY": 1.0, "bodyPitch": -18, "fl": 72, "fr": 72, "hl": 18, "hr": 18, "headPitch": 22,
                "tailPitch": [-70, -20, 0, 10, 20]},
}


def T(v):
    return Matrix.Translation(Vector(v))


def ang(rx=0.0, ry=0.0, rz=0.0):
    r = math.radians
    return Matrix.Rotation(r(rx), 4, "X") @ Matrix.Rotation(r(ry), 4, "Y") @ Matrix.Rotation(r(rz), 4, "Z")


def bones(P, segments=4, fold=False):
    B = {}
    body = T((0, P.get("bodyY", 1.0), P.get("bodyZ", 0.1))) @ ang(P.get("bodyPitch", 0), 0, P.get("bodyRoll", 0))
    B["body"] = body
    neck = body @ T(NECK) @ ang(0, P.get("headYaw", 0), 0) @ ang(P.get("headPitch", 0), 0, P.get("headRoll", 0))
    hd = neck @ T(HEAD_FROM_NECK)
    B["head"] = hd
    base = Vector(EAR_BASE.tolist())
    f = ang(-70) if fold else Matrix.Identity(4)
    back = ang(P.get("earsBack", 0))
    B["earR"] = hd @ T(base) @ ang(0, 0, -EAR_TILT) @ f @ back
    B["earL"] = hd @ T((-base.x, base.y, base.z)) @ ang(0, 0, EAR_TILT) @ f @ back
    for bone, key, hip, sx in (("legFL", "fl", HIP_F, -1), ("legFR", "fr", HIP_F, 1),
                               ("legHL", "hl", HIP_H, -1), ("legHR", "hr", HIP_H, 1)):
        B[bone] = body @ T((sx * hip.x, hip.y, hip.z)) @ ang(P.get(key, 0))
    t = body @ T(TAIL_ROOT)
    tp, ty = P.get("tailPitch", TAIL_UP), P.get("tailYaw", [0])
    for i in range(1, segments + 2):
        t = t @ ang(0, ty[min(i, len(ty)) - 1]) @ ang(tp[min(i, len(tp)) - 1])
        B["tail%d" % i] = t
        t = t @ T((0, 0, TAIL_STEP))
    return B


def lin(c):
    def ch(v):
        v = v / 255.0
        return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4
    return (ch(c[0]), ch(c[1]), ch(c[2]), 1.0)


_mats = {}


def fur_mat(color, rough=0.3, coat=0.7, emit=0.0):
    key = (tuple(color), rough, coat, emit)
    if key in _mats:
        return _mats[key]
    m = bpy.data.materials.new("m%d" % len(_mats))
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = lin(color)
    b.inputs["Roughness"].default_value = rough
    if "Coat Weight" in b.inputs:
        b.inputs["Coat Weight"].default_value = coat
        b.inputs["Coat Roughness"].default_value = 0.08
    if emit:
        b.inputs["Emission Color"].default_value = lin(color)
        b.inputs["Emission Strength"].default_value = emit
    _mats[key] = m
    return m


def outline_mat(color):
    key = ("outline", tuple(color))
    if key in _mats:
        return _mats[key]
    m = bpy.data.materials.new("outline")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    mix = nt.nodes.new("ShaderNodeMixShader")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = lin(color)
    tr = nt.nodes.new("ShaderNodeBsdfTransparent")
    nt.links.new(geo.outputs["Backfacing"], mix.inputs["Fac"])
    nt.links.new(tr.outputs[0], mix.inputs[1])
    nt.links.new(em.outputs[0], mix.inputs[2])
    nt.links.new(mix.outputs[0], out.inputs["Surface"])
    _mats[key] = m
    return m


# Roblox (x, y, z) → Blender (x, -z, y)
TO_BLENDER = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))


def add_mesh(name, verts, tris, matrix, material, flip=False):
    me = bpy.data.meshes.new(name)
    t = tris[:, [0, 2, 1]] if flip else tris
    me.from_pydata(verts.tolist(), [], t.tolist())
    me.update()
    for p in me.polygons:
        p.use_smooth = True
    obj = bpy.data.objects.new(name, me)
    obj.matrix_world = TO_BLENDER @ matrix
    obj.data.materials.append(material)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def sphere(name, matrix, size, material):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=0.5)
    obj = bpy.context.active_object
    obj.name = name
    obj.matrix_world = TO_BLENDER @ matrix @ Matrix.Diagonal((size[0], size[1], size[2], 1))
    bpy.ops.object.shade_smooth()
    obj.data.materials.append(material)
    return obj


def rod(name, a, b, thick, matrix, material):
    a, b = Vector(a), Vector(b)
    d = b - a
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=thick / 2, depth=d.length)
    obj = bpy.context.active_object
    obj.name = name
    rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    obj.matrix_world = TO_BLENDER @ matrix @ T((a + b) / 2) @ rot
    obj.data.materials.append(material)
    return obj


BREEDS = {
    "tabby": {"fur": (250, 168, 92), "accent": (214, 112, 52), "chest": (255, 238, 214), "iris": (120, 190, 110),
              "shells": [("cat_head_tabby", "accent"), ("cat_head_muzzle", "chest"), ("cat_torso_stripes", "accent"),
                         ("cat_torso_bib", "chest"), ("cat_torso_belly", "chest"), ("cat_leg_front_stripes", "accent"),
                         ("cat_leg_hind_stripes", "accent"), ("cat_leg_front_mitt", "chest"), ("cat_leg_hind_mitt", "chest")],
              "rings": "accent"},
    "tuxedo": {"fur": (58, 52, 66), "accent": (40, 36, 46), "chest": (255, 250, 245), "iris": (240, 200, 70),
               "shells": [("cat_head_blaze", "chest"), ("cat_torso_bib", "chest"), ("cat_torso_belly", "chest"),
                          ("cat_leg_front_mitt", "chest"), ("cat_leg_hind_mitt", "chest")], "tip": "chest"},
    "calico": {"fur": (255, 250, 245), "accent": (240, 150, 70), "chest": (255, 250, 245), "patch": (70, 60, 66),
               "iris": (200, 150, 60),
               "shells": [("cat_head_patch_a", "accent"), ("cat_head_patch_b", "patch"), ("cat_torso_patch_a", "accent"),
                          ("cat_torso_patch_b", "patch")], "tip": "patch"},
    "siamese": {"fur": (250, 236, 214), "accent": (110, 80, 70), "chest": (250, 236, 214), "iris": (100, 170, 255),
                "shells": [("cat_head_mask", "accent"), ("cat_leg_front_sock", "accent"), ("cat_leg_hind_sock", "accent")],
                "points": True},
}


# Göz katmanları (CatRig ile aynı): { konum, boyut } × E (E = 0.92 × yüz ölçeği)
EYE = {
    "eye": ((0, 0, 0), (0.46, 0.6, 0.1)),
    "iris": ((0, -0.13, 0.03), (0.34, 0.26, 0.06)),
    "shine": ((-0.1, 0.12, 0.06), (0.17, 0.21, 0.05)),
    "spark": ((0.11, -0.17, 0.07), (0.07, 0.07, 0.04)),
}


def assemble(meshes, anchors, P, breed, origin=Vector((0, 0, 0)), yaw=0.0):
    style = BREEDS[breed]
    roles = {k: v for k, v in style.items() if isinstance(v, tuple) and len(v) == 3}
    fur = style["fur"]
    outline_color = tuple(int(c * 0.22 + o * 0.78) for c, o in zip(fur, (40, 25, 30)))
    oline = outline_mat(outline_color)
    B = bones(P)
    # zemine oturt (taban parçaların en alt noktası)
    placements = []

    def part(name, bone, color):
        placements.append((name, bone, color))

    part("cat_torso", "body", fur)
    part("cat_head", "head", fur)
    for bone in ("legFL", "legFR"):
        part("cat_leg_front", bone, fur)
    for bone in ("legHL", "legHR"):
        part("cat_leg_hind", bone, fur)
    ear_color = roles["accent"] if style.get("points") else fur
    for bone in ("earL", "earR"):
        part("cat_ear_normal", bone, ear_color)
    for i in range(1, 5):
        c = roles["accent"] if style.get("points") else (roles[style["rings"]] if style.get("rings") and i % 2 == 0 else fur)
        part("cat_tail_seg", "tail%d" % i, c)
    tip = roles[style["tip"]] if style.get("tip") else (roles["accent"] if style.get("points") else fur)
    part("cat_tail_tip", "tail5", tip)
    low = 1e9
    for name, bone, _ in placements:
        v = meshes[name][0]
        M = B[bone]
        w = np.array([(M @ Vector(p)).y for p in v[:: max(1, len(v) // 400)]])
        low = min(low, w.min())
    root = T(origin) @ ang(0, yaw) @ T((0, -low, 0))
    for name, bone, color in placements:
        v, _, t = meshes[name]
        M = root @ B[bone]
        add_mesh(name, v, t, M, fur_mat(color))
        hv, _, ht = meshes[name + "_hull"]
        if os.environ.get("KK_HULL", "1") == "1":
            hull = add_mesh(name + "_hull", hv, ht, M, oline, flip=True)
            # yalnızca kameraya görünür (yoksa gövdenin ışığını keser)
            for attr in ("visible_diffuse", "visible_glossy", "visible_shadow", "visible_transmission",
                         "visible_volume_scatter"):
                setattr(hull, attr, False)
    shell_bones = {"cat_head": ["head"], "cat_torso": ["body"], "cat_leg_front": ["legFL", "legFR"],
                   "cat_leg_hind": ["legHL", "legHR"]}
    for shell, role in style["shells"]:
        base = SHELLS[shell][0]
        for bone in shell_bones[base]:
            v, _, t = meshes[shell]
            add_mesh(shell, v, t, root @ B[bone], fur_mat(roles[role]))
    for bone in ("earL", "earR"):
        v, _, t = meshes["cat_ear_normal_inner"]
        add_mesh("inner", v, t, root @ B[bone], fur_mat((255, 170, 190)))
    # yüz (CatRig ile aynı ölçüler)
    H = root @ B["head"]
    u = 1.0
    E = 0.92 * u

    def surface(key):
        a = anchors[key]
        p, n = Vector(a[0:3]), Vector(a[3:6]).normalized()
        z = n
        x = Vector((0, 1, 0)).cross(z).normalized()
        y = z.cross(x)
        m = Matrix((x, y, z)).transposed().to_4x4()
        m.translation = p
        return m

    dark = (28, 22, 32)
    white = (255, 255, 255)
    closed = P.get("eyesClosed", False)
    for side in ("R", "L"):
        cf = surface("eye" + side)
        if not closed:
            sphere("eye", H @ cf, Vector(EYE["eye"][1]) * E, fur_mat(dark, rough=0.15, coat=1.0))
            sphere("iris", H @ cf @ T(Vector(EYE["iris"][0]) * E), Vector(EYE["iris"][1]) * E,
                   fur_mat(style["iris"], rough=0.2))
            sphere("shine", H @ cf @ T(Vector(EYE["shine"][0]) * E), Vector(EYE["shine"][1]) * E,
                   fur_mat(white, emit=2.0))
            sphere("spark", H @ cf @ T(Vector(EYE["spark"][0]) * E), Vector(EYE["spark"][1]) * E,
                   fur_mat(white, emit=2.0))
        else:
            pts = []
            for i in (1, 2, 3):
                a = anchors["lid%s%d" % (side, i)]
                pts.append(Vector(a[0:3]) + Vector(a[3:6]) * 0.015)
            for a, b in ((pts[0], pts[1]), (pts[1], pts[2])):
                rod("lid", a, b, 0.05 * u, H, fur_mat((60, 40, 50)))
        blush = surface("blush" + side)
        sphere("blush", H @ blush @ T((0, 0, 0.01)), Vector((0.34, 0.2, 0.05)) * E, fur_mat((255, 150, 175), rough=0.5))
        sign = 1 if side == "R" else -1
        for index in (1, 2):
            a = anchors["whisker%s%d" % (side, index)]
            rootp, n = Vector(a[0:3]), Vector(a[3:6])
            tipp = rootp + Vector((sign * 0.5, 0.05 - (index - 1) * 0.11, 0.1)) * u
            rod("whisker", rootp + n * 0.01, tipp, 0.022 * u, H, fur_mat(white))
    mouth = fur_mat((90, 50, 60))

    def mp(key):
        a = anchors[key]
        return Vector(a[0:3]) + Vector(a[3:6]) * 0.012

    rod("mouth", mp("mouthTop"), mp("mouthMid"), 0.035 * u, H, mouth)
    for side in ("R", "L"):
        rod("mouth", mp("mouthMid"), mp("mouthLow" + side), 0.035 * u, H, mouth)
        rod("mouth", mp("mouthLow" + side), mp("mouthUp" + side), 0.035 * u, H, mouth)
    sphere("nose", H @ surface("nose"), Vector((0.18, 0.12, 0.08)) * u, fur_mat((240, 120, 145), rough=0.2))
    if P.get("tongue"):
        mid = anchors["mouthMid"]
        at = Vector(mid[0:3]) + Vector(mid[3:6]) * 0.05 - Vector((0, 0.05, 0))
        sphere("tongue", H @ T(at) @ ang(-20), Vector((0.15, 0.06, 0.2)) * u, fur_mat((255, 120, 150)))


def preview(out_path, pose="sit", breed="tabby"):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    names = ["cat_torso", "cat_head", "cat_leg_front", "cat_leg_hind", "cat_ear_normal", "cat_tail_seg",
             "cat_tail_tip", "cat_ear_normal_inner"]
    names += [n + "_hull" for n in names if n in PARTS]
    for b in BREEDS.values():
        names += [s for s, _ in b["shells"]]
    names = sorted(set(names))
    meshes = {}
    raw = {}
    for n in names:
        sdf, lo, hi, res, _ = spec(n)
        raw[n] = surface_nets(sdf, lo, hi, res)
    counts = {n: len(raw[n][1]) for n in raw}
    for base in PARTS:
        if base not in counts:
            sdf, lo, hi, res, _ = spec(base)
            counts[base] = len(surface_nets(sdf, lo, hi, res)[1])
    for n in names:
        meshes[n] = build_mesh(n, counts, raw)
    anchors = face_anchors()
    poses = pose.split(",")
    breeds = breed.split(",")
    for i, ps in enumerate(poses):
        bpy.ops.object.select_all(action="DESELECT")
        assemble(meshes, anchors, POSES[ps], breeds[i % len(breeds)], origin=Vector(((i - (len(poses) - 1) / 2) * 3.2, 0, 0)),
                 yaw=-25)
    render(out_path)


def render(out_path):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 96
    sc.cycles.device = "CPU"
    sc.cycles.transparent_max_bounces = 16
    sc.cycles.use_denoising = True
    sc.render.resolution_x = 1200
    sc.render.resolution_y = 800
    sc.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("w")
    sc.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = lin((255, 236, 244))
    world.node_tree.nodes["Background"].inputs[1].default_value = 1.0
    bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 0, 0))
    bpy.context.active_object.data.materials.append(fur_mat((255, 228, 238), rough=0.8, coat=0))
    for name, energy, loc in (("key", 1400, (-5, 7, 9)), ("rim", 600, (6, -4, 6)), ("fill", 300, (4, 8, 2))):
        light = bpy.data.objects.new(name, bpy.data.lights.new(name, "AREA"))
        light.data.energy = energy
        light.data.size = 6
        light.location = loc
        light.rotation_euler = (Vector((0, 0, 1)) - light.location).to_track_quat("-Z", "Y").to_euler()
        sc.collection.objects.link(light)
    objs = [o for o in sc.objects if o.type == "MESH" and o.name != "Plane"]
    bpy.context.view_layer.update()
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    for o in objs:
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            lo = Vector(min(lo[i], w[i]) for i in range(3))
            hi = Vector(max(hi[i], w[i]) for i in range(3))
    center = (lo + hi) / 2
    radius = (hi - lo).length / 2
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.lens = 60
    d = Vector((0.35, 1.0, 0.42)).normalized()
    cam.location = center + d * radius * 3.3
    cam.rotation_euler = (center - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.collection.objects.link(cam)
    sc.camera = cam
    sc.render.filepath = out_path
    bpy.ops.render.render(write_still=True)
    print("ONIZLEME", out_path)


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    cmd = argv[0] if argv else "build"
    if cmd == "build":
        bpy.ops.wm.read_factory_settings(use_empty=True)
        build()
    elif cmd == "preview":
        preview(argv[1], argv[2] if len(argv) > 2 else "sit", argv[3] if len(argv) > 3 else "tabby")
