"""Blender 4.x | Pebble Pond landmark. Distances in the builder are studs."""
import argparse
import math
import sys
from pathlib import Path

from math import cos, sin, pi, sqrt, hypot

STUD = 0.28
COLORS = dict(Stone="6F7F95", StoneRim="A9B6C8", Water="E9F8FF",
              Glow="7FE3FF", Wood="B07A45", Trim="F2B33D",
              Letter="FFE066", Outline="1A1423", Basin="5C6B7A",
              Disc="FFC64D", DiscRim="E8962E", GlowStrong="5CEBFF")
NAMES = ("Basin", "RingArch1", "RingArch2", "RingArch3", "Stone", "Eye",
         "EyeGlow", "TitleBoard", "TitleLetters", "TitleOutline", "Posts", "Trims")


def turn(a, b, c):
    return (b[0]-a[0])*(c[1]-a[1]) - (b[1]-a[1])*(c[0]-a[0])


def ccw(loop):
    area = sum(turn((0, 0), p, q) for p, q in zip(loop, loop[1:]+loop[:1]))
    return loop if area > 0 else loop[::-1]


def cap(points, loops):
    # Bridge each rectangular counter to the closest outside corner. Duplicate
    # bridge indices only in the walk, so both triangles share a real edge.
    walk = loops[0][:]
    for hole in loops[1:]:
        i, j = min(((i, j) for i in loops[0] for j in hole
                     if len(loops) == 2 or abs(points[i][0]) > 1.1),
                   key=lambda ij: math.dist(points[ij[0]], points[ij[1]]))
        k, s = walk.index(i), hole.index(j)
        walk[k:k+1] = [i] + hole[s:] + hole[:s+1] + [i]
    faces = []
    while len(walk) > 2:
        for n, b in enumerate(walk):
            a, c = walk[n-1], walk[(n+1) % len(walk)]
            x, y, z = points[a], points[b], points[c]
            if turn(x, y, z) <= 1e-8:
                continue
            if any(min(turn(x, y, points[p]), turn(y, z, points[p]),
                       turn(z, x, points[p])) >= -1e-8
                   for p in walk if p not in (a, b, c)):
                continue
            faces.append((a, b, c))
            walk.pop(n)
            break
        else:
            raise ValueError("Invalid profile: " + str(points))
    return faces


class Part:
    def __init__(self):
        self.vertices, self.faces, self.roles = [], [], []

    def loft(self, sections, bands, ends, holes=(), profile=None):
        """Sweep matching closed loops. Bands can vary by layer or by edge."""
        count = len(sections[0])
        starts = [0, *holes, count]
        loops = [list(range(a, b)) for a, b in zip(starts, starts[1:])]
        if profile is None:  # convex section
            lid = [(0, i, i+1) for i in range(1, count-1)]
        else:
            lid = cap(profile, loops)
        faces = [(c, b, a) for a, b, c in lid]
        roles = [ends] * len(lid)
        for k, band in enumerate(bands):
            for loop in loops:
                for i, j in zip(loop, loop[1:]+loop[:1]):
                    a, b = count*k+i, count*k+j
                    faces.extend(((a, b, b+count), (a, b+count, a+count)))
                    roles.extend([band if isinstance(band, str) else band[i]]*2)
        off = (len(sections)-1)*count
        faces.extend((a+off, b+off, c+off) for a, b, c in lid)
        roles.extend([ends]*len(lid))
        verts = [p for section in sections for p in section]
        # Each separate solid gets outward winding even on reversed sweeps.
        volume = sum(verts[i][2] * (verts[j][0]*verts[k][1]-verts[j][1]*verts[k][0])
                     + verts[j][2] * (verts[k][0]*verts[i][1]-verts[k][1]*verts[i][0])
                     + verts[k][2] * (verts[i][0]*verts[j][1]-verts[i][1]*verts[j][0])
                     for i, j, k in faces)
        assert abs(volume) > 1e-7
        base = len(self.vertices)
        self.vertices.extend(verts)
        self.faces.extend(tuple(base+i for i in (f if volume > 0 else f[::-1])) for f in faces)
        self.roles.extend(roles)

    def block(self, pos, size, role, bevel=.13, corner=None, angle=0):
        # Octagonal footprint with small chamfers on both horizontal edges.
        x, d, h = pos
        w, t, z = [s*.5 for s in size]
        b = min(bevel, min(w, t, z)*.44)
        c = min(corner or 1.5*b, .85*min(w, t))
        layers = []
        for dz, inset in ((-z, b), (-z+b, 0), (z-b, 0), (z, b)):
            u, v, r = w-inset, t-inset, c-.55*inset
            layers.append([(x+i*cos(angle)-dz*sin(angle), d+j, h+dz*cos(angle)+i*sin(angle))
                           for i, j in [(-u+r,-v),(u-r,-v),(u,-v+r),(u,v-r),
                                        (u-r,v),(-u+r,v),(-u,v-r),(-u,-v+r)]])
        self.loft(layers, [role]*3, role)


