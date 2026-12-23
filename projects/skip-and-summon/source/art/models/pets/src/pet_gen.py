"""Blender 5.2 -b --factory-startup -P pet_gen.py -- --all pets.json --out DIR --preview [--only KEY ...]"""
import argparse
import json
import math
import os
import re
import sys
from math import cos, sin, pi, hypot
from pathlib import Path

STUD = 0.28
SIDES = (-1, 1)
NEON = {"iris", "ice", "white", "gold", "glow"}


def start(row):
    global palette, parts
    palette = {}
    for role, color in row["palette"].items():
        if not re.fullmatch("#[0-9A-Fa-f]{6}",color):
            raise ValueError(f"Invalid {role} color {color}")
        palette[role] = color[1:] + ("*" if role in ("base","light","belly","shade") else "")
    parts = {s: ([], []) for s in ("", "_Glow")}


def group(role):
    return "_Glow" if role in NEON else ""


def turn(a, b, c):
    return (b[0]-a[0])*(c[1]-a[1]) - (b[1]-a[1])*(c[0]-a[0])


def cap(points):
    # Clip ears in the profile plane, including the inside corners of forks and smiles.
    ids = list(range(len(points)))
    while len(ids) > 3:
        for i, b in enumerate(ids):
            a, c = ids[i-1], ids[(i+1) % len(ids)]
            tri = (a, b, c)
            if turn(*(points[k] for k in tri)) <= 1e-7:
                continue
            if any(all(turn(points[j], points[k], points[p]) >= -1e-7
                       for j, k in ((a,b), (b,c), (c,a))) for p in ids if p not in tri):
                continue
            yield tri
            ids.pop(i)
            break
        else:
            raise ValueError(points)
    yield tuple(ids)


def prism(role, profile, depth, width, plane="xz", bevel=0, shift=(0,0)):
    # Local axes are right handed. XZ profiles face the camera along -Y.
    verts, faces = parts[group(role)]
    pts = list(profile)
    if sum(p[0]*q[1]-q[0]*p[1] for p,q in zip(pts,pts[1:]+pts[:1])) < 0:
        pts.reverse()
    n = len(pts)
    base = len(verts)
    mid = -depth if plane == "xz" else depth
    rings = [(-width/2, 0), (width/2, 0)]
    if bevel:
        rings = [(-width/2, bevel), (-width/2+bevel, 0),
                 (width/2-bevel, 0), (width/2, bevel)]
    for d, inset in rings:
        for i,(u,v) in enumerate(pts):
            if inset:
                for a,b in (pts[i-1], pts[(i+1)%n]):
                    t = inset / hypot(a-pts[i][0], b-pts[i][1])
                    u += (a-pts[i][0])*t
                    v += (b-pts[i][1])*t
            u += shift[0]*d/width
            v += shift[1]*d/width
            w = mid+d
            verts.append((u,-w,v) if plane == "xz" else (w,u,v) if plane == "yz" else (u,v,w))
    last = base + (len(rings)-1)*n
    for a,b,c in cap(pts):
        faces.extend([((base+c,base+b,base+a),role), ((last+a,last+b,last+c),role)])
    for j in range(base,last,n):
        for i in range(n):
            a,b = j+i, j+(i+1)%n
            faces.extend([((a,b,b+n),role), ((a,b+n,a+n),role)])


def rect(x,z,w,h,cut=0,angle=0):
    a,b = w/2,h/2
    r = cut
    pts = [(-a,-b),(a,-b),(a,b),(-a,b)]
    if r:
        pts = [(-a+r,-b),(a-r,-b),(a,-b+r),(a,b-r),
               (a-r,b),(-a+r,b),(-a,b-r),(-a,-b+r)]
    return [(x+u*cos(angle)-v*sin(angle), z+v*cos(angle)+u*sin(angle)) for u,v in pts]


def box(role,x,y,z,w,d,h,b=0,angle=0):
    prism(role,rect(x,z,w,h,angle=angle),y,d,bevel=b)


def panel(role,y,pts,d=.15,s=1,shift=(0,0)):
    prism(role,[(s*x,z) for x,z in pts],y,d,shift=shift)


def layers(steps, plane="xy", back=True, face=None):
    # Each cross section supplies the material of the band leading into it.
    verts,faces = parts[group(steps[0][0])]
    n = len(steps[0][2])
    assert plane in ("xy", "xz") and (not face or group(face)==group(steps[0][0]))
    for j,(role,d,profile) in enumerate(steps):
        assert len(profile) == n and group(role) == group(steps[0][0])
        base = len(verts)
        verts.extend((u,v,d) if plane=="xy" else (u,d,v) for u,v in profile)
        if j:
            for i in range(n):
                a,b = base+i,base+(i+1)%n
                faces.extend([((a-n,b-n,b),role),((a-n,b,a),role)])
        if j == 0 and back:
            faces.extend(((base+c,base+b,base+a),role) for a,b,c in cap(profile))
        if j == len(steps)-1:
            faces.extend(((base+a,base+b,base+c),face or role) for a,b,c in cap(profile))


def badge(role,y,pts,d=.12):
    # Rear cap is buried in the backing brick.
    if sum(p[0]*q[1]-q[0]*p[1] for p,q in zip(pts,pts[1:]+pts[:1])) < 0:
        pts = pts[::-1]
    layers([(role,y+d,pts),(role,y,pts)],"xz",back=False)


def eye(kind,s,x,y,z):
    x *= s
    w,h,r = [(2.12,2.07,.39),(1.68,2.08,.49),(1.66,1.58,.46),(1.95,2.02,.51),
             (1.91,1.93,.56)][kind]
    # The lip projects past the inset black lens and both square reflections.
    lens = rect(x,z,w,h,r)
    lip = rect(x,z,w+.38,h+.38,r+.10)
    layers([("base",y+.23,lip),("base",y-.34,lip),
            ("light",y-.34,lens),("shade",y-.15,lens)],"xz",back=False,face="ink")
    badge("iris",y-.19,[(x+w*u,z+h*v) for u,v in
          [(-.38,-.23),(-.24,-.43),(.23,-.43),(.38,-.23),(.34,-.15),(-.32,-.19)]],.06)
    badge("ice",y-.21,rect(x+w*.13,z-h*.335,w*.23,.17),.04)
    badge("white",y-.24,rect(x-w*.15,z+h*.16,.52,.52,angle=pi/4 if kind==1 else 0),.11)
    badge("white",y-.23,rect(x+w*.19,z+.05,.23,.23),.10)
    if kind==2:
        panel("ink",y-.37,[(s*x+u,z+v) for u,v in
              [(.28,.73),(.84,.55),(1.21,.97),(.77,.83),(.55,.9)]],.16,s)
    else:
        box("light",x+.15*s,y-.31,z+h*.5+.21,1.14,.34,.23,angle=s*(.13 if kind==3 else -.09))


def blush(s,x,y,z,w=1):
    badge("cheek",y-.17,rect(s*x,z,w,.47,.16),.46)
    badge("white",y-.21,rect(s*x-.15,z+.03,.12,.19,angle=-.31),.06)


def smile(y,z,w):
    badge("ink",y,[(w*u,z+v) for u,v in [(-.5,.24),(-.29,.12),(.29,.12),(.5,.24),
          (.46,-.09),(.24,-.44),(-.24,-.44),(-.46,-.09)]],.23)
    badge("cheek",y-.045,rect(0,z-.29,w*.43,.21),.06)


def blade(role,x,pts,w):
    prism(role,pts,x,w,"yz")


def loft(rows, plane="xz", back=True):
    layers([(role,d,rect(*profile)) for role,d,*profile in rows],plane,back)


def pearl(x,y,z,w,core="glow",rim="ice"):
    loft([(core,y+.42*w,x,z,w*.71,w*.71,w*.19),
          (core,y-.24*w,x,z,w,w,w*.27),
          (rim,y-.44*w,x,z,w*.73,w*.73,w*.17)])
    badge("white",y-.44*w-.055,rect(x-.14*w,z+.14*w,.26*w,.24*w))
    badge(core,y-.44*w-.05,rect(x+.09*w,z-.19*w,.32*w,.11*w))



# Geometry checks and stud grid projection
def sub(a,b):
    return tuple(x-y for x,y in zip(a,b))


def cross(a,b):
    x,y,z = a
    u,v,w = b
    return (y*w-z*v,z*u-x*w,x*v-y*u)


def dot(a,b):
    return sum(x*y for x,y in zip(a,b))


def normal(verts,ids):
    a,b,c = (verts[i] for i in ids)
    n = cross(sub(b,a),sub(c,a))
    length = math.sqrt(dot(n,n))
    if length <= .000001:
        raise ValueError(f"Degenerate triangle {ids}")
    return tuple(v/length for v in n)


def uv(p,n):
    x,y,z = p
    axis = max(range(3),key=lambda i: abs(n[i]))
    if axis == 2:
        return x,y
    return (y if n[0]>0 else -y,z) if axis == 0 else (x if n[1]<0 else -x,z)


def face(y,z,x,kind,drop):
    for s in SIDES:
        eye(kind,s,x,y,z)
        badge("shade",y-.18,rect(s*(x+.55),z-drop,1.44,.69,.27),.66)
        blush(s,x+.55,y-.07,z-drop,1.18)


def plate(role,x,y,z,w,d,h,cut,angle=0,bevel=0):
    prism(role,rect(x,y,w,d,cut,angle),z,h,"xy",bevel)


def jewel(role,x,y,z,w):
    badge(role,y,rect(x,z,w,w,angle=pi/4),.24)


def dibbit():
    # Rocker hull and flicked-up rump.
    loft([("shade",5.36,0,3.66,1.66,1.02,.42),
          ("base",4.57,0,2.74,3.51,2.88,.83),
          ("base",2.95,0,2.05,5.41,3.84,1.29),
          ("base",.36,0,2.04,6.05,3.98,1.21),
          ("belly",-1.64,0,2.04,5.4,3.55,.98),
          ("belly",-2.77,0,2.18,3.86,2.54,.69)])
    loft([("base",1.13,0,4.21,4.63,4.16,1.11),
          ("base",-.4,0,4.19,6.71,5.26,1.54),
          ("base",-2.48,0,4.13,7.12,5.19,1.19),
          ("base",-3.63,0,4.05,6.26,4.64,.89)])
    loft([("belly",-2.25,0,3.08,6.81,2.65,.96),
          ("belly",-3.69,0,3.09,6.02,2.34,.74),
          ("belly",-3.88,0,3.12,4.92,1.92,.51)])
    face(-3.7,4.73,1.56,4,1.39)
    # Broad hinged bill with a dark smile between the halves.
    for role,z,w,d,h in [("shade",2.74,2.41,1.91,.46),("ink",3.01,2.59,2.03,.21),
                         ("shade",3.31,2.92,2.22,.51)]:
        plate(role,0,-4.16,z,w,d,h,.54,bevel=.055)
    loft([("shade",-3.71,0,3.58,1.89,.84,.27),
          ("shade",-4.52,0,3.46,1.97,.51,.19),
          ("shade",-5.19,0,3.38,2.04,.39,.13)])
    for s in SIDES:
        plate("ink",s*.56,-4.68,3.7,.21,.36,.1,.065,.21*s)
        # Each wing folds in three tiers, with fluted cream tips.
        for j in range(3):
            y,z=.92+j*.19,1.37+j*.66
            edge=3.13+.48*j
            prism(("shade","base","belly")[j],[(y-1.63,z+.23),(y-1.09,z-.54),
                  (edge-.91,z-.39),(edge+.44,z+.47),(edge+.64,z+1.11),
                  (y+.37,z+.76),(y-.91,z+.84)],s*(2.83+.18*j),1.15-j*.16,"yz",.11)
            prism("base" if j==2 else "belly",[(edge-1.39,z+.06),(edge+.36,z+.88),
                  (edge-.09,z+.32),(edge-.61,z+.06)],s*(3.39+.11*j),.26,"yz",.04)
        for j in range(3):
            prism("base",rect(.34+.96*j,2.37+.27*j,1.38,.89,.32,.48),
                  s*(3.62-.04*j),.39,"yz",.1)
        for j in range(2):
            prism("belly",rect(-1.99+.79*j,3.71+.33*j,.86,.48,.18,.32),
                  s*3.49,.39,"yz",.07)
            prism("shade",rect(-1.94+.79*j,3.74+.33*j,.32,.18,angle=.32),
                  s*3.69,.09,"yz")
        # Webbed toes fan out from the ankle.
        plate("shade",s*1.92,-.58,.41,1.67,1.98,.83,.48,-s*.33,.13)
        for j in (-1,0,1):
            plate("shade",s*(2.06+.63*j),-1.61+.24*abs(j),.22,.81,1.91,.49,.27,s*(.23+.31*j),.11)
        blade("belly",s*.84,[(2.53,3.03),(4.74,3.52),(5.14,4.57),(3.67,4.21)],1.07)
        for j in range(2):
            plate("base",s*(.81+j*.64),3.84-.49*j,3.59-.28*j,1.27,2.29,.69,
                  .41,-s*.38,.12)
        badge("belly",-3.76,rect(.39*s,5.88,.31,.47,.09,-s*.41),.42)
    # Two water-worn stones with pale strata and a sprout in the seam.
    for x,y,z,w,d,a in [(-.08,-1.36,6.49,4.34,3.65,-.12),(.32,-1.26,7.36,2.98,2.49,.28)]:
        loft([("light",z,x,y,w*.78,d*.79,.59,a),
              ("light",z+.31,x,y,w,d,.74,a),
              ("belly",z+.46,x,y,w,d,.74,a),
              ("light",z+.81,x,y,w*.91,d*.93,.59,a),
              ("light",z+1,x,y,w*.71,d*.71,.45,a)],"xy")
    for s in SIDES:
        panel("light",-1.31,[(.04,8.18),(.38,8.88),(1.59,9.17+s*.33),
                              (1.31,8.53+s*.23),(.64,8.16)],.64,s)
        panel("glow",-1.66,[(.16,8.29),(.54,8.69),(1.32,9+s*.32),(.77,8.53)],.12,s)
    box("light",0,-1.26,8.35,.38,.56,.78,.08)
    for j in range(3):
        jewel("belly",-.15+.39*j,-2.57+.11*j,7.96-.09*j,.22)


