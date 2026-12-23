"""Blender modellerini oyuna taşır: OBJ → sıkıştırılmış Luau veri modülleri (src/visual/meshes/<Paket>*.luau).
İstemci MeshKit ile EditableMesh → MeshPart kurar (Experience Settings → Security → "Allow Mesh / Image APIs"
açık olmalı; kapalıysa oyun eski parçalarla çalışır). Studio Import 3D gerekmez.

Biçim (mesh başına, little-endian, base64): u32 köşe sayısı, u32 üçgen sayısı, f32×3 yarım boyut,
köşe başına i16×3 konum (yarım boyuta göre −32767..32767) + i8×3 normal, üçgen başına u16×3 (köşe < 65536).
Konumlar mesh sınır kutusu merkezine göredir (MeshPart kökü de orasıdır).

Kullanım:
  python3 tools/blender/meshpack.py cats            # build/catmesh/KediKafe_Kedi.obj + meta.json → CatMeshBlender
  python3 tools/blender/meshpack.py obj DOSYA.obj PAKET [--center]   # genel: her "o" nesnesi bir mesh
"""
import base64
import json
import math
import os
import struct
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_DIR = os.path.join(ROOT, "src", "visual", "meshes")
CHUNK = 180_000  # bir modüldeki en çok karakter (Studio kaynak sınırının altında)


def read_obj(path):
    """{ad: (köşeler [(x,y,z)], üçgenler [(a,b,c)] yerel dizinli)}; normaller yüzlerden hesaplanır."""
    objects = {}
    order = []
    verts = []
    current = None
    for line in open(path, encoding="utf-8"):
        if line.startswith("v "):
            _, x, y, z = line.split()[:4]
            verts.append((float(x), float(y), float(z)))
        elif line.startswith("o ") or line.startswith("g "):
            current = line.split(maxsplit=1)[1].strip()
            if current not in objects:
                objects[current] = []
                order.append(current)
        elif line.startswith("f "):
            idx = [int(p.split("/")[0]) for p in line.split()[1:]]
            idx = [i - 1 if i > 0 else len(verts) + i for i in idx]
            for k in range(1, len(idx) - 1):
                objects[current].append((idx[0], idx[k], idx[k + 1]))
    result = {}
    for name in order:
        tris = objects[name]
        used = sorted({i for t in tris for i in t})
        remap = {g: l for l, g in enumerate(used)}
        result[name] = ([verts[g] for g in used], [(remap[a], remap[b], remap[c]) for a, b, c in tris])
    return result


def vertex_normals(vs, tris):
    ns = [[0.0, 0.0, 0.0] for _ in vs]
    for a, b, c in tris:
        ax, ay, az = vs[a]
        bx, by, bz = vs[b]
        cx, cy, cz = vs[c]
        ux, uy, uz = bx - ax, by - ay, bz - az
        wx, wy, wz = cx - ax, cy - ay, cz - az
        nx, ny, nz = uy * wz - uz * wy, uz * wx - ux * wz, ux * wy - uy * wx
        for i in (a, b, c):
            ns[i][0] += nx
            ns[i][1] += ny
            ns[i][2] += nz
    out = []
    for n in ns:
        L = math.sqrt(n[0] ** 2 + n[1] ** 2 + n[2] ** 2) or 1
        out.append((n[0] / L, n[1] / L, n[2] / L))
    return out


def pack(vs, tris):
    """(base64, merkez, boyut) — konumlar sınır kutusu merkezine göre."""
    lo = [min(v[i] for v in vs) for i in range(3)]
    hi = [max(v[i] for v in vs) for i in range(3)]
    center = [(lo[i] + hi[i]) / 2 for i in range(3)]
    half = [max((hi[i] - lo[i]) / 2, 1e-4) for i in range(3)]
    ns = vertex_normals(vs, tris)
    assert len(vs) < 65536, "65536'dan fazla köşe"
    buf = bytearray()
    buf += struct.pack("<II3f", len(vs), len(tris), *half)
    for v, n in zip(vs, ns):
        q = [int(round((v[i] - center[i]) / half[i] * 32767)) for i in range(3)]
        buf += struct.pack("<3h3b", *q, *[int(round(c * 127)) for c in n])
    for t in tris:
        buf += struct.pack("<3H", *t)
    size = [half[i] * 2 for i in range(3)]
    return base64.b64encode(bytes(buf)).decode("ascii"), center, size