def oval(x, d, h, w, z, n=24, power=1):
    return [(x+w*cos(a), d, h+z*sin(a)*abs(sin(a))**(power-1))
            for a in (i*2*pi/n for i in range(n))]


def basin(p):
    # A recessed deck bounded by a broad, segmented coping. The studs come
    # from MaterialVariant at import, so no dot geometry or baked texture.
    for h, w, depth, height, role, corner in [
        (.65, 38.8, 19.8, 1.3, "Basin", 3.8),
        (1.48, 38, 19, .52, "StoneRim", 3.5),
        (2.82, 37.6, 18.8, 2.3, "Basin", 3.4),
        (4.02, 39.6, 20.4, .78, "Stone", 3.9)]:
        p.block((0, 3.5, h), (w, depth, height), role, .2, corner)
    for side in (-1, 1):
        for i in range(-2, 3):
            p.block((6.35*i, 3.5+side*9.43, 4.86), (6.31, 1.46, 1.04), "StoneRim")
        for i in (-1, 0, 1):
            p.block((side*19, 3.5+i*4.18, 4.86), (1.5, 4.13, 1.04), "StoneRim")
        for end in (-1, 1):
            # Mitred corner keystones.
            q = Part()
            q.block((0, 0, 4.86), (4.35, 1.46, 1.04), "StoneRim")
            p.vertices.extend((side*17.47+(a+b*side*end)/sqrt(2),
                               3.5+end*7.91+(-a*side*end+b)/sqrt(2), z)
                              for a, b, z in q.vertices)
            offset = len(p.vertices)-len(q.vertices)
            p.faces.extend(tuple(offset+i for i in f) for f in q.faces)
            p.roles.extend(q.roles)


def drop(p, x, d, h, r, lean):
    layers = []
    for height, radius in ((-1.6,.18), (-.2,1), (.65,.78), (1,.32)):
        layers.append([(x+r*(radius*cos(i*pi/4)+height*lean),
                        d+r*radius*sin(i*pi/4), h+r*height) for i in range(8)])
    p.loft(layers, ["Water"]*3, "Water")


def arch(p, x, d, top, radius, width, depth):
    # Distances in from the outer rim and back from the pond-facing plane.
    # The cyan lip is integral to the section, with no duplicate surfaces.
    section = [(0,.34), (.34,0), (.57,0), (.63,-.09), (.96,-.09),
               (1.02,0), (width-.32,0), (width,.32), (width,depth-.32),
               (width-.32,depth), (.34,depth), (0,depth-.34)]
    roles = ["Glow" if 2 <= i <= 4 else "Water" for i in range(len(section))]
    spring = top-1.32*radius
    def row(a, y):
        return [(x+(radius-r)*sin(a), d-depth/2+t, y+(1.32*radius-r)*cos(a))
                for r, t in section]
    rows = [row(-pi/2,4.32)] + [row(i*pi/20, spring) for i in range(-10,11)]
    rows.append(row(pi/2,4.32))
    p.loft(rows, [roles]*(len(rows)-1), "Water", profile=ccw(section))