def bobbun():
    loft([("shade",.09,0,.84,3.66,3.02,.77),
          ("base",.78,0,.79,5.36,4.42,1.12),
          ("base",2.47,0,.71,5.09,4.14,1.19),
          ("base",3.81,0,.32,3.71,3.27,.95)],"xy")
    loft([("base",2.48,0,5.28,4.22,3.81,1.08),
          ("base",.89,0,5.36,6.57,4.93,1.36),
          ("base",-.98,0,5.18,7.08,4.95,1.21),
          ("base",-2.45,0,5.11,6.36,4.29,.92)])
    face(-2.49,5.41,1.61,1,1.43)
    for s in SIDES:
        prism("belly",rect(s*.51,4.25,1.34,1.09,.35,s*.08),-2.57,.57,bevel=.09)
        badge("ink",-2.91,[(s*x,z) for x,z in [(0,4.31),(.27,4.11),(.61,4.24),
                                          (.39,3.98),(.22,3.96),(0,4.11)]])
        for j in range(2):
            prism("belly",rect(-.46+.79*j,4.87+.29*j,.89,.52,.19,.46),s*3.43,.46,"yz",.07)
            prism("belly",rect(s*(.36+.39*j),6.91-.19*j,.36,.36,.08,.79),-2.46,.35,bevel=.08)
        prism("base",rect(s*2.17,1.53,2.42,2.98,.82,-s*.31),.31,2.92,bevel=.19)
        prism("belly",rect(s*2.34,.78,1.98,1.61,.47,s*.33),-1.57,1.83,bevel=.17)
        badge("cheek",-2.55,rect(s*2.34,.71,.89,.61,.17,s*.33),.29)
        for j in (-1,0,1):
            badge("base",-2.54,rect(s*(2.17+j*.37),1.16+.13*j-.11*abs(j),.24,.26,.07),.34)
        # Forepaws fold over the fishing float.
        prism("base",rect(2.11*s,2.36,1.39,2.44,.47,-s*.59),-1.65,2.08,bevel=.19)
        prism("belly",rect(s*1.63,2.05,1.16,1.34,.36,-s*.44),-2.89,1.33,bevel=.13)
        for j in (-1,1):
            box("base",1.58*s+.19*j,-3.56,1.87+.09*j*s,.105,.09,.39,angle=-s*.44)
    badge("shade",-2.99,[(-.39,4.63),(.39,4.63),(.27,4.44),(0,4.26),(-.27,4.44)],.37)
    badge("white",-3.03,rect(-.1,4.55,.21,.09))
    # One tall ear and one ear folded forward at the tip.
    for s,tip in [(-1,11.76),(1,10.16)]:
        loft([("shade",6.63,s*1.61,-.21,1.89,1.62,.38),
              ("base",8.24,s*2.04,-.23,2.26,1.64,.46),
              ("base",tip-.63,s*2.63,-.17,2.03,1.51,.45),
              ("base",tip,s*2.61,-.18,1.23,1.12,.36)],"xy")
        panel("shade",-1,[(1.34,7.44),(1.41,8.37),(2.11,tip-.61),(2.79,tip-.45),
                          (3.29,tip-.81),(2.66,8.39),(2.24,7.37)],.29,s)
        panel("cheek",-1.16,[(1.69,7.78),(2.31,tip-.81),(2.91,tip-.89),(2.24,7.79)],.14,s)
    for s in SIDES:
        prism("belly",rect(s*2.13,4.01,1.59,.74,.28),-2.53,.28,bevel=.06)
    prism("base",rect(3.26,9.17,2.44,2.63,.67,.48),-1.23,1.49,bevel=.21)
    panel("belly",-2,[(2.38,8.79),(3.69,9.07),(4.36,8.77),(4.04,8.19),(3.09,7.76)],.19)
    prism("light",rect(-1.93,7.63,2.53,.67,.23,-.29),-.26,2.06)
    pearl(-2.13,-1.52,7.73,1.04,"gold","glow")
    prism("belly",rect(.88,1.83,2.41,2.26,.68),3.03,2.22,bevel=.32)
    # Bobber, brass loop and a weighted keel.
    loft([("light",.29,0,-2.64,1.53,1.39,.41),
          ("belly",.88,0,-2.64,2.61,2.37,.71),
          ("belly",1.48,0,-2.64,2.83,2.51,.79),
          ("light",1.77,0,-2.64,2.86,2.57,.79),
          ("shade",2.51,0,-2.64,2.59,2.39,.72),
          ("shade",2.96,0,-2.64,1.54,1.51,.43)],"xy")
    for s in SIDES:
        for j in range(3):
            a=.53*j+.34
            x=s*1.32*sin(a)
            y=-2.64-1.21*cos(a)
            prism("gold",rect(x,1.62,.16,.16,angle=pi/4),y,.28)
        prism("light",rect(1.77*s,2.57,1.28,.39,.17,-s*.44),-2.81,1.15,bevel=.09)
    plate("light",0,-2.64,3.01,1.13,1.12,.36,.27)
    for s in SIDES:
        box("gold",s*.32,-2.66,3.42,.19,.27,.64,.035)
    box("gold",0,-2.66,3.73,.81,.29,.19,.04)
    plate("light",0,-2.64,.24,.67,.67,.48,.16)
    jewel("white",-.47,-3.92,2.34,.41)
    jewel("white",.08,-3.94,2.12,.18)


def jarnel():
    # A rippling foot supports the long neck and the jar.
    loft([("shade",.08,0,.62,3.93,9.78,1.15),
          ("belly",.46,0,.67,4.54,10.44,1.42),
          ("belly",.94,0,.49,4.66,10.13,1.51),
          ("base",1.56,0,.18,4.12,8.71,1.36),
          ("base",2.29,0,-.38,3.24,6.52,.87)],"xy")
    loft([("base",.31,0,2.67,3.74,3.86,.86),
          ("base",-1.81,0,3.11,5.64,4.56,1.27),
          ("base",-3.71,0,3.18,6.06,4.73,1.14),
          ("base",-4.98,0,3.06,5.76,4.04,.91)])
    face(-5.02,3.31,1.46,2,1.19)
    smile(-5.15,2.63,1.25)
    for s in SIDES:
        # Curved stalks point out past the shoulders of the bottle.
        loft([("shade",4.78,s*1.61,-3.21,1.24,1.1,.32),
              ("base",5.44,s*1.84,-3.16,.86,.89,.22),
              ("base",6.41,s*2.33,-3.11,.62,.63,.17),
              ("shade",6.91,s*2.79,-3.21,.79,.83,.21)],"xy")
        prism("shade",rect(s*2.86,7.11,1.58,1.52,.47),-3.24,1.35,bevel=.18)
        pearl(s*2.86,-3.82,7.13,1.21,"gold","glow")
        for j in range(5):
            y=-2.19+1.43*j
            prism("base",rect(y,1.02+.12*(j%2),1.61,.99,.32,.16),
                  s*(2.12-.16*(j==4)),.57,"yz",.09)
        for j in range(2):
            jewel("belly",s*(.29+.32*j),-5.09,4.37+.21*j,.27)
    # Broad facets frame the coil. A stoppered neck rises above the water line.
    loft([("shade",1.14,0,2.48,3.91,4.62,1.07),
          ("shade",1.99,0,2.48,5.14,6.41,1.34),
          ("light",3.01,0,2.48,5.88,7.06,1.53),
          ("light",5.46,0,2.48,5.88,7.06,1.53),
          ("light",6.91,0,2.48,4.96,5.76,1.41),
          ("light",7.58,0,2.48,3.59,3.64,.91)],"xy")
    for role,z,w,h in [("shade",7.67,3.77,.44),("light",8.02,4.47,.54),
                       ("belly",8.36,4.31,.21),("gold",8.68,3.31,.64),
                       ("belly",9.07,3.58,.29)]:
        plate(role,0,2.48,z,w,w,h,.79)
    for s in SIDES:
        # Concentric glass, water and a continuous square spiral.
        for role,x,w in [("shade",2.72,5.67),("belly",2.97,5.21),("light",3.18,4.86)]:
            prism(role,rect(2.48,4.33,w,w,1.37),s*x,.46,"yz",.08)
        blade("shade",s*3.43,[(.24,1.97),(.24,5.42),(1.42,6.53),(3.46,6.53),
              (4.56,5.46),(4.56,3.49),(3.63,2.54),(1.94,2.54),(1.32,3.22),
              (1.32,4.83),(1.97,5.46),(2.99,5.46),(3.46,4.97),(3.46,3.84),
              (2.79,3.84),(2.79,4.69),(2.06,4.69),(2.06,3.52),(2.33,3.24),
              (3.31,3.24),(3.92,3.86),(3.92,5.16),(3.19,5.86),(1.71,5.86),
              (.91,5.13),(.91,1.85)],.29)
        for y,z,w in [(1.16,5.89,.46),(1.88,6.41,.24),(3.63,2.99,.29)]:
            prism("white",rect(y,z,w,w,angle=.79),s*3.59,.14,"yz")
        # Paired shoots grow from the cork.
        panel("shade",2.41,[(0,9.06),(.46,10.34),(1.46,10.87+s*.39),
                            (2.74,10.93+s*.41),(2.09,9.76),(.71,9.09)],.92,s)
        panel("base",1.96,[(.11,9.18),(.73,10.24),(2.52,10.84+s*.36),
                            (1.84,9.91),(.91,9.37)],.26,s)
        panel("glow",1.79,[(.21,9.19),(.97,9.98),(2.06,10.46+s*.24),(.97,9.69)],.13,s)
    pearl(0,.41,7.98,1.12,"glow","ice")
    for s in SIDES:
        for j in range(3):
            prism("belly",rect(-3.46+.54*j,2.91+.37*(j%2),.38,.41,.11,.55),
                  2.92*s,.37,"yz")
    # A flower nods over the front of the cork.
    for j in range(5):
        a=2*pi*j/5
        prism("belly",rect(.56*sin(a),9.46+.56*cos(a),.79,1.16,.28,-a),1.24,.64,bevel=.11)
    pearl(0,.93,9.46,.94,"gold","gold")


def scullby():
    # Backstroke pose. The rudder kicks off to one side.
    loft([("shade",7.51,3.14,1.64,1.48,.86,.32),
          ("base",6.69,2.47,1.05,2.29,1.42,.42),
          ("shade",5.31,1.17,.71,2.89,1.36,.48),
          ("shade",3.41,0,.94,3.27,1.67,.63)])
    loft([("shade",4.74,0,1.83,3.39,2.47,.94),
          ("base",3.64,0,1.91,5.17,3.44,1.13),
          ("base",1.46,0,1.99,5.89,3.97,1.31),
          ("base",-.83,0,2.11,5.46,4.02,1.16),
          ("base",-2.74,0,2.29,4.37,3.64,1.01)])
    loft([("belly",2.88,0,3.16,3.92,1.53,.52),
          ("belly",.96,0,3.51,4.28,1.34,.41),
          ("belly",-1.97,0,3.49,3.53,1.16,.39)])
    loft([("base",-.62,0,3.6,5.63,4.13,1.42),
          ("base",-2.11,0,3.66,7.34,5.38,1.49),
          ("base",-3.64,0,3.51,7.54,5.25,1.23),
          ("base",-4.89,0,3.35,6.72,4.69,1.06)])
    face(-4.94,3.87,1.76,0,1.48)
    smile(-5.36,2.34,1.41)
    for s in SIDES:
        x=s*3.22
        prism("shade",rect(x,5.63,2.06,2.14,.63,-s*.19),-2.53,1.46,bevel=.23)
        prism("base",rect(x,5.68,1.73,1.69,.54),-3.13,.59)
        badge("cheek",-3.51,rect(x,5.64,1.07,1.02,.31))
        prism("belly",rect(s*.69,2.89,1.68,1.17,.46,s*.16),-5.12,.89,bevel=.16)
        for j in range(3):
            box("shade",s*(.81+.31*j),-5.57,2.93+.17*(j%2),.16,.18,.16,angle=.76)
        for j in range(2):
            panel("belly",-4.89,[(2.71,2.39+j*.37),(4.47,2.13+j*.94),
                                  (4.19,1.94+j*.91),(2.61,2.21+j*.37)],.28,s)
        # Tall flippers with three pale toe caps.
        z=3.23+s*.46
        prism("shade",rect(s*1.91,z,2.28,4.14,.72,-s*.34),4.02,1.71,bevel=.26)
        prism("base",rect(s*1.98,z+.36,1.98,3.46,.63,-s*.34),3.66,1.42,bevel=.21)
        for j in (-1,0,1):
            prism("belly",rect(s*(2.56+j*.58),z+1.86-.19*j-.19*abs(j),
                  .69,1.43,.23,-s*(.26+j*.15)),3.74,1.39,bevel=.11)
        badge("cheek",2.87,rect(s*2.24,z+.74,1.21,1.07,.32,-s*.28),.35)
        # Forearms cradle the shell.
        prism("base",rect(2.81*s,3.05,1.61,3.51,.51,s*.49),.76,1.76,bevel=.23)
        prism("belly",rect(2.13*s,4.31,1.52,1.69,.47,s*.48),.61,1.69,bevel=.22)
        for j in range(2):
            jewel("light",s*(2.79-.17*j),-.17,3.47-.54*j,.44-.07*j)
    prism("ink",rect(0,3.35,.97,.64,.24),-5.56,.47,bevel=.07)
    badge("white",-5.84,rect(-.18,3.45,.29,.11))
    for s in SIDES:
        for j in range(2):
            prism("belly",rect(-3.23+j*.69,3.27+.24*j,.63,.49,.19,.36),
                  s*3.69,.39,"yz")
        jewel("belly",.41*s,-4.99,5.19,.37)
    # Paired scallop valves. Each ridge radiates from the hinge.
    for j in range(-3,4):
        a=.35*j
        length=4.77-abs(j)*.26
        x=sin(a)*length/2
        z=3.72+cos(a)*length/2
        prism("shade",rect(x,z,1.31,length,.39,-a),2.34,.79)
        prism("light",rect(x,z,1.07,length-.23,.37,-a),1.94,.44,bevel=.11)
        prism("ice",rect(x*1.33,z+(z-3.72)*.33,.23,length*.41,.08,-a),1.71,.18)
        plate("light",x,1.83-cos(a)*length*.42,4.17,.98,length*.76,.43,.31,a)
    pearl(.59,.72,5.93,3.05,"glow","gold")



