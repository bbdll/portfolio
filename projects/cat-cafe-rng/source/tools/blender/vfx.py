"""Sol's RNG tarzı aura ve cutscene efekt dokuları (kullanıcı 2026-09-27: "tüm visuallar Sol's RNG'deki gibi").
Blender'ın Python'unda numpy ile analitik çizim: beyaz/gri + alfa (ParticleEmitter/Beam Color ile boyanır),
flipbook'lar ParticleEmitter.FlipbookLayout ile (Grid4x4 = 16 kare). Parıltılar "additive" düşünülerek
yumuşak çekirdek + ince ışınlar.

Kullanım:
  /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup --python tools/blender/vfx.py -- OUT_DIR [ad ...]
"""
import math
import os
import sys

import bpy
import numpy as np

RNG = np.random.default_rng(11)


def save(name, rgba, out):
    h, w = rgba.shape[:2]
    img = bpy.data.images.new(name, w, h, alpha=True)
    img.pixels = np.flipud(np.clip(rgba, 0, 1)).astype(np.float32).ravel()
    img.filepath_raw = os.path.join(out, name + ".png")
    img.file_format = "PNG"
    img.save()
    print("VFX", img.filepath_raw)


def grid(n):
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    return (x + 0.5) / n * 2 - 1, (y + 0.5) / n * 2 - 1  # −1..1


def white(alpha, tint=None):
    h, w = alpha.shape
    rgba = np.ones((h, w, 4), np.float32)
    if tint is not None:
        rgba[..., :3] = tint
    rgba[..., 3] = np.clip(alpha, 0, 1)
    return rgba