def sculpture(parts):
    arch(parts["RingArch1"], -13.8,-3.2,23.4,5.3,2.15,4.2)
    arch(parts["RingArch2"], -6.9,2,32.3,6.45,2.45,4.6)
    arch(parts["RingArch3"], 6.3,8,42.4,10.5,2.85,5.6)
    for i, sprays in enumerate([
        [(-18.5,24,.78,-.47), (-16.6,26,.46,-.24)],
        [(-12.9,31.9,1,-.48), (-11.2,34.7,.56,-.3)],
        [(17.7,36.8,1.12,.5), (18.75,33.3,.54,.74), (-3.8,39,.8,-.52)]]):
        for x, h, r, lean in sprays:
            drop(parts["RingArch"+str(i+1)], x, (-3.2,2,8)[i], h, r, lean)

    # The flat underside is a tangent plane to the actual faceted crest.
    # Pitch towards the pond reveals the upper face from below.
    x, d = 6.3, 8
    def slope(u, v):
        return -.19*u + .48*v
    base = max(h-slope(u-x, v-d) for u, v, h in parts["RingArch3"].vertices)
    stone = []
    for z, scale in [(0,.78), (.85,.97), (1.7,1), (2.48,.99), (3.35,.89), (3.83,.68)]:
        row = []
        for i in range(16):
            a = i*pi/8
            u = 11.65*scale*cos(a)*(1+.055*sin(3*a))
            v = 6.32*scale*sin(a)*(1-.09*cos(a))
            row.append((x+u, d+v, base+z+slope(u,v)))
        stone.append(row)
    parts["Stone"].loft(stone, ["Disc","Disc","DiscRim","Disc","Disc"], "Disc")

    # A subtly pointed, lenticular eye. A vertical pupil and twin glints
    # preserve the creature read even without emissive materials.
    h = 29.1
    parts["EyeGlow"].loft([oval(x,v,h,w,z,32,1.24) for v,w,z in
                            [(8.85,6.1,5.05),(8.5,6.5,5.45),(7.68,6.5,5.45),
                             (7.39,6.26,5.22)]], ["Glow"]*3, "Glow")
    eye = parts["Eye"]
    eye.loft([oval(x,v,h,w,z,32,1.24) for v,w,z in
              [(7.44,6,4.95),(6.85,5.75,4.76),(6.18,4.9,4.14),(5.8,3.02,3.02)]],
             ["Water"]*3, "Water")
    for u, y, v, w, z, role, n in [(0,0,5.81,2.48,2.78,"Trim",24),
                                    (0,0,5.51,1.24,2.27,"Outline",12),
                                    (-.66,1.13,5.21,.53,.53,"Water",10),
                                    (.58,-.92,5.21,.22,.22,"Water",8)]:
        eye.loft([oval(x+u,v-t,h+y,w*s,z*s,n)
                  for t,s in [(0,1),(.2,1),(.31,.89)]], [role]*2, role)