def write_pack(pack_name, entries, header_lines=None):
    """entries: {ad: base64}. Birden çok modüle böler; kök modül parçaları birleştirir."""
    os.makedirs(OUT_DIR, exist_ok=True)
    chunks, cur, size = [], {}, 0
    for name in sorted(entries):
        data = entries[name]
        if cur and size + len(data) > CHUNK:
            chunks.append(cur)
            cur, size = {}, 0
        cur[name] = data
        size += len(data)
    if cur:
        chunks.append(cur)
    for i, c in enumerate(chunks, 1):
        lines = ["--!strict", "-- OTOMATİK ÜRETİLDİ: tools/blender/meshpack.py (Blender modeli, sıkıştırılmış). Elle düzenleme.",
                 "return {"]
        for name, data in c.items():
            lines.append(f'\t["{name}"] = "{data}",')
        lines.append("} :: { [string]: string }")
        open(os.path.join(OUT_DIR, f"{pack_name}{i}.luau"), "w", encoding="utf-8").write("\n".join(lines) + "\n")
    root = ["--!strict", "-- OTOMATİK ÜRETİLDİ: tools/blender/meshpack.py. Paket: " + pack_name, ""]
    root += header_lines or []
    root += ["local parts = {"]
    for i in range(1, len(chunks) + 1):
        root.append(f'\t"{pack_name}{i}",')
    root += ["}", "", ("return { name = \"%s\", modules = parts, parts = %s }"
                       % (pack_name, "partInfo" if any("partInfo" in h for h in (header_lines or [])) else "{}"))]
    open(os.path.join(OUT_DIR, f"{pack_name}.luau"), "w", encoding="utf-8").write("\n".join(root) + "\n")
    total = sum(len(v) for v in entries.values())
    print(f"{pack_name}: {len(entries)} mesh, {len(chunks)} modül, {total // 1024} KB")


def v3(v):
    return "Vector3.new(%s)" % ", ".join(f"{x:.4f}" for x in v)


def cats():
    obj = os.path.join(ROOT, "build", "catmesh", "KediKafe_Kedi.obj")
    saved = json.load(open(os.path.join(ROOT, "build", "catmesh", "meta.json"), encoding="utf-8"))
    meshes, meta = saved["meshes"], saved["meta"]
    objects = read_obj(obj)
    entries, infos = {}, {}
    for name in sorted(meshes):
        if name not in objects:
            raise SystemExit("OBJ'de yok: " + name)
        vs, tris = objects[name]
        grid = meshes[name]["grid"]
        # OBJ'de mesh ızgara konumunda: yerel = köşe − ızgara (merkez meta'daki center ile aynı kalır)
        vs = [(v[0] - grid[0], v[1] - grid[1], v[2] - grid[2]) for v in vs]
        data, center, size = pack(vs, tris)
        entries[name] = data
        infos[name] = (center, size, len(tris))
    # CatMeshData ile aynı biçimde meta modülü (id boş: MeshKit veriden kurar)
    out = ["--!strict", "-- OTOMATİK ÜRETİLDİ: tools/blender/meshpack.py cats. Blender kedi seti (tools/blender/cats.py);",
           "-- istemci EditableMesh açıksa CatMeshData yerine bunu kullanır. Geometri: meshes/KediBlender*.luau.", "",
           "local CatMeshBlender = {}", "", "CatMeshBlender.blender = true", "CatMeshBlender.importRotationY = 0",
           f"CatMeshBlender.headScale = {meta['headScale']:g}", f"CatMeshBlender.earBase = {v3(meta['earBase'])}",
           f"CatMeshBlender.earTilt = {meta['earTilt']:g}", "CatMeshBlender.ears = {"]
    for name, e in sorted(meta["ears"].items()):
        out.append(f"\t{name} = {{ length = {e['L']:g}, radius = {e['r1']:g} }},")
    out += ["}", "", "CatMeshBlender.meshes = {"]
    for name in sorted(infos):
        c, s, t = infos[name]
        out.append(f'\t{name} = {{ id = "", center = {v3(c)}, size = {v3(s)}, tris = {t} }},')
    out += ["}", "", "CatMeshBlender.face = {"]
    for key in sorted(meta["anchors"]):
        a = meta["anchors"][key]
        out.append(f"\t{key} = {{ {v3(a[0:3])}, {v3(a[3:6])} }},")
    out += ["}", "", "return CatMeshBlender"]
    open(os.path.join(ROOT, "src", "visual", "CatMeshBlender.luau"), "w", encoding="utf-8").write("\n".join(out) + "\n")
    write_pack("KediBlender", entries)


def generic(obj_path, pack_name):
    """Her nesne bir mesh; kök modülde parçaların birleşik modeldeki merkezleri (parts) de yazılır."""
    objects = read_obj(obj_path)
    entries = {}
    parts = ["local partInfo = {"]
    for name, (vs, tris) in objects.items():
        data, center, size = pack(vs, tris)
        entries[name] = data
        parts.append(f'\t["{name}"] = {{ center = {v3(center)}, size = {v3(size)} }},')
    parts += ["}", ""]
    write_pack(pack_name, entries, parts)