def star4(x, y, size, rot, rays=4, glow=0.35):
    """Parlak çekirdek + ince ışın çarpısı (twinkle)."""
    c, s = math.cos(rot), math.sin(rot)
    u, v = x * c - y * s, x * s + y * c
    r = np.sqrt(u * u + v * v)
    core = np.exp(-(r / (0.08 * size)) ** 2)
    halo = np.exp(-(r / (glow * size)) ** 2) * 0.45
    beam = np.zeros_like(r)
    for k in range(rays // 2):
        a = k * math.pi / (rays // 2)
        ca, sa = math.cos(a), math.sin(a)
        along = u * ca + v * sa
        across = -u * sa + v * ca
        beam += np.exp(-(across / (0.018 * size + 0.004)) ** 2) * np.clip(1 - np.abs(along) / size, 0, 1) ** 2.2
    return np.clip(core + halo + beam, 0, 1)


def flipbook(frames, cell):
    """16 kareyi 4×4 ızgaraya dizer (Roblox Grid4x4: soldan sağa, yukarıdan aşağı)."""
    n = int(math.sqrt(len(frames)))
    out = np.zeros((cell * n, cell * n, 4), np.float32)
    for i, f in enumerate(frames):
        r, c = divmod(i, n)
        out[r * cell:(r + 1) * cell, c * cell:(c + 1) * cell] = f
    return out


# ── dokular ──────────────────────────────────────────────────────────────────────────────────────────────


def fx_sparkle(out):
    cell = 128
    x, y = grid(cell)
    frames = []
    for i in range(16):
        t = i / 15
        k = math.sin(t * math.pi) ** 0.8  # büyü → sön
        a = star4(x, y, 0.25 + 0.7 * k, t * 0.9, rays=4) * (0.25 + 0.75 * k)
        a += star4(x, y, (0.15 + 0.35 * k), t * 0.9 + math.pi / 4, rays=4) * 0.35 * k
        frames.append(white(a))
    save("fx_sparkle", flipbook(frames, cell), out)


def fx_glow(out):
    x, y = grid(256)
    r = np.sqrt(x * x + y * y)
    a = np.exp(-(r / 0.42) ** 2) * 0.9 + np.exp(-(r / 0.15) ** 2) * 0.4
    save("fx_glow", white(a), out)


def fx_ring(out):
    x, y = grid(512)
    r = np.sqrt(x * x + y * y)
    a = np.exp(-((r - 0.86) / 0.035) ** 2) + np.exp(-((r - 0.86) / 0.12) ** 2) * 0.35
    a += np.exp(-((r - 0.72) / 0.015) ** 2) * 0.35
    save("fx_ring", white(a), out)


def paw_mask(x, y, cx, cy, s, rot):
    """Pati izi: alt yastık + üstte dört parmak (dizide −y yukarı)."""
    c, sn = math.cos(rot), math.sin(rot)
    u = ((x - cx) * c - (y - cy) * sn) / s
    v = ((x - cx) * sn + (y - cy) * c) / s
    m = ((u / 0.5) ** 2 + ((v - 0.28) / 0.4) ** 2) < 1
    for dx, dy in ((-0.56, -0.2), (-0.2, -0.56), (0.2, -0.56), (0.56, -0.2)):
        m |= ((u - dx) ** 2 + (v - dy) ** 2) < 0.18 ** 2
    return m.astype(np.float32)


def fx_circle(out):
    """Büyü çemberi (yerde döner): halkalar, yıldız çokgeni, pati izleri, tik işaretleri, rün noktaları."""
    n = 1024
    x, y = grid(n)
    r = np.sqrt(x * x + y * y)
    th = np.arctan2(y, x)
    a = np.zeros_like(r)
    for rr, w, v in ((0.97, 0.012, 1.0), (0.9, 0.006, 0.8), (0.62, 0.008, 0.9), (0.56, 0.004, 0.6), (0.2, 0.006, 0.7)):
        a += np.exp(-((r - rr) / w) ** 2) * v
    # tik işaretleri iki halka arasında
    ticks = (np.abs(np.sin(th * 36)) > 0.93) & (r > 0.905) & (r < 0.965)
    a += ticks * 0.8
    # rün noktaları
    for i in range(48):
        ang = i / 48 * 2 * math.pi
        cx, cy = math.cos(ang) * 0.935, math.sin(ang) * 0.935
        if i % 4 == 0:
            a += np.exp(-(((x - cx) ** 2 + (y - cy) ** 2) / 0.012 ** 2)) * 0.9
    # çiçek: iç içe geçen sekiz halka (dini simge değil, yumuşak desen)
    for k in range(8):
        ang = k / 8 * 2 * math.pi
        cx, cy = math.cos(ang) * 0.33, math.sin(ang) * 0.33
        d = np.sqrt((x - cx) ** 2 + (y - cy) ** 2)
        a += np.exp(-((d - 0.24) / 0.006) ** 2) * 0.7
    # halkalar arasında pati izleri
    for i in range(6):
        ang = i / 6 * 2 * math.pi + math.pi / 6
        a += paw_mask(x, y, math.cos(ang) * 0.76, math.sin(ang) * 0.76, 0.06, ang + math.pi / 2) * 0.9
    # merkezde pati
    a += paw_mask(x, y, 0, 0.0, 0.1, 0) * 0.95
    glow = np.exp(-(r / 0.95) ** 8) * 0.08
    save("fx_circle", white(np.clip(a + glow, 0, 1)), out)


def fx_pillar(out):
    """Işık sütunu (Beam; U boyuna 0 alt → 1 üst, V enine)."""
    w, h = 512, 128
    u = np.linspace(0, 1, w)[None, :]
    v = np.linspace(-1, 1, h)[:, None]
    core = np.exp(-(v / 0.18) ** 2)
    soft = np.exp(-(v / 0.55) ** 2) * 0.5
    fade = np.clip(1 - u, 0, 1) ** 0.6 * np.clip(u * 12, 0, 1)
    streak = 1 + 0.25 * np.sin(u * 40 + v * 3) * np.exp(-(v / 0.4) ** 2)
    save("fx_pillar", white((core + soft) * fade * streak), out)


def fx_wisp(out):
    """Yükselen alev/ruh (4×4 flipbook): damla biçimi, kıvrılarak yükselip söner."""
    cell = 128
    x, y = grid(cell)
    frames = []
    for i in range(16):
        t = i / 15
        sway = math.sin(t * math.pi * 2) * 0.12
        yy = y + 0.1 - t * 0.2
        xx = x - sway * (1 - yy) * 0.6
        width = 0.34 * (1 - 0.5 * t) * np.clip((yy + 0.9) / 1.2, 0.05, 1) ** 0.8
        body = np.exp(-(xx / np.maximum(width, 1e-3)) ** 2) * np.clip(1 - (yy + 0.2) ** 2 / 0.7, 0, 1)
        core = np.exp(-((xx / (width * 0.4 + 1e-3)) ** 2 + ((yy - 0.25) / 0.3) ** 2))
        k = math.sin(min(1, t * 1.3) * math.pi) ** 0.6
        frames.append(white((body * 0.8 + core * 0.6) * k))
    save("fx_wisp", flipbook(frames, cell), out)


def bolt(n, seed):
    rng = np.random.default_rng(seed)
    x, y = grid(n)
    a = np.zeros_like(x)
    pts = [(rng.uniform(-0.2, 0.2), 0.95)]
    for k in range(10):
        px, py = pts[-1]
        pts.append((px + rng.uniform(-0.3, 0.3), py - 0.19))
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        dx, dy = x1 - x0, y1 - y0
        L2 = dx * dx + dy * dy
        t = np.clip(((x - x0) * dx + (y - y0) * dy) / L2, 0, 1)
        d = np.sqrt((x - x0 - t * dx) ** 2 + (y - y0 - t * dy) ** 2)
        a += np.exp(-(d / 0.012) ** 2) + np.exp(-(d / 0.06) ** 2) * 0.35
    return np.clip(a, 0, 1)


def fx_lightning(out):
    cell = 256
    frames = [white(bolt(cell, s)) for s in (3, 7, 12, 21)]
    out_img = np.zeros((cell * 2, cell * 2, 4), np.float32)
    for i, f in enumerate(frames):
        r, c = divmod(i, 2)
        out_img[r * cell:(r + 1) * cell, c * cell:(c + 1) * cell] = f
    save("fx_lightning", out_img, out)


def fx_heart(out):
    x, y = grid(256)
    xx, yy = x / 0.75, -(y / 0.75) + 0.15
    f = (xx ** 2 + yy ** 2 - 1) ** 3 - xx ** 2 * yy ** 3
    inside = (f < 0).astype(np.float32)
    edge = np.exp(-(np.maximum(f, 0) / 0.02))
    r = np.sqrt(x * x + y * y)
    a = np.clip(inside * 0.85 + edge * 0.5 + np.exp(-(r / 0.9) ** 2) * 0.2, 0, 1)
    save("fx_heart", white(a), out)


def fx_feather(out):
    x, y = grid(256)
    u, v = x / 0.3, y / 0.85
    shape = np.clip(1 - (u ** 2 + v ** 2), 0, 1) ** 0.5
    barbs = 0.75 + 0.25 * np.sin((y * 40) + np.abs(x) * 30)
    spine = np.exp(-(x / 0.015) ** 2) * (np.abs(y) < 0.9)
    save("fx_feather", white(np.clip(shape * barbs + spine * 0.5, 0, 1)), out)


def fx_starfield(out):
    n = 1024
    a = np.zeros((n, n), np.float32)
    x, y = np.mgrid[0:n, 0:n].astype(np.float32)
    for _ in range(360):
        cx, cy = RNG.uniform(0, n, 2)
        s = RNG.choice([1.4, 2.0, 2.8, 4.2], p=[0.5, 0.3, 0.14, 0.06])
        # dikişsiz: sarmalı uzaklık
        dx = np.minimum(np.abs(x - cx), n - np.abs(x - cx))
        dy = np.minimum(np.abs(y - cy), n - np.abs(y - cy))
        a += np.exp(-(dx * dx + dy * dy) / (s * s)) * RNG.uniform(0.5, 1)
    tint = np.ones((n, n, 3), np.float32)
    rgba = white(np.clip(a, 0, 1))
    rgba[..., :3] = tint
    save("fx_starfield", rgba, out)


def fx_swirl(out):
    """Galaksi sarmalı: iki kol, merkez parlak."""
    x, y = grid(1024)
    r = np.sqrt(x * x + y * y) + 1e-4
    th = np.arctan2(y, x)
    arms = np.cos(2 * (th - np.log(r) * 3.2)) * 0.5 + 0.5
    arms = arms ** 3 * np.exp(-(r / 0.75) ** 2)
    core = np.exp(-(r / 0.12) ** 2)
    dust = (RNG.random(r.shape) ** 18) * np.exp(-(r / 0.8) ** 2) * 1.5
    save("fx_swirl", white(np.clip(arms * 0.9 + core + dust, 0, 1)), out)


def fx_rays(out):
    """Kedinin arkasında dönen ışın patlaması."""
    x, y = grid(1024)
    r = np.sqrt(x * x + y * y)
    th = np.arctan2(y, x)
    rays = (np.cos(th * 12) * 0.5 + 0.5) ** 6 + (np.cos(th * 12 + math.pi) * 0.5 + 0.5) ** 14 * 0.5
    a = rays * np.exp(-(r / 0.8) ** 2) * np.clip(r * 6, 0, 1) + np.exp(-(r / 0.25) ** 2) * 0.6
    save("fx_rays", white(np.clip(a, 0, 1)), out)


def fx_dots(out):
    """Yörünge halkası için kayan ışıltı noktaları (Beam, Wrap): U boyunca 4 nokta."""
    w, h = 256, 64
    u = np.linspace(0, 1, w)[None, :]
    v = np.linspace(-1, 1, h)[:, None]
    a = np.zeros((h, w), np.float32)
    for c in (0.125, 0.375, 0.625, 0.875):
        a += np.exp(-(((u - c) * 8) ** 2 + (v / 0.45) ** 2))
    a += np.exp(-(v / 0.12) ** 2) * 0.18
    save("fx_dots", white(np.clip(a, 0, 1)), out)


def fx_vignette(out):
    """Ekran kenarı kararması (ortası saydam)."""
    x, y = grid(512)
    r = np.sqrt((x * 0.85) ** 2 + y ** 2)
    a = np.clip((r - 0.55) / 0.6, 0, 1) ** 1.6
    save("fx_vignette", white(a), out)


def fx_speedlines(out):
    """Merkeze akan hız çizgileri (ortası boş, kenarlarda ince ışınlar)."""
    x, y = grid(1024)
    r = np.sqrt(x * x + y * y)
    th = np.arctan2(y, x)
    lines = np.zeros_like(r)
    for _ in range(90):
        a0 = RNG.uniform(-math.pi, math.pi)
        w = RNG.uniform(0.004, 0.012)
        start = RNG.uniform(0.45, 0.8)
        d = np.abs(np.angle(np.exp(1j * (th - a0))))
        lines += np.exp(-(d / w) ** 2) * np.clip((r - start) / 0.25, 0, 1) * RNG.uniform(0.4, 1)
    save("fx_speedlines", white(np.clip(lines, 0, 1)), out)


def fx_energy(out):
    """Çatırdayan enerji çizgisi (Beam, Wrap, hızlı kayar): kırık zikzak + parlama; U boyunca döşenir."""
    w, h = 512, 96
    u = np.linspace(0, 1, w)[None, :]
    v = np.linspace(-1, 1, h)[:, None]
    rng = np.random.default_rng(5)
    pts = rng.uniform(-0.5, 0.5, 17)
    pts[-1] = pts[0]  # dikişsiz
    xs = np.linspace(0, 1, 17)
    line = np.interp(u[0], xs, pts)[None, :]
    fine = 0.12 * np.sin(u * 90 + 1.3) * np.sin(u * 37)
    d = np.abs(v - (line + fine))
    a = np.exp(-(d / 0.05) ** 2) + np.exp(-(d / 0.22) ** 2) * 0.35
    save("fx_energy", white(np.clip(a, 0, 1)), out)


def fx_cracks(out):
    """Zeminde parlayan ışınsal çatlaklar (güçlenme anı)."""
    x, y = grid(1024)
    a = np.zeros_like(x)
    rng = np.random.default_rng(9)
    for k in range(14):
        ang = k / 14 * 2 * math.pi + rng.uniform(-0.15, 0.15)
        px, py = math.cos(ang) * 0.1, math.sin(ang) * 0.1
        L = rng.uniform(0.6, 0.9)
        steps = 9
        for i in range(steps):
            ang += rng.uniform(-0.45, 0.45)
            seg = L / steps
            qx, qy = px + math.cos(ang) * seg, py + math.sin(ang) * seg
            dx, dy = qx - px, qy - py
            t = np.clip(((x - px) * dx + (y - py) * dy) / (dx * dx + dy * dy), 0, 1)
            d = np.sqrt((x - px - t * dx) ** 2 + (y - py - t * dy) ** 2)
            wdt = 0.007 * (1 - i / steps) + 0.0025
            a = np.maximum(a, np.exp(-(d / wdt) ** 2) + np.exp(-(d / (wdt * 4)) ** 2) * 0.18)
            px, py = qx, qy
    r = np.sqrt(x * x + y * y)
    a += np.exp(-(r / 0.09) ** 2) * 0.6
    save("fx_cracks", white(np.clip(a, 0, 1)), out)


def fx_nightsky(out):
    """Opak gece gökyüzü (Sky kutusu yüzleri): koyu lacivert, pastel nebula bulutları, yoğun yıldız."""
    n = 1024
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32) / n
    rng = np.random.default_rng(21)

    def noise(scale, seed):
        r = np.random.default_rng(seed)
        g = r.random((scale + 1, scale + 1)).astype(np.float32)
        g[-1, :] = g[0, :]
        g[:, -1] = g[:, 0]
        fx, fy = xx * scale, yy * scale
        x0, y0 = np.floor(fx).astype(int), np.floor(fy).astype(int)
        tx, ty = fx - x0, fy - y0
        tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)
        a = g[y0, x0] * (1 - tx) + g[y0, x0 + 1] * tx
        b = g[y0 + 1, x0] * (1 - tx) + g[y0 + 1, x0 + 1] * tx
        return a * (1 - ty) + b * ty

    fbm = sum(noise(2 ** i * 3, 40 + i) / 2 ** i for i in range(5)) / 1.9
    fbm2 = sum(noise(2 ** i * 2, 70 + i) / 2 ** i for i in range(5)) / 1.9
    base = np.stack([np.full_like(xx, 0.035), np.full_like(xx, 0.03), np.full_like(xx, 0.085)], -1)
    neb1 = np.clip((fbm - 0.5) * 2.2, 0, 1)[..., None] * np.array([0.42, 0.2, 0.55])
    neb2 = np.clip((fbm2 - 0.55) * 2.4, 0, 1)[..., None] * np.array([0.18, 0.32, 0.6])
    img = base + neb1 * 0.55 + neb2 * 0.5
    stars = np.zeros((n, n), np.float32)
    for _ in range(900):
        cx, cy = rng.uniform(0, n, 2)
        sz = rng.choice([0.7, 1.0, 1.5, 2.2], p=[0.5, 0.3, 0.15, 0.05])
        x0, x1 = int(max(cx - 6, 0)), int(min(cx + 7, n))
        y0, y1 = int(max(cy - 6, 0)), int(min(cy + 7, n))
        gy, gx = np.mgrid[y0:y1, x0:x1]
        stars[y0:y1, x0:x1] += np.exp(-((gx - cx) ** 2 + (gy - cy) ** 2) / (sz * sz)) * rng.uniform(0.5, 1)
    img = np.clip(img + stars[..., None] * np.array([1.0, 0.97, 1.0]), 0, 1)
    rgba = np.ones((n, n, 4), np.float32)
    rgba[..., :3] = img
    save("fx_nightsky", rgba, out)


JOBS = {f.__name__: f for f in (fx_nightsky, fx_energy, fx_cracks, fx_vignette, fx_speedlines, fx_sparkle, fx_glow, fx_ring, fx_circle, fx_pillar, fx_wisp, fx_lightning, fx_heart,
                                  fx_feather, fx_starfield, fx_swirl, fx_rays, fx_dots)}

if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out_dir = os.path.abspath(argv[0] if argv else "build/vfx")
    os.makedirs(out_dir, exist_ok=True)
    for n in argv[1:] or list(JOBS):
        JOBS[n](out_dir)