# Original condensed block alphabet on a 24 by 50 grid, baseline at zero.
# Slashes separate counters. The outer black silhouette backs small counters
# completely so that they stay dark when seen obliquely.
GLYPHS = {
    "A":"0,0 0,43 6,50 18,50 24,43 24,0 16,0 16,16 8,16 8,0/8,24 16,24 16,41 8,41",
    "B":"0,0 19,0 24,5 24,21 20,25 24,29 24,45 19,50 0,50/8,8 16,8 16,21 8,21/8,29 16,29 16,42 8,42",
    "C":"5,0 19,0 24,5 24,16 16,16 16,9 8,9 8,41 16,41 16,34 24,34 24,45 19,50 5,50 0,45 0,5",
    "D":"0,0 17,0 24,7 24,43 17,50 0,50/8,9 16,9 16,41 8,41",
    "E":"0,0 24,0 24,9 8,9 8,21 21,21 21,29 8,29 8,41 24,41 24,50 0,50",
    "F":"0,0 8,0 8,20 21,20 21,29 8,29 8,41 24,41 24,50 0,50",
    "G":"5,0 19,0 24,5 24,28 12,28 12,21 16,21 16,9 8,9 8,41 16,41 16,35 24,35 24,45 19,50 5,50 0,45 0,5",
    "H":"0,0 8,0 8,21 16,21 16,0 24,0 24,50 16,50 16,30 8,30 8,50 0,50",
    "I":"1,0 23,0 23,8 16,8 16,42 23,42 23,50 1,50 1,42 8,42 8,8 1,8",
    "J":"5,0 19,0 24,5 24,50 5,50 5,41 16,41 16,9 8,9 8,19 0,19 0,5",
    "K":"0,0 8,0 8,18 10,21 16,0 24,0 16,27 24,50 16,50 8,29 8,50 0,50",
    "L":"0,0 24,0 24,9 8,9 8,50 0,50",
    "M":"0,0 7,0 7,31 11,16 13,16 17,31 17,0 24,0 24,50 16,50 12,34 8,50 0,50",
    "N":"0,0 7,0 7,27 17,0 24,0 24,50 17,50 17,23 7,50 0,50",
    "O":"5,0 19,0 24,5 24,45 19,50 5,50 0,45 0,5/8,9 16,9 16,41 8,41",
    "P":"0,0 8,0 8,17 19,17 24,22 24,45 19,50 0,50/8,25 16,25 16,41 8,41",
    "Q":"5,2 14,2 16,0 24,0 21,6 24,10 24,45 19,50 5,50 0,45 0,7/8,11 16,11 16,41 8,41",
    "R":"0,0 8,0 8,18 11,18 16,0 24,0 18,19 24,24 24,45 19,50 0,50/8,26 16,26 16,41 8,41",
    "S":"5,0 19,0 24,5 24,24 19,29 8,29 8,41 16,41 16,36 24,36 24,45 19,50 5,50 0,45 0,26 5,21 16,21 16,9 8,9 8,14 0,14 0,5",
    "T":"8,0 16,0 16,41 24,41 24,50 0,50 0,41 8,41",
    "U":"5,0 19,0 24,5 24,50 16,50 16,9 8,9 8,50 0,50 0,5",
    "V":"8,0 16,0 24,50 16,50 12,19 8,50 0,50",
    "W":"4,0 10,0 12,16 14,0 20,0 24,50 17,50 16,24 14,35 10,35 8,24 7,50 0,50",
    "X":"0,0 8,0 12,16 16,0 24,0 17,25 24,50 16,50 12,34 8,50 0,50 7,25",
    "Y":"8,0 16,0 16,20 24,50 16,50 12,32 8,50 0,50 8,20",
    "Z":"0,0 24,0 24,9 9,9 24,42 24,50 0,50 0,41 15,41 0,8",
    "0":"6,0 18,0 24,7 24,43 18,50 6,50 0,43 0,7/8,10 16,10 16,40 8,40",
    "1":"2,0 23,0 23,8 17,8 17,50 10,50 1,42 1,33 9,39 9,8 2,8",
    "2":"0,0 24,0 24,9 8,9 8,20 19,20 24,25 24,45 19,50 5,50 0,45 0,37 8,37 8,41 16,41 16,29 5,29 0,24",
    "3":"5,0 19,0 24,5 24,21 20,25 24,29 24,45 19,50 5,50 0,45 0,36 8,36 8,42 16,42 16,29 7,29 7,21 16,21 16,8 8,8 8,14 0,14 0,5",
    "4":"13,0 21,0 21,12 24,12 24,20 21,20 21,50 9,50 0,23 0,12 13,12/7,20 14,20 14,39",
    "5":"5,0 19,0 24,5 24,25 19,30 8,30 8,41 24,41 24,50 0,50 0,21 16,21 16,9 8,9 8,14 0,14 0,5",
    "6":"5,0 19,0 24,5 24,25 19,30 8,30 8,42 21,42 21,50 5,50 0,45 0,5/8,8 16,8 16,22 8,22",
    "7":"4,0 13,0 24,42 24,50 0,50 0,37 8,37 8,41 18,41",
    "8":"5,0 19,0 24,5 24,21 20,25 24,29 24,45 19,50 5,50 0,45 0,29 4,25 0,21 0,5/8,8 16,8 16,21 8,21/8,29 16,29 16,42 8,42",
    "9":"3,0 19,0 24,5 24,45 19,50 5,50 0,45 0,25 5,20 16,20 16,8 3,8/8,28 16,28 16,42 8,42"
}