def wicksy():
    # The top wings sweep back from the head. Shorter hindwings hang below.
    for s in SIDES:
        for root,tip,center,depth in [
            ([(1.57,5.09),(2.86,7.97),(5.41,9.62),(8.21,9.91),(8.04,7.19),
              (7.13,6.54),(6.89,5.41),(4.42,4.59)],(6.26,8.06),(5.29,7.24),1.07),
            ([(1.24,4.96),(4.43,5.51),(6.98,4.42),(6.71,2.69),(5.51,2.31),
              (5.22,.77),(3.89,1.36),(2.26,3.13)],(4.94,3.39),(4.39,3.51),.62)]:
            cx,cz=center
            def wing(role,k,y,d):
                outline=[(s*(cx+k*(x-cx)),cz+k*(z-cz)) for x,z in root]
                prism(role,outline,y+depth,d,bevel=.08)
            wing("light",1,0,1.03)
            wing("shade",.89,-.43,.62)
            wing("base",.76,-.76,.24)
            x,z=tip
            for role,w,y in [("belly",1.57,.96),("light",1.12,1.09),("glow",.62,1.21)]:
                prism(role,rect(s*x,z,w,w,.16*w,.79),depth-y,.21)
            for j in (-1,1):
                jewel("gold",s*(x-.89+j*.34),depth-1.05,z+j*.69,.27)
        for j in range(3):
            x=4.42+j*1.36
            z=(8.51,9.19,9.35)[j]
            jewel("ice",s*x,.12,z,.39-.05*j)
        panel("gold",.04,[(2.36,5.19),(4.37,6.93),(5.61,7.31),(4.83,6.51),
                         (6.51,6.14),(5.14,5.93),(4.34,6.09)],.24,s)
        panel("gold",-.32,[(2.11,4.61),(3.49,4.38),(4.04,3.83),(3.71,3.01)],.29,s)
    loft([("light",.81,0,.24,1.14,1.34,.41),
          ("shade",1.79,0,.51,2.51,2.38,.74),
          ("base",2.41,0,.48,3.04,2.94,.81),
          ("light",2.83,0,.46,3.29,3.11,.84),
          ("base",4.31,0,.31,3.71,3.58,.91),
          ("belly",5.39,0,.18,3.31,3.11,.84)],"xy")
    loft([("shade",.69,0,6.31,4.18,3.43,.91),
          ("base",-.64,0,6.24,6.32,4.87,1.23),
          ("base",-2.21,0,6.11,6.91,4.74,1.27),
          ("belly",-3.64,0,5.94,6.12,4.11,.91)])
    face(-3.68,6.22,1.53,2,1.24)
    smile(-3.79,5.61,1.19)
    for s in SIDES:
        # Feather combs and velvet ruff.
        panel("light",-1.63,[(.71,8.31),(1.43,9.87),(3.14,11.11),
                               (3.51,11.03),(1.96,9.51),(1.29,8.01)],.71,s)
        for j in range(3):
            x,z=1.49+j*.47,9.38+j*.46
            prism("shade",rect(x*s,z+.51,.53,1.63-.19*j,.17,s*.36),-1.63,.56)
            prism("gold",rect(x*s,z+.53,.29,1.28-.19*j,.12,s*.36),-1.99,.23)
        pearl(s*3.31,-1.63,11.09,1.04,"glow","ice")
        for j in range(3):
            prism("belly",rect(s*(.51+.89*j),3.78+.21*j,1.51,1.67,.43,.41*s),
                  -1.91+.41*j,2.46,bevel=.14)
        prism("shade",rect(1.87*s,2.87,1.11,2.16,.42,-.69*s),-1.93,1.37,bevel=.17)
        prism("belly",rect(s*1.53,2.61,1.09,1.29,.36,-s*.61),-2.81,1.31,bevel=.14)
        jewel("gold",.57*s,-3.76,7.43,.29)
    jewel("light",0,-3.73,7.74,.81)
    jewel("glow",0,-3.84,7.74,.51)
    for s in SIDES:
        for j in range(3):
            prism("base",rect(-1.86+.63*j,5.74+.26*j,1.04,1.41,.26,-.27),
                  s*(3.32-.09*j),.39,"yz")
            prism("belly",rect(-1.86+.63*j,5.74+.26*j,.43,.61,.14,-.27),
                  s*(3.51-.09*j),.21,"yz")
    # Amber lamp with corner posts, a tiered roof and a dangling lozenge.
    for role,z,w,h in [("light",.67,2.34,.32),("gold",.91,2.16,.26),
                       ("ice",1.66,1.99,1.37),("light",2.43,2.54,.39),
                       ("gold",2.71,1.94,.24),("shade",2.97,1.41,.38)]:
        plate(role,0,-2.82,z,w,w,h,.29)
    for s in SIDES:
        for t in SIDES:
            box("light",s*.81,-2.82+t*.81,1.66,.32,.33,1.67,.06)
        box("gold",s*.47,-2.82,3.39,.19,.23,.71)
    box("gold",0,-2.82,3.72,1.11,.23,.17)
    prism("gold",rect(0,.26,.72,.72,angle=pi/4),-2.82,.66,bevel=.11)
    jewel("gold",0,-3.91,1.64,.81)
    jewel("white",0,-3.99,1.64,.42)


def tinglet():
    # A single rising curl trails behind the floating chest.
    loft([("shade",7.41,4.61,4.37,1.36,1.91,.52),
          ("base",6.06,3.33,2.63,2.76,2.68,.87),
          ("base",4.13,1.71,1.61,3.56,2.81,.97),
          ("base",1.81,.39,1.97,4.42,3.61,1.16),
          ("base",-.43,0,2.46,5.19,4.18,1.16),
          ("belly",-2.33,0,2.86,4.24,3.67,1.13)])
    for y,x,z,a in [(3.71,1.43,1.64,.13),(5.12,2.57,2.11,-.23)]:
        prism("light",rect(x,z,3.57,3.12,.97,a),y,.69,shift=(-.57,-.21))
    # An asymmetrical brush of cold flame wraps around the tail tip.
    for role,y,d,points in [
        ("shade",6.94,1.94,[(3.21,2.94),(5.62,3.64),(6.92,5.41),(7.03,7.46),
                             (6.33,6.69),(6.54,8.31),(5.79,10.14),(5.06,8.07),
                             (3.73,7.43),(3.89,6.09),(2.86,6.63),(2.54,4.76)]),
        ("light",6.31,1.34,[(3.56,3.31),(5.83,4.26),(6.72,6.68),(5.87,6.27),
                              (6.19,8.11),(5.74,9.83),(5.24,7.77),(4.16,7.06),
                              (4.49,5.41),(3.11,6.11),(3.06,4.89)]),
        ("glow",5.62,.61,[(3.69,3.69),(5.57,4.51),(6.07,5.86),(5.31,5.54),
                            (5.74,8.29),(4.61,6.86),(4.89,4.91),(3.43,5.21)]),
        ("ice",5.26,.28,[(4.14,3.91),(5.23,4.84),(4.24,4.63)])]:
        prism(role,points,y,d)
    for x,z,w in [(3.61,8.71,.73),(7.29,8.53,.58),(7.74,6.93,.36)]:
        prism("light",rect(x,z,w,1.63*w,.24*w,-.41),6.73,w,bevel=.08)
        jewel("ice",x,6.68-w/2,z,.54*w)
    loft([("shade",1.71,0,6.04,5.92,4.46,1.21),
          ("base",.12,0,6.23,7.73,5.64,1.33),
          ("base",-2.21,0,6.18,7.94,5.46,1.29),
          ("base",-3.59,0,6.01,6.91,4.86,1.13)])
    face(-3.64,6.31,1.89,3,1.47)
    for s in SIDES:
        # Tall ear tufts around a luminous inner triangle.
        for role,y,d,pts in [
            ("shade",-1.29,2.59,[(.59,8.14),(3.86,11.74),(4.07,7.86),(3.49,6.59)]),
            ("base",-2.27,1.31,[(.79,8.24),(3.72,11.49),(3.93,7.84),(3.34,7.01)]),
            ("light",-2.89,.53,[(1.51,8.43),(3.51,10.81),(3.47,7.71)]),
            ("glow",-3.17,.21,[(2.36,8.63),(3.22,9.98),(3.11,8.41)])]:
            panel(role,y,pts,d,s)
        for j in range(2):
            z=4.66+j*.89
            panel("base",-2.43,[(2.79,z+.66),(4.83-j*.26,z+1.17),
                                   (4.17,z+.13),(3.01,z-.39)],1.56,s)
            panel("belly",-3.11,[(2.79,z+.44),(4.57-j*.26,z+.94),
                                   (3.84,z+.21),(3.01,z-.13)],.41,s)
            box("ice",s*(3.64+.17*j),-3.74,4.69+.59*j,1.77,.21,.13,angle=s*(.46*j-.14))
        prism("belly",rect(.53*s,5.19,1.37,1.13,.39),-3.76,.71,bevel=.12)
        badge("ink",-4.19,[(s*x,z) for x,z in [(0,5.21),(.34,4.97),(.71,5.13),
                                      (.51,4.86),(.27,4.81),(0,5.02)]])
        for j in range(2):
            prism("shade",rect(-1.44,8.91+j*.83,2.89,.51,.18,-.12),
                  s*3.87,.54,"yz",.09)
            prism("gold",rect(-1.44,8.91+j*.83,2.97,.29,.11,-.12),
                  s*3.93,.58,"yz",.08)
        # Little forefeet trail below a layered collar.
        prism("base",rect(2.23*s,2.11,1.68,3.14,.61,s*.39),-1.66,1.89,bevel=.19)
        prism("light",rect(2.56*s,1.39,1.89,.59,.17,s*.39),-1.89,2.02,bevel=.11)
        prism("belly",rect(2.73*s,.93,1.96,1.61,.52,s*.29),-2.23,2.28,bevel=.18)
        for j in (-1,0,1):
            prism("belly",rect(s*(2.76+j*.54),.59+.16*j,.59,.94,.23,s*.26),
                  -3.26,.71,bevel=.11)
        for j in range(2):
            prism("light",rect(-1.51+j*1.11,6.38+.37*j,.81,1.24,.21,-.33),
                  s*3.91,.31,"yz")
        jewel("ice",s*.81,-3.77,7.77,.31)
        for j in range(3):
            prism("light",rect(-.36+j*.84,2.91-.36*j,.69,1.27,.23,-.51),
                  s*(2.46-.12*j),.56,"yz",.09)
            prism("glow",rect(-.36+j*.84,2.91-.36*j,.38,.71,.13,-.51),
                  s*(2.69-.12*j),.24,"yz")
    badge("shade",-4.25,[(-.44,5.53),(.44,5.53),(0,5.11)],.37)
    badge("cheek",-4.31,[(-.31,5.49),(.31,5.49),(0,5.23)])
    jewel("shade",0,-3.69,7.92,1.14)
    jewel("glow",0,-3.79,7.92,.78)
    jewel("white",0,-3.88,7.93,.34)
    for s in SIDES:
        for j in range(2):
            prism("shade",rect(-1.21+.96*j,2.96-.24*j,.83,1.11,.26,-.54),
                  s*(2.67-.23*j),.26,"yz")
    for role,z,w,h in [("light",3.19,5.69,.71),("shade",3.63,6.02,.53),("gold",3.29,5.79,.19)]:
        plate(role,0,-.67,z,w,5.42,h,1.21)
    prism("shade",rect(0,3.16,1.21,1.24,.34),-3.38,.79,bevel=.11)
    pearl(0,-3.81,3.22,.91,"glow","ice")
    loft([("gold",.62,0,-3.38,1.39,1.24,.41),
          ("gold",1.11,0,-3.38,2.19,1.84,.56),
          ("gold",2.26,0,-3.38,2.08,1.81,.51),
          ("gold",2.84,0,-3.38,1.16,1.11,.37)],"xy")
    plate("shade",0,-3.38,1.89,2.29,1.99,.19,.57)
    badge("ink",-4.41,rect(0,1.41,.54,.54,.17),.31)
    box("ink",0,-4.21,.96,.18,.52,.71)
    jewel("white",-.43,-4.32,2.29,.34)


