"""Quadric Error Metrics (Garland-Heckbert) ile üçgen ağ sadeleştirme; saf Python, bağımlılıksız.

Kapalı (watertight) ağlar içindir. Kenar birleştirme; bağlantı koşulu (link condition) ile manifold
korunur, yüz ters dönmesi ve çok ince üçgen reddedilir. Hedef üçgen sayısına inene kadar çalışır.
"""
import heapq
import math


def _plane(p0, p1, p2):
    ux, uy, uz = p1[0] - p0[0], p1[1] - p0[1], p1[2] - p0[2]
    vx, vy, vz = p2[0] - p0[0], p2[1] - p0[1], p2[2] - p0[2]
    nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
    length = math.sqrt(nx * nx + ny * ny + nz * nz)
    if length < 1e-12:
        return None, 0.0
    nx, ny, nz = nx / length, ny / length, nz / length
    return (nx, ny, nz, -(nx * p0[0] + ny * p0[1] + nz * p0[2])), length * 0.5


def _add_plane(q, plane, weight):
    a, b, c, d = plane
    q[0] += weight * a * a
    q[1] += weight * a * b
    q[2] += weight * a * c
    q[3] += weight * a * d
    q[4] += weight * b * b
    q[5] += weight * b * c
    q[6] += weight * b * d
    q[7] += weight * c * c
    q[8] += weight * c * d
    q[9] += weight * d * d


def _error(q, x, y, z):
    return (q[0] * x * x + 2 * q[1] * x * y + 2 * q[2] * x * z + 2 * q[3] * x + q[4] * y * y
            + 2 * q[5] * y * z + 2 * q[6] * y + q[7] * z * z + 2 * q[8] * z + q[9])


def _optimal(q, pa, pb):
    a11, a12, a13, a22, a23, a33 = q[0], q[1], q[2], q[4], q[5], q[7]
    det = a11 * (a22 * a33 - a23 * a23) - a12 * (a12 * a33 - a23 * a13) + a13 * (a12 * a23 - a22 * a13)
    candidates = []
    if abs(det) > 1e-10:
        b1, b2, b3 = -q[3], -q[6], -q[8]
        x = (b1 * (a22 * a33 - a23 * a23) - a12 * (b2 * a33 - a23 * b3) + a13 * (b2 * a23 - a22 * b3)) / det
        y = (a11 * (b2 * a33 - a23 * b3) - b1 * (a12 * a33 - a23 * a13) + a13 * (a12 * b3 - b2 * a13)) / det
        z = (a11 * (a22 * b3 - b2 * a23) - a12 * (a12 * b3 - b2 * a13) + b1 * (a12 * a23 - a22 * a13)) / det
        # çözüm kenardan çok uzaklaşırsa güvenme
        mx, my, mz = (pa[0] + pb[0]) / 2, (pa[1] + pb[1]) / 2, (pa[2] + pb[2]) / 2
        edge = math.dist(pa, pb)
        if math.dist((x, y, z), (mx, my, mz)) <= edge * 1.5:
            candidates.append((x, y, z))
    candidates.append(tuple(pa))
    candidates.append(tuple(pb))
    candidates.append(((pa[0] + pb[0]) / 2, (pa[1] + pb[1]) / 2, (pa[2] + pb[2]) / 2))
    best = min(candidates, key=lambda p: _error(q, *p))
    return best, max(0.0, _error(q, *best))


def decimate(positions, tris, target):
    """positions: [(x,y,z)], tris: [(a,b,c)] 0 tabanlı. Dönüş: (positions, tris) sadeleştirilmiş."""
    if len(tris) <= target:
        return [tuple(p) for p in positions], [tuple(t) for t in tris]
    pos = [list(p) for p in positions]
    faces = [list(t) for t in tris]
    face_alive = [True] * len(faces)
    vert_alive = [True] * len(pos)
    vert_faces = [set() for _ in pos]
    for fi, (a, b, c) in enumerate(faces):
        vert_faces[a].add(fi)
        vert_faces[b].add(fi)
        vert_faces[c].add(fi)
    quadric = [[0.0] * 10 for _ in pos]
    for fi, (a, b, c) in enumerate(faces):
        plane, area = _plane(pos[a], pos[b], pos[c])
        if plane:
            for v in (a, b, c):
                _add_plane(quadric[v], plane, area)
    version = [0] * len(pos)

    def neighbors(v):
        result = set()
        for fi in vert_faces[v]:
            result.update(faces[fi])
        result.discard(v)
        return result

    heap = []

    def push(a, b):
        if a > b:
            a, b = b, a
        q = [x + y for x, y in zip(quadric[a], quadric[b])]
        point, cost = _optimal(q, pos[a], pos[b])
        heapq.heappush(heap, (cost, a, b, version[a], version[b], point))

    seen = set()
    for a, b, c in faces:
        for u, v in ((a, b), (b, c), (c, a)):
            key = (min(u, v), max(u, v))
            if key not in seen:
                seen.add(key)
                push(*key)

    alive_count = len(faces)
    while alive_count > target and heap:
        cost, a, b, va, vb, point = heapq.heappop(heap)
        if not (vert_alive[a] and vert_alive[b]) or version[a] != va or version[b] != vb:
            continue
        shared = vert_faces[a] & vert_faces[b]
        # bağlantı koşulu: kapalı ağda ortak komşu tam 2 olmalı
        if len(neighbors(a) & neighbors(b)) != 2 or len(shared) != 2:
            continue
        # yüz dönmesi / dejenerasyon kontrolü
        ok = True
        for v, other in ((a, b), (b, a)):
            for fi in vert_faces[v]:
                if fi in shared:
                    continue
                f = faces[fi]
                before, _ = _plane(pos[f[0]], pos[f[1]], pos[f[2]])
                moved = [point if x == v else pos[x] for x in f]
                after, area = _plane(*moved)
                if before is None or after is None:
                    ok = False
                    break
                if before[0] * after[0] + before[1] * after[1] + before[2] * after[2] < 0.3:
                    ok = False
                    break
                edges = [math.dist(moved[i], moved[(i + 1) % 3]) for i in range(3)]
                if area < 1e-9 or (4 * math.sqrt(3) * area) / (sum(e * e for e in edges)) < 0.12:
                    ok = False
                    break
            if not ok:
                break
        if not ok:
            continue
        # b'yi a'ya birleştir
        pos[a] = list(point)
        for fi in shared:
            face_alive[fi] = False
            alive_count -= 1
            for v in faces[fi]:
                vert_faces[v].discard(fi)
        for fi in list(vert_faces[b]):
            f = faces[fi]
            faces[fi] = [a if x == b else x for x in f]
            vert_faces[a].add(fi)
        vert_faces[b] = set()
        vert_alive[b] = False
        quadric[a] = [x + y for x, y in zip(quadric[a], quadric[b])]
        version[a] += 1
        for n in neighbors(a):
            version[n] += 0  # komşuların sürümü değişmez; kenar maliyeti a üzerinden yeniden hesaplanır
            push(a, n)

    remap = {}
    out_pos = []
    out_tris = []
    for fi, f in enumerate(faces):
        if not face_alive[fi]:
            continue
        tri = []
        for v in f:
            if v not in remap:
                remap[v] = len(out_pos)
                out_pos.append(tuple(pos[v]))
            tri.append(remap[v])
        out_tris.append(tuple(tri))
    return out_pos, out_tris