def shell(loop):
    # Offset straight edges by .30. Bound pointed miters to the glyph cell.
    normals = []
    for (x,y), (u,v) in zip(loop, loop[1:]+loop[:1]):
        length = hypot(u-x, v-y)
        normals.append(((v-y)/length, (x-u)/length))
    result = []
    for i, (x, y) in enumerate(loop):
        a, b = normals[i-1]
        c, d = normals[i]
        scale = .3/(1+a*c+b*d)
        result.append((max(-1.48,min(1.48,x+scale*(a+c))),
                       max(-.3,min(5.3,y+scale*(b+d)))))
    return result


def glyph(parts, ch, x, h):
    rings = [ccw([((int(u)-12)*.098, int(v)*.1)
                  for u,v in (word.split(",") for word in ring.split())])
             for ring in GLYPHS[ch].split("/")]
    outline = shell(rings[0])
    # Collapse notches narrower than twice the shell offset at the
    # intersection of their expanded edges.
    if ch in "KR":
        x0 = outline[1][0]
        (a,b), (c,d) = outline[3:5]
        outline[2:4] = [(x0, b+(d-b)*(x0-a)/(c-a))]
    elif ch == "G":
        outline[4:9] = [(outline[8][0], outline[4][1])]
    elif ch == "M":
        outline[2:6] = [(outline[1][0], 1.3), (outline[6][0], 1.3)]
    elif ch == "W":
        outline = [outline[i] for i in (0,4,5,12)]
    path, holes = rings[0][:], []
    for ring in rings[1:]:
        holes.append(len(path))
        path += ring[::-1]
    def layers(points, depths):
        return [[(x+u, d, h+v) for u,v in points] for d in depths]
    parts["TitleOutline"].loft(layers(outline, [-11.67,-12.14]),
                               ["Outline"], "Outline", profile=outline)
    parts["TitleLetters"].loft(layers(path, [-12.14,-13.30,-13.64]),
                               ["Letter","Trim"], "Letter", holes, path)


def advance(line):
    return sum(1.5 if ch == " " else 3 for ch in line)


def wrap(title):
    title = title.replace(r"\n", "\n").upper()
    if (len(title.replace("\n", "")) > 22 or title.count("\n") > 1
            or any(ch not in GLYPHS and ch not in " \n" for ch in title)):
        raise ValueError("Use up to 22 letters, digits or spaces, with one optional newline")
    rows = [row.strip() for row in title.split("\n")]
    if not all(rows):
        raise ValueError("Each line needs at least one letter or digit")
    if len(rows) == 1 and len(rows[0]) > 11:
        s = rows[0]
        k = s.rfind(" ", 0, 12)
        k = k if k > 0 else 11
        rows = [s[:k].rstrip(), s[k:].lstrip()]
    # An early space or forced break can leave 14+ solid letters on row 2.
    # That cannot fit at fixed pitch. Preserve every glyph and the size cap.
    if max(map(advance, rows)) > 39:
        s = title.replace("\n", "").strip()
        rows = [s[:11].rstrip(), s[11:].lstrip()]
        print("Overwide line: using the 11-character hard break.")
    return rows