def scoopbill():
    loft([("shade",6.21,0,3.98,1.86,1.44,.48),
          ("base",4.71,0,2.86,4.27,3.46,1.14),
          ("base",2.47,0,2.49,6.44,4.68,1.37),
          ("belly",.11,0,2.59,6.72,4.77,1.36),
          ("belly",-2.48,0,3.13,5.44,4.46,1.27)])
    loft([("belly",1.72,0,5.94,5.37,4.52,1.31),
          ("base",.13,0,6.13,7.56,5.84,1.51),
          ("base",-2.65,0,6.06,7.91,5.78,1.43),
          ("belly",-4.19,0,5.92,7.16,5.14,1.09)])
    face(-4.23,6.41,1.91,0,1.52)
    # The bottom of the pouch sags well behind the hooked tip.
    loft([("gold",-3.39,0,3.04,3.24,2.36,.69),
          ("gold",-4.86,0,2.49,4.41,3.56,1.02),
          ("gold",-6.43,0,2.37,4.23,3.69,1.16),
          ("gold",-7.89,0,2.84,3.48,2.71,.88),
          ("gold",-8.91,0,3.63,2.51,1.14,.41)])
    loft([("shade",-3.87,0,4.19,3.29,.58,.21),
          ("shade",-5.43,0,4.12,4.62,.56,.19),
          ("shade",-7.34,0,4.11,4.16,.49,.17),
          ("shade",-9.06,0,4.11,2.67,.42,.14)])
    loft([("ink",-4.01,0,4.53,2.91,.51,.19),
          ("ink",-5.61,0,4.46,3.76,.51,.19),
          ("ink",-8.94,0,4.32,2.51,.29,.09)])
    loft([("shade",-4.06,0,5.02,2.26,1.32,.42),
          ("shade",-5.36,0,4.92,3.79,.81,.29),
          ("shade",-7.84,0,4.71,3.32,.59,.19),
          ("shade",-9.03,0,4.58,2.71,.63,.21),
          ("shade",-9.48,0,4.28,1.34,.54,.19)])
    blade("glow",0,[(-4.14,5.36),(-4.21,5.74),(-7.86,5.13),(-9.22,4.91),
                    (-9.69,4.31),(-9.48,3.87),(-9.13,4.41)],.61)
    for s in SIDES:
        plate("ink",s*.71,-5.57,5.32,.26,.67,.13,.11,-.26*s)
        blade("glow",s*2.07,[(-4.41,4.03),(-7.29,3.94),(-6.34,3.39),
                              (-5.64,3.51),(-5.21,3.08)],.32)
        for j in range(2):
            prism("ice",rect(-6.21+.79*j,2.39-.38*j,.43-.11*j,.43-.11*j,angle=.79),
                  s*2.16,.19,"yz")
            prism("belly",rect(-2.24+.88*j,5.89+.41*j,1.14,.66,.23,.41),
                  s*3.84,.49,"yz",.09)
        jewel("base",s*.46,-4.31,7.94,.46)
        # A webbed foot kicks back while the other scoops forward.
        y=1.13+1.19*s
        plate("shade",s*2.11,y,.71,1.68,2.34,1.08,.53,-s*.36,.16)
        for j in (-1,0,1):
            plate("shade",s*(2.34+.69*j),y-1.42+.25*abs(j),.39,
                  .94,2.44,.63,.36,s*(.19+.34*j),.12)
        # Stepped flight feathers rise on the near wing.
        for j in range(3):
            x=3.12+.31*j
            z=1.34+.81*j
            y=4.28+.63*j
            tip=z+1.31+.74*s+.43*j
            prism("light",[(.12,z+.51),(1.46,z-.49),(y-.84,tip-1.16),
                  (y+.72,tip),(y+.89,tip+1.16),(y-1.34,tip+.24),(1.21,z+1.07)],
                  s*x,1.31,"yz",.13)
            prism("belly",[(.08,z+.56),(1.31,z-.31),(y-.99,tip-.92),
                  (y+.69,tip+.91),(y-1.61,tip+.14),(1.34,z+.97)],
                  s*(x+.54),.61,"yz",.11)
            prism("gold",rect(y-.99,tip-.31,.78,.26,.11,.55),s*(x+.86),.17,"yz")
        prism("base",rect(.91,3.12,3.33,2.93,.91,.36),s*3.74,1.51,"yz",.23)
        for j in range(2):
            plate("belly",s*(.74+.57*j),5.18-.44*j,4.31-.27*j,
                  1.32,3.49-.41*j,.91,.41,-s*.33,.13)
        # Wind-combed crest with a luminous central vane.
        for j in range(2):
            x=s*(.67+1.31*j)
            z=8.66-.41*j
            y=3.87-1.09*j
            prism("light" if j==0 else "base",[(-3.29,z-.51),(-2.03,z+1.24),
                  (.56,z+2.11),(y,z+3.83-1.24*j),(y-.71,z+1.34-.66*j),
                  (.81,z-.31)],x,1.57,"yz",.17)
            blade("ice" if j==0 else "belly",x+s*.79,
                  [(-2.21,z+.39),(.44,z+1.61),(y-.44,z+3.21-1.19*j),
                   (.39,z+1.01)],.21)
            blade("gold",x+s*.87,[(-1.59,z+.53),(.39,z+1.48),(1.36,z+1.71),
                                 (.39,z+1.23)],.14)
    for s in SIDES:
        # Stamped coins nest against the wing and in the corner of the bill.
        for x,y,z,w in [(4.49,.74,3.24,2.14),(2.02,-5.51,4.61,1.09)]:
            for role,k,offset,d in [("shade",1,0,.44),("gold",.91,.21,.29),
                                    ("light",.66,.36,.11),("gold",.39,.42,.11)]:
                a=w*k
                prism(role,rect(y,z,a,a,0 if k==.39 else .29*a,pi/4 if k==.39 else 0),
                      s*(x+offset),d,"yz")
            prism("white",rect(y-.26*w,z+.28*w,.17*w,.17*w,angle=.78),
                  s*(x+.39),.13,"yz")
        for j in range(3):
            prism("glow",rect(1.97+.49*j,3.79+.39*j+.27*s,.49,1.04,.14,-.49),
                  s*4.58,.29,"yz")
            prism("ice",rect(1.97+.49*j,3.79+.39*j+.27*s,.21,.67,.09,-.49),
                  s*4.74,.14,"yz")
    pearl(0,-3.24,8.83,1.21,"gold","ice")


def r2_ski(s,rear):
    x=s*(7.53 if rear else 4.86)
    y=5.13 if rear else -3.39
    lift=1.14 if not rear and s<0 else 0
    # The ski bends up at the toe. Pitch the whole binding on the leading foot.
    first={key:len(v) for key,(v,f) in parts.items()}
    loft([("shade",2.83,0,.48,1.34,.41,.13),
          ("shade",2.41,0,.39,2.06,.71,.21),
          ("shade",-1.79,0,.39,2.19,.72,.23),
          ("shade",-2.68,0,.76,1.97,.66,.19),
          ("shade",-3.14,0,1.51,1.36,.46,.13)])
    loft([("ice",2.58,0,.69,1.79,.29,.11),
          ("ice",-1.82,0,.69,2.07,.34,.13),
          ("ice",-2.59,0,1.08,1.84,.33,.11),
          ("ice",-3.19,0,1.72,1.34,.31,.13)])
    plate("base",0,.24,.91,1.92,4.33,.34,.44)
    prism("belly",rect(0,1.34,1.69,1.37,.42),.19,2.29,bevel=.18)
    plate("light",0,.18,1.76,1.84,1.66,.64,.36,bevel=.12)
    plate("gold",0,.18,2.04,1.64,1.46,.19,.29)
    for j in range(2):
        blade("glow",0,[(-3.26+.41*j,1.68-.43*j),(-3.21+.41*j,1.94-.43*j),
                         (-2.87+.41*j,1.61-.43*j),(-2.91+.41*j,1.39-.43*j)],1.53)
    a=s*(-.28 if rear else .31)
    b=-.23*lift
    for key,(verts,faces) in parts.items():
        for i in range(first[key],len(verts)):
            u,v,w=verts[i]
            v,w=v*cos(b)-w*sin(b),w*cos(b)+v*sin(b)
            verts[i]=(x+u*cos(a)-v*sin(a),y+v*cos(a)+u*sin(a),w+lift)
    # A bent knee and a bright pivot join the strut to the thorax.
    knee=y+(.02 if rear else .83)
    z=4.46+lift*.66
    loft([("shade",1.86+lift,x,y+.21,1.08,1.11,.33),
          ("shade",z,x*.86,knee,1.39,1.49,.43)],"xy")
    loft([("shade",knee if rear else -.39,x*.86 if rear else s*2.04,z-.24,1.36,1.38,.41),
          ("shade",2.04 if rear else knee,s*2.19 if rear else x*.86,3.68 if rear else z,1.31,1.31,.39)])
    prism("base",rect(x*.86,z,1.91,1.83,.56,-.26*s),knee,1.78,bevel=.18)
    jewel("glow",x*.86,knee-.96,z,.91)
    jewel("white",x*.86,knee-1.03,z,.46)


def spinstride():
    loft([("shade",5.67,0,4.69,1.74,1.46,.51),
          ("base",4.26,0,4.31,4.21,3.41,.96),
          ("base",2.61,0,4.08,5.21,4.06,1.28),
          ("shade",.29,0,4.12,5.38,4.24,1.13),
          ("belly",-1.73,0,4.41,4.49,3.67,1.13)])
    for y,w,h,z in [(2.88,5.31,4.14,4.11),(4.14,4.62,3.67,4.34)]:
        prism("shade",rect(0,z,w,h,1.14),y,.54)
        prism("ice",rect(0,z,w+.08,h+.08,1.15),y,.22)
    for s in SIDES:
        for rear in (False,True):
            r2_ski(s,rear)
    loft([("shade",.61,0,5.69,5.11,4.08,1.21),
          ("base",-.66,0,5.71,7.34,5.11,1.43),
          ("base",-2.93,0,5.53,7.38,5.19,1.36),
          ("base",-4.16,0,5.39,6.64,4.63,1.03)])
    face(-4.21,5.57,1.71,1,1.41)
    smile(-4.39,4.64,1.38)
    for s in SIDES:
        for j in range(2):
            prism("belly",rect(-2.43+.89*j,5.56+.41*j,.49,1.39,.16,-.51),
                  s*3.62,.34,"yz")
        panel("shade",-2.16,[(1.39,7.56),(2.14,8.91),(3.38,9.41-s*.24),
                              (3.47,8.93-s*.24),(2.51,8.54),(1.98,7.43)],.61,s)
        pearl(3.46*s,-2.16,9.21-s*.24,1.17,"glow","ice")
        jewel("belly",.48*s,-4.29,7.03,.31)
        for j in range(2):
            plate("belly",s*(.61+.68*j),-1.99,8.09,.39,2.39-.56*j,.36,.14,.17*s)
    # A gold stud on the brow lines up with the pinwheel hub.
    jewel("shade",0,-4.23,7.33,.91)
    jewel("gold",0,-4.31,7.33,.62)
    for role,z,w,h in [("shade",6.24,2.12,.68),("light",6.67,1.58,.49),
                       ("gold",7.02,1.11,.34),("shade",10.22,.59,6.36)]:
        plate(role,0,1.76,z,w,w,h,w*.24)
    prism("shade",rect(0,13.16,1.34,1.34,.41),1.24,1.74,bevel=.11)
    for j in range(4):
        a=j*pi/2+.19
        for role,y,d,pts in [
            ("light",.61,.66,[(-.31,.39),(-1.66,2.19),(-1.41,3.49),
                               (1.39,3.49),(.71,1.18),(.19,.06)]),
            ("glow",.26,.23,[(-1.61,2.18),(-1.39,3.51),(1.39,3.51),
                               (1.27,3.14),(-1.09,3.14)]),
            ("belly",.12,.26,[(-.27,.39),(-1.64,2.21),(-1.38,3.49),
                                (-.36,1.79),(.64,.73)]),
            ("gold",-.04,.13,[(-.31,.52),(-1.46,2.19),(-.39,1.31),(.39,.47)])]:
            prism(role,[(u*cos(a)-v*sin(a),13.16+u*sin(a)+v*cos(a)) for u,v in pts],
                  y,d,bevel=.045)
        jewel("white",.59*cos(a)-2.76*sin(a),.19,13.16+.59*sin(a)+2.76*cos(a),.42)
        panel("glow",.97,[(u*cos(a)-v*sin(a),13.16+u*sin(a)+v*cos(a)) for u,v in
                         [(-1.31,3.29),(.96,3.29),(.73,2.79),(-.79,2.79)]],.21)
    prism("gold",rect(0,13.16,1.61,1.61,.46),2.03,.41)
    prism("glow",rect(0,13.16,.84,.84,angle=.79),2.29,.21)
    prism("shade",rect(0,13.16,2.19,2.19,.61),.01,.81,bevel=.13)
    pearl(0,-.38,13.16,1.78,"gold","glow")


