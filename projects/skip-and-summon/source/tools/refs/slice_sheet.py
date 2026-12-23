#!/usr/bin/env python3
"""Slice a reference grid sheet into individual panel PNGs.

Usage:
  slice_sheet.py SHEET [--rows R --cols C] [--out DIR] [--prefix NAME]
                 [--mode auto|fixed] [--no-trim] [--inset PX] [--contact]

auto (default): for each expected grid line (k/rows, k/cols) it searches a
window around it for the lowest-variation line (the gutter) and cuts through
the middle of that gutter, so panels keep their full background (e.g. sky).
Outer sheet margins are trimmed. Falls back to a fixed even grid when no clear
separator is found.
Writes panel_<sheet>_<rr><cc>.png (1-based row/col) and panels.json with boxes.
Requires Pillow only.
"""
import argparse, json, os, sys
from PIL import Image


def _spread(img, axis):
    """Mean abs deviation from the median for each row (axis=0) or column (axis=1)."""
    g = img.convert("L")
    w, h = g.size
    data = g.tobytes()
    out = []
    if axis == 0:
        lines = [data[y * w:(y + 1) * w] for y in range(h)]
    else:
        lines = [data[x::w] for x in range(w)]
    for line in lines:
        srt = sorted(line)
        med = srt[len(srt) // 2]
        out.append(sum(abs(v - med) for v in line) / len(line))
    return out


def _separators(spread, n, win_frac=0.3):
    """Find n-1 separator positions, one near each expected grid line k*size/n.
    Each separator is the centre of the lowest-spread run inside a window
    around the expected line. Returns None if a separator is not clearly a gutter."""
    size = len(spread)
    step = size / n
    win = max(2, int(step * win_frac))
    cuts = [0]
    for k in range(1, n):
        e = int(round(k * step))
        lo, hi = max(0, e - win), min(size, e + win)
        seg = spread[lo:hi]
        i = int(min(range(len(seg)), key=lambda k: seg[k]))
        # widen to the run of near-minimal spread around i
        thr = seg[i] + max(2.0, 0.25 * (_median(seg) - seg[i]))
        a = b = i
        while a > 0 and seg[a - 1] <= thr:
            a -= 1
        while b < len(seg) - 1 and seg[b + 1] <= thr:
            b += 1
        if seg[i] > 0.6 * _median(spread):
            return None
        cuts.append(lo + (a + b + 1) // 2)
    cuts.append(size)
    return cuts


def _shrink_outer(spread, cuts, n):
    """Trim outer margin gutters (sheet border) from first/last cells."""
    size = len(spread)
    step = size / n
    first_end = int(step * 0.12)
    i = 0
    while i < first_end and spread[i] < 0.5 * _median(spread):
        i += 1
    cuts[0] = i if i < first_end else 0
    j = size
    while j > size - first_end and spread[j - 1] < 0.5 * _median(spread):
        j -= 1
    cuts[-1] = j if j > size - first_end else size
    return cuts


def _median(vals):
    v = sorted(vals)
    return v[len(v) // 2]


def detect(img, rows, cols):
    w, h = img.size
    out = []
    for axis, n, size in ((0, rows, h), (1, cols, w)):
        sp = _spread(img, axis)
        cuts = _separators(sp, n)
        if cuts is None:
            return None
        cuts = _shrink_outer(sp, cuts, n)
        out.append([(cuts[k], cuts[k + 1]) for k in range(n)])
    return out[0], out[1]


def fixed(size, n):
    step = size / n
    return [(int(round(i * step)), int(round((i + 1) * step))) for i in range(n)]


def trim_gutter(box_img, tol=14.0, max_frac=0.08):
    """Shave thin leftover gutter strips from panel edges."""
    w, h = box_img.size
    rs, cs = _spread(box_img, 0), _spread(box_img, 1)
    top, bot, left, right = 0, h, 0, w
    lim_y, lim_x = int(h * max_frac), int(w * max_frac)
    while top < lim_y and rs[top] < tol: top += 1
    while bot > h - lim_y and rs[bot - 1] < tol: bot -= 1
    while left < lim_x and cs[left] < tol: left += 1
    while right > w - lim_x and cs[right - 1] < tol: right -= 1
    return (left, top, right, bot)


def slice_sheet(path, rows=4, cols=4, out=None, prefix=None, mode="auto", inset=0, trim=True, tol=10.0):
    img = Image.open(path).convert("RGB")
    w, h = img.size
    out = out or os.path.splitext(path)[0] + "_panels"
    prefix = prefix or os.path.splitext(os.path.basename(path))[0]
    os.makedirs(out, exist_ok=True)
    used = "fixed"
    rb, cb = fixed(h, rows), fixed(w, cols)
    if mode == "auto":
        d = detect(img, rows, cols)
        if d is not None:
            rb, cb, used = d[0], d[1], "auto"
        else:
            used = "fixed (auto found no clear separators)"
    panels = []
    for r, (y0, y1) in enumerate(rb, 1):
        for c, (x0, x1) in enumerate(cb, 1):
            box = [x0 + inset, y0 + inset, x1 - inset, y1 - inset]
            p = img.crop(tuple(box))
            if trim:
                t = trim_gutter(p)
                p = p.crop(t)
                box = [box[0] + t[0], box[1] + t[1], box[0] + t[2], box[1] + t[3]]
            name = f"panel_{prefix}_{r}{c}.png"
            p.save(os.path.join(out, name))
            panels.append({"file": name, "row": r, "col": c, "box": box, "size": list(p.size)})
    meta = {"sheet": os.path.basename(path), "sheet_size": [w, h], "rows": rows, "cols": cols,
            "grid_detection": used, "panels": panels}
    with open(os.path.join(out, "panels.json"), "w") as f:
        json.dump(meta, f, indent=1)
    return meta


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("sheet")
    ap.add_argument("--rows", type=int, default=4)
    ap.add_argument("--cols", type=int, default=4)
    ap.add_argument("--out")
    ap.add_argument("--prefix")
    ap.add_argument("--mode", choices=["auto", "fixed"], default="auto")
    ap.add_argument("--inset", type=int, default=0)
    ap.add_argument("--tol", type=float, default=10.0)
    ap.add_argument("--no-trim", action="store_true")
    a = ap.parse_args()
    m = slice_sheet(a.sheet, a.rows, a.cols, a.out, a.prefix, a.mode, a.inset, not a.no_trim, a.tol)
    print(f"{m['sheet']}: {len(m['panels'])} panels, grid={m['grid_detection']}")


if __name__ == "__main__":
    main()