def sign(parts, rows):
    width = min(39.6, max(30, max(map(advance, rows))+7.5))
    top = 15.65 if len(rows) == 2 else 9.6
    mid = (top+1)/2
    board, posts, braces = (parts[k] for k in ("TitleBoard","Posts","Trims"))
    board.block((0,-10.5,mid), (width-.24,2.5,top-1), "Basin", .24)
    # Upper and lower timber rails with inset weld plates.
    for z in (1.77, top-.77):
        board.block((0,-10.65,z), (width,2.88,1.54), "Wood", .19)
        for side in (-1,1):
            x = side*(width/2-4.45)
            board.block((x,-12.12,z), (1.58,.32,1.39), "Stone", .1)
            for angle in (-pi/4,pi/4):
                braces.block((x,-12.32+.025*angle,z), (.26,.21,1.56), "Wood", .042, angle=angle)
    # Long lines pass in front of the uprights, never through a cap or weld.
    recessed = width-max(map(advance,rows)) < 6.45
    depth = -9.17 if recessed else -10.62
    for side in (-1,1):
        x = side*(width/2-1.57)
        posts.block((x,depth,(top+.45)/2), (2.64,3.39,top+.45), "Wood", .2)
        for z, w, size, role in [(.52,3.14,1.04,"Basin"),(1.28,2.98,.56,"StoneRim"),
                                  (top-.74,2.86,.58,"Stone"),(top+.1,3.14,1.1,"StoneRim")]:
            if recessed and z > top:
                z += .36
                size += .72
            posts.block((x,depth,z), (w,3.96,size), role, .15)
        if not recessed:
            posts.block((x,depth-1.74,mid), (2.35,.41,3.07), "Basin")
            weld_z, length, thickness, face = mid, 3.03, .43, depth-2
        else:
            weld_z, length, thickness, face = top+.76, 1.07, .21, depth-2.02
        for angle in (-.62,.62):
            braces.block((x,face+.03*angle,weld_z), (thickness,.26,length), "Wood", .06, angle=angle)
    for i, row in enumerate(rows):
        x = -advance(row)/2
        for ch in row:
            if ch != " ":
                glyph(parts, ch, x+1.5, 2.8+6.05*(len(rows)-1-i))
            x += advance(ch)


def bounds(verts):
    return [(min(axis),max(axis)) for axis in zip(*verts)]


def build(title):
    parts = {name:Part() for name in NAMES}
    basin(parts["Basin"])
    sculpture(parts)
    sign(parts, wrap(title))
    dims = [b-a for a,b in bounds([v for p in parts.values() for v in p.vertices])]
    total = sum(len(p.faces) for p in parts.values())
    assert dims[0] <= 40 and dims[1] <= 30 and 45 <= dims[2] <= 60, dims
    assert total <= 20000 and all(0 < len(p.faces) <= 10000 for p in parts.values())
    print("Landmark studs (width, depth, height):", dims, "triangles:", total)
    return parts


def linear(hexcode):
    def channel(i):
        v = int(hexcode[i:i+2],16)/255
        return v/12.92 if v <= .04045 else ((v+.055)/1.055)**2.4
    return tuple(channel(i) for i in (0,2,4))+(1.0,)


def materials(bpy):
    mats = {}
    for role, code in COLORS.items():
        mat = bpy.data.materials.new(role)
        mat.use_nodes = True
        mat.diffuse_color = rgba = linear(code)
        bsdf = next(n for n in mat.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
        bsdf.inputs["Base Color"].default_value = rgba
        bsdf.inputs["Roughness"].default_value = .52
        if role == "Glow":
            bsdf.inputs["Emission Color"].default_value = rgba
            bsdf.inputs["Emission Strength"].default_value = 1.45
        mats[role] = mat
    return mats


def to_blender(v):
    # Viewer-right, away from pond, height -> Blender -> FBX (-x, h, d).
    # Looking from -Z toward +Z in a right-handed Y-up world, right is -X.
    x,d,h = v
    return (-x*STUD,-d*STUD,h*STUD)


def make_object(bpy, name, part, mats):
    (l,r),(f,b),(low,_) = bounds(part.vertices)
    origin = ((l+r)/2,(f+b)/2,low)
    vs = [to_blender(tuple(a-b for a,b in zip(v,origin))) for v in part.vertices]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vs, [], part.faces)
    mesh.update()
    if mesh.validate(verbose=True):
        raise ValueError("Mesh validation changed " + name)
    slots = list(dict.fromkeys(part.roles))
    for key in slots:
        mesh.materials.append(mats[key])
    uv = mesh.uv_layers.new(name="StudUV")
    for poly, role in zip(mesh.polygons, part.roles):
        poly.material_index = slots.index(role)
        # Project in a shared world grid. Flip the U axis on opposite faces.
        n = poly.normal
        axis = max(range(3), key=lambda i: abs(n[i]))
        for idx in poly.loop_indices:
            x,d,h = part.vertices[mesh.loops[idx].vertex_index]
            u,v = ((-d,h),(x,h),(x,d))[axis]
            uv.data[idx].uv = (u if n[axis] > 0 else -u,v)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = to_blender(origin)
    obj.select_set(True)
    return obj