def r2_horn(s):
    # One continuous tapering coil. Leave a purple channel between turns.
    x,z=5.31,7.03
    prism("light",rect(s*x,z,5.22,5.23,1.47),-.34,2.81,bevel=.29)
    for role,y,d,k in [("shade",-.51,3.39,1),("gold",-2.21,.54,.84),
                       ("base",-2.49,.37,.58)]:
        outer,inner=[],[]
        for j in range(19):
            a=pi*(.91-j/6)+.04*(k-1)
            r=3.48-.156*j
            w=k*(1.07-.038*j)
            outer.append((s*(x+(r+w)*cos(a)),z+(r+w)*sin(a)))
            inner.append((s*(x+(r-w)*cos(a)),z+(r-w)*sin(a)))
        prism(role,outer+inner[::-1],y,d,bevel=.09 if role=='shade' else 0)
        if role=="shade":
            edge=outer[1:13]
            rim=[(s*x+(u-s*x)*1.03,z+(v-z)*1.03) for u,v in edge]
            inner_edge=[(s*x+(u-s*x)*.96,z+(v-z)*.96) for u,v in edge]
            prism("gold",rim+inner_edge[::-1],-.46,.46)
    prism("gold",rect(s*x,z,1.81,1.81,.36,.79),1.16,.59)
    prism("glow",rect(s*x,z,.92,.92,angle=.79),1.51,.28)
    for j in range(2,14):
        a=pi*(.91-j/6)
        r=3.48-.156*j
        u,v=s*(x+r*cos(a)),z+r*sin(a)
        if j%3==0:
            prism("light",rect(u,v,1.69-.047*j,.53,.13,s*a),-2.69,.36)
            prism("glow",rect(u,v,1.31-.047*j,.27,angle=s*a),-2.91,.18)
        else:
            prism("shade",rect(u,v,1.19-.049*j,.19,angle=s*a),-2.71,.21)
    pearl(s*x,-2.47,z,1.49,"glow","ice")


def sundial_ram():
    loft([("shade",5.43,0,3.99,2.64,2.36,.69),
          ("base",4.13,0,3.64,5.46,4.61,1.37),
          ("belly",1.38,0,3.56,6.61,5.42,1.61),
          ("base",-1.83,0,3.54,5.62,4.29,1.23)])
    prism("belly",rect(.83,5.17,2.32,2.29,.74,-.37),5.16,2.06,bevel=.26)
    for s in SIDES:
        r2_horn(s)
        # Floppy ears hang below the dials.
        panel("base",-1.51,[(2.51,5.08),(4.09,5.01),(5.63,3.87),(5.91,2.64),
                             (4.69,2.71),(3.36,3.67)],1.51,s)
        panel("cheek",-2.26,[(3.31,4.46),(4.31,4.28),(5.43,3.03),(4.74,3.21)],.23,s)
        for rear in (True,False):
            lifted=not rear and s>0
            x=s*(2.09 if rear else (2.76 if lifted else 1.88))
            y=3.16 if rear else (-4.81 if lifted else -2.06)
            z=1.51 if lifted else 0
            loft([("shade",z+.06,x,y,1.74,1.86,.47),
                  ("shade",z+.86,x,y,1.91,2.01,.54),
                  ("base",z+1.61,x,y+.19,1.79,1.79,.51),
                  ("belly",3.39,x,y+(2.21 if lifted else .31),2.31,2.36,.73)],"xy")
            plate("light",x,y+.09,z+1.23,2.16,2.19,.63,.58)
            plate("gold",x,y+.09,z+1.04,2.21,2.22,.18,.61)
            badge("ink",y-1.04,[(x-.11,z+.04),(x+.11,z+.04),(x,z+.61)],.29)
        for j in range(3):
            prism("belly",rect(.09+1.54*j,3.61+.56*(j%2),2.41,2.46,.73,.31),
                  s*2.81,1.54,"yz")
    # Bell-shaped cape with a radiant clasp.
    loft([("light",2.14,0,-1.21,6.81,5.61,1.48),
          ("light",2.62,0,-1.21,7.21,5.96,1.57),
          ("light",3.79,0,-1.21,5.83,4.83,1.31)],"xy")
    plate("gold",0,-1.21,2.44,7.29,6.09,.24,1.62)
    prism("gold",rect(0,2.38,1.58,1.58,.27,pi/4),-4.09,.57,bevel=.09)
    pearl(0,-4.36,2.38,1.34,"glow","ice")
    loft([("base",1.21,0,6.76,5.32,4.64,1.13),
          ("base",-.97,0,6.51,7.94,6.01,1.46),
          ("base",-2.89,0,6.23,8.17,5.97,1.43),
          ("base",-4.19,0,6.08,7.26,5.41,1.07)])
    face(-4.24,6.35,1.85,3,1.47)
    for s in SIDES:
        prism("belly",rect(s*.64,4.97,1.67,1.49,.49,.16*s),-4.44,1.21,bevel=.16)
        badge("ink",-5.11,[(s*x,z) for x,z in [(0,5.01),(.34,4.69),(.81,4.87),
                                     (.61,4.55),(.29,4.49),(0,4.76)]])
        for j in range(2):
            x=.92+1.69*j
            z=9.17-.59*j
            prism("belly",rect(s*x,z,2.89,2.43,.76,-s*.19),-2.42,3.73,bevel=.24)
            prism("belly",rect(s*x,z,2.26,1.94,.61,-s*.29),-4.16,.71,bevel=.16)
            jewel("gold",s*x,-4.59,z+.04,.61)
    badge("shade",-5.19,[(-.53,5.34),(-.34,5.51),(.34,5.51),(.53,5.34),(0,4.89)],.41)
    badge("white",-5.24,rect(-.14,5.36,.21,.11))
    # A short gnomon sits on the fleece, aligned with the bridge of the nose.
    for role,z,w,h in [("light",10.21,3.31,.51),("gold",10.59,3.64,.27),
                       ("light",10.84,2.67,.36)]:
        plate(role,0,-2.31,z,w,w,h,w*.23)
    prism("gold",[(-1.06,10.93),(0,13.57),(1.06,10.93)],-2.36,1.56,bevel=.16)
    panel("ice",-3.14,[(-.43,11.19),(0,12.97),(.43,11.19)],.13)
    jewel("light",0,-4.53,8.69,1.44)
    jewel("glow",0,-4.61,8.69,.94)
    jewel("white",0,-4.69,8.69,.41)


def r2_shell(s):
    # Each cover bows out from its hinge, with a gold welt around the open edge.
    first={key:len(v) for key,(v,f) in parts.items()}
    outline=[(1.47,5.03),(2.26,8.14),(4.44,10.83),(6.81,11.91),
             (7.91,10.74),(8.14,7.84),(7.17,5.39),(5.32,4.26),(3.27,4.11)]
    for role,y,d,k in [("shade",2.44,2.54,1),("gold",1.21,.56,.96),
                       ("shade",.93,.41,.88),("base",.64,.61,.79)]:
        profile=[(s*(5.11+(x-5.11)*k),7.81+(z-7.81)*k) for x,z in outline]
        prism(role,profile,y,d,bevel=.14,shift=(-.43*s,-.29))
    # Constellations on the outer velvet and a luminous flash on the lining.
    for x,z,w in [(5.71,9.22,2.31),(6.51,6.94,1.29),(4.37,7.11,1.06)]:
        for role,y,k in [("shade",.31,1),("glow",.13,.71)]:
            prism(role,rect(s*x,z,k*w,k*w,k*w*.31,.41),y,.34)
        star=[(s*(x+w*u),z+w*v) for u,v in
              [(0,.31),(.08,.09),(.27,0),(.08,-.08),(0,-.31),(-.08,-.08),(-.27,0),(-.08,.09)]]
        badge("ice",-.09,star,.17)
    panel("light",3.73,[(2.34,5.39),(3.04,8.14),(5.21,10.53),(6.71,11.18),
                        (5.49,8.73),(4.26,5.79)],.41,s)
    panel("glow",3.97,[(2.89,5.84),(3.63,8.04),(6.04,10.46),(4.11,6.34)],.19,s)
    for x,z,w in [(6.31,7.69,1.52),(5.57,6.09,.79)]:
        prism("gold",rect(s*x,z,w,w,.21*w,.79),3.76,.54)
        prism("glow",rect(s*x,z,w*.57,w*.57,angle=.79),4.04,.24)
    for key,(verts,faces) in parts.items():
        for i in range(first[key],len(verts)):
            x,y,z=verts[i]
            verts[i]=(x,y+.39*(z-7.11)+.19*(abs(x)-5),z)


def velvet_diver():
    loft([("shade",6.39,0,4.94,2.46,2.04,.61),
          ("base",4.74,0,4.51,5.37,4.11,1.22),
          ("shade",2.31,0,4.48,6.23,5.21,1.51),
          ("shade",.04,0,4.71,6.54,5.19,1.33),
          ("belly",-2.19,0,4.91,5.91,4.16,1.21)])
    for s in SIDES:
        r2_shell(s)
        # Rear legs tuck against the belly in pairs.
        for j in range(2):
            y=1.64+2.41*j
            prism("shade",rect(s*2.84,3.06,1.27,3.38,.48,s*.69),y,1.63,bevel=.12)
            prism("base",rect(s*3.86,2.36,1.47,1.83,.51,-s*.36),y+.44,2.81,bevel=.16)
            prism("gold",rect(s*3.81,2.41,1.59,1.96,.54,-s*.36),y+.81,.39)
        # The flared blades scissor out from gold ankle bands.
        h=.76*s
        prism("shade",rect(2.14*s,3.39+h*.43,1.87,3.49,.59,s*.44),-1.67,2.34,bevel=.17)
        prism("light",rect(s*2.87,2.72+h*.63,2.13,1.67,.49,s*.49),-2.11,2.39,bevel=.19)
        prism("gold",rect(s*3.09,2.39+h*.71,2.31,.46,.17,s*.49),-2.23,2.51)
        for role,y,d,outline in [
            ("shade",-2.41,1.31,[(2.11,2.26),(3.83,3.04),(6.48,1.67),
                                   (6.47,.97),(4.31,.76),(3.04,1.06)]),
            ("light",-3.06,.51,[(2.41,2.16),(3.81,2.86),(6.24,1.61),
                                 (6.21,1.09),(4.41,.94),(3.23,1.21)]),
            ("ice",-3.34,.19,[(3.11,2.26),(3.66,2.41),(5.87,1.29),(4.91,1.33)])]:
            prism(role,[(s*x,z+h*(x-1.51)/4.98) for x,z in outline],
                  y,d,bevel=.08,shift=(.41*s,-.19))
    # The tank's upper band leaves the trapped spark visible above the goggles.
    loft([("glow",5.41,0,2.11,2.66,2.61,.79),
          ("glow",6.93,0,2.11,3.86,3.79,1.09),
          ("glow",11.49,0,2.11,3.86,3.79,1.09),
          ("ice",12.32,0,2.11,2.47,2.43,.74)],"xy")
    for role,z,w,h in [("shade",6.71,4.47,.81),("gold",7.17,4.41,.29),
                       ("gold",11.27,4.19,.31),("light",11.71,4.41,.63),
                       ("shade",12.17,3.39,.41),("gold",12.72,1.74,.78),
                       ("light",13.27,2.73,.43)]:
        plate(role,0,2.11,z,w,w,h,w*.27)
    for s in SIDES:
        box("gold",s*1.66,.84,9.25,.41,.41,4.22,.07)
        box("ice",s*.87,.19,10.03,.19,.19,1.89)
        prism("gold",rect(s*1.19,13.29,.64,1.06,.19),2.11,1.19,bevel=.12)
    badge("white",.04,[(0,11.02),(.26,10.37),(.77,10.14),(.26,9.92),(0,9.30),
                       (-.26,9.92),(-.77,10.14),(-.26,10.37)],.36)
    for x,y,z,w in [(.19,2.11,14.19,.69),(-.64,2.29,15.07,1.09),(.56,2.23,15.55,.49)]:
        prism("glow",rect(x,z,w,w,angle=.79),y,w*.71,bevel=.09)
        jewel("ice",x,y-w*.39,z,w*.49)
    loft([("shade",.61,0,6.19,5.43,4.21,1.19),
          ("base",-.89,0,6.13,7.67,5.49,1.38),
          ("base",-3.47,0,6.01,8.31,5.64,1.44),
          ("belly",-4.88,0,5.87,7.36,4.91,1.16)])
    # The gold rims meet at a teal bridge above the smile.
    for s in SIDES:
        for role,y,w,h in [("shade",-4.86,3.39,3.24),("gold",-5.07,3.13,2.97)]:
            prism(role,rect(s*1.81,6.41,w,h,.89),y,.39)
        eye(0,s,1.81,-5.31,6.41)
        badge("shade",-5.09,rect(s*2.27,4.71,1.57,.74,.29),.51)
        blush(s,2.27,-4.99,4.71,1.32)
        plate("gold",s*2.14,-2.99,9.33,.91,1.04,.37,.26)
        prism("light",rect(2.49*s,3.94,1.01,.29,.11,-s*.19),-4.56,.76)
        for j in range(2):
            prism("ice",rect(-2.59+.81*j,6.41,.21,.89,angle=-.26),s*4.84,.13,"yz")
        prism("light",rect(-2.43,6.39,3.71,1.23,.34),s*3.94,.53,"yz",.11)
        for role,x,w in [("shade",4.16,2.14),("gold",4.43,1.69),("glow",4.61,1.22)]:
            prism(role,rect(-2.19,6.39,w,w,w*.29),s*x,.46,"yz")
        panel("shade",-2.99,[(1.61,8.21),(1.87,9.71),(2.84,10.69+s*.38),
                              (3.19,10.36+s*.38),(2.46,9.38),(2.39,8.04)],.71,s)
        pearl(s*3.04,-2.99,10.57+s*.38,1.39,"glow","ice")
    for j in range(3):
        a=(j-1)*.47
        prism("glow",rect(1.24*sin(a),4.81+.86*cos(a),.46,.46,angle=.79),6.31,.34)
    box("light",0,-5.18,6.49,1.14,.81,.66,.14)
    smile(-5.09,4.89,1.61)


# Builder, yaw, elevation and uniform vertex scale. Objects retain identity transforms.
def r3_star(x,y,z,r,core="glow",points=4):
    for role,k,d in [("gold",1,.42),(core,.65,.17)]:
        pts = [(x+k*r*sin(i*pi/points)*(.43 if i%2 else 1),
                z+k*r*cos(i*pi/points)*(.43 if i%2 else 1)) for i in range(2*points)]
        prism(role,pts,y,d)
        y -= .22