def combine(out_path, inputs, only=None):
    """Birden çok OBJ'yi tek dosyada birleştirir (Studio Import 3D'ye tek seferde). inputs: [(yol, (dx, dy, dz))].
    Her nesneye "o" + "g" satırı yazılır (Studio grupla ayırır; "g"siz nesne önceki gruba karışıyordu).
    only: yalnız bu adlardaki nesneler. Köşeler nesne başına yeniden dizinlenir."""
    lines, total = ["# Kedi Kafe Blender paketi (tools/blender/meshpack.py combine)"], 0
    for path, (dx, dy, dz) in inputs:
        for name, (vs, tris) in read_obj(path).items():
            if only is not None and name not in only:
                continue
            lines.append(f"o {name}")
            lines.append(f"g {name}")
            for x, y, z in vs:
                lines.append(f"v {x + dx:.5f} {y + dy:.5f} {z + dz:.5f}")
            for a, b, c in tris:
                lines.append(f"f {a + 1 + total} {b + 1 + total} {c + 1 + total}")
            total += len(vs)
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    open(out_path, "w", encoding="utf-8").write("\n".join(lines) + "\n")
    print(f"birleşik OBJ: {out_path}")


PROPS_IDS = r'''
local model = workspace:FindFirstChild(MODEL)
assert(model, "içe aktarılan model yok: " .. MODEL)
local out = {}
for _, d in model:GetDescendants() do
	if d:IsA("MeshPart") then
		out[d.Name] = { id = d.MeshId, size = { d.Size.X, d.Size.Y, d.Size.Z } }
	end
end
return game:GetService("HttpService"):JSONEncode(out)
'''


def prop_ids(model_name, rotation_y):
    """İçe aktarılan modelden sahne eşyalarının MeshId'lerini PropMeshData.luau'ya yazar."""
    sys.path.insert(0, os.path.join(ROOT, "tools"))
    from studio import StudioClient
    client = StudioClient()
    try:
        raw = client.text("execute_luau", {"code": PROPS_IDS.replace("MODEL", json.dumps(model_name)), "datamodel_type": "Edit"}, timeout=120)
    finally:
        client.close()
    imported = json.loads(raw)
    objects = read_obj(os.path.join(ROOT, "build", "props", "SahneBlender.obj"))
    out = ["--!strict",
           "-- OTOMATİK ÜRETİLDİ: tools/blender/meshpack.py propids <Model>. Blender sahne eşyaları (tools/blender/cutscene_props.py;",
           "-- Studio Import 3D ile yüklenen MeshId'ler). Boşken cutscene eski parça kaidesini ve kutu resmini kullanır.", "",
           "export type PropInfo = { id: string, center: Vector3, size: Vector3 }", "", "local PropMeshData = {}", "",
           f"PropMeshData.importRotationY = {rotation_y:g}", "PropMeshData.meshes = {"]
    for name, (vs, tris) in objects.items():
        if name not in imported:
            raise SystemExit("içe aktarılmamış: " + name)
        _, center, size = pack(vs, tris)
        out.append(f'\t{name} = {{ id = "{imported[name]["id"]}", center = {v3(center)}, size = {v3(size)} }},')
    out += ["} :: { [string]: PropInfo }", "", "return PropMeshData"]
    open(os.path.join(ROOT, "src", "visual", "PropMeshData.luau"), "w", encoding="utf-8").write("\n".join(out) + "\n")
    print(f"PropMeshData: {len(objects)} eşya")


if __name__ == "__main__":
    if len(sys.argv) >= 2 and sys.argv[1] == "bundle":
        combine(os.path.join(ROOT, "build", "import", "KediKafe_Blender.obj"), [
            (os.path.join(ROOT, "build", "catmesh", "KediKafe_Kedi.obj"), (0, 0, 0)),
            (os.path.join(ROOT, "build", "props", "SahneBlender.obj"), (0, 0, -40)),
        ])
        sys.exit(0)
    if len(sys.argv) >= 2 and sys.argv[1] == "bundle2":
        # ilk pakette eşyalar son kedi grubuna karıştı: bozulan parça + eşyalar ayrı dosyada
        props = set(read_obj(os.path.join(ROOT, "build", "props", "SahneBlender.obj")))
        combine(os.path.join(ROOT, "build", "import", "KediKafe_Blender2.obj"), [
            (os.path.join(ROOT, "build", "catmesh", "KediKafe_Kedi.obj"), (0, 0, 0)),
            (os.path.join(ROOT, "build", "props", "SahneBlender.obj"), (0, 0, -40)),
        ], only=props | {"cat_torso_stripes"})
        sys.exit(0)
    if len(sys.argv) >= 3 and sys.argv[1] == "propids":
        prop_ids(sys.argv[2], float(sys.argv[3]) if len(sys.argv) >= 4 else 0)
        sys.exit(0)
    if len(sys.argv) >= 2 and sys.argv[1] == "cats":
        cats()
    elif len(sys.argv) >= 4 and sys.argv[1] == "obj":
        generic(sys.argv[2], sys.argv[3])
    else:
        print(__doc__)
        sys.exit(1)