def preview(bpy, objects, directory):
    from mathutils import Vector
    scene = bpy.context.scene
    scene.render.engine = 'BLENDER_EEVEE_NEXT' if (4, 2, 0) <= bpy.app.version < (5, 0, 0) else 'BLENDER_EEVEE'
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = 'PNG'
    scene.view_settings.view_transform = 'Standard'
    scene.world = bpy.data.worlds.new("Pond sky")
    scene.world.use_nodes = True
    sky = scene.world.node_tree.nodes.get("Background")
    sky.inputs[0].default_value = linear("426C8C")
    sky.inputs[1].default_value = .85

    def aim(obj, location, target):
        scene.collection.objects.link(obj)
        obj.location = to_blender(location)
        obj.rotation_euler = (Vector(to_blender(target))-obj.location).to_track_quat('-Z','Y').to_euler()

    for name, loc, power, size, color in [
            ("Softbox", (-32,-43,69), 6300, 11, (1,.91,.78)),
            ("Fill", (42,-30,32), 2900, 10, (.68,.85,1)),
            ("Rim", (12,27,62), 7000, 9, (.65,.87,1))]:
        light = bpy.data.lights.new(name, "AREA")
        light.energy, light.size, light.color = power, size, color
        aim(bpy.data.objects.new(name,light), loc, (0,0,23))

    cam = bpy.data.cameras.new("Pond")
    scene.camera = camera = bpy.data.objects.new("Pond", cam)
    aim(camera, (31,-98,7), (0,0,25))
    bpy.context.view_layer.update()
    # Vertical fit keeps both shots at the same angular height. Frame the
    # projected geometry including the closer, wider-than-average sign.
    cam.sensor_fit = 'VERTICAL'
    inv = camera.matrix_world.inverted()
    pts = [inv @ (obj.matrix_world @ v.co) for obj in objects for v in obj.data.vertices]
    (x0,x1),(y0,y1) = bounds([(p.x/-p.z,p.y/-p.z) for p in pts])
    span = max((x1-x0)/.90,(y1-y0)/.82)
    cam.lens = cam.sensor_height/span
    cam.shift_x, cam.shift_y = (x0+x1)/(2*span), (y0+y1)/(2*span)
    for width,height in [(1920,1080),(512,512)]:
        scene.render.resolution_x, scene.render.resolution_y = width,height
        scene.render.filepath = str(directory / f"hub_landmark_{width}.png")
        bpy.ops.render.render(write_still=True)


def main():
    import bpy
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--title", default="SKIP AND SUMMON")
    parser.add_argument("--out", type=Path, default=Path("out"))
    parser.add_argument("--preview", action="store_true")
    args = parser.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])
    parts = build(args.title)
    COLORS["Glow"] = COLORS["GlowStrong"]
    directory = args.out.expanduser().resolve()
    directory.mkdir(parents=True,exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = 'METRIC'
    scene.unit_settings.scale_length = 1
    mats = materials(bpy)
    objects = [make_object(bpy,k,p,mats) for k,p in parts.items()]
    bpy.context.view_layer.objects.active = objects[0]
    bpy.context.view_layer.update()
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(directory / "hub_landmark.blend"))
    status = bpy.ops.export_scene.fbx(
        filepath=str(directory / "hub_landmark.fbx"), use_selection=True,
        object_types={'MESH'}, axis_up='Y', axis_forward='-Z', global_scale=1.0,
        apply_unit_scale=True, use_space_transform=True, bake_space_transform=True,
        use_triangles=True, bake_anim=False, add_leaf_bones=False,
        apply_scale_options='FBX_SCALE_UNITS')
    if 'FINISHED' not in status:
        raise RuntimeError("FBX export failed")
    # Keep preview helpers out of both assets.
    if args.preview:
        preview(bpy, objects, directory)


if __name__ == "__main__":
    main()