def r3_polar(center,tilt,roll,a,r,h=0):
    x,y = r*cos(a),r*sin(a)
    z = y*sin(tilt)+h*cos(tilt)
    return (center[0]+x*cos(roll)-z*sin(roll),center[1]+y*cos(tilt)-h*sin(tilt),
            center[2]+x*sin(roll)+z*cos(roll))

def r3_ring(center,tilt,roll,r,w,h,band,trim,n):
    # A closed chamfered rim. Each section names the band to its next corner.
    verts,faces = parts["_Glow"]
    section = [(w,-h*.52,band),(w,h*.52,trim),(.63*w,h,trim),
               (-.63*w,h,trim),(-w,h*.52,band),(-w,-h*.52,trim),
               (-.63*w,-h,trim),(.63*w,-h,trim)]
    if n==12:
        section = [(w,-h,band),(w,h,trim),(-w,h,band),(-w,-h,trim)]
    start = len(verts)
    for i,(dr,dz,role) in enumerate(section):
        for j in range(n):
            verts.append(r3_polar(center,tilt,roll,j*2*pi/n,r+dr,dz))
            a = start+i*n
            b = start+(i+1)%len(section)*n
            k = (j+1)%n
            faces.extend([((a+j,a+k,b+k),role),((a+j,b+k,b+j),role)])

def r3_mark():
    return {key:len(v) for key,(v,f) in parts.items()}

def r3_pose(start,transform):
    for key,(verts,_) in parts.items():
        for i in range(start[key],len(verts)):
            verts[i] = transform(*verts[i])

def ribbon_crane():
    # The neck doubles back in two sharp folds above the prow.
    loft([("shade",4.77,0,3.44,1.83,1.27,.39),
          ("base",2.84,0,2.74,4.68,3.74,1.14),
          ("base",.28,0,2.42,6.05,4.36,1.37),
          ("belly",-1.71,0,2.43,4.81,3.68,1.08),
          ("belly",-3.29,0,2.89,2.56,2.13,.69)])
    neck = [(-1.68,1.84),(-3.32,2.01),(-5.41,3.67),(-5.43,4.58),
            (-3.43,6.31),(-5.81,8.98),(-4.02,9.19),(-1.83,6.52),
            (-1.94,5.77),(-3.52,4.19),(-1.29,3.62)]
    prism("belly",neck,0,2.21,"yz",.13)
    for s in SIDES:
        blade("base",s*1.12,[(-5.3,3.82),(-3.51,4.16),(-2,5.92),(-1.91,6.43),
                              (-3.39,6.31)],.26)
        blade("shade",s*1.14,[(-3.41,6.4),(-5.56,8.77),(-4.23,8.96),(-2.04,6.51)],.27)
        blade("glow",s*1.26,[(-5.23,3.93),(-3.58,4.63),(-2.08,6.21),(-3.13,5.81)],.13)
        prism("light",rect(-2.27,2.65,2.81,.49,.18,-.55),s*1.43,.86,"yz",.09)
        # Feet swept back under the paper hull.
        prism("shade",rect(2.54,.89,3.71,.49,.16,.28),s*.95,.67,"yz",.08)
        for j in (-1,0,1):
            plate("gold",s*(1.09+.31*j),4.41,1.37,.41,1.36,.42,.13,-s*j*.26)

    # Fan of folded, swallow-cut wish strips. The two tips of each strip part in flight.
    for j in range(-2,3):
        k = abs(j)
        x = j*2.51
        y = 9.67-.72*k
        z = 8.65-3.72*k+.22*j
        for role,w,h,d in [("shade",1.69,.48,0),("glow",1.37,.27,.25),("iris",.51,.14,.4)]:
            loft([(role,y-.31*d,x,z+d,w,h,.05),
                  (role,6.64,j*1.94,z-.41+.34*k+d,w*.86,h,.05),
                  (role,5.19,j*1.43,4.63-.76*k+d,w,h,.05),
                  (role,3.12+.3*d,j*.61,3.09+d,1.04*w,h,.05)])
        for s in SIDES:
            prism("glow",[(x,y-.21),(x+s*.81,y-.21),(x+s*.92+.19*j,y+1.24)],
                  z+.16,.36,"xy")
        plate("gold",x,y-.37,z+.52,.55,.55,.19,.09,.79)

    # Kite-shaped wings, one raised. The contrasting triangles share a diagonal crease.
    for s in SIDES:
        tip = 9.97-s*.82
        start = r3_mark()
        wing = [(1.61,2.15),(2.48,5.11),(6.58,tip),(5.67,5.16),(4.04,3.04)]
        prism("shade",[(s*x,z) for x,z in wing],1.38,1.23,bevel=.11)
        panel("light",.76,[(1.79,2.61),(2.61,5.09),(6.41,tip-.27),(4.47,4.19)],.39,s)
        panel("belly",.49,[(1.87,2.49),(4.32,4.88),(6.42,tip-.31),
                           (5.51,5.29),(4.09,3.27)],.26,s)
        panel("base",.27,[(1.78,2.62),(2.54,4.91),(5.93,tip-1.02),(4.01,4.48)],.31,s)
        for y,crease in [(.08,.26),(2.04,2.04)]:
            panel("glow",y,[(2.38,3.52),(3.22,5.23),(5.58,tip-1.41),(3.96,5.07)],.17,s)
            panel("iris",crease,[(3.39,3.14),(5.36,5.38),(5.94,tip-1.51),(4.72,5.41)],.27,s)
        for j in range(3):
            prism("base",rect(s*(2.76+j*.52),2.93+j*.41,1.01,2.36,.31,-s*.69),
                  -.14+.11*j,1.09,bevel=.13)
            jewel("gold",s*(2.99+j*.52),-.74+.11*j,3.21+j*.41,.36)

        # Fold the near wing back and lift the other above the fan.
        if s>0:
            r3_pose(start,lambda x,y,z: (x,y+.77*(x-3.49),z))
        else:
            r3_pose(start,lambda x,y,z: (x-.48*(x+2.18),y-1.58*(x+2.18),z))
        for j in range(3):
            prism("base",rect(-.91+j*.72,2.27-.34*j,1.47,.94,.33,.44),
                  s*(2.82-.07*j),.57,"yz",.12)
            prism("light",rect(-.91+j*.72,2.27-.34*j,.58,.41,.13,.44),
                  s*(3.08-.07*j),.14,"yz")
        blade("shade",s*2.12,[(-2.24,1.87),(-1.27,1.02),(.31,.94),(-.63,1.39)],.39)

    # A sealed wish hangs by a cord from the lower bend.
    for s in SIDES:
        box("gold",s*.72,-5.29,3.39,.19,.23,1.32,angle=-s*.34)
    prism("shade",rect(0,2.34,3.12,2.14,.31),-5.11,.68,bevel=.12)
    prism("belly",rect(0,2.31,2.87,1.84,.17),-5.48,.29)
    panel("base",-5.68,[(-1.42,3.16),(1.42,3.16),(1.26,2.91),(0,2.07),(-1.26,2.91)],.19)
    pearl(0,-5.79,2.28,.84,"gold","glow")

    start = r3_mark()
    loft([("shade",-1.98,0,9.36,3.88,3.43,1.01),
          ("base",-3.47,0,9.34,6.34,4.86,1.36),
          ("base",-5.39,0,9.17,6.48,4.69,1.14),
          ("belly",-6.62,0,9.06,5.86,4.08,.89)])
    face(-6.66,9.34,1.42,2,1.19)
    # Taper the bill to a narrow folded edge.
    for role,z,h,length in [("gold",8.07,.41,2.05),("ink",8.29,.16,2.19),("gold",8.57,.63,2.34)]:
        loft([(role,-6.41+.17*(z-8.29),0,z,1.98,h,h*.26),
              (role,-7.32,0,z,1.69,h*.91,h*.26),
              (role,-6.52-length,0,8.23+(z-8.29)*.41,.31,h*.36,h*.11)])
    for s in SIDES:
        for j in range(3):
            prism(("shade","base","belly")[j],rect(-4.87+.31*j,8.51+.54*j,2.88,.92,.29,.34),
                  s*(3.11+.05*j),.57,"yz",.12)
        blade("glow",s*3.52,[(-5.12,9.22),(-3.07,9.96),(-3.61,9.53),(-4.66,9.16)],.16)
        jewel("base",s*.54,-6.71,10.57,.44)
        blade("shade",s*.69,[(-5.39,11.09),(-3.82,12.36),(-.67,12.79+.47*s),
                              (-2.64,11.41),(-4.26,10.91)],.98)
        blade("glow",s*1.18,[(-4.72,11.41),(-3.64,12.19),(-1.14,12.61+.41*s),(-3.11,11.76)],.17)
    plate("base",0,-4.43,11.57,2.86,2.47,.63,.64,bevel=.12)
    r3_star(0,-5.84,11.69,.88,"ice")
    r3_pose(start,lambda x,y,z: (x,y-.38,z+.94))

def doze_bat():
    # Thread a web behind the roost and bind the cords to the glowing hoop.
    center = (0,.81,9.01)
    r3_ring(center,pi/2,0,6.89,.46,.49,"iris","glow",24)
    for j in range(12):
        a = j*pi/6
        x,y,z = r3_polar(center,pi/2,0,a,6.88)
        prism("shade",rect(x,z,1.17,.84,.19,a),y,1.19)
        prism("gold",rect(x,z,1.24,.39,.11,a),y,1.31)
        if j%3:
            jewel("ice",x,.09,z,.44)
        # Each chord skips two knots.
        b = a+pi/4
        box("iris",4.82*cos(b),1.24,9.01+4.82*sin(b),.14,.18,9.72,angle=b)
    for s in SIDES:
        r3_star(6.86*s,.06,9.01,.89,"ice")
        for j in range(2):
            x = s*(3.44+2.52*j)
            z = 3.06+2.49*j
            box("gold",x,.81,z-.71,.14,.17,1.62)
            pearl(x,.81,z-.81,.71,"glow","ice")
            panel("iris",.78,[(s*x-.26,z-1.17),(s*x+.36,z-1.13),(s*x+.92,z-2.56),
                              (s*x+.19,z-2.32),(s*x-.21,z-2.83)],.41,s)
            panel("glow",.52,[(s*x-.11,z-1.11),(s*x+.21,z-1.14),(s*x+.61,z-2.32),
                              (s*x+.09,z-2.12),(s*x-.09,z-2.51)],.19,s)
    r3_star(0,.51,1.18,1.16,"glow",5)
    # Two pairs of hooked toes curl over the rim.
    for s in SIDES:
        prism("base",rect(s*1.14,13.89,1.28,2.13,.41,-s*.13),.36,1.49,bevel=.18)
        plate("light",s*1.23,.36,14.45,1.37,1.41,.49,.29,bevel=.08)
        plate("gold",s*1.23,.36,14.44,1.53,1.61,.19,.31)
        for j in SIDES:
            prism("belly",[(.56,14.49),(-.18,14.69),(-.38,15.94),(-.02,16.58),
                           (1.22,16.58),(1.69,16.09),(1.54,15.51),(1.11,15.97),
                           (.29,15.94),(.21,15.61)],s*(1.27+.32*j),.57,"yz",.08)

    start = r3_mark()
    loft([("shade",8.38,0,.11,3.77,3.09,.91),
          ("belly",10.29,0,.21,5.31,4.11,1.24),
          ("base",12.57,0,.34,4.79,3.74,.99),
          ("base",13.61,0,.41,3.21,2.79,.81)],"xy")
    panel("gold",-1.59,[(-.18,11.73),(-.74,12.01),(-.96,12.61),(-.61,13.24),
                         (.01,13.46),(.54,13.24),(-.11,13.09),(-.32,12.61),
                         (-.06,12.26),(.49,12.21),(.83,12.61),(.76,12.09),(.39,11.79)],.57)
    prism("ice",rect(.39,12.74,.51,.51,angle=.79),-1.62,.61)
    # Scalloped wings wrap across the chest like a quilt.
    for s in SIDES:
        start_wing = r3_mark()
        wing = [(1.32,9.01),(3.03,8.36),(4.37,9.48),(4.47,10.74),(3.47,12.89),
                (2.69,12.19),(1.94,12.27),(1.37,12.92),(.86,11.84),(-.31,11.39)]
        prism("shade",[(s*x,z) for x,z in wing],.14,2.81,bevel=.16)
        panel("iris",-1.28,[(1.41,9.16),(3.24,8.81),(4.21,9.94),(3.41,12.41),
                             (2.62,11.81),(1.94,11.92),(1.43,12.46),(.91,11.62),
                             (.31,11.37)],.29,s)
        for j in range(3):
            x = .44+1.44*j
            panel("base",-1.46,[(3.19,9.09),(3.78,9.41),(x+.14,11.69+.36*j),
                                   (x-.21,11.41+.39*j)],.26,s)
        panel("glow",-1.63,[(3.76,9.13),(4.17,9.61),(4.07,10.77),(3.45,12.43),
                               (3.61,10.64)],.17,s)
        prism("belly",rect(s*3.74,9.31,.84,1.41,.27,-.39*s),-1.66,.68,bevel=.12)
        r3_pose(start_wing,lambda x,y,z: (x,y+.43*(s*x-3.17),z))
        for j in range(2):
            jewel("gold",s*(2.34+.49*j),-2.05+.19*j,10.72+.51*j,.36)
    loft([("shade",1.63,0,7.21,5.68,4.21,1.16),
          ("base",.28,0,7.22,7.83,5.38,1.39),
          ("base",-1.83,0,7.14,7.93,5.36,1.36),
          ("base",-3.32,0,7.13,6.97,4.91,1.12)])
    head = r3_mark()
    # Build the face right side up, then turn it with the ears.
    for s in SIDES:
        ear_start = r3_mark()
        ear = [(1.09,8.61),(2.21,10.31),(4.26,11.73),(4.31,9.41),
               (3.94,8.11),(3.02,7.69)]
        prism("shade",[(s*x,z) for x,z in ear],-1.13,2.61,bevel=.18)
        panel("belly",-2.39,[(1.43,8.81),(2.47,10.17),(4.04,11.39),(3.99,9.57),
                               (3.69,8.34),(2.97,8.13)],.46,s)
        panel("cheek",-2.68,[(1.93,8.99),(3.83,10.98),(3.56,8.81),(2.96,8.41)],.23,s)
        panel("glow",-2.83,[(2.36,9.14),(3.53,10.41),(3.27,9.23),(2.91,8.81)],.12,s)
        r3_pose(ear_start,lambda x,y,z: (x-s*.22*(z-8.45),y,8.45+.84*(z-8.45)))
        for j in range(2):
            prism("belly",rect(s*(3.46+.19*j),6.09+j*.63,1.91,.89,.29,s*.39),
                  -1.93,1.69,bevel=.14)
        prism("belly",rect(s*1.91,7.04,3.13,3.24,1.02),-3.26,.42,bevel=.09)
    face(-3.51,7.34,1.79,4,1.38)
    for s in SIDES:
        # Heavy upper lids leave both catchlights visible.
        prism("shade",rect(s*1.79,8.14,2.19,.57,.18,s*.14),-3.86,.28,bevel=.06)
        panel("belly",-3.84,[(.41,6.69),(.79,6.69),(.57,6.19)],.32,s)
    prism("ink",rect(0,6.24,.99,1.17,.32),-3.51,.56,bevel=.09)
    badge("cheek",-3.85,rect(0,5.99,.59,.38,.13))
    prism("shade",rect(0,6.93,1.07,.63,.22),-3.66,.64,bevel=.09)
    badge("cheek",-4.03,[(-.39,7.09),(.39,7.09),(0,6.76)])
    r3_star(0,-3.53,8.92,.74,"ice")
    r3_pose(head,lambda x,y,z: (-x,y,14.26-z))
    # Swing from the ankles.
    a = .081
    r3_pose(start,lambda x,y,z: (x*cos(a)-(z-13.71)*sin(a),y,
                                  13.71+x*sin(a)+(z-13.71)*cos(a)))

