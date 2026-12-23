"""Kedi ağacının ana gövdesi: pürüzsüz, yumuşak hatlı özel mesh (Blender, ekransız) → .glb.

Kullanım:
  /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python tools/blender/trunk.py -- OUT_DIR

Ölçüler stud cinsinden (1 birim = 1 stud; Studio'da MapKit.place yüksekliğe göre yeniden ölçekler):
  yükseklik 520, yarıçap 56 (rampa iç kenarı), tabanda yumuşak etek, 120/264/408'de yuvarlak kuşaklar,
  tepede yuvarlatılmış dudak. Renk: alttan üste pastel pembe geçiş + rampa yönünde hafif sarmal şerit,
  kuşaklar krem. AO + renk tek dokuya pişirilir (props.py ile aynı hat).
"""
import math
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import props  # noqa: E402  (reset, bake_and_export, rgb)

H = 520.0
R = 56.0
BANDS = (120.0, 264.0, 408.0)
SEGMENTS = 72  # çevre
ROW = 3.2  # dikey örnekleme (stud)
RISE_PER_DEG = 0.4  # CatTreeMap.RISE_PER_DEGREE: şerit rampayla aynı yönde döner


def radius_at(y: float) -> float:
    r = R
    r += 9.0 * math.exp(-y / 7.0)  # taban eteği
    for b in BANDS:
        d = (y - b) / 3.2
        r += 3.4 * math.exp(-d * d)  # yuvarlak kuşak
    top = (y - (H - 6.0)) / 4.0
    r += 3.0 * math.exp(-top * top)  # tepe dudağı
    return r


def build_trunk():
    rows = int(H / ROW) + 1
    verts, faces = [], []
    for i in range(rows):
        y = min(H, i * ROW)
        r = radius_at(y)
        for j in range(SEGMENTS):
            a = 2 * math.pi * j / SEGMENTS
            verts.append((math.cos(a) * r, math.sin(a) * r, y))
    for i in range(rows - 1):
        for j in range(SEGMENTS):
            a = i * SEGMENTS + j
            b = i * SEGMENTS + (j + 1) % SEGMENTS
            c = (i + 1) * SEGMENTS + (j + 1) % SEGMENTS
            d = (i + 1) * SEGMENTS + j
            faces.append((a, b, c, d))
    # tepe kapağı (gövde üstü teras zemininin altında kalır)
    top_center = len(verts)
    verts.append((0.0, 0.0, H))
    base = (rows - 1) * SEGMENTS
    for j in range(SEGMENTS):
        faces.append((base + j, base + (j + 1) % SEGMENTS, top_center))
    me = bpy.data.meshes.new("KK_Govde")
    me.from_pydata(verts, [], faces)
    me.update()
    obj = bpy.data.objects.new("KK_Govde", me)
    bpy.context.collection.objects.link(obj)
    for p in me.polygons:
        p.use_smooth = True

    # renk: alttan üste pastel pembe; rampa yönünde hafif sarmal şerit; kuşaklar krem
    attr = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    low, high = props.rgb(240, 158, 186), props.rgb(255, 214, 228)
    cream = props.rgb(255, 244, 236)
    for idx, v in enumerate(me.vertices):
        y = v.co.z
        t = min(1.0, max(0.0, y / H))
        base_col = [low[k] + (high[k] - low[k]) * t for k in range(3)]
        ang = math.degrees(math.atan2(v.co.y, v.co.x))
        phase = (y / RISE_PER_DEG - ang) / 360.0 * 6.0  # 6 sarmal şerit
        s = 0.5 + 0.5 * math.cos(2 * math.pi * phase)
        s = s ** 6  # ince, yumuşak şerit
        col = [base_col[k] + (1.0 - base_col[k]) * 0.35 * s for k in range(3)]
        band = 0.0
        for b in BANDS:
            d = (y - b) / 3.0
            band = max(band, math.exp(-d * d))
        col = [col[k] + (cream[k] - col[k]) * band for k in range(3)]
        attr.data[idx].color = (col[0], col[1], col[2], 1.0)
    me.color_attributes.active_color = attr
    return obj


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out_dir = os.path.abspath(argv[0] if argv else "build/blender")
    os.makedirs(out_dir, exist_ok=True)
    props.reset()
    props.TEX = 1024
    trunk = build_trunk()
    props.bake_and_export(trunk, out_dir, ao_strength=0.25)