def orrery_stag():
    palette["ice"] = palette["edge"]
    # A short bound, with the near forehoof folded up under the chin.
    loft([("shade",4.71,0,4.04,3.16,3.24,.94),
          ("base",3.31,0,4.07,5.31,4.24,1.12),
          ("base",1.37,0,3.96,5.62,4.27,1.21),
          ("base",-.91,0,4.23,5.29,4.62,1.21),
          ("belly",-2.61,0,4.61,3.91,3.89,1.01)])
    for s in SIDES:
        for front in (True,False):
            x = s*(1.66 if front else 1.89)
            y = -1.39 if front else 2.92
            kick = front and s==1
            z = 1.69 if kick else (.41 if not front and s==-1 else .04)
            toe = y+(-2.03 if kick else -.38 if front else .81)
            loft([("shade",z,x,toe,1.54,1.81,.38),
                  ("shade",z+.49,x,toe,1.74,1.96,.49),
                  ("light",z+.78,x,toe+.11,1.49,1.44,.39),
                  ("belly",z+1.24,x,toe+.19,1.32,1.41,.36),
                  ("base",z+1.69,x,y-.44,1.62,1.89,.44),
                  ("base",3.81,x,y,1.89,2.44,.57),
                  ("base",4.71,x,y,1.49,1.89,.49)],"xy")
            plate("gold",x,toe+.12,z+.84,1.68,1.74,.24,.38)
            box("ink",x,toe-.92,z+.24,.12,.18,.49)
        prism("base",rect(2.86,3.54,3.26,3.47,.91,-.31),s*2.11,1.76,"yz",.31)
        for j in range(3):
            prism("belly",rect(2.09+.71*j,4.11+.49*(j%2),.51,.59,.14,.79),
                  s*2.96,.26,"yz")
        for j in range(3):
            prism("belly",rect(s*(.49+.84*j),3.91+.42*j,1.41,2.61,.49,s*.42),
                  -2.46+.32*j,1.66,bevel=.17)
    prism("belly",rect(4.91,5.49,2.13,3.31,.64,-.67),0,2.03,"yz",.28)
    for s in SIDES:
        blade("light",s*1.01,[(4.14,4.72),(4.46,5.99),(6.23,6.99),(5.66,5.36)],.29)
    plate("light",0,-.79,4.81,5.83,5.59,.63,1.24)
    plate("gold",0,-.79,4.71,5.91,5.68,.23,1.31)
    prism("shade",rect(0,4.27,1.89,1.89,.41,.79),-3.56,.64,bevel=.11)
    r3_star(0,-4,4.27,1.11,"ice")

    loft([("shade",.81,0,7.87,4.94,4.27,1.21),
          ("base",-.61,0,7.87,7.43,5.72,1.53),
          ("base",-2.93,0,7.69,7.74,5.63,1.28),
          ("base",-4.29,0,7.43,6.69,4.93,1.14)])
    face(-4.34,7.57,1.77,1,1.46)
    loft([("belly",-4.13,0,6.34,3.27,2.19,.71),
          ("belly",-4.93,0,6.29,2.94,1.84,.57),
          ("belly",-5.34,0,6.29,2.11,1.32,.41)])
    for s in SIDES:
        badge("ink",-5.41,[(s*x,z) for x,z in [(0,6.31),(.31,6.04),(.68,6.19),
                                                 (.44,5.91),(.27,5.89),(0,6.09)]])
        # Wide, cupped ears sit below the two forks.
        ear = [(2.51,8.01),(3.14,9.61),(4.56,10.13),(6.66,10.02),
               (6.19,8.61),(4.83,7.83),(3.36,7.67)]
        prism("base",[(s*x,z) for x,z in ear],-1.92,1.69,bevel=.19)
        panel("shade",-2.79,[(3.28,8.19),(3.94,9.37),(6.26,9.81),
                              (5.83,8.83),(4.69,8.16)],.31,s)
        panel("cheek",-2.98,[(3.69,8.34),(4.36,9.17),(5.97,9.61),(5.12,8.71)],.19,s)
        prism("gold",rect(5.37*s,8.36,.51,1.09,.14,-s*.41),-2.01,2.11)
        pearl(s*5.49,-2.97,7.73,.86,"ice","glow")
        for j in range(2):
            prism("belly",rect(-2.19+.83*j,7.11+.48*j,.81,1.06,.24,-.47),
                  s*3.76,.44,"yz")
            jewel("belly",s*(.89+.57*j),-4.44,9.04+.31*j,.36)
    prism("ink",rect(0,6.59,1.21,.77,.27),-5.33,.57,bevel=.11)
    badge("white",-5.66,rect(-.21,6.73,.33,.14))
    r3_star(0,-4.41,9.61,.94,"ice")

    # Gold boughs with cool enamel down the center of each tine.
    for s in SIDES:
        for branch in [
            [(1.34,9.93),(2.06,11.46),(1.64,12.81),(2.08,15.54),(2.67,15.63),
             (2.71,13.24),(3.26,11.69),(2.46,9.67)],
            [(2.57,11.21),(4.14,11.61),(5.16,12.83),(5.28,15.06),
             (4.62,14.93),(4.23,13.04),(3.68,12.57),(2.21,12.36)],
            [(1.96,12.63),(.69,13.74),(.66,14.77),(1.26,14.38),(2.34,13.61)]]:
            pts = [(s*x,z) for x,z in branch]
            prism("shade",pts,-1.17,1.29,bevel=.12)
            prism("gold",[(x*.966,z) for x,z in pts],-1.76,.61,bevel=.09)
        panel("ice",-2.11,[(1.81,10.14),(2.51,11.69),(2.01,12.94),(2.39,15.39),
                           (2.44,13.21),(2.86,11.69),(2.23,10.19)],.18,s)
        panel("ice",-2.12,[(2.61,11.81),(3.91,12.07),(4.73,12.96),(4.97,14.74),
                            (4.16,12.86),(3.74,12.33),(2.79,12.16)],.16,s)
        plate("gold",s*1.97,-1.29,10.41,1.97,2.14,.46,.47)
        r3_star(s*2.36,-1.81,15.69,1.09,"glow",5)
        r3_star(s*4.97,-1.81,15.06,.89,"glow")
    center = (0,-1.21,13.37)
    tilt,roll = .135,.192
    r3_ring(center,tilt,roll,6.87,.23,.31,"ice","gold",24)
    for a,w,role in [(pi+.37,2.21,"iris"),(.49,1.84,"ice")]:
        x,y,z = r3_polar(center,tilt,roll,a,6.87)
        pearl(x,y,z,w,role,role)
        r3_ring((x,y,z),.11,-.42,w*.64,.14,.14,"gold","glow",12)

def atlas_whale():
    palette["ice"] = palette["edge"]
    # The spine sweeps right and rises into a split fan.
    loft([("shade",9.21,4.46,6.23,1.88,1.47,.47),
          ("base",8.17,3.93,5.41,2.42,2.44,.79),
          ("base",6.64,2.81,3.69,3.29,3.11,.91),
          ("base",4.81,1.38,3.18,4.71,3.76,1.07),
          ("base",2.19,.23,3.81,7.71,5.78,1.74),
          ("base",.06,0,4.16,9.43,7.09,2.03),
          ("base",-2.87,0,4.06,9.64,7.27,1.81),
          ("base",-4.98,0,3.99,8.39,6.36,1.53),
          ("base",-5.93,0,3.81,7.38,5.17,1.16)])
    loft([("belly",6.89,2.94,2.84,2.19,1.44,.52),
          ("belly",4.69,1.23,2.27,4.21,2.19,.69),
          ("belly",1.47,0,1.73,7.74,2.89,1.11),
          ("belly",-1.76,0,1.56,9.19,2.97,1.09),
          ("belly",-4.59,0,1.81,8.29,2.91,.99),
          ("belly",-5.98,0,2.07,7.34,2.11,.74),
          ("belly",-6.23,0,2.11,5.81,1.64,.51)])
    face(-6.01,4.48,2.01,0,1.51)
    badge("ink",-6.32,[(-1.46,2.98),(-.77,2.71),(.77,2.71),(1.46,2.98),
                         (1.31,2.61),(.61,2.09),(-.61,2.09),(-1.31,2.61)],.54)
    badge("cheek",-6.38,rect(0,2.32,1.12,.31,.11))
    for s in SIDES:
        for j in range(3):
            x = s*(.48+.86*j)
            prism("base",rect(x,1.74-.06*j,.14,.76+.12*j,angle=-s*(.19+j*.21)),
                  -6.19,.19)
        for j in range(2):
            jewel("belly",s*(.41+.52*j),-6.06,5.74+.31*j,.39-.09*j)
        # Six lights on either flank trace a single constellation.
        path = [(4.51,-3.59,4.32),(4.77,-2.57,4.97),(4.73,-1.34,5.31),
                (4.68,-.13,4.93),(4.31,.99,4.57),(3.67,2.33,4.81)]
        loft([("gold",y,s*x+max(0,y)*.11,z,.31,.15,.04) for x,y,z in reversed(path)])
        for j,(x,y,z) in enumerate(path):
            x += s*max(0,y)*.11
            w = .94 if j in (0,2,5) else .57
            prism("shade",rect(y,z,w,w,.21*w,.79),s*x,.46,"yz")
            prism("glow",rect(y,z,w*.69,w*.69,.14*w,.79),s*(x+.24),.19,"yz")
        for j in range(2):
            prism("light",rect(-3.26+j*.63,3.31+.41*j,1.01,.53,.19,.49),
                  s*(4.59+.17*j),.44,"yz",.09)

        # Broad pectoral fins bank in opposite directions.
        start = r3_mark()
        outline = [(3.27,-2.39),(5.59,-2.13),(7.59,-.69),(9.11,1.86),
                   (9.16,3.51),(6.79,2.76),(4.79,1.39),(3.53,-.16)]
        for role,k,z,h in [("shade",1,2.21,1.09),("belly",.93,2.69,.69),
                           ("base",.79,3.01,.51)]:
            pts = [(s*(6.16+k*(x-6.16)),.36+k*(y-.36)) for x,y in outline]
            prism(role,pts,z,h,"xy",.09)
        for role,pts in [
            ("gold",[(4.49,-1.44),(5.93,-.97),(8.59,2.77),(6.39,.61)]),
            ("ice",[(4.81,-.46),(6.26,.78),(7.77,2.33),(6.36,1.64)]),
            ("ice",[(5.92,-1.29),(7.19,-.31),(8.47,2.19),(6.73,.22)])]:
            prism(role,[(s*x,y) for x,y in pts],3.34 if role=="gold" else 3.29,.19,"xy")
        plate("glow",s*7.51,1.44,3.47,.74,.74,.26,.12,.79)
        if s>0:
            r3_pose(start,lambda x,y,z: (x,y,z-.39*(x-3.71)))
        else:
            r3_pose(start,lambda x,y,z: (x,y+.69*(x+3.71),z-.71*(x+3.71)))

    # A star clasp joins the two flukes at their notch.
    start = r3_mark()
    for s in SIDES:
        fluke = [(0,5.43),(2.37,5.86),(3.97,7.19),(4.54,9.91),
                 (2.19,9.27),(.94,8.18),(0,6.77)]
        for role,k,y,d in [("shade",1,8.89,1.31),("base",.91,8.36,.89),
                           ("light",.68,7.91,.39)]:
            pts = [(4.46+s*(1.97+k*(x-1.97)),7.48+k*(z-7.48)) for x,z in fluke]
            prism(role,pts,y,d,bevel=.11)
        panel("ice",9.58,[(4.46+s*x,z) for x,z in
                           [(.29,6.17),(2.64,6.96),(4.04,9.26),(1.97,8.33)]],.23)
        panel("glow",9.73,[(4.46+s*x,z) for x,z in
                            [(1.09,6.83),(2.31,7.33),(3.59,8.92),(2.22,8.04)]],.15)
        panel("glow",7.67,[(4.46+s*x,z) for x,z in
                            [(.43,6.24),(2.91,7.39),(3.96,9.31),(2.31,8.29)]],.21)
        panel("gold",7.61,[(4.46+s*x,z) for x,z in
                            [(1.38,6.53),(3.12,7.67),(3.71,8.96),(2.61,7.61)]],.19)
    r3_star(4.46,7.29,6.94,1.49,"ice",5)
    r3_pose(start,lambda x,y,z: (x,y+.39*(x-4.46),z+.16*(x-4.46)))
    for y,x,z,w,h,dx,dz in [(5.81,2.16,3.46,4.27,3.73,.37,.13),
                            (6.94,3.03,4.03,3.38,3.27,.31,.48)]:
        loft([("gold",y+.24,x+dx/2,z+dz/2,w-.17,h-.11,.97),
              ("gold",y,x,z,w+.09,h+.09,1.01),
              ("gold",y-.24,x-dx/2,z-dz/2,w+.19,h+.12,1.09)])
    # Stepped compass rose, with a dial suspended above the smaller halo.
    plate("shade",0,-1.56,7.68,4.41,4.41,.54,1.21,bevel=.11)
    plate("gold",0,-1.56,7.97,3.84,3.84,.23,1.09)
    plate("light",0,-1.56,8.19,2.61,2.61,.44,.83)
    center = (0,-1.56,10.31)
    r3_ring((0,-1.56,8.93),0,0,2.83,.24,.24,"ice","glow",16)
    r3_ring(center,.23,-.09,4.31,.33,.37,"ice","gold",24)
    start = r3_mark()
    for j in range(8):
        a = pi*j/4
        r = 4.53 if j%2==0 else 2.94
        for role,k,z in [("glow",1,0),("gold",.76,.19)]:
            pts = [(x*cos(a)-y*sin(a),x*sin(a)+y*cos(a))
                   for x,y in [(.59,0),(1.47,-.64*k),(r*k,0),(1.47,.64*k)]]
            prism(role,pts,z,.29,"xy")
        plate("glow",4.31*cos(a),4.31*sin(a),.36,.84,.84,.41,.14,a+.79)
    plate("shade",0,0,.24,2.74,2.74,.49,.79)
    plate("gold",0,0,.56,2.41,2.41,.27,.71)
    plate("ice",0,0,.86,1.87,1.87,.51,.59)
    r3_pose(start,lambda x,y,z: r3_polar(center,.23,-.09,math.atan2(y,x),hypot(x,y),z))
    r3_star(0,-1.84,12.17,1.57,"glow")


BUILDERS = {
    "1101_dibbit": (dibbit,32,20,.92),
    "1102_bobbun": (bobbun,26,16,.84),
    "1201_jarnel": (jarnel,48,18,1.02),
    "1202_scullby": (scullby,44,27,1.01),
    "1301_wicksy": (wicksy,23,14,.93),
    "1302_tinglet": (tinglet,35,15,1.02),
    "1401_scoopbill": (scoopbill,41,16,1.12),
    "1402_spinstride": (spinstride,-11,23,1.06),
    "1501_sundial_ram": (sundial_ram,19,14,1.22),
    "1502_velvet_diver": (velvet_diver,14,16,1.22),
    "1601_ribbon_crane": (ribbon_crane,47,14,0.93),
    "1602_doze_bat": (doze_bat,15,8,1.08),
    "1701_orrery_stag": (orrery_stag,30,13,1.14),
    "1702_atlas_whale": (atlas_whale,41,21,1),
}


def setup(key,row):
    builder,_,_,scale = BUILDERS[key]
    start(row)
    builder()
    limit = {"Basic":3500,"Uncommon":3500,"Rare":4000,"Epic":4000,
             "Legendary":4500,"Mythic":4500,"Divine":4500}[row["tier"]]
    counts = []
    for suffix,(vertices,faces) in parts.items():
        counts.append(len(faces))
        vertices[:] = [(x*scale,y*scale,z*scale) for x,y,z in vertices]
        roles = {r for ids,r in faces}
        if not 1 <= len(roles) <= 6 or not roles <= palette.keys():
            raise ValueError(f"Bad materials for {key}{suffix}: {roles}")
        for ids,role in faces:
            normal(vertices,ids)
    count = sum(counts)
    if count>limit:
        raise ValueError(f"{key} has {count} triangles, limit {limit}")
    print(f"{key} {counts} {count}/{limit} triangles",flush=True)


def framing(key):
    _,yaw,elevation,_ = BUILDERS[key]
    angle,pitch = math.radians(yaw),math.radians(elevation)
    right = (cos(angle),sin(angle),0)
    view = (sin(angle)*cos(pitch),-cos(angle)*cos(pitch),sin(pitch))
    up = cross(view,right)
    coords = [(dot(p,right),dot(p,up)) for v,f in parts.values() for p in v]
    xs,ys = zip(*coords)
    size = max(max(xs)-min(xs),max(ys)-min(ys))*1.13
    x,y = (max(xs)+min(xs))/2,(max(ys)+min(ys))/2
    location = tuple(STUD*(r*x+u*y)+v*10 for r,u,v in zip(right,up,view))
    return location,(pi/2-pitch,0,angle),STUD*size


def linear(hex_color):
    def channel(i):
        c = int(hex_color[i:i+2],16)/255
        return c/12.92 if c < .04045 else ((c+.055)/1.055)**2.4
    return (channel(0),channel(2),channel(4),1.0)


def stud_value(x,y,sample):
    # Square the game's radial falloff without stretching the pitch of the grid.
    a,b = abs(x),abs(y)
    r = max(a,b)+.24*min(a,b)**6/(max(a,b)**5+1e-9)
    luma = sample(min(.49,r*1.20))
    edge = max(0,1-abs(r-.272)/.061)
    slope = (-x if a>b else y)/max(a,b,.001)
    return max(.34,1+(luma-236/255)*2.17+edge*(.31*slope-.087))


def tile_image():
    n = 128
    row = [(245 if abs(i/n-.5)<.32 else 236)/255 for i in range(n)]
    tile = bpy.data.images.new("Square stud",width=n,height=n,float_buffer=True)
    tile.colorspace_settings.name = 'Non-Color'
    pixels = []
    for j in range(n):
        for i in range(n):
            f = stud_value((i+.5)/n-.5,(j+.5)/n-.5,lambda r: row[int((.5-r)*n)])
            pixels.extend((f,f,f,1.0))
    tile.pixels.foreach_set(pixels)
    tile.update()
    return tile


def preview(mat,role,tile):
    nodes = mat.node_tree.nodes
    link = mat.node_tree.links.new
    shader = nodes.get("Principled BSDF")
    color = linear(palette[role])
    shader.inputs["Base Color"].default_value = color
    shader.inputs["Specular IOR Level"].default_value = .42 if role=="ink" else .24
    if palette[role].endswith("*"):
        tex = nodes.new("ShaderNodeTexImage")
        tex.image = tile
        tex.extension = 'REPEAT'
        mul = nodes.new("ShaderNodeMixRGB")
        mul.blend_type = 'MULTIPLY'
        mul.inputs[0].default_value = 1
        mul.inputs[1].default_value = color
        link(tex.outputs["Color"],mul.inputs[2])
        link(mul.outputs[0],shader.inputs["Base Color"])
    if role in NEON:
        shader.inputs["Emission Color"].default_value = color
        shader.inputs["Emission Strength"].default_value = .83 if role=="glow" else .27


def mesh_object(name,data,materials):
    vertices,faces = data
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(t*STUD for t in v) for v in vertices],[],[idx for idx,r in faces])
    mesh.update()
    roles = list(dict.fromkeys(r for idx,r in faces))
    for role in roles:
        if role not in materials:
            mat = bpy.data.materials.new(role)
            mat.diffuse_color = linear(palette[role])
            mat.roughness = .19 if role=="ink" else .34
            mat.use_nodes = True
            shader = mat.node_tree.nodes.get("Principled BSDF")
            shader.inputs["Base Color"].default_value = linear(palette[role])
            shader.inputs["Roughness"].default_value = mat.roughness
            materials[role] = mat
        mesh.materials.append(materials[role])
    layer = mesh.uv_layers.new(name="StudGrid")
    for poly,(idx,role) in zip(mesh.polygons,faces):
        poly.material_index = roles.index(role)
        poly.use_smooth = False
        n = normal(vertices,idx)
        for loop,k in zip(poly.loop_indices,idx):
            layer.data[loop].uv = uv(vertices[k],n)
    obj = bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def light(name,loc,power,size,color):
    lamp = bpy.data.lights.new(name,'AREA')
    lamp.energy, lamp.shape, lamp.size, lamp.color = power,'DISK',size,color
    obj = bpy.data.objects.new(name,lamp)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    direction = -obj.location
    direction.z += .7
    obj.rotation_euler = direction.to_track_quat('-Z','Y').to_euler()


def studio(scene):
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.samples = 24
    scene.cycles.max_bounces = 3
    scene.cycles.use_denoising = True
    scene.render.resolution_x = scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = True
    scene.render.use_file_extension = True
    scene.render.use_overwrite = True
    scene.render.image_settings.file_format = 'PNG'
    scene.render.image_settings.color_mode = 'RGBA'
    scene.render.image_settings.color_depth = '8'
    scene.view_settings.view_transform = 'Standard'
    scene.world = bpy.data.worlds.new("Softbox")
    scene.world.use_nodes = True
    background = scene.world.node_tree.nodes.get("Background")
    background.inputs["Color"].default_value = (.49,.51,.65,1)
    light("Key",(-3.7,-5.4,6.4),435,4.0,(1,.91,.83))
    light("Fill",(4.8,-3.5,3.3),155,4.5,(.71,.88,1))
    light("Rim",(1.5,3.6,5.6),510,3.0,(.86,.92,1))
    cam = bpy.data.cameras.new("Portrait")
    cam.type = 'ORTHO'
    scene.camera = bpy.data.objects.new("Portrait",cam)
    bpy.context.collection.objects.link(scene.camera)


def export(key,out,render):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = 'METRIC'
    scene.unit_settings.scale_length = 1.0
    mats = {}
    objects = {suffix:mesh_object(key+suffix,data,mats) for suffix,data in parts.items()}
    for obj in objects.values():
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[""]
    bpy.context.view_layer.update()
    result = bpy.ops.export_scene.fbx(
        filepath=str(out/(key+".fbx")),use_selection=True,object_types={"MESH"},
        global_scale=1.0,apply_unit_scale=True,apply_scale_options="FBX_SCALE_UNITS",
        axis_forward="-Z",axis_up="Y",use_space_transform=True,bake_space_transform=True,
        mesh_smooth_type=("FACE" if os.environ.get("SMOOTH","1") == "0" else "OFF"),
        use_triangles=True,bake_anim=False,add_leaf_bones=False)
    if "FINISHED" not in result:
        raise RuntimeError("FBX export failed for "+key)
    if not render:
        return
    # Preview nodes stay out of the FBX. Roblox supplies its own MaterialVariant.
    studio(scene)
    tile = tile_image()
    for role,mat in mats.items():
        preview(mat,role,tile)
    cam = scene.camera
    cam.location,cam.rotation_euler,cam.data.ortho_scale = framing(key)
    scene.render.filepath = str(out/(key+".png"))
    if 'FINISHED' not in bpy.ops.render.render(write_still=True):
        raise RuntimeError(f'Render failed for {scene.render.filepath}')


def run():
    parser = argparse.ArgumentParser(description=__doc__)
    source = parser.add_mutually_exclusive_group(required=True)
    source.add_argument("--params",type=Path)
    source.add_argument("--all",type=Path)
    parser.add_argument("--out",required=True,type=Path)
    parser.add_argument("--preview",action="store_true")
    parser.add_argument("--only",nargs="+")
    args = parser.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])
    source = args.params or args.all
    paths = sorted(source.glob("*.json")) if source.is_dir() else [source]
    if not paths:
        parser.error("no JSON files found")
    out = args.out.resolve()
    out.mkdir(parents=True,exist_ok=True)
    seen = set()
    for path in paths:
        data = json.loads(path.read_text(encoding="utf8"))
        if "id" in data:
            data = {None:data}
        for key,row in data.items():
            if key in ("eggs","unlocks"):
                continue
            if key is None:
                key = f'{row["id"]}_{row["slug"]}'
            if args.only and key not in args.only:
                continue
            if key in seen:
                raise ValueError(f"Duplicate name {key}")
            seen.add(key)
            if key not in BUILDERS:
                print("SKIP",key,flush=True)
                continue
            if key != f'{row["id"]}_{row["slug"]}' or not re.fullmatch("[a-z0-9_]+",key):
                raise ValueError(f"Bad name {key}")
            setup(key,row)
            export(key,out,args.preview)
    for key in args.only or []:
        if key not in seen:
            print("SKIP",key,flush=True)


if __name__ == "__main__":
    import bpy
    run()
