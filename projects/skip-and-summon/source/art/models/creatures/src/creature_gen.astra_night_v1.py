"""Blender 5.2 -b --factory-startup -P creature_gen.py -- --all creatures.json --out DIR --preview [--only KEY ...]"""
import argparse
import json
import math
import os
import re
import sys
from math import cos, sin, pi, hypot
from pathlib import Path

STUD = 0.28
DORSAL_SCALE = 1.0
# Each entry is a material role. A trailing * marks plastic that takes the stud grid.
COMMON = dict(ink="211932", cheek="FF78A2", white="FFFCF4", ice="8CFFF6",
              iris="297EA9", blue="50CCFF", violet="8162E8", gold="FFCA58")
NIGHT = dict(shell="302843*", ridge="514171*", void="030209", ichor="191629*",
             glow="B44CFF", teal="2FD6C3", tooth="FFF2DC", enamel="A18BC9")
SIDES = (-1, 1)


def start(**colors):
    global palette, parts
    palette = {**COMMON, **NIGHT, **colors}
    parts = {s: ([], []) for s in ("", "_Glow", "_TrueForm", "_TrueForm_Teeth")}


def group(role):
    if role in ("tooth", "enamel"):
        return "_TrueForm_Teeth"
    if role in NIGHT:
        return "_TrueForm"
    if role in COMMON and role not in ("ink", "cheek"):
        return "_Glow"
    return ""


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


def smile(y,z,w,fang=False):
    badge("ink",y,[(w*u,z+v) for u,v in [(-.5,.24),(-.29,.12),(.29,.12),(.5,.24),
          (.46,-.09),(.24,-.44),(-.24,-.44),(-.46,-.09)]],.23)
    badge("cheek",y-.045,rect(0,z-.29,w*.43,.21),.06)
    if fang:
        for s in SIDES:
            panel("white",y-.04,[(.31,.12+z),(.62,.16+z),(.44,z-.16)],.09,s)


def fang(x,y,z,dx,dz,w,role="tooth",depth=.43,dy=0):
    # A square root tapers to a narrow chisel edge in both axes.
    length = hypot(dx,dz)
    u,v = -dz*w/(2*length), dx*w/(2*length)
    verts,faces = parts[group(role)]
    base = len(verts)
    for t,k in ((0,1),(1,.11)):
        for a,b in ((-1,-1),(-1,1),(1,1),(1,-1)):
            verts.append((x+t*dx+a*k*u,y+t*dy+b*k*depth/2,z+t*dz+a*k*v))
    for a,b,c,d in ((3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)):
        faces.extend([((base+a,base+b,base+c),role),((base+a,base+c,base+d),role)])


def blade(role,x,pts,w):
    prism(role,pts,x,w,"yz")


def sweep_tip(start_index,y0,length,z0,drop):
    # Keep the full thickness over the original paddle. Rake only the free ends.
    verts = parts["_TrueForm"][0]
    for i in range(start_index,len(verts)):
        x,y,z = verts[i]
        t = min(1,max(0,(y-y0)/length))
        verts[i] = (x,y,z0+(z-z0)*(1-.84*t)-drop*t)


def candy(row, **colors):
    p = row["palette"]
    if row.get("shiny"):
        p = {**p, **row.get("shiny_palette", {})}
    start(base=p["Body"][1:]+"*", shade=p["Fin"][1:]+"*", belly=p["Belly"][1:]+"*",
          light=p["Accent"][1:]+"*", iris=p["Eye"][1:], gold=p["Glow"][1:], **colors)


def loft(rows, plane="xz", back=True):
    layers([(role,d,rect(*profile)) for role,d,*profile in rows],plane,back)


def web(role,s,z,h,outline,shift=(0,0)):
    prism(role,[(s*x,y) for x,y in outline],z,h,"xy",shift=(s*shift[0],shift[1]))


def pearl(x,y,z,w,core="blue",rim="ice"):
    loft([(core,y+.42*w,x,z,w*.71,w*.71,w*.19),
          (core,y-.24*w,x,z,w,w,w*.27),
          (rim,y-.44*w,x,z,w*.73,w*.73,w*.17)])
    badge("white",y-.44*w-.055,rect(x-.14*w,z+.14*w,.26*w,.24*w))
    badge(core,y-.44*w-.05,rect(x+.09*w,z-.19*w,.32*w,.11*w))


def minnow(row):
    candy(row)
    # A narrow, upswept tail stock behind a broad forehead and a scooped chin.
    loft([("shade",5.54,1.63,2.53,1.49,1.68,.36),
          ("shade",3.17,.48,2.32,3.11,2.93,.65),
          ("base",1.75,.06,2.42,5.14,4.03,.96),
          ("base",-.34,0,2.61,6.32,4.82,1.14),
          ("base",-2.42,0,2.61,6.22,4.76,.99),
          ("base",-3.29,0,2.54,5.71,4.21,.77),
          ("light",-3.56,0,2.51,5.21,3.68,.71)])
    loft([("belly",3.32,.49,1.51,2.98,1.29,.4),
          ("belly",.92,0,.97,5.39,1.81,.66),
          ("belly",-2.48,0,.92,5.93,2.04,.72),
          ("belly",-3.54,0,1.04,5.18,1.91,.57),
          ("belly",-3.87,0,1.32,3.41,1.61,.53)])
    for x,y,z,w,h in [(.68,3.42,2.37,3.01,2.88),(1.35,4.59,2.47,2.21,2.33)]:
        prism("light",rect(x,z,w,h,.55),y,.43)
    blade("shade",1.94,[(4.67,1.96),(4.77,3.26),(7.26,5.65),(9.24,5.99),
          (8.66,4.45),(7.32,2.71),(8.61,.42),(8.19,-.21),(6.67,.19)],1.21)
    for k in SIDES:
        def lobe(role,w,pts):
            blade(role,1.94,[(y,2.61+k*z) for y,z in pts],w)
        lobe("light",1.37,[(5.29,.31),(7.07,2.49),(8.37,2.77),(7.91,1.74),(6.49,.46)])
        lobe("belly",1.46,[(5.83,.16),(7.92,1.89),(7.18,.57)])
        lobe("gold",1.54,[(7.44,2.41),(8.73,2.96),(8.21,1.89),(7.71,1.51)])
    # A cushion of overlapping moss leaves, with two ripe pollen beads.
    for j,(x,y,w) in enumerate([(.25,.99,3.24),(-.37,-.18,3.83),(.18,-1.43,3.45)]):
        prism("shade",rect(x,y,w,2.06,.63,.12*(-1)**j),4.79,.53,"xy")
        prism("light",rect(x,y,w-.32,1.69,.51),5.09,.34,"xy")
    for x,z,a,y in [(-1.96,6.47,-1,-.7),(1.98,6.79,1,-.45),(.54,7.48,1,.25)]:
        panel("shade",y,[(0,5.02),(x-.65*a,z),(x+.5*a,z+.09),
              (x+.24*a,z-.84),(.61*a,4.81)],1.32)
        panel("light",y-.6,[(.12*a,5.23),(x-.56*a,z-.15),(x+.32*a,z),
              (x+.02*a,z-.81),(.52*a,5.11)],.46)
        panel("belly",y-.87,[(.51*a,5.36),(x-.16*a,z-.42),(x-.09*a,z-.79)],.13)
    pearl(-.97,-1.32,5.94,1.26,"gold","ice")
    pearl(.24,-1.52,5.51,.81,"gold","ice")
    for s in SIDES:
        # Curved gill covers overlap the first row of diamond scales.
        for j in range(3):
            x,y = 3.03-.08*j,-2.78+.81*j
            blade(("shade","light","shade")[j],s*x,[(y,3.86),(y+.58,4.31),
                  (y+1.31,3.58),(y+1.16,2.24),(y+.47,1.57),(y+.58,2.83)],.54)
            blade("belly",s*(x+.27),[(y+.44,3.84),(y+.84,3.55),(y+.79,2.67)],.12)
        for j,(x,y,z) in enumerate([(3.08,.15,3.39),(2.86,.99,2.91),(2.66,1.54,3.44),
                                     (2.19,2.01,2.89),(1.85,2.45,2.28)]):
            prism("light" if j%2 else "belly",rect(y,z,.71,.71,angle=.66),s*x,.39,"yz")
        web("shade",s,1.91,1.07,[(2.54,-1.71),(3.51,-1.39),(5.11,.43),
            (5.38,1.93),(4.28,1.69),(2.56,.37)],(-.25,-.14))
        web("light",s,2.32,.56,[(2.91,-1.3),(3.63,-1.04),(5.08,.67),
            (5.25,1.74),(4.11,.96)],(-.19,-.13))
        web("belly",s,1.52,.49,[(2.84,-.41),(4.91,1.41),(4.71,2.21),(3.42,1.57)])
        web("gold",s,2.63,.18,[(3.42,-.99),(4.81,.58),(4.33,.41)])
        # A pale lateral stripe wraps around the bottom of the fin.
        web("belly",s,1.46,.41,[(2.71,-1.81),(3.68,-1.44),(5.28,.44),
            (5.33,1.49),(4.69,.73),(3.46,-.53)])
        web("gold",s,2.01,1.12,[(4.62,.94),(5.18,.87),(5.33,1.49),(4.93,1.37)])
        loft([("shade",-2.01,2.54*s,2.46,1.47,2.92,.51),
              ("base",-3.08,2.39*s,2.32,1.44,2.68,.49),
              ("light",-3.53,2.29*s,2.21,1.16,2.13,.46)])
        eye(4,s,1.41,-3.56,3.06)
        badge("belly",-3.79,rect(1.97*s,1.56,1.49,.79,.34),.67)
        blush(s,1.91,-3.71,1.57,1.08)
        badge("white",-3.95,rect(2.14*s,1.61,.13,.17,angle=-.32))
        for j in range(2):
            badge("gold",-3.64,rect(s*(.29+.4*j),3.64+.56*j,.21,.21,angle=.55),.43)
        for j in range(3):
            y = -2.1+j*1.02
            blade("belly",s*(2.86-.07*j),[(y-.43,1.63),(y+.46,1.66),
                  (y+.73,.81),(y+.21,.39),(y-.31,.72)],.44)
    # Button lips.
    badge("light",-3.98,rect(0,1.97,1.14,1.05,.32),.54)
    badge("ink",-4.03,rect(0,1.97,.76,.73,.23))
    badge("cheek",-4.08,rect(.03,1.79,.42,.19,.07))

    # Moss zip. Serrated dorsal plates continue into a ragged fork.
    loft([("ichor",5.99,1.64,2.61,2.62,2.72,.49),
          ("shell",3.17,.32,2.48,5.28,5.04,.74),
          ("shell",1.24,0,2.63,7.05,5.87,.92),
          ("shell",-2.83,0,2.62,7.33,6.03,.83),
          ("ichor",-4.31,0,2.52,6.62,5.47,.62)])
    blade("shell",1.94,[(4.07,1.44),(4.29,3.68),(6.94,6.33),(10.9,7.11),
          (9.58,4.83),(8.01,2.69),(10.19,-1.26),(6.29,-.41)],2.07)
    for k in SIDES:
        blade("ridge",2,[(5.14,2.56+k*.53),(7.03,2.56+k*3.48),(11.43,2.56+k*4.91),
              (8.89,2.56+k*2.79),(9.21,2.56+k*2.26),(7.01,2.56+k*.81)],2.42)
        blade("teal",3.22,[(6.44,2.56+k*1.89),(7.65,2.56+k*3.11),
              (10.49,2.56+k*4.32),(7.73,2.56+k*2.67)],.13)
    panel("ichor",-.41,[(-2.99,4.44),(-2.96,6.92),(-1.27,7.24),(-.46,8.09),
          (1.53,8.21),(1.75,7.41),(3.14,7.23),(2.68,4.34)],3.72)
    for j in range(5):
        x = (j-2)*1.23
        z = (7.61,8.44,9.01,7.79,8.22)[j]
        blade("ridge" if j%2 else "shell",x,[(-3.19,4.83),(-2.29,z-1.42),
              (.51,z),(3.41,z+.37),(1.46,z-.91),(2.77,z-1.11),(1.07,4.14)],1.38)
        blade("glow",x,[(-2.49,z-1.53),(-1.42,z-.79),(-1.76,z-1.42),(-3.16,5.14)],.19)
    for s in SIDES:
        web("ichor",s,1.96,2.02,[(2.21,-2.22),(4.09,-1.89),(5.93,.42),
            (6.36,3.94),(3.31,2.39),(2.11,.76)])
        web("ridge",s,2.21,1.69,[(2.79,-2.11),(4.31,-1.81),(6.15,.12),
            (7.21,4.42),(5.83,2.59),(5.81,3.53),(4.81,.87)],(-.29,-.52))
        web("teal",s,3.06,.14,[(3.51,-1.91),(5.84,.33),(6.46,2.36),(5.41,.57)])
        web("shell",s,1.47,1.01,[(3.17,-1.44),(5.47,.23),(6.47,3.41),
            (6.26,4.57),(5.31,3.19),(4.21,3.09)],(.19,-.38))
        panel("ridge",-1.72,[(3.36,1.62),(4.56,3.39),(6.54,4.04),
              (5.14,2.49),(5.53,2.61),(4.32,1.62)],1.02,s,shift=(-.58*s,.16))
        panel("glow",-2.26,[(4.32,2.49),(5.91,3.66),(4.78,2.54)],.18,s)
        for j in range(4):
            y,x = -3.13+1.41*j,3.59-.19*max(0,j-1)
            blade("shell" if j%2 else "ridge",s*x,[(y-.47,4.92),(y+.64,5.39),
                  (y+2.01,4.12),(y+1.09,4.31),(y+1.56,2.44),(y-.24,1.23),
                  (y+.16,3.21)],.83)
            blade("glow",s*(x+.44),[(y,4.34),(y+.74,4.08),(y+.23,2.47),
                  (y+.34,3.91)],.12)
        # Each eye sits in a broken socket tucked under an overhanging slab.
        z = 5.11+s*.29
        panel("shell",-4.39,[(.06,z-.16),(.96,z+1.31),(3.92,z+1.72),
              (3.48,z-.87),(1.71,z-1.09)],2.07,s)
        prism("void",rect(s*2.04,z,2.31,1.53,.38,s*.23),-5.51,.31)
        box("teal",s*1.89,-5.72,z-.18,.34,.18,.89+s*.37,angle=-.12)
        box("glow",s*2.47,-5.72,z+.06,.18,.16,.23)
        panel("ridge",-5.42,[(.28,z+.76),(1.28,z+.13),(3.61,z+.63),
              (4.27,z+2.44),(2.79,z+1.43),(2.59,z+1.87)],1.21,s)
    # Two crooked rails unfasten toward the left, ending at a hanging pull on the right.
    prism("void",rect(0,1.96,7.38,4.79,.68,.13),-4.76,1.71)
    for k in SIDES:
        def rail(role,y,d,pts):
            panel(role,y,[(x,1.94+.16*x+k*h) for x,h in pts],d)
        rail("ichor",-5.46,2.12,[(-3.98,.73),(-2.61,1.48),(-.42,1.39),
             (2.89,.34),(3.71,.08),(3.93,1.36),(.24,2.56),(-3.61,2.52)])
        rail("shell",-6.42,.69,[(-3.98,.91),(-2.51,1.58),(-.23,1.51),
             (3.48,.31),(3.81,.97),(-.89,2.41),(-3.82,2.37)])
        rail("ridge",-6.77,.22,[(-3.61,1.62),(-2.37,1.94),(-.46,1.86),
             (2.47,.89),(-.73,2.21),(-2.48,2.24)])
        for j in range(11):
            x = -3.34+j*.59+k*.14
            h = min(1.57,1.62-.32*(x+.4),1.61+.53*(x+2.53))
            z = 1.94+.16*x+k*h
            fang(x,-6.39,z,.21*k+.09,-k*h*(1.17 if j%3==1 else .79),.48,
                 "tooth",.52,-.43)
            if j<9:
                fang(x+.21,-5.91,z,.12*k,-k*h*.73,.39,"enamel",.42,-.17)
    prism("ridge",rect(3.23,2.49,1.54,1.52,.35,-.21),-6.55,.95)
    badge("teal",-7.12,rect(3.23,2.52,.54,.54,angle=pi/4))
    prism("shell",rect(3.47,1.02,1.08,1.89,.19,.17),-6.82,.54)
    badge("void",-7.17,rect(3.47,.93,.62,.86,.11,.17))


def newt(row):
    candy(row)
    # The ribbon tail twists up at the tip. Its ridge follows the bend.
    web("shade",1,1.37,1.43,[(-1.49,2.36),(1.29,2.45),(1.69,4.03),(4.82,5.86),
        (5.57,7.28),(5.09,9.23),(4.41,7.39),(1.17,6.19),(-.82,4.93)])
    web("base",1,1.66,1.21,[(-1.16,2.79),(1.16,2.67),(1.59,4.22),(4.69,6.02),
        (5.29,7.33),(5.11,8.79),(4.33,7.21),(1.41,5.94),(-.69,4.74)])
    for x,y,z,a in [(.34,4.44,2.64,-.54),(1.83,5.31,2.53,-1.02),
                    (3.47,6.12,2.39,-.91),(4.69,7.17,2.24,-.31)]:
        prism("light",rect(x,y,.88,1.79,.27,a),z,.81,"xy")
    loft([("shade",4.36,.27,1.68,2.87,2.14,.56),
          ("base",2.63,.06,1.71,4.49,3.29,.87),
          ("base",.71,0,1.87,4.33,3.42,.91),
          ("base",-1.53,0,2.13,5.38,3.66,.83)])
    loft([("belly",3.31,.18,.74,3.04,1.28,.48),
          ("belly",.4,0,.71,4.53,1.32,.47),
          ("belly",-2.79,0,1.01,5.32,1.74,.63)])
    loft([("shade",-1.04,0,2.67,5.48,3.71,1.06),
          ("base",-2.31,0,2.74,6.89,4.37,1.21),
          ("base",-3.88,0,2.68,6.92,4.13,.99),
          ("base",-4.66,0,2.57,6.16,3.59,.78),
          ("light",-4.93,0,2.37,5.53,2.71,.63)])
    loft([("belly",-2.31,0,1.27,6.02,2.11,.69),
          ("belly",-4.33,0,1.32,6.33,1.99,.65),
          ("belly",-5.04,0,1.59,5.44,1.49,.53),
          ("belly",-5.29,0,1.64,4.04,1.19,.42)])
    for s in SIDES:
        # Two fronds per cheek frame the sleepy half lids.
        for j in range(2):
            x,z = 3.08-j*.07,3.21-j*.88
            panel("shade",-1.82+j*.41,[(x-.64,z),(x+.16,z+.87),(x+1.61,z+1.33),
                  (x+1.31,z+.32),(x+.37,z-.49)],1.49,s,shift=(-s*.79,-.51))
            panel("light",-2.61+j*.41,[(x-.29,z+.09),(x+.9,z+.73),
                  (x+.52,z+.04),(x,z-.11)],.26,s)
        eye(3,s,1.61,-4.93,3.12)
        panel("base",-5.29,[(.51,3.85),(1.32,3.69),(2.71,3.61),(2.56,4.21),
              (1.93,4.51),(.99,4.34)],.38,s)
        box("shade",1.61*s,-5.5,3.74,2.09,.16,.17,angle=-.09*s)
        badge("belly",-5.22,rect(s*2.12,1.79,1.47,.73,.29),.72)
        blush(s,2.09,-5.14,1.78,1.11)
        badge("shade",-5.33,rect(s*.28,2.67,.17,.14,angle=.32*s),.47)
        # Crooked elbows and folded haunches carry separate three-toed feet.
        for rear in (False,True):
            y = 2.01 if rear else -1.44
            x = 3.38 if rear else 3.97
            loft([("shade",.39,s*(x-.36),y+.49,1.91,2.11,.42),
                  ("base",1.32,s*(x-.74),y+.26,2.43,2.39,.69),
                  ("base",2.31,s*(x-1.28),y-.03,2.46,2.23,.53),
                  ("light",2.62,s*(x-1.36),y-.16,1.65,1.61,.47)],"xy")
            loft([("light",-.16,s*x,y-.86,1.49,1.76,.39),
                  ("base",.71,s*x,y-.36,1.63,1.69,.42),
                  ("base",1.31,s*(x-.27),y+.47,1.26,1.39,.37)],"xy")
            prism("shade",rect(s*x,y-1.21,1.94,1.56,.49,s*.21),.03,.51,"xy")
            for j in (-1,0,1):
                u,v = s*(x+.69*j),y-2.01+abs(j)*.27
                prism("light",rect(u,v,.57,1.29,.15,s*j*.42),.05,.48,"xy")
                prism("belly",rect(u+s*j*.18,v-.43,.64,.64,.17 if not rear else 0),.19,.32,"xy")
        for j in range(3):
            prism("shade",rect(s*(1.47-.18*j),.11+1.01*j,.69,.74,.21,.27*s),
                  3.27-.09*j,.32,"xy")
    badge("ink",-5.41,[(-1.16,2.26),(-.72,2.16),(.81,2.16),(1.19,2.33),
          (.98,2.01),(-.9,1.99)],.36)
    # A comb of backward-curling drops, tallest at the brow.
    for j,(y,z,h) in enumerate([(-3.71,4.46,2.04),(-1.93,4.18,1.89),
                                (-.31,3.29,1.74),(1.31,3.16,1.33),(2.91,2.69,1.16)]):
        blade("shade",0,[(y,z-.46),(y+.23,z+.61*h),(y+1.12,z+h),
              (y+1.81,z+.91*h),(y+1.32,z+.49*h),(y+1.36,z-.57)],1.29-.09*j)
        blade("light",0,[(y+.19,z+.17*h),(y+.49,z+.59*h),(y+1.44,z+.86*h),
              (y+.91,z+.42*h)],1.51-.09*j)
    pearl(0,-3.36,5.59,1.19,"gold","ice")

    # A knuckled tail and a low plated spine balance the dropped lower jaw.
    web("ichor",1,1.52,2.49,[(-1.96,2.11),(1.91,2.08),(2.44,3.63),(5.54,5.33),
        (6.12,7.31),(5.09,10.83),(3.77,7.91),(.58,6.56),(-1.61,5.17)])
    for j,(x,y,a) in enumerate([(.27,4.23,-.59),(1.87,5.47,-1.07),
                               (3.74,6.38,-.87),(4.99,7.91,-.16)]):
        prism("ridge",rect(x,y,1.96,2.64,.37,a),2.71-j*.11,1.35,"xy")
        prism("teal",rect(x,y,.25,1.94,angle=a),3.39-j*.11,.11,"xy")
    loft([("shell",4.81,.22,1.79,4.12,3.07,.65),
          ("shell",2.79,0,1.84,5.31,4.17,.74),
          ("shell",-.31,0,2.09,5.81,4.49,.87),
          ("ichor",-2.69,0,2.48,7.82,5.54,.73)])
    loft([("shell",-1.04,0,2.66,7.31,4.97,.71),
          ("shell",-3.61,0,2.55,7.64,5.62,.64),
          ("ichor",-5.64,0,2.48,6.81,4.71,.61)])
    blade("shell",0,[(-4.31,4.29),(-4.19,6.51),(-2.68,7.31),(4.79,4.63),
          (5.07,2.51),(-.36,2.49)],1.89)
    for j in range(5):
        y,z = -4.09+j*1.79,6.31-j*.61
        blade("ridge",0,[(y,z-2.07),(y+.29,z+.61),(y+2.68,z+1.73),
              (y+1.94,z+.18),(y+2.42,z+.27),(y+1.59,z-1.71)],2.21-.09*j)
        blade("glow",0,[(y-.01,z-1.31),(y+.24,z+.69),(y+1.73,z+1.29),
              (y+.49,z+.46)],.27)
    for s in SIDES:
        for j in range(3):
            z = 4.67-j*1.27
            panel("ridge" if j%2==0 else "ichor",-1.46,[(2.22,z-.74),(3.41,z+.73),
                  (6.36-j*.31,z+1.66),(5.07,z-.21),(3.12,z-1.61)],3.14,s,
                  shift=(-.87*s,-.89))
            panel("teal",-3.08,[(3.29,z-.36),(5.43-j*.28,z+.91),(4.23,z-.13)],.17,s)
        for x,y in [(3.38,2.01),(3.97,-1.44)]:
            panel("shell",y,[(x-2.73,.57),(x-2.54,2.86),(x-.74,3.29),
                  (x+1.29,1.77),(x+1.52,-.47),(x-.93,-.31)],3.23,s)
            prism("ichor",rect(s*x,y-1.24,3.03,3.53,.54),.29,1.65,"xy")
            panel("ridge",y-.59,[(x-.91,1.74),(x+.49,3.03),(x+1.74,3.49),
                  (x+1.61,.73),(x+.57,.04)],2.49,s)
            for j in (-1,0,1):
                u,v = s*(x+j*1.03),y-2.53+abs(j)*.24
                box("shell",u,v,.03,.99,2.31,1.11,angle=-s*j*.23)
                fang(u,v-.91,.18,s*j*.36,-.97,.83,"enamel",.78,-1.12)
    # Behind the teeth the black throat folds down into the floor of the scoop.
    prism("void",rect(0,-.23,6.98,6.19,.92),-5.17,1.71)
    blade("void",0,[(-8.31,-3.54),(-5.61,-.91),(-3.72,.82),(-3.67,-1.47),
          (-6.94,-4.02)],5.86)
    panel("shell",-6.09,[(-3.74,1.59),(-2.17,2.04),(.47,1.83),(2.31,2.16),
          (3.81,1.32),(3.62,4.46),(.21,4.98),(-3.97,4.06)],1.84)
    panel("ridge",-6.97,[(-3.52,2.49),(-2.91,3.22),(-.67,3.41),(.11,3.82),
          (1.09,3.28),(3.53,2.78),(2.01,2.31),(-.24,2.12)],.47)
    panel("shell",-7.34,[(-3.56,-2.56),(-1.94,-3.29),(1.73,-3.31),(3.61,-2.42),
          (3.08,-4.16),(.47,-5.27),(-2.57,-4.73)],2.36,shift=(0,-.83))
    for s in SIDES:
        blade("ichor",s*3.12,[(-3.14,1.79),(-4.67,2.16),(-6.21,-1.41),
              (-8.69,-3.11),(-7.31,-4.51),(-4.02,-2.47)],1.34)
        blade("ridge",s*3.68,[(-3.17,1.73),(-4.71,2.44),(-5.07,.11),
              (-8.31,-3.33),(-6.26,-3.21),(-4.43,-1.41)],.76)
        prism("void",rect(-4.21,1.38,1.69,1.72,.39),4.09*s,.29,"yz")
        prism("teal",rect(-4.21,1.38,.61,.61,angle=.74),4.27*s,.16,"yz")
        panel("ridge",-8.47,[(.24,-4.39),(3.61,-3.24),(2.88,-4.71),
              (1.24,-5.81)],.77,s)
        z = 3.93+s*.29
        prism("void",rect(2.29*s,z,2.63,1.69,.36,s*.29),-7.05,.32)
        box("teal",2.11*s,-7.29,z,.26,.21,.82+s*.42,angle=-s*.32)
        panel("shell",-6.51,[(.21,z+.97),(1.79,z+.19),(3.61,z+.64),
              (4.46,z+2.47),(2.43,z+1.47),(2.11,z+1.96)],2.01,s)
        panel("glow",-7.54,[(1.69,z+.61),(3.42,z+1.46),(3.09,z+.94)],.13,s)
        for j in range(5):
            fang(3.12*s,-5.29-j*.61,.16-j*.83,-s*.74,1.46-.13*j,.53,
                 "enamel",.61,-.52)
        panel("glow",-.36,[(3.71,1.36),(4.36,2.74),(4.27,2.07),(4.76,2.54),
              (4.12,1.36)],.21,s)
    for j in range(-5,6):
        x = j*.56
        fang(x,-6.82,2.11-.05*abs(j),-.13*x,-(1.13,1.67,2.51)[j%3],.54,"tooth",.63,-.41)
        fang(x,-8.09,-3.51+.13*abs(j),-.21*x,(1.19,2.23,1.61,1.74)[j%4],.49,"tooth",.51,.29)
        if j<5:
            fang(x+.26,-6.34,2.04,-.07*x,-1.48+.54*(j%2),.43,"enamel",.53,.04)
            fang(x+.27,-7.43,-3.19+.11*abs(j),-.12*x,1.49-.48*(j%2),.42,"enamel",.54,.13)


def toad(row):
    candy(row,blue=row["palette"]["Accent"][1:])
    # Haunches flare behind a narrow waist and a low, overhanging muzzle.
    loft([("shade",-.29,0,.69,4.78,4.63,1.01),
          ("shade",.44,0,.55,6.26,5.57,1.19),
          ("base",1.87,0,.27,7.87,6.11,1.34),
          ("base",2.77,0,-.13,8.27,6.39,1.47),
          ("base",3.49,0,-.31,7.71,5.71,1.09),
          ("base",4.07,0,-.36,5.68,4.01,.94)],"xy")
    loft([("belly",1.89,0,1.11,5.57,2.61,.93),
          ("belly",-1.89,0,1.32,6.24,3.47,.99),
          ("belly",-2.84,0,1.37,5.31,3.56,.97),
          ("belly",-3.47,0,1.39,4.39,2.93,.82),
          ("belly",-3.58,0,1.47,3.79,2.49,.64)])
    for j,w in enumerate([2.39,3.29,3.58]):
        z = .59+.44*j
        badge("gold",-3.65,[(w*u,z+v) for u,v in
              [(-.5,.21),(-.27,-.04),(.27,-.04),(.5,.21),(.31,.29),(0,.16),(-.31,.29)]],.26)
    loft([("base",-2.51,0,3.14,4.87,1.92,.57),
          ("base",-3.29,0,3.11,4.01,1.47,.46),
          ("belly",-3.61,0,2.94,2.87,1.09,.37)],back=False)
    badge("cheek",-3.73,[(-.94,2.48),(-.47,2.81),(0,2.67),(.47,2.81),
          (.94,2.48),(.49,2.11),(-.47,2.11)],.24)
    badge("ink",-3.81,[(-.77,2.41),(-.28,2.59),(.32,2.59),(.77,2.41),
          (.29,2.32),(-.29,2.32)])
    badge("white",-3.84,rect(-.29,2.21,.29,.09))
    for s in SIDES:
        # Folded rear legs, knee caps and backward pointing webbed feet.
        loft([("shade",-.39,3.44*s,1.16,2.89,3.74,.71),
              ("shade",.51,3.64*s,1.24,3.17,4.01,.92),
              ("base",1.91,3.89*s,1.29,2.73,3.69,.82),
              ("base",2.67,3.79*s,1.44,2.36,2.81,.74),
              ("belly",2.96,3.83*s,1.67,1.46,1.77,.41)],"xy")
        web("shade",s,-.23,.46,[(2.61,1.18),(4.83,1.53),(5.21,3.41),
            (4.64,3.64),(4.28,3.29),(4.04,3.98),(3.43,3.89),(3.23,3.31),(2.87,3.24)])
        for j in range(3):
            prism("base",rect(s*(3.18+j*.79),3.36-.24*abs(j-1),.52,1.08,.17,
                  s*(1-j)*.32),-.01,.36,"xy")
        for j in range(3):
            prism("light" if j==1 else "shade",rect(s*(3.38+j*.43),1.82-.59*j,
                  .52,.59,.17),2.94-.12*abs(j-1),.34,"xy")
        # Forward-sloping arm, wrist cuff, then a fan of sticky pads.
        loft([("shade",-.21,3.18*s,-2.51,1.56,1.34,.41),
              ("base",.69,3.41*s,-2.14,1.66,1.71,.46),
              ("base",1.78,3.46*s,-1.83,1.57,1.89,.54),
              ("base",2.41,3.29*s,-1.59,1.42,1.66,.44)],"xy")
        prism("shade",rect(3.29*s,-2.51,1.84,1.45,.43),.56,.41,"xy")
        web("base",s,-.11,.53,[(2.26,-1.97),(4.01,-1.95),(4.28,-3.22),
            (3.83,-3.39),(3.58,-3.21),(3.46,-3.61),(2.94,-3.61),
            (2.81,-3.11),(2.56,-3.39),(2.17,-3.26)])
        for j in (-1,0,1):
            x,y = s*(3.11+j*.72),-3.26+.21*abs(j)
            prism("belly",rect(x,y,.76,.91,.21,.31*j*s),-.14,.49,"xy")
            prism("base",rect(x,y,.57,.64,.16,.31*j*s),.13,.21,"xy")
        # Eye towers lean out of the crown, narrowing to a tilted cap.
        loft([("shade",1.71,s*2.34,3.71,2.49,1.91,.47),
              ("base",.33,s*2.26,4.11,3.34,3.29,.81),
              ("base",-1.09,s*2.17,4.53,3.58,3.69,.91),
              ("base",-2.58,s*2.15,4.69,3.32,3.37,.81),
              ("base",-3.19,s*2.11,4.71,2.93,2.96,.71)])
        prism("base",rect(s*2.09,-1.66,2.18,2.47,.53,s*.16),6.19,.52,"xy")
        prism("light",rect(s*2.24,-1.74,1.51,1.94,.39,s*.27),6.47,.23,"xy")
        eye(0,s,2.11,-3.19,4.72)
        badge("belly",-3.42,rect(s*2.73,3.01,1.68,.84,.32),1.02)
        blush(s,2.72,-3.34,3.03,1.26)
        badge("white",-3.56,rect(s*2.96,3.07,.12,.19,angle=-.31))
        badge("shade",-3.65,rect(s*.51,3.31,.27,.19,angle=s*.31),.41)
        for j,(y,z) in enumerate([(-2.34,4.62),(-1.58,4.19),(-.84,4.69)]):
            prism("shade",rect(y,z,.77,.79,.21),s*3.81,.37,"yz")
            prism("light",rect(y,z,.48,.49,.14),s*4.01,.16,"yz")
        for j in range(3):
            x,y = s*(.68+.61*j),2.52-.24*j
            prism("shade",rect(x,y,1.21,1.49,.34),3.71-.13*j,.61,"xy")
            prism("light",rect(x,y,.78,1.04,.29),4.07-.13*j,.24,"xy")
    loft([("base",3.61,0,.55,4.34,2.81,.63),
          ("base",5.19,0,.33,3.54,2.17,.49),
          ("shade",5.97,-.18,.41,2.87,1.72,.43)],"xy")
    # Interlocking soda bubbles with two-tone rims.
    for x,y,z,w in [(-1.61,.84,6.86,2.02),(-.18,.71,7.51,1.54),(1.01,.56,6.57,1.52)]:
        pearl(x,y,z,w)
    # The two banks of the split flare out from a buried black throat.
    panel("shell",.10,[(-4.28,-.54),(4.28,-.54),(4.28,4.45),(4.04,6.45),
          (2.4,6.91),(-3.2,6.71),(-4.09,6.4),(-4.28,4.3)],7.44)
    panel("ichor",1.24,[(-2.81,5.86),(-2.81,7.95),(-.91,7.95),(-.91,8.36),
          (1.13,8.36),(1.13,7.47),(2.25,7.47),(2.25,5.86)],2.92)
    for i,(x,z) in enumerate([(-2.06,8.52),(-.39,9.13),(.71,8.87),(1.72,7.96)]):
        blade("ridge" if i%2 else "shell",x,[(-.41,6.31),(.09,z-.57),(2.17,z),
              (1.93,z-.75),(3.54,z-.94),(3.14,5.92)],1.54 if i==0 else 1.03)
        blade("glow",x,[(.06,z-.66),(.34,z-.72),(.74,6.43),(.38,6.67)],.13)
    panel("void",-3.89,[(0,-1.26),(-3.62,1.41),(-3.48,5.22),(-1.81,7.12),
          (0,7.66),(2.1,6.82),(3.66,4.41),(3.49,1.63)],.96)
    for s in SIDES:
        box("shell",s*3.8,1.11,1.14,2.95,4.36,3.43)
        for j in range(3):
            y = 2.83+.68*j
            z = 7.33-1.34*j
            panel("ridge" if j==1 else "shell",y,[(.15,z-2.32),(.11,z-.42),
                  (.88,z+.8),(1.21,z-.14),(2.43,z+.14),(3.62,z-1.33),
                  (2.47,z-1.17),(1.34,z-2.39)],1.39,s,shift=(0,.64))
            panel("glow",y+.72,[(.59,z-.15),(1.39,z-.91),(1.03,z-.97),
                  (1.46,z-1.88),(.71,z-.82),(1.04,z-.76)],.11,s)
        panel("ichor",3.23,[(2.01,.18),(3.44,3.47),(5.15,2.78),
              (5.72,-.57),(3.34,-.78)],1.64,s)
        box("shell",s*4.23,4.16,-.38,2.61,1.74,.88)
        panel("ridge",1.27,[(3.15,1.47),(3.98,3.65),(5.38,4.12),
              (5.9,1.19),(5.25,-.33),(4.49,.45)],3.41,s)
        box("ichor",3.22*s,-2.53,-.32,2.41,2.61,.98)
        # Forearms bend around the jaw hinge and end in three hooked digits.
        panel("shell",-2.77,[(3.44,3.67),(4.62,4.16),(6.31,1.53),(5.08,.38),
              (4.51,2.07)],3.75,s)
        panel("ridge",-4.51,[(4.69,1.14),(5.43,2.37),(6.55,2.75),
              (6.18,-.69),(4.36,-.75)],2.51,s)
        for j in range(3):
            x = s*(4.54+j*.85)
            y = -6.27+.35*j
            box("shell",x,y,-.41,.79,2.43,.89,angle=s*(.21*j-.2))
            fang(x,y-1.03,-.35,s*(j-1)*.39,-.88,.66,"enamel",.68,-.78)
        panel("ichor",-4.93,[(0,7.74),(.83,6.19),(1.57,5.76),(2.32,4.22),
              (2.91,3.37),(2.39,1.51),(1.79,1.21),(.46,-1.23),
              (2.25,-.94),(4.27,.88),(4.93,3.75),(4.21,6.72),
              (3.37,7.68)],2.93,s,shift=(s*.56,.12*s))
        panel("shell",-5.93,[(.76,-1.17),(2.21,-.97),(4.33,.86),(4.99,4.37),
              (3.47,3.39),(2.86,1.22),(2.11,.89)],1.46,s)
        panel("ridge",-6.41,[(3.46,3.21),(5.36,4.73),(4.61,1.72),
              (2.88,.76)],.95,s)
        panel("glow",-6.93,[(3.29,1.49),(4.46,2.59),(4.09,2.54),
              (4.91,3.98),(3.74,2.17),(4.07,2.23)],.15,s)
        panel("shell",-5.32,[(.58,7.08),(1.63,5.91),(3.33,3.48),
              (4.74,4.16),(4.49,7.35),(3.56,8.29),(1.76,7.69)],2.43,s)
        z = 5.64+s*.18
        prism("void",rect(3.27*s,z,2.49,1.91,.39,s*.38),-6.57,.22)
        box("teal",3.03*s,-6.71,z-.07,.29,.125,1.04+s*.21,angle=-s*.14)
        box("glow",3.63*s,-6.72,z+.12,.16,.14,.39)
        panel("ridge",-6.51,[(.58,7.21),(1.86,5.36),(4.69,6.81),
              (4.88,8.49+s*.38),(3.24,7.51),(1.93,6.59)],1.11,s)
        # Stagger the pale outer knives against shorter violet teeth down the gullet.
        for j,(x,z,dx,dz) in enumerate([
                (.78,6.84,-.51,-1.36),(1.34,6.19,-.75,-1.73),
                (1.91,5.71,-.86,-1.36),(2.23,5.01,-1.41,-1.26),
                (2.68,4.35,-1.02,-.58),(3.05,3.77,-1.63,-.51),
                (3.11,3.07,-1.08,.14),(2.92,2.39,-1.58,.69),
                (2.71,1.66,-.91,.57),(2.21,1.27,-1.31,1.31),
                (1.75,.71,-.88,.93),(1.31,.04,-.85,1.86),(.73,-.65,-.46,1.21)]):
            fang(s*(x+.19),-6.18,z+s*.12,s*(dx-.19),dz,.61,"tooth",.59,-.29)
            if j%2:
                fang(s*(x+.14),-5.13,z+.24,s*(dx*.84-.55),dz*.93,.53,"enamel",.67,-.26)
    box("glow",-.14,-4.43,3.12,.24,.17,1.39,angle=-.12)
    box("teal",.29,-4.43,3.44,.12,.19,.54)


def perch(row):
    candy(row,blue="74CFFF")
    # A high shoulder pinches down to three offset tail cuffs.
    loft([("shade",5.24,1.21,2.61,2.27,2.37,.53),
          ("shade",4.01,.41,2.63,3.89,3.49,.76),
          ("base",2.78,.04,2.71,5.41,4.34,1.03),
          ("base",1.11,0,2.76,6.81,5.42,1.29),
          ("base",-.94,0,2.81,7.21,5.71,1.23),
          ("base",-2.37,0,2.78,6.99,5.33,1.11),
          ("base",-3.14,0,2.71,6.27,4.83,.87),
          ("base",-3.39,0,2.67,5.53,4.19,.74)])
    loft([("belly",3.17,.21,1.23,4.31,1.32,.47),
          ("belly",1.33,0,1.04,5.93,2.07,.69),
          ("belly",-.87,0,1.01,6.97,2.27,.81),
          ("belly",-2.71,0,1.02,6.53,2.18,.82),
          ("belly",-3.37,0,1.19,5.43,2.09,.73),
          ("belly",-3.55,0,1.44,4.23,1.61,.56)])
    for j,(x,y,w,h) in enumerate([(.47,3.72,4.23,3.71),(.81,4.26,3.37,3.09),
                                   (1.51,4.95,2.01,2.33)]):
        prism("shade" if j==1 else "light",rect(x,2.64,w,h,.54),y,.53)
    blade("shade",2.03,[(4.42,2.04),(4.47,3.65),(7.51,5.94),(9.82,6.62),
          (7.28,2.58),(9.61,-1.37),(7.19,-.57)],1.38)
    for s in SIDES:
        for role,w,pts in [
                ("base",1.49,[(4.99,.21),(6.18,2.11),(8.37,3.21),(7.22,1.27),(6.41,.27)]),
                ("light",1.56,[(5.34,.34),(7.51,2.66),(9.68,3.77),(8.41,2.22),(7.33,1.88)]),
                ("belly",1.66,[(6.14,.18),(8.17,1.71),(7.38,.57)]),
                ("blue",1.79,[(7.58,2.17),(9.22,3.44),(8.39,2.34)])]:
            blade(role,2.03,[(y,2.62+s*z) for y,z in pts],w)
        prism("ice",rect(9.03,2.62+s*3.39,.77,.76,angle=.55*s),2.04,1.89,"yz")
    prism("shade",rect(0,-.11,4.43,3.87,.81),5.33,.61,"xy")
    prism("light",rect(0,.11,3.32,3.79,.61),5.69,.39,"xy")
    # Swept dorsal rays and a curled strand of mist on each face of the web.
    blade("shade",0,[(-1.72,5.49),(-.21,7.73),(3.29,7.73),(2.61,6.46),
          (3.62,6.63),(2.31,4.87)],1.25)
    for j in range(3):
        y,z = -1.83+j*1.34,8.78-j*.75
        blade("light" if j!=1 else "belly",0,[(y,5.46),(y+1.32,z-.44),
              (y+2.02,z),(y+1.17,5.27)],1.73-j*.08)
        blade("blue",0,[(y+.41,5.81),(y+1.34,z-.63),(y+1.05,5.81)],1.81-j*.08)
    pearl(0,-.11,8.46,.91,"gold","ice")
    for s in SIDES:
        blade("ice",s*.745,[(-1.09,6.41),(-.48,7.19),(.53,7.19),(.94,6.73),
              (.56,6.37),(.09,6.37),(.32,6.69),(-.29,6.69),(-.71,6.12),
              (1.49,6.12),(1.94,6.63),(2.74,6.63),(1.83,5.81),(-.89,5.81)],.19)
        # Stepped gill flaps with three graduated vent slits and a row of scales.
        for j in range(3):
            x,y = 3.39+.07*(j%2),-2.86+j*.83
            blade("light" if j==1 else "shade",s*x,[(y,4.02),(y+.69,4.77),
                  (y+1.41,3.56),(y+1.31,2.68),(y+.64,1.81),(y+.59,3.27)],.53)
            blade("belly",s*(x+.26),[(y+.54,4.27),(y+1.04,3.49),(y+.84,2.71),
                  (y+.79,3.54)],.11)
            prism("belly",rect(y+.51,1.16,.97,1.14,.28),s*(x-.17),.48,"yz")
        for j,(x,y,z) in enumerate([(3.35,.11,4.17),(3.26,.85,3.59),(3.07,1.61,3.89),
                                    (2.96,2.06,2.85),(2.55,2.76,3.16),(2.51,2.93,2.14)]):
            prism("belly" if j%2 else "light",rect(y,z,.78,.78,.12,pi/4),s*x,.39,"yz")
        for role,z,h,outline in [
                ("shade",2.13,1.14,[(3.18,-1.49),(4.57,-.84),(5.55,2.21),(4.29,1.86),(3.11,.62)]),
                ("base",2.43,.69,[(3.31,-1.29),(4.53,-.73),(5.47,1.83),(4.62,1.44),(3.56,.41)]),
                ("light",2.64,.55,[(3.46,-1.13),(4.58,-.58),(5.49,2.07),(4.76,1.26)]),
                ("belly",1.77,.39,[(3.47,-.62),(4.62,.14),(5.04,2.17),(4.31,1.72)])]:
            web(role,s,z,h,outline,(-.18,-.17))
        box("ice",s*5.18,2.01,2.52,.59,.61,.59,angle=-s*.72)
        eye(1,s,1.66,-3.39,3.34)
        badge("belly",-3.62,rect(2.11*s,1.78,1.51,.78,.26),.61)
        blush(s,2.12,-3.53,1.79,1.09)
        badge("white",-3.76,rect(s*2.33,1.83,.12,.17,angle=-.31))
        for j in range(2):
            badge("ice",-3.47,rect(s*(.36+j*.23),3.91+j*.29,.21,.21,angle=pi/4),.36)
    loft([("belly",-3.18,0,2.17,2.33,1.66,.48),
          ("belly",-3.61,0,2.26,1.83,1.53,.49),
          ("light",-3.81,0,2.32,1.41,1.23,.37)],back=False)
    badge("cheek",-3.89,rect(0,2.33,1.27,1.03,.32))
    badge("ink",-3.96,rect(0,2.33,.71,.54,.19))
    badge("white",-4.02,rect(-.23,2.69,.26,.11),.19)
    # The perch has a high sail, a narrow caudal stalk and a fork of saber plates.
    blade("shell",0,[(-3.68,-.24),(-3.68,5.48),(-2.04,5.89),(2.42,5.63),
          (4.27,4.91),(4.27,.16),(2.22,-.28)],7.52)
    box("ichor",0,0,5.44,5.38,4.38,1.11)
    box("shell",.61,4.35,2.67,3.97,2.28,3.25)
    blade("ichor",2.02,[(3.76,1.59),(4.03,3.82),(7.19,6.24),(10.82,7.43),
          (7.69,2.55),(10.42,-1.99),(7.04,-.93)],2.12)
    for s in SIDES:
        blade("ridge",2.11,[(5.31,2.63+s*.64),(7.26,2.63+s*3.53),
              (11.43,2.63+s*5.13),(8.12,2.63+s*2.16)],2.29)
        blade("teal",3.29,[(6.88,2.63+s*1.94),(7.82,2.63+s*3.19),
              (10.34,2.63+s*4.48)],.12)
    blade("shell",0,[(-2.14,5.61),(-.49,7.96),(3.55,7.96),(3.21,6.84),
          (4.53,7.26),(2.74,5.13)],1.69)
    for j in range(4):
        y = -2+j*1.53
        z = (9.84,9.32,8.67,7.39)[j]
        blade("ridge" if j%2==0 else "ichor",0,[(y,5.54),(y+1.41,z-.72),
              (y+2.93,z),(y+1.65,5.28)],2.13-j*.09)
    for s in SIDES:
        fin_start = len(parts["_TrueForm"][0])
        prism("shell",[(s*x,y) for x,y in [(2.88,-2.16),(4.89,-1.11),
              (6.67,4.36),(4.64,2.76),(3.06,1.28)]],2.24,1.59,"xy")
        prism("ridge",[(s*x,y) for x,y in [(3.71,-1.34),(5.12,-.14),
              (6.91,4.94),(5.26,3.22)]],2.27,1.93,"xy")
        prism("ichor",[(s*x,y) for x,y in [(3.19,-1.11),(5.03,.07),(5.74,4.07),
              (4.31,2.89)]],1.28,.54,"xy",shift=(-s*.34,-.16))
        sweep_tip(fin_start,2.27,2.67,2.23,1.81)
        prism("shell",[(s*x,y) for x,y in [(3.02,-1.76),(4.85,-.97),
              (5.84,2.49),(4.04,2.33),(3.01,1.09)]],2.23,1.44,"xy")
        panel("ridge",.39,[(3.64,1.78),(4.37,3.31),(6.82,4.25),
              (5.59,2.72),(6.41,2.84),(5.04,1.68)],1.29,s,shift=(-s*1.06,-.43))
        panel("teal",-.29,[(4.27,2.81),(5.64,3.62),(4.78,2.75)],.18,s)
        blade("ichor",3.77*s,[(-3.91,1.51),(-3.83,5.46),(-.63,6.18),
              (1.43,5.51),(-.42,4.46),(.32,4.08),(-2.23,2.29)],.68)
        for j in range(3):
            y = -3.33+.94*j
            blade("glow",4.13*s,[(y,4.85),(y+.85,5.23),(y+.33,4.45),
                  (y+.57,4.41),(y-.27,3.15),(y+.13,4.29),(y-.14,4.21)],.1)
    # Divergent jaw beams enclose a wedge of darkness behind the two palisades.
    box("void",0,-3.84,2.81,7.49,.66,5.74)
    for k in SIDES:
        z = 2.71+k*3.06
        panel("shell",-6.02,[(-3.84,z-k*.63),(-3.72,z+k*.74),
              (-2.52,z+k*1.21),(2.66,z+k*1.21),(3.72,z+k*.81),
              (3.84,z-k*.63),(2.63,z-k*.58),(2.21,z-k*.19),
              (-2.11,z-k*.19),(-2.55,z-k*.58)],5.23,shift=(0,1.65*k))
        panel("ichor",-6.18,[(-3.32,z-k*.47),(-2.67,z-k*.62),
              (0,z-k*.34),(2.33,z-k*.61),(3.38,z-k*.38),
              (3.27,z+k*.17),(-3.18,z+k*.17)],4.61,shift=(0,1.43*k))
        for j in range(-5,6):
            x = .57*j
            h = (1.79,1.09,2.35,1.31,1.67)[(j+2*k)%5]
            fang(x,-8.38,z+k*(.49-.07*abs(j)),-x*.19,-k*h,.47,
                 "tooth",.49,.31)
            if j<5:
                fang(x+.27,-7.56,z+k*(.14-.06*abs(j)),-x*.14,
                     -k*(1.13+.58*(j%2)),.39,"enamel",.44,.32)
        for s in SIDES:
            for j in range(6):
                fang(3.35*s,-7.83+j*.65,z-k*(.55+j*.19)+k*.59,
                     -s*(.41+j*.08),-k*(1.32+.54*((j+k)%3==0)),.52,
                     "tooth" if j%2==0 else "enamel",.57,.32)
    for s in SIDES:
        blade("void",3.35*s,[(-7.07,5.87),(-3.48,5.3),(-3.45,.24),
              (-6.62,-.14),(-5.38,2.44)],.66)
        for j in range(3):
            y = -6.64+j*.54
            fang(s*3.69,y,5.53-.61*j,-s*.21,-1.46+.27*j,.41,"enamel",.51,-.72)
            fang(s*3.61,y,.01+.54*j,-s*.25,1.31-.29*j,.44,"enamel",.51,-.61)
        blade("shell",3.68*s,[(-7.51,6.08),(-5.37,2.51),(-6.78,-.46),
              (-3.99,-.04),(-2.77,3.51),(-3.46,5.82)],.71)
        blade("ridge",3.89*s,[(-5.57,3.28),(-4.53,5.93),(-1.84,6.87),
              (-3.73,4.31)],.81)
        panel("ridge",-7.94,[(1.03,6.92),(2.25,6.17),(3.86,5.53),
              (4.21,7.91),(2.84,7.35)],1.79,s)
        prism("void",rect(2.86*s,6.78+s*.12,1.63,1.23,.33,s*.29),-8.89,.28)
        box("teal",2.79*s,-9.07,6.62+s*.07,.33,.13,.36,angle=.27)
        panel("shell",-8.76,[(1.24,6.39),(1.61,7.31),(4.36,8.42),
              (3.82,7.51),(2.22,6.87)],1.07,s)
        panel("ridge",-8.21,[(.42,-1.08),(3.61,-.46),(4.21,-.02),
              (3.26,-2.32),(2.13,-2.69)],1.16,s)
    # Broken antenna bends forward over the maw.
    blade("ichor",-.29,[(-5.09,6.5),(-6.34,9.39),(-8.63,10.28),(-9.84,9.09),
          (-9.57,8.88),(-8.51,9.69),(-6.67,8.91),(-5.92,6.68)],.48)
    prism("teal",rect(-.29,8.82,.92,1.13,.21),-9.76,.85)


def jelly():
    start(base="FF9BD6*",shade="F255A4*",light="AA72F0*",belly="FFE3A0*",
          iris="AD50C8",cheek="FF5085",blue="50D8F9",violet="7452D6")
    # Flared skirt, soft shoulders, then two narrower tiers of crown bricks.
    layers([("light",-.21,rect(0,0,7.69,5.88,.92)),
            ("light",.41,rect(0,0,8.72,6.34,1.01)),
            ("shade",1.26,rect(0,0,8.64,6.39,.93)),
            ("base",2.12,rect(0,0,7.78,6.12,.81)),
            ("base",3.64,rect(0,0,7.51,6.12,.72)),
            ("base",4.31,rect(0,0,6.48,5.46,.71))])
    prism("shade",rect(0,0,6.51,5.19,.68),4.28,.32,"xy")
    layers([("base",4.39,rect(0,0,6.18,4.88,.91)),
            ("base",4.88,rect(0,0,6.18,4.88,.91)),
            ("base",5.38,rect(0,0,4.24,3.87,.64))],back=False)
    prism("belly",rect(-.38,-.16,2.87,2.48,.52),5.42,.39,"xy")
    prism("base",rect(-.41,-.22,2.23,1.96,.53),5.72,.39,"xy")
    # Scallops wrap around the corners. Alternate the aprons and pearl settings.
    for s in SIDES:
        for side in (False,True):
            count = 1 if side else 2
            for j in range(-count,count+1):
                x = j*(1.81 if side else 1.59)
                z = .49-.24*(j%2)
                rim = [(x+u,z+v) for u,v in [(-.78,.66),(.78,.66),(.78,.02),
                       (.46,-.49),(-.43,-.49),(-.78,-.08)]]
                d = (4.0 if side else 2.99)-(.31 if not side and abs(j)==2 else 0)
                plane = "yz" if side else "xz"
                prism("belly",rim,d*s,.73,plane)
                prism("base" if j%2 else "shade",[(x+.95*(u-x),z+.32+(v-z)*.86) for u,v in rim],
                      (d+.05)*s,.82,plane)
                prism("gold" if j%2 else "ice",rect(x,z+.02,.43,.43,angle=pi/4),
                      (d+.46)*s,.19,plane)
        for j in range(3):
            y = -1.62+j*1.61
            blade("shade",(3.68+.04*(j%2))*s,[(y-.74,3.68),(y+.71,3.68),(y+.87,2.14),
                  (y+.31,1.56),(y-.36,1.56),(y-.88,2.28)],.55)
            prism("belly",rect(y,2.74+.29*(j%2),.64,.64,angle=pi/4),s*3.98,.17,"yz")
        eye(2,s,1.77,-3.06,2.96)
        badge("shade",-3.19,rect(2.29*s,1.93,1.54,.69,.27),.29)
        blush(s,2.29,-3.2,1.93,1.17)
        badge("white",-3.42,rect(2.49*s,1.95,.12,.17,angle=-.31))
        box("shade",s*1.46,-2.91,4.16,.78,.4,.21,angle=-s*.23)
        for j in range(2):
            badge("white",-3.13,rect(s*(.46+j*.33),3.78+j*.21,.17,.17,angle=pi/4),.42)
    badge("ink",-3.29,[(-.53,2.41),(-.17,2.29),(0,2.37),(.17,2.29),(.53,2.41),
          (.44,2.11),(.19,1.99),(-.19,1.99),(-.44,2.11)],.32)
    badge("cheek",-3.34,rect(0,2.12,.39,.16))
    # The knot sits over folded loops, split streamers and a faceted pearl.
    for s in SIDES:
        def ribbon(role,y,d,pts):
            prism(role,[(1.29+s*u,5.00+v+s*u*.12) for u,v in pts],y,d)
        ribbon("violet",-2.66,.51,[(0,.07),(.53,.08),(1.23,-1.21),
               (.74,-1.03),(.45,-1.39)])
        ribbon("blue",-2.81,.77,[(0,-.26),(1.06,-.83),(1.54,-.49),
               (1.54,.51),(1.13,.84),(0,.28)])
        ribbon("ice",-3.19,.21,[(.24,-.12),(1.11,-.51),(1.39,-.29),
               (1.39,.38),(1.15,.62),(.24,.14)])
        ribbon("blue",-3.32,.13,[(.34,.07),(1.02,-.27),(1.24,.03),(1.06,.34)])
    prism("gold",rect(1.29,5.00,1.27,1.26,.31,.17),-3.24,.67)
    badge("white",-3.67,rect(1.29,5.00,.84,.84,.23),.17)
    badge("ice",-3.72,rect(1.41,4.83,.28,.19))
    # Stagger the six candy curls in depth, length and bend direction.
    for s in SIDES:
        for y,h,path,extra in [
                (-1.57,3.44,[1.25,1.03,1.28,.85,1.02,1.32],0),
                (-.27,2.44,[2.92,2.75,3.03,3.75,3.94,4.29],.18),
                (1.79,2.77,[1.74,2.07,1.96,2.28,2.38,1.91],.36)]:
            levels = [.03,-.87,-1.51,-h,-h-.89,-h-(1.84-.31*s+extra)]
            widths = [1.19,.91,.98,.94,.88,.63]
            for k,role in enumerate(("light","base","light","shade","base")):
                a,b = path[k:k+2]
                t,u = levels[k:k+2]
                w,v = widths[k]/2,widths[k+1]/2
                panel(role,y,[(a-w,t),(a+w,t),(b+v,u),(b-v,u)],1.04+.09*(k%2),s)
            for k in (2,4):
                box("belly",s*path[k],y,levels[k],1.07,1.21,.27,angle=s*(.13 if k==2 else -.18))
            panel("base",y-.54,[(path[2]-.21,-1.74),(path[2]+.13,-1.74),
                  (path[3]+.21,-h+.15),(path[3]-.08,-h+.15)],.11,s)
            x,z = s*path[-1],levels[-1]
            prism("ice",rect(x,z-.23,.82,1.03,.21),y,1.01)
            badge("white",y-.56,rect(x-.13,z-.09,.21,.19))
    # The bell overhangs a recessed black chamber on all four sides.
    prism("void",rect(0,0,9.19,7.18,.91),1.87,4.63,"xy")
    prism("ichor",rect(0,0,8.17,6.94,.63),4.16,1.38,"xy")
    prism("shell",rect(.05,-.17,6.42,6.32,.72),5.14,1.81,"xy")
    prism("ridge",rect(-.26,-.26,4.24,4.69,.61),6.01,.83,"xy")
    # A chipped off-center crown breaks up the stepped top.
    panel("shell",-1.07,[(-2.58,5.26),(-1.38,6.82),(.94,7.09),
          (1.84,5.81),(.11,5.67)],3.91)
    panel("ichor",-3.82,[(-5.28,1.73),(-4.58,4.16),(-2.68,6.12),(-1.38,6.73),
          (1.52,6.44),(3.72,5.19),(5.47,1.38),(2.53,3.24),
          (.39,2.71),(-.89,3.13),(-2.91,2.27)],1.96)
    for s in SIDES:
        # Stagger separate shingles over the rim, leaving a torn edge.
        for j in range(4):
            y = -3.08+j*2.18
            z = (.17,-.68,.53,-.91)[j]+s*.32
            panel("shell" if j%2 else "ridge",y,[(2.04,5.88),(3.14,5.91),
                  (4.67,4.34),(5.92,z+.86),(5.97,z-.63),(4.88,z+.82),
                  (4.46,z+.51),(3.47,3.96)],2.32,s,shift=(s*.35,-.47))
            panel("ichor",y,[(4.44,3.11),(5.18,2.78),(5.94,z-.41),
                  (5.29,z-.04),(5.44,z-1.48),(4.29,z-.17)],1.87,s)
        blade("shell",s*2.17,[(1.18,5.21),(2.87,5.64),(4.14,3.61),
              (5.22,-.34),(4.02,.56),(3.11,2.46)],4.61)
        for j in range(3):
            x = s*(.58+1.47*j)
            z = -.41+(j%2)*1.23+s*.37
            blade("ridge" if j==1 else "ichor",x,[(2.17,4.88),(3.81,3.99),
                  (5.33,z),(4.76,z+.45),(4.54,z-.59),(3.38,1.19)],1.34)
            fang(x,3.73,.21,-.42*s,-1.87-.33*j,.69,"enamel",.65,.42)
        panel("shell",-4.57,[(2.37,4.87),(3.39,5.17),(5.16,3.77),
              (6.06,-1.16),(4.91,.15),(4.62,-.64),(3.84,1.77)],2.07,s)
        panel("ridge",-4.84,[(1.18,5.96),(2.21,6.28),(4.47,4.09),
              (5.23,1.19),(3.64,2.62),(3.52,1.78),(2.21,4.31)],1.75,s)
        panel("glow",-5.76,[(2.42,5.59),(3.85,4.08),(3.53,4.12),
              (4.63,2.18),(3.13,4.28),(3.57,4.19)],.13,s)
        panel("ichor",-4.02,[(3.17,3.21),(4.17,3.77),(5.31,-.76),
              (4.08,-2.26),(3.98,-.84),(3.33,-1.28)],1.69,s)
        for j in range(4):
            fang(s*(3.88+.22*(j%2)),-4.12+j*1.78,.15,-s*.38,
                 -2.45+.71*(j%3),.68,"enamel",.72,-.11)
    panel("shell",-4.92,[(-3.59,2.56),(-2.38,5.94),(-.93,6.62),
          (.84,5.71),(2.18,6.03),(3.51,2.17),(1.7,3.38),
          (.89,2.69),(.08,3.41),(-1.27,2.22),(-1.52,3.08)],1.92)
    panel("ridge",-5.63,[(-2.83,3.63),(-1.46,6.09),(-.79,6.52),
          (.31,5.89),(1.94,5.51),(2.51,3.52),(.17,4.86),
          (-.83,3.03),(-1.12,4.32)],.91)
    panel("glow",-6.13,[(-1.22,6.23),(-.41,5.64),(-.96,5.41),
          (-.31,4.12),(-1.36,5.49),(-.82,5.71)],.12)
    # Only the eyes project from the dark recess. Unequal lengths avoid a regular grille.
    for x,z,w,h,a,r in [(-3.06,1.01,.24,.69,-.26,"glow"),
                         (-2.23,1.46,.37,1.24,-.17,"teal"),
                         (-1.45,.94,.17,.53,.1,"teal"),
                         (-.47,1.38,.65,1.97,-.09,"teal"),
                         (.61,1.06,.21,.77,.08,"glow"),
                         (1.51,1.56,.39,1.38,.21,"teal"),
                         (2.34,1.21,.19,.65,.18,"teal"),
                         (2.97,.84,.23,.47,.25,"glow")]:
        prism(r,rect(x,z,w,h,w*.29,a),-3.68,.34)
        if w>.32:
            box("void",x,-3.88,z,.115,.12,h*.79,angle=a)
    for j in range(-5,6):
        x = j*.63
        z = -.21+.12*(j%3)+.025*abs(j)
        fang(x,-3.32,z,-.041*j,-(.91,2.16,1.37,1.65,1.11)[j%5],
             .57,"tooth",.67,-.54)
        fang(x+.16,-2.86,-.23,-.11*j,-1.37-.74*(j%2),.41,"enamel",.45,-.17)
    for s in SIDES:
        # Each inner leg encloses its candy counterpart down through the end cap.
        for j,(x,y,u,h) in enumerate([(1.19,-1.57,.98,3.44),(2.87,-.27,3.89,2.44),
                                       (1.87,1.79,2.34,2.77)]):
            panel("ichor",y,[(x-.77,.27),(x+.77,.27),(x+.77,-1.47),
                  (u+.76,-h+.17),(u+.76,-h-.97),(u-.72,-h-.97),
                  (u-.72,-h-.09),(x-.77,-1.73)],1.56,s)
            end = -h-3.76+s*.72-.66*j
            v = u+(.92,1.38,-1.32)[j]
            panel("shell",y,[(u-.71,-h+.22),(u+.78,-h-.21),
                  (u+.78,-h-1.16),(v+.46,end),(v-.54,end-.22),
                  (u-.79,-h-1.21)],1.44,s)
            box("ridge",s*u,y,-h-.58,1.68,1.75,.61,angle=-s*.21)
            panel("glow",y-.92,[(u-.69,-h-.33),(u+.67,-h-.64),
                  (u+.62,-h-.81),(u-.62,-h-.43)],.12,s)
            fang(s*v,y,end+.11,-s*(.91-.61*j),-1.71+.23*j,.91,"ridge",1.23,-.68)
            fang(s*(v+.13),y,end+.41,.96*s,-.53,.54,"ichor",.76,-.24)
        # Narrow feelers kink past the heavy legs, then curl back toward the prey.
        y = -2.77
        x = 2.57+s*.21
        h = -9.81+s*.84
        panel("ichor",y,[(x-.59,-.21),(x+.49,-.19),(x+1.48,-3.17),
              (x+.39,-5.23),(x+1.63,-7.22),(x+.87,h),(x+.17,h+.14),
              (x+.73,-7.31),(x-.56,-5.12),(x+.53,-3.09)],.77,s)
        panel("ridge",y-.27,[(x+.31,-6.36),(x+1.72,-7.11),(x+2.28,-6.83),
              (x+.95,-8.38),(x+.89,-7.58)],.49,s)
        fang(s*(x+.57),y,h+.12,-1.63*s,-.83,.68,"ridge",.72,-.72)
        fang(s*(x+.56),y,h+.19,.44*s,-1.49,.51,"ichor",.56,-.52)
        for u,z in [(x+1,-3.11),(x-.05,-5.19),(x+1.19,-7.29)]:
            box("teal",s*u,y-.41,z,.42,.13,.15,angle=s*.44)
        # Outer limbs trail in different planes, with reversed hooks at the elbows.
        for j,y in enumerate((-3.21,1.56)):
            z = -3.48+s*.42+j*1.51
            x = 6.39+1.09*j
            u = x-.87+s*.37
            panel("shell",y,[(4.19,.54),(5.29,.87),(x+.83,z+.59),
                  (x+.58,z-.71),(u+.42,z-2.84),(u-.65,z-2.94),
                  (x-.79,z+.07),(4.01,-.95)],1.29,s,shift=(s*.16,.41))
            panel("ridge",y-.16,[(x-.92,z+.68),(x+.81,z+1.13),
                  (x+1.57,z+1.86),(x+.76,z-.48),(x-.58,z-.91)],1.42,s)
            panel("teal",y-.91,[(x-.62,z+.36),(x+.93,z+1.02),
                  (x+.34,z+.33),(x+.51,z+.63)],.14,s)
            fang(s*u,y,z-2.53,s*1.42,-1.84,.94,"ridge",1.04,-.84)
            fang(s*(u-.24),y,z-2.19,-s*.97,-1.17,.62,"ichor",.81,-.42)
            fang(s*5.37,y,-.69,s*1.69,.33,.71,"ichor",.62,.12)
        for j in range(4):
            y = -3.08+j*2.18
            z = (.17,-.68,.53,-.91)[j]+s*.32
            prism("glow",[(y-.78,3.95),(y+.49,3.04),(y-.07,2.92),
                  (y+.69,1.43),(y-.52,3.11),(y+.06,3.17)],s*5.13,.21,"yz",
                  shift=(0,-s*(.53-.13*z)))


def shark():
    start(base="FF866A*",shade="ED4560*",light="FFBC79*",belly="AAFAEC*",
          iris="197C99",cheek="FF4973",ice="53FCE6",blue="0DBEBF")
    # A rounded nose leads into a level back, then a lateral kick at the tail.
    layers([("shade",6.13,rect(2.48,2.66,2.32,2.21,.56)),
            ("shade",4.23,rect(.78,2.61,4.92,2.57,.69)),
            ("base",3.46,rect(.13,2.56,6.16,4.29,.93)),
            ("base",1.68,rect(0,2.71,7.92,4.94,1.04)),
            ("base",-2.37,rect(0,2.78,8.17,5.18,1.03)),
            ("base",-3.83,rect(0,2.76,7.36,5.03,.81)),
            ("base",-4.28,rect(0,2.79,6.79,4.52,.69))],"xz")
    layers([("belly",3.93,rect(.12,1.26,4.17,1.93,.46)),
            ("belly",1.27,rect(0,1.01,6.97,2.09,.62)),
            ("belly",-2.72,rect(0,1.06,7.87,2.26,.66)),
            ("belly",-4.33,rect(0,1.13,6.82,2.28,.65)),
            ("belly",-4.86,rect(0,1.23,5.42,1.94,.64))],"xz")
    prism("light",rect(.03,-.38,6.15,4.21,.8),5.35,.5,"xy")
    prism("base",rect(.26,.12,4.42,3.76,.64),5.62,.34,"xy")
    # Taper the single swept dorsal from a wide foot to a short chisel tip.
    def sail(role,outline,width):
        verts = parts[group(role)][0]
        first = len(verts)
        blade(role,0,outline,width)
        for k in range(first,len(verts)):
            x,y,z = verts[k]
            t = min(1,max(0,(z-5.4)/5.6))
            verts[k] = (1.88+.83*t+x*(1-.79*t),y,5.4+(z-5.4)*DORSAL_SCALE if z>5.4 else z)
    sail("shade",[(-1.81,5.11),(-.74,7.29),(.56,9.26),(4.23,11.14),
          (2.08,7.57),(1.89,6.29),(2.21,5.17),(2.16,4.76)],1.61)
    sail("base",[(-2.07,5.47),(-.72,7.91),(.54,9.44),(4.31,11.23),
          (1.83,8.45),(1.21,6.34),(.08,5.16)],1.86)
    sail("light",[(-1.24,6.99),(-.47,8.12),(.69,9.61),
          (3.49,10.97),(1.62,9.11),(.68,8.47)],2.06)
    sail("blue",[(-.97,5.51),(.38,7.43),(1.59,8.16),(.83,6.51),
          (1.62,5.56)],2.09)
    sail("ice",[(1.41,9.77),(1.77,10.24),(4.4,11.32),(3.92,10.44),(2.64,9.42)],2.21)
    # Grok fix: a dark crest blade hides the cute dorsal during the reveal.
    sail("shell",[(-1.44, 6.87), (-0.86, 7.88), (0.52, 9.57), (0.69, 9.75), (1.87, 10.45), (3.77, 11.25), (4.77, 11.63), (2.3, 4.42), (-2.06, 4.8), (-2.35, 5.2)],2.7)
    # Tapered caudal stock and unequal lobes, edged with sea glass.
    prism("light",rect(.51,2.74,4.73,3.08,.73),4.04,.41)
    prism("shade",rect(1.54,2.61,3.59,2.69,.66),5.06,.52)
    prism("light",rect(2.6,2.68,2.12,2.54,.43),5.91,1.02)
    tail = {key:len(parts[key][0]) for key in ("","_Glow")}
    blade("shade",3.53,[(5.09,1.86),(5.23,3.37),(7.63,5.93),(9.51,6.53),
          (8.31,4.57),(6.89,2.78),(10.37,-.58),(7.49,.68)],1.36)
    blade("base",3.53,[(5.32,2.72),(6.17,4.29),(7.65,6.08),(9.59,6.69),
          (8.27,5.08),(7.08,3.09)],1.62)
    blade("base",3.53,[(5.63,2.91),(7.29,2.04),(10.29,-.55),
          (7.39,.67),(5.61,2.12)],1.59)
    blade("belly",3.53,[(6.17,2.93),(7.64,4.82),(8.94,5.96),
          (7.76,4.29),(7.29,3.21)],1.77)
    blade("light",3.53,[(6.03,2.01),(7.52,1.59),(8.71,.46),(7.34,1.17)],1.79)
    blade("blue",3.53,[(7.49,5.8),(7.78,6.14),(9.61,6.72),
          (9.03,5.79),(8.05,5.03)],1.83)
    blade("ice",3.53,[(8.23,.54),(8.57,.92),(10.23,-.53),(8.53,.13)],1.78)
    for key,first in tail.items():
        verts = parts[key][0]
        for k in range(first,len(verts)):
            x,y,z = verts[k]
            t = max(0,(z-3.6)/3.2)
            verts[k] = (3.53+(x-3.53)*(1-.53*t),y,z)
    # Short stacked jaw, upper muzzle and a grin with two milk teeth.
    layers([("light",-4.13,rect(0,3.09,2.77,1.67,.53)),
            ("light",-4.84,rect(0,3.18,2.46,1.46,.44)),
            ("base",-5.27,rect(0,3.15,2.07,1.18,.32))],"xz",False)
    layers([("belly",-4.11,rect(0,1.87,3.81,2.32,.8)),
            ("belly",-5.16,rect(0,1.89,3.43,2.11,.73)),
            ("belly",-5.39,rect(0,1.94,2.83,1.68,.56))],"xz",False)
    smile(-5.53,2.14,2.17,True)
    for s in SIDES:
        badge("shade",-5.33,rect(s*.57,3.27,.29,.19,angle=s*.36))
        eye(3,s,2.11,-4.28,3.43)
        badge("light",-4.56,rect(2.53*s,1.91,1.41,.83,.29),.61)
        blush(s,2.55,-4.55,1.9,1.22)
        badge("white",-4.79,rect(2.75*s,1.94,.13,.18,angle=-.32))
        for j in range(3):
            y = -3.16+j*1.03
            z = 3.62-j*.17
            # Stepped ribs over three curved gill slits.
            blade("light",(4.04+.04*(j%2))*s,[(y-.19,z+.65),(y+.51,z+1.04),(y+1.27,z+.13),
                  (y+1.21,z-.71),(y+.58,z-1.45),(y-.03,z-1.19),
                  (y+.41,z-.21)],.61)
            blade("shade",4.31*s,[(y+.21,z+.8),(y+.76,z+.43),(y+1.02,z-.19),
                  (y+.78,z-.91),(y+.26,z-1.12),(y+.61,z-.19)],.23)
            blade("blue",4.42*s,[(y+.54,z+.41),(y+.88,z-.16),
                  (y+.59,z-.79),(y+.69,z-.13)],.07)
            prism("belly",rect(-2.84+1.29*j,1.19-j*.07,1.45,1.28,.23,-.11),
                  s*(3.94-.06*(j==0)+.035*(j%2)),.49,"yz")
        for j in range(3):
            prism("light",rect(.49+j*.76,4.19-.51*(j%2),.58,.58,angle=pi/4),
                  s*(3.89-.17*(j==2)),.43,"yz")
        blade("light",s*3.65,[(.44,2.17),(1.78,2.48),(2.41,2.17),
              (1.94,1.22),(1.13,.87),(.51,1.09)],.72)
        blade("belly",s*3.57,[(.13,1.62),(1.92,1.81),(2.22,1.43),
              (1.64,.84),(.71,.49),(.14,.76)],.81)
        # The broad rear web sits above a downturned leading edge.
        for role,z,h,outline in [
                ("shade",1.77,1.35,[(3.51,-1.64),(5.02,-1.4),(6.71,.81),
                                    (6.72,2.24),(4.97,1.81),(3.58,1.13)]),
                ("base",2.25,.61,[(3.66,-1.23),(5.41,-.79),(6.65,1.12),
                                   (6.78,2.21),(4.79,1.36)]),
                ("belly",1.29,.41,[(3.57,-1.46),(4.86,-1.08),(6.52,.91),
                                    (6.67,2.33),(3.52,1.02)])]:
            prism(role,[(s*x,y) for x,y in outline],z,h,"xy",shift=(-s*.27,-.19))
        panel("shade",.03,[(4.19,2.11),(5.56,2.79),(6.23,2.56),(8.69,.48),
              (9.41,-.91),(7.04,.48),(5.44,.94)],1.29,s,shift=(-s*.51,.14))
        panel("base",-.18,[(4.2,2.16),(5.01,2.68),(6.21,2.49),(8.89,.24),
              (9.22,-.69),(6.82,.88),(5.55,1.08)],1.06,s,shift=(-s*.42,.09))
        panel("light",-.49,[(4.92,2.26),(5.47,2.58),(6.28,2.38),(8.37,.53),
              (6.16,1.78)],.51,s,shift=(-s*.21,.09))
        panel("blue",-.11,[(7.29,1.01),(7.72,1.29),(8.93,.19),(9.37,-.91),
              (7.72,.19)],1.21,s,shift=(-s*.43,.12))
        panel("ice",-.68,[(7.61,.85),(7.78,1.02),(8.72,.23),(8.81,-.06)],.14,s)
    # A low wedge carries the paired dorsal keels into a bent tail stock.
    blade("shell",0,[(-3.94,-.31),(-3.94,5.27),(-1.83,5.61),(2.29,5.34),
          (3.36,4.68),(3.36,.17),(.49,-.42)],8.53)
    box("ichor",0,-.16,5.43,6.82,4.88,.84)
    box("ichor",0,3.17,2.53,6.74,2.19,4.91)
    prism("shell",[(-2.96,2.61),(3.76,2.91),(3.83,6.47),(2.23,7.21),
          (-1.19,5.66)],2.58,2.89,"xy")
    blade("shell",3.58,[(4.43,1.63),(4.61,3.85),(7.19,6.15),
          (11.66,8.14),(9.16,5.11),(7.53,2.81),(10.12,-.51),
          (7.12,.58)],1.94)
    blade("ichor",3.59,[(5.67,2.33),(6.84,4.17),(10.24,6.49),
          (8.13,3.61),(9.18,3.96),(7.94,2.56),(9.94,.19)],2.21)
    blade("ridge",3.53,[(5.54,3.98),(7.26,6.27),(12.83,8.86),
          (10.76,6.69),(8.16,5.52)],2.14)
    blade("ridge",3.61,[(5.16,2.24),(7.16,.31),(11.36,-1.27),
          (8.01,1.77)],2.19)
    for s in SIDES:
        blade("glow",3.58+s*1.12,[(7.09,4.37),(8.13,5.32),(9.97,6.29),
              (8.31,4.99),(8.83,5.14),(7.24,3.63),(8.26,4.89)],.12)
        panel("shell",.22,[(.72,4.78),(1.11,8.47),(1.91,9.96),
              (3.14,10.14),(3.72,8.73),(3.13,4.63)],2.59,s)
        blade("ichor",s*2.37,[(-2.47,5.34),(-1.03,8.36),(.34,10.28),
              (4.91,11.87),(3.18,9.04),(4.52,9.42),(2.44,6.89),
              (3.91,6.61),(3.36,4.26)],1.81)
        blade("ridge",s*2.53,[(-2.64,5.11),(-1.48,8.33),(.26,10.59),
              (5.76,12.34),(.73,9.74),(-.78,7.62),(-.38,6.22)],1.97)
        blade("shell",s*3.33,[(-1.41,6.11),(.01,8.84),(3.14,10.46),
              (1.77,8.54),(2.39,8.58),(.91,6.18)],.84)
        blade("glow",s*3.78,[(-.81,6.49),(.53,8.81),(2.43,9.94),
              (.91,8.62),(1.42,8.71),(.32,7.31),(.69,8.22)],.12)
        panel("shell",-.28,[(.82,6.71),(1.46,9.02),(2.26,10.31),
              (3.47,10.97),(3.04,8.64),(2.54,7.31)],1.47,s,shift=(s*.34,-.22))
        panel("ridge",-1.11,[(1.36,5.42),(2.03,8.41),(2.49,9.08),
              (3.61,8.39),(3.19,5.12)],.79,s)
        panel("ichor",-1.55,[(1.79,5.64),(2.39,8.31),(2.56,7.13),
              (3.08,7.67),(2.64,5.91)],.29,s)
        panel("glow",-1.73,[(2.21,6.06),(2.43,7.21),(2.58,6.82),
              (2.87,7.16),(2.49,6.39),(2.43,6.61)],.13,s)
        # A long leading blade covers the original paddle out to its far corner.
        fin_start = len(parts["_TrueForm"][0])
        prism("shell",[(s*x,y) for x,y in [(3.34,-2.38),(5.24,-1.79),
              (7.17,.32),(10.41,6.92),(6.11,3.31),(3.13,1.91)]],
              1.87,1.86,"xy",shift=(-s*.39,-.37))
        prism("ridge",[(s*x,y) for x,y in [(4.21,-2.38),(5.64,-1.84),
              (7.41,.19),(10.95,7.65),(7.11,2.13),(6.41,.39)]],
              1.77,1.42,"xy",shift=(s*.24,.18))
        prism("ichor",[(s*x,y) for x,y in [(4.11,-1.09),(6.64,.77),
              (9.42,5.68),(7.12,3.49),(7.53,5.68),(4.68,2.37)]],1.68,1.91,"xy")
        prism("teal",[(s*x,y) for x,y in [(6.02,-.45),(7.06,.46),
              (9.25,4.95),(7.18,1.87),(7.29,2.71)]],2.66,.12,"xy")
        sweep_tip(fin_start,2.35,5.43,1.87,3.24)
        prism("shell",[(s*x,y) for x,y in [(3.34,-2.09),(4.95,-1.84),
              (6.94,.89),(6.94,2.68),(3.18,1.49)]],1.87,1.62,"xy")
        panel("ridge",.08,[(4.13,2.24),(5.19,3.02),(6.39,2.82),
              (9.06,.57),(9.84,-1.29),(6.81,.31),(5.78,.27)],
              1.69,s,shift=(-s*.79,.26))
        panel("ichor",-.69,[(4.92,2.31),(6.17,2.43),(9.21,-.61),
              (6.23,1.23)],.53,s,shift=(-s*.29,.17))
        panel("teal",-.97,[(5.37,2.22),(6.21,2.17),(7.76,.63),
              (6.05,1.94)],.16,s)
        # Gill ribs cast deep slots over forked seams of light.
        blade("void",4.28*s,[(-4.47,2.36),(-3.71,5.61),(-1.31,5.92),
              (2.72,5.21),(2.32,2.93),(-1.08,1.42)],.53)
        for j in range(5):
            y = -4.28+j*1.27
            z = 5.79-.19*max(0,j-1)
            blade("shell" if j%2==0 else "ridge",s*4.59,
                  [(y,z+.17),(y+1.04,z+.29),(y+1.88,z-1.13),
                   (y+1.73,z-2.83),(y+.69,z-3.56),(y+1.11,z-1.31)],.92)
            blade("teal" if j<2 else "glow",s*4.93,
                  [(y-.18,z-.17),(y+.93,z-1.24),(y+.62,z-1.47),
                   (y+.84,z-1.58),(y+.34,z-2.82),(y+.58,z-1.73),
                   (y+.28,z-1.56),(y+.62,z-1.22)],.31)

    # The black throat runs downhill into a dropped mandible. Leave the sides open.
    blade("void",0,[(-6.51,3.71),(-3.66,4.58),(-3.64,-.14),
          (-7.33,-3.24),(-7.67,-2.85),(-5.73,-.39)],7.53)
    blade("ichor",0,[(-8.92,-2.91),(-7.19,-2.59),(-4.11,.39),
          (-3.24,-.07),(-6.63,-3.94),(-8.41,-4.26)],6.82)
    panel("shell",-8.26,[(-3.73,-2.47),(-2.12,-3.14),(1.84,-3.18),
          (3.64,-2.49),(3.27,-3.92),(1.97,-4.81),(-2.03,-4.81),
          (-3.26,-4.06)],2.02,shift=(0,-.51))
    panel("ridge",-9.19,[(-2.68,-3.55),(-.21,-4.07),(2.77,-3.59),
          (1.42,-5.08),(-1.44,-5.11)],.64)
    # Blunt snout narrows toward the nose in plan view.
    prism("shell",[(-4.31,-3.21),(-4.58,-7.94),(-2.21,-10.63),
          (2.21,-10.63),(4.58,-7.94),(4.31,-3.21)],4.52,2.29,"xy")
    prism("ichor",[(-4.3,-5.11),(-4.39,-8.01),(-1.99,-10.52),
          (2.04,-10.52),(4.39,-8.01),(4.3,-5.11)],3.49,.74,"xy")
    panel("shell",-9.86,[(-2.61,3.55),(-2.02,5.12),(-1.36,5.78),
          (1.31,5.78),(2.02,5.12),(2.61,3.55),(1.37,3.29),
          (-1.37,3.29)],2.03)
    for s in SIDES:
        prism("ridge",[(s*x,y) for x,y in [(.28,-9.47),(2.51,-8.28),
              (3.38,-4.23),(1.34,-5.97),(.53,-8.01)]],5.69,.53,"xy")
        prism("ichor",[(s*x,y) for x,y in [(.69,-8.81),(1.93,-7.96),
              (2.91,-5.24),(1.64,-6.68)]],5.96,.21,"xy")
        panel("void",-10.93,[(.57,4.59),(1.69,4.96),(1.36,4.41),
              (.68,4.35)],.18,s)
        blade("shell",3.78*s,[(-8.72,-2.86),(-7.42,-2.31),(-5.22,.19),
              (-4.14,2.93),(-2.12,.37),(-4.38,-1.73),(-7.62,-4.22)],1.23)
        blade("ridge",4.19*s,[(-7.99,-3.31),(-5.03,-.76),(-3.44,1.97),
              (-3.73,-.17),(-2.24,-.01),(-4.11,-1.79)],.89)
        blade("void",3.79*s,[(-7.46,3.51),(-4.31,3.64),(-4.52,.06),
              (-7.33,-2.33),(-5.79,.72)],.74)
        blade("ichor",4.11*s,[(-7.91,3.47),(-6.14,1.22),(-7.42,-2.39),
              (-4.15,.49),(-3.56,4.82)],.83)
        # Brow and socket wrap around the bevel of the skull.
        panel("ichor",-8.41,[(1.64,5.18),(4.34,6.58),(4.94,5.11),
              (4.12,3.12),(2.34,3.45)],2.89,s,shift=(-s*.86,0))
        panel("void",-9.82,[(1.77,4.53),(2.64,5.44),(4.58,6.02),
              (4.34,4.31),(3.33,3.84),(2.41,4.01)],.69,s,shift=(-s*.42,0))
        panel("teal",-10.21,[(2.27,4.54),(4.14,5.31),(3.53,4.58),
              (2.89,4.34)],.26,s)
        box("void",s*3.19,-10.39,4.79,.14,.16,.61,angle=-s*.09)
        panel("ridge",-9.41,[(1.21,5.89),(1.97,4.48),(3.41,5.15),
              (5.33,5.58),(5.82,6.94),(3.03,6.17)],2.07,s,shift=(-s*.87,-.19))
        panel("shell",-9.68,[(2.13,3.56),(3.33,3.74),(4.91,4.99),
              (4.44,3.24),(3.42,2.84)],.75,s)
        blade("shell",4.46*s,[(-9.64,4.17),(-8.87,5.52),(-6.82,6.03),
              (-4.03,5.82),(-5.84,4.32),(-4.41,4.05),(-6.29,2.04)],.83)
        blade("ridge",4.77*s,[(-9.12,5.19),(-6.24,5.67),(-4.33,6.41),
              (-5.98,4.63),(-7.77,4.52)],.77)
        blade("void",4.92*s,[(-8.91,4.91),(-6.18,4.87),(-7.51,3.51),
              (-8.29,3.64)],.26)
        blade("teal",5.09*s,[(-8.76,4.33),(-6.87,4.69),(-7.64,4.16),
              (-8.24,4.07)],.16)
        # Interlocking saws recede along both side rails.
        for j in range(6):
            y = -8.47+.51*j
            fang(s*3.92,y,3.44,-s*.32,-1.92+.16*j+.39*(j%2),.79,
                 "tooth",.56,-.48)
            fang(s*3.56,y+.19,3.37,-s*.54,-1.72+.12*j,.62,"enamel",.48,-.27)
            fang(s*3.76,y,-2.87+.54*j,-s*.27,1.77-.16*j,.71,"tooth",.56,-.62)
            fang(s*3.21,y+.17,-2.78+.52*j,-s*.37,1.53-.12*j,.65,"enamel",.56,-.47)
    for j in range(-4,5):
        x = j*.84
        y = -10.39+max(0,abs(x)-1.67)*.94
        fang(x,y,3.52,-x*.12,-(2.07,1.52,1.91,2.49,1.49)[abs(j)],
             .88,"tooth",.79,.31)
        fang(x*.92,-8.87+.13*abs(j),-3.43+.15*abs(j),-.14*x,
             (1.97,1.57,2.32,1.62,2.07)[abs(j)],.81,"tooth",.69,-.46)
        if j<4:
            fang(x+.41,y+.81,3.41,-(x+.41)*.13,-1.84-.64*(j%2),
                 .77,"enamel",.76,.56)
            fang(x*.91+.38,-8.09+.09*abs(j),-3.12+.09*abs(j),
                 -.11*x,1.74+.69*(j%2),.72,"enamel",.68,-.14)


def night_eye(s,x,y,z,w,h,tilt,pin=False):
    # A broken brow stands proud of the lens. Coordinates use the near face of the skull.
    def lens(scale):
        return [(s*x+u*w*scale,z+(v*h+tilt*u)*scale) for u,v in
                [(-.5,-.03),(-.24,-.46),(.21,-.5),(.5,.13),(.28,.48),(-.28,.39)]]
    layers([("shell",y+.52,lens(1.22)),("shell",y-.43,lens(1.18)),
            ("ridge",y-.43,lens(1)),("ichor",y-.13,lens(.92))],"xz",False,"void")
    if pin:
        badge("glow",y-.21,rect(s*x+.08,z,.32,.32,angle=.69))
    else:
        badge("teal",y-.22,[(s*x+u*w,z+v*h+u*tilt) for u,v in
              [(-.38,0),(-.11,.19),(.38,.06),(.08,-.21),(-.16,-.14)]])
        box("void",s*x,y-.27,z,.12,.13,h*.54,angle=-tilt*.19)


def pike(row):
    candy(row)
    # Long caudal stock, two-tone scooped bill and a high set of reed bars.
    loft([("light",6.86,2.14,2.49,1.42,1.59,.34),
          ("shade",4.56,.85,2.42,2.97,2.25,.55),
          ("base",1.97,.09,2.53,4.95,3.84,.92),
          ("base",-.66,0,2.63,6.24,4.89,1.11),
          ("base",-3.25,0,2.56,6.13,4.59,.88),
          ("light",-3.82,0,2.48,5.64,3.94,.67)])
    loft([("belly",3.21,.31,1.51,3.24,1.32,.39),
          ("belly",-.91,0,1,5.83,2.05,.59),
          ("belly",-3.71,0,1.14,5.47,1.96,.58),
          ("belly",-4.51,0,1.09,3.22,1.57,.46),
          ("belly",-6.18,0,1.33,2.69,1.29,.37),
          ("belly",-6.58,0,1.44,2.31,1.01,.28)])
    loft([("base",-3.61,0,2.29,2.32,1.63,.54),
          ("base",-5.38,0,2.13,2.82,1.28,.42),
          ("light",-6.39,0,2.04,2.54,.92,.29)])
    panel("ink",-6.57,[(-1.05,1.89),(-.43,1.66),(.43,1.66),(1.05,1.89),
          (.98,1.68),(.41,1.45),(-.41,1.45),(-.98,1.68)],.23)
    for s in SIDES:
        eye(1,s,1.61,-3.82,3.12)
        badge("shade",-4.21,rect(1.69*s,4.07,1.53,.24,angle=.13*s),.26)
        badge("belly",-4.06,rect(2.09*s,1.69,1.52,.77,.29),.81)
        blush(s,2.09,-4,1.69,1.08)
        badge("shade",-6.43,rect(s*.59,2.19,.26,.15,angle=.26*s))
        blade("ink",s*1.31,[(-6.24,1.85),(-5.38,1.74),(-4.58,1.93),
              (-5.31,1.55),(-6.26,1.69)],.19)
        for j,(x,y,z) in enumerate([(3,-3.27,3.96),(3.04,-2.33,4.32),
                                     (3,-1.21,4.22),(2.88,-.15,4),(2.61,.92,3.77)]):
            blade("shade",x*s,[(y,z),(y+.5,z+.14),(y+1.01,2.98),
                  (y+.71,1.52+j*.13),(y+.29,2.89)],.46)
            blade("light",s*(x+.22),[(y+.13,z-.04),(y+.54,z-.16),
                  (y+.74,3.02),(y+.43,2.51)],.14)
            prism("belly",rect(y+.23,1.52+j*.14,.57,.54,angle=.65),s*x,.44,"yz")
        # Paired back-swept leaf paddles with contrasting midribs.
        for role,d,pts in [
                ("shade",1.62,[(2.54,1.97),(3.79,2.34),(5.35,1.56),(6.49,.08),(4.31,.49),(2.52,1.11)]),
                ("light",1.75,[(3.01,1.89),(3.73,2.18),(5.21,1.47),(6.21,.33),(4.91,1.12)]),
                ("belly",1.81,[(3.17,1.67),(4.62,1.33),(5.83,.57),(4.33,1.06)])]:
            panel(role,-.71,pts,d,s,(s*-.93,.34))
        web("shade",s,1.84,.77,[(2.18,-.6),(4.75,.01),(5.14,2.64),(3.52,1.88),(2.09,.94)])
        web("light",s,2.22,.24,[(2.45,-.16),(4.36,.23),(5.03,2.44),(3.75,1.13)])
        for j in range(3):
            prism("gold",rect(-2.79+j*.87,2.37+.24*j,.25,.25,angle=.67),s*3.31,.21,"yz")
    for j in range(3):
        prism("belly",rect(0,-2.91+1.23*j,4.14-.41*j,1.49,.36),.04,.36,"xy")
        prism("shade",rect(0,-2.91+1.23*j,2.49-.29*j,.28),-.14,.14,"xy")
    for y,x,w,h in [(3.25,.4,4.21,3.33),(4.53,.92,3.24,2.61),(5.91,1.68,2.31,2.07)]:
        prism("light",rect(x,2.49,w,h,.51),y,.42)
    for k in SIDES:
        def fork(role,w,pts):
            blade(role,2.41,[(y,2.5+k*z+(.24 if k>0 else 0)) for y,z in pts],w)
        fork("shade",1.53,[(5.98,-.32),(6.02,.68),(8.34,2.98),(10.97,3.53),(9.71,1.31),(7.31,-.29)])
        fork("light",1.68,[(6.52,.59),(8.51,2.83),(10.56,3.34),(9.24,2.08)])
        fork("belly",1.75,[(7.19,.37),(9.76,2.41),(9.04,1.28)])
        fork("gold",1.84,[(9.28,3.03),(10.95,3.54),(10.34,2.51)])
    blade("shade",.73,[(1.16,3.77),(3.72,5.94),(6.49,6.31),(5.24,4.97),(5.97,4.91),(4.47,3.15)],1.12)
    blade("light",.73,[(2.37,4.38),(3.82,5.78),(5.72,6.09),(4.33,4.87)],1.33)
    prism("shade",rect(0,-1.04,3.21,2.83,.64),4.93,.47,"xy")
    for s in SIDES:
        panel("light",-.92,[(.11,4.91),(.58,6.04),(2.57,7.14+s*.39),
              (1.79,5.44),(.63,4.89)],1.13,s)
        panel("shade",-1.51,[(.38,5.11),(.97,5.99),(2.13,6.72+s*.37),(.99,5.42)],.17,s)
    box("shade",-.23,-1.46,6.19,.41,.51,2.63,angle=.19)
    prism("gold",rect(-.55,7.48,1.12,2.16,.36,.19),-1.47,1.07)
    badge("white",-2.05,rect(-.86,7.79,.24,.71,angle=.19))

    for j in range(3):
        prism("light",rect(.24*j,.26+.93*j,3.29-.41*j,1.18,.26),4.81-.29*j,.37,"xy")
    # Scissors pivot under the snout. Two opposing cutting edges rake forward.
    loft([("ichor",7.3,2.08,2.5,2.86,2.91,.51),
          ("shell",4.34,.69,2.52,4.84,4.42,.73),
          ("shell",.73,0,2.57,7.18,5.73,.79),
          ("shell",-3.64,0,2.54,7.51,5.86,.66),
          ("ichor",-4.62,0,2.51,6.78,5.38,.61),
          ("shell",-5.29,0,1.81,4.16,3.54,.61),
          ("ichor",-6.98,0,1.59,3.52,2.76,.49)])
    blade("shell",.75,[(.16,4.27),(3.36,6.94),(8.44,7.71),(6.31,5.46),(7.55,5.63),(5.15,2.97)],1.95)
    for k in SIDES:
        def barb(role,w,pts):
            blade(role,2.41,[(y,2.61+k*z) for y,z in pts],w)
        barb("shell",2.26,[(5.46,-.44),(5.64,1.13),(8.14,3.68),(12.82,4.88),(10.29,1.21),(7.59,-.52)])
        barb("ridge",2.59,[(6.41,.84),(8.33,3.68),(13.81,5.54),(10.29,3.29),(11.33,3.17),(8.84,2.23)])
        barb("glow",2.68,[(7.51,1.91),(8.58,3.37),(12.24,4.71),(9.56,3.29),(9.92,3.12)])
    panel("ichor",-1.11,[(-1.87,4.63),(-1.51,9.31),(-.18,10.61),(.61,7.13),
          (3.71,8.77),(2.29,4.46)],2.78)
    panel("ridge",-2.48,[(-1.94,5.01),(-1.56,9.41),(-.09,11.01),(-.81,8.46),(-.24,8.81),(-.41,5.12)],.67)
    panel("glow",-2.85,[(-1.46,5.12),(-1.35,9.17),(-.49,10.28),(-1.04,8.11),(-.74,8.22)],.14)
    for j in range(3):
        prism("ichor",rect(0,-2.89+j*1.19,5.04-.34*j,1.62,.44),-.33,.61,"xy")
        prism("glow",rect(0,-2.89+j*1.19,3.07-.41*j,.27),-.67,.14,"xy")
        blade("ridge",-.26,[(-.71+j*1.66,4.56),(.51+j*1.66,6.04),
              (2.44+j*1.66,6.83),(.84+j*1.66,4.01)],1.39)
    panel("void",-7.04,[(-1.49,2.94),(1.49,2.94),(2.91,1.56),(1.17,-.45),
          (0,-1.01),(-1.16,-.45),(-2.91,1.56)],.69)
    for s in SIDES:
        panel("shell",-1,[(.16,4.96),(.59,6.73),(3.82,8.53),(2.78,5.41),(1.41,4.34)],2.01,s)
        panel("teal",-2.04,[(.74,5.62),(1.29,6.78),(3.17,7.92),(2.04,6.47)],.16,s)
        night_eye(s,1.9,-5.04,3.83+.12*s,2.93,1.86,s*.87,s<0)
        panel("ridge",-4.79,[(.16,5.17),(.61,4.51),(2.39,5.21),(4.56,5.81),
              (3.12,6.37),(1.48,5.51)],1.79,s)
        for j in range(4):
            y = -4.12+j*1.63
            blade("ridge",s*(3.63-.06*j),[(y,4.77),(y+.91,5.41),(y+2.29,5.64),
                  (y+1.52,3.41),(y+.77,.74),(y+.62,3.03)],.83)
            blade("teal" if j==0 else "glow",s*(4.04-.06*j),
                  [(y+.38,4.72),(y+1.92,5.44),(y+1.12,4.23),(y+.84,2.26)],.15)
        web("shell",s,1.85,1.51,[(1.94,-1.26),(5.15,-.71),(6.19,4.89),(3.46,2.16),(1.94,1.46)])
        panel("ichor",-.69,[(2.44,2.63),(4.29,2.95),(6.44,1.59),(8.61,-1.46),
              (4.24,.01),(2.31,.89)],2.31,s,(-s*.96,.36))
        panel("ridge",-1.83,[(3.09,2.46),(4.31,2.91),(6.04,1.47),(8.41,-1.71),
              (5.64,.36)],.67,s)
        panel("teal",-2.19,[(3.41,2.43),(4.31,2.61),(6.94,-.04),(4.41,1.92)],.14,s)
        # Crossed shanks, serrated inner edges and an offset hinge washer.
        y = -7.63-.31*s
        panel("shell",y,[(-2.93,2.87),(-1.19,2.84),(.94,.84),(3.97,-1.04),
              (5.73,-4.73),(2.62,-2.26),(-.84,.71)],1.04,s)
        panel("ridge",y-.51,[(-2.8,2.91),(-1.57,2.91),(1.33,.62),(4.06,-1.02),
              (5.81,-4.74),(3.43,-1.83)],.37,s)
        panel("teal",y-.73,[(1.13,.59),(3.91,-1.17),(5.37,-3.96),(3.44,-1.64)],.15,s)
        for j in range(7):
            t = j*.52
            fang(s*(.74+t),y,.04-t*.91,-s*(.88+.37*(j%2)), -1.41+.06*j,
                 .66,"tooth",.61,-.14)
            fang(s*(.94+t),y+.33,-.14-t*.91,-s*.91,-1.22,.53,"enamel",.36)
        for j in range(3):
            fang(s*(1.46+.48*j),-7.36,2.54-.36*j,-s*.48,-.82-.25*(j%2),.46)
    prism("ichor",rect(0,1.06,2.23,2.27,.61),-8.21,1.39)
    prism("glow",rect(0,1.06,1.56,1.57,.49),-8.92,.23)
    badge("void",-9.09,rect(0,1.06,.83,.83,angle=pi/4))


def tadpole(row):
    candy(row,cheek="FF6491")
    # A pear-shaped swimmer with hind buds and a translucent-looking ribbon tail.
    loft([("shade",3.32,.79,2.19,2.24,2.19,.59),
          ("base",2.04,.2,2.41,4.83,4.08,1.08),
          ("base",.45,0,2.67,6.11,5.21,1.41),
          ("base",-1.39,0,2.77,6.23,5.43,1.38),
          ("base",-2.61,0,2.71,5.71,4.97,1.04),
          ("base",-3.13,0,2.69,5.02,4.33,.87)])
    loft([("belly",2.35,.28,1.15,3.79,1.48,.46),
          ("belly",.23,0,.89,5.21,2.06,.71),
          ("belly",-1.87,0,.99,5.39,2.21,.71),
          ("belly",-3.09,0,1.26,4.78,1.83,.59),
          ("belly",-3.38,0,1.29,3.59,1.33,.47)])
    for s in SIDES:
        eye(0,s,1.37,-3.14,3.16)
        badge("light",-3.48,rect(1.79*s,1.62,1.51,.75,.26),.62)
        blush(s,1.76,-3.41,1.61,1.14)
        badge("white",-3.64,rect(1.76*s+.19,1.66,.11,.19,angle=-.28))
        for j in range(3):
            y = -2.21+.79*j
            blade("light",s*(2.91+.07*j),[(y,3.81),(y+.58,4.12),
                  (y+.96,3.17),(y+.52,2.26),(y+.24,2.41),(y+.43,3.23)],.44)
            prism("gold",rect(y+.46,3.29,.31,.31,angle=.71),s*(3.13+.07*j),.16,"yz")
        panel("shade",-.48,[(2.44,2.23),(3.29,2.3),(4.14,1.7),(4.23,.96),
              (3.91,.73),(2.77,1.12)],1.39,s,(-s*.54,.24))
        panel("base",-1.14,[(2.74,2.12),(3.39,2.09),(3.91,1.37),
              (3.69,1.07),(2.81,1.39)],.54,s)
        panel("belly",-1.43,[(2.86,1.95),(3.39,1.79),(3.66,1.38),(3.12,1.58)],.13,s)
        web("shade",s,1.29,1.11,[(1.33,.44),(2.41,.51),(3.53,1.67),
            (3.49,2.49),(2.63,2.82),(1.37,1.74)],(.31,-.2))
        web("base",s,1.73,.74,[(1.72,.63),(2.37,.69),(3.52,1.81),(3.04,2.22),(1.87,1.56)])
        for j in range(2):
            prism("light",rect(s*(2.94-.56*j),2.65+.29*j,.64,1.21,.21,s*.17),
                  1.19,.71,"xy")
    # Petal cap and a small droplet echo the lamp.
    for x,y,a in [(-.69,-.92,.54),(.66,-.84,-.64),(.14,.02,-.09)]:
        prism("shade",rect(x,y,1.29,2.01,.42,a),5.35,.48,"xy")
        prism("light",rect(x,y,1.04,1.62,.39,a),5.58,.28,"xy")
    pearl(-.09,-1.41,5.86,1.14,"gold","white")
    loft([("base",6.74,4.83,4.24,.92,1.19,.24),
          ("light",6.14,3.71,2.91,1.21,1.56,.29),
          ("base",4.91,2.67,1.84,1.66,1.87,.41),
          ("shade",3.64,1.17,1.96,2.17,2.08,.39),
          ("base",2.29,.49,2.33,2.74,2.72,.63)])
    panel("shade",5.12,[(1.51,1.82),(1.44,3.74),(2.28,4.86),(3.59,5.26),
          (3.32,4.13),(5.28,3.37),(4.03,.99),(2.54,.21),(1.51,.32)],1.14)
    panel("base",4.56,[(1.73,2.27),(1.84,3.81),(3.24,4.89),(2.96,3.68),(4.42,3.21)],.26)
    panel("light",4.37,[(2.21,2.29),(2.27,3.57),(2.91,4.38),(2.71,3.41),(3.99,3.19)],.19)
    for j in range(3):
        prism("gold",rect(2.37+.64*j,1.02+.3*j,.37,.37,angle=pi/4),4.52,.19)
    blade("shade",4.79,[(5.41,2.98),(6.23,2.09),(7.61,3.42),(7.39,5.64),(5.89,5.53)],1.17)
    prism("light",rect(4.79,6.42,2.11,1.88,.47),4.74,.61,"xy")
    # Lantern with brass hoops, fluted glass, floating wick and a scalloped roof.
    x,y = 4.81,6.41
    loft([("gold",4.87,x,y,1.82,1.61,.41),("gold",5.57,x,y,3.07,2.49,.73),
          ("gold",6.98,x,y,3.01,2.46,.72),("gold",7.43,x,y,1.91,1.69,.47)],"xy")
    for z in (5.04,7.36):
        prism("shade",rect(x,y,2.56,2.19,.53),z,.33,"xy")
        prism("light",rect(x,y,2.79,2.36,.64),z+.19,.17,"xy")
    for s in SIDES:
        box("light",x+s*.88,5.27,6.18,.22,.28,2.16)
    badge("white",5.09,rect(x,6.21,.93,.93,angle=pi/4),.23)
    prism("shade",rect(x,y,1.64,1.45,.28),7.72,.49,"xy")
    pearl(x,6.34,8.23,.91,"gold","ice")

    # The back of the lantern carries a second wick behind the ribs.
    prism("white",rect(x,6.21,.81,.81,angle=pi/4),7.64,.21)
    for s in SIDES:
        box("light",x+s*.88,7.54,6.18,.22,.31,2.16)
        blade("white",x+s*1.54,rect(6.4,6.24,.66,.66,angle=pi/4),.17)
        for j in range(3):
            prism("light",rect(s*(1.57-.36*j),.81+.68*j,.86,.81,.19,.53*s),
                  (4.91,4.57,4.06)[j],.51,"xy")
    for j in range(3):
        prism("belly",rect(0,-1.47+.97*j,3.74-.57*j,1.32,.37),
              .07+.07*j,.33,"xy")
    # A hood with a diagonal constellation of eyes. The tail does the feeding.
    loft([("ichor",3.94,.84,2.13,3.71,3.41,.51),
          ("shell",1.41,.11,2.46,6.69,5.67,1.14),
          ("shell",-.14,0,2.72,7.33,6.36,1.07),
          ("shell",-2.71,0,2.56,7.06,6.19,.91),
          ("ichor",-3.91,0,2.61,6.19,5.61,.79)])
    prism("shell",rect(0,-.72,4.42,4.27,.78),5.58,1.04,"xy")
    panel("ridge",-1.03,[(-2.73,4.64),(-1.13,6.82),(-.39,6.76),(1.46,7.71),
          (1.04,6.01),(2.46,6.48),(2.01,4.69)],2.34)
    for s in SIDES:
        panel("shell",-2.12,[(.05,5.31),(.96,6.91+s*.61),(2.96,7.64+s*.71),
              (2.19,6.02),(2.61,5.36),(.86,4.87)],1.34,s)
        panel("glow",-2.83,[(.71,5.41),(1.29,6.64+s*.61),(2.59,7.31+s*.71),
              (1.57,6.14+s*.51)],.14,s)
    panel("void",-3.96,[(-2.91,3.59),(-1.46,4.94),(1.79,4.78),(2.9,3.31),
          (2.31,1.61),(.16,.29),(-1.93,1.23)],.41)
    night_eye(1,.91,-4.21,3.33,3.01,2.13,.93)
    night_eye(-1,1.74,-4.16,3.76,1.29,1.31,-.28,True)
    night_eye(-1,.86,-4.19,1.96,1.48,1.29,.22,True)
    for s in SIDES:
        panel("ridge",-3.98,[(.04,.16),(1.97,.61),(3.52,2.64),
              (4.31,5.66),(3.11,4.79),(2.17,2.21)],.96,s)
        panel("teal",-4.48,[(.51,.41),(2.09,1.11),(3.48,3.59),(1.99,1.62)],.12,s)
        panel("ichor",-.56,[(2.15,2.79),(3.76,2.88),(4.87,1.68),(5.14,-.69),
              (3.21,.37),(2.17,1.18)],2.11,s,(-.34*s,.14))
        panel("ridge",-1.64,[(2.84,2.69),(4.27,2.58),(4.93,1.47),
              (5.26,-.97),(4.19,.72),(4.03,.11)],.6,s)
        fang(s*4.28,-.76,1.24,-.41*s,-2.69,.79,"shell",1.09,-.61)
        web("shell",s,1.33,2.36,[(1.11,.14),(3.11,.22),(4.1,1.65),(3.93,4.54),(1.11,3.61)])
        for j in range(3):
            y = -2.37+1.14*j
            blade("ridge",3.39*s,[(y,4.49),(y+1.38,5.37),(y+.89,2.61),(y+.13,1.81)],.81)
            blade("glow",3.82*s,[(y+.17,4.32),(y+.98,4.91),(y+.42,2.68)],.16)
    loft([("shell",7.18,4.81,4.13,2.17,3.13,.44),
          ("shell",6.13,3.87,3.01,2.83,3.33,.51),
          ("ichor",4.86,2.41,1.94,3.39,3.21,.68),
          ("shell",2.41,.89,2.13,4.31,4.06,.79)])
    panel("shell",5.13,[(.59,.34),(.93,4.46),(4.46,6.22),(4.17,4.54),
          (6.13,4.33),(4.52,.41),(1.66,-.51)],1.88)
    blade("ichor",4.79,[(5.1,3.14),(6.39,1.46),(8.48,3.29),(7.81,6.07),(5.33,5.61)],1.88)
    for j in range(3):
        fang(.09,.81+.96*j,4.83-.66*j,.19,1.53-.16*j,2.74-.48*j,"ridge",1.77,1.61)
    # The shutters peel out to the sides of a vertical, double-depth trap.
    prism("ichor",rect(x,6.41,3.89,3.41,.65),6.54,4.91,"xy")
    layers([("shell",5.31,rect(x,6.74,4.11,4.51,.72)),
            ("ridge",3.91,rect(x,6.74,4.43,4.96,.88)),
            ("ichor",3.91,rect(x,6.74,3.76,4.51,.81)),
            ("void",4.61,rect(x,6.74,3.16,4.08,.54))],"xz",face="void")
    for s in SIDES:
        panel("shell",4.21,[(x+s*u,z) for u,z in [(1.73,4.26),(3.41,3.16),(2.39,5.91),
              (2.31,7.21),(3.54,9.94),(1.69,9.04),(1.54,6.36)]],1.62)
        panel("glow",3.34,[(x+s*u,z) for u,z in [(1.97,4.53),(2.81,3.97),(2.04,5.83),
              (2.03,7.13),(2.83,9.09),(1.97,8.63),(1.71,6.59)]],.19)
        for j in range(6):
            z = 5.12+j*.61+.17*s
            fang(x+s*(1.71-.09*(j%5==0)),3.91,z,-s*(.91+.51*(j%2)),.29*s-.13,
                 .59,"tooth",.54,-.34)
            fang(x+s*1.57,4.31,z+.16,-s*(1.26-.36*(j%2)),.15*s,.53,"enamel")
        for j in range(4):
            fang(x-1.03+j*.66,4.06,6.76+2.11*s,.19*s,-s*(.71+.34*(j%2)),.59)
    for s in SIDES:
        for j in range(2):
            blade("ridge",x+1.94*s,rect(6.36,5.73+1.89*j,1.61,1.61,angle=pi/4),.42)
            blade("teal",x+2.17*s,rect(6.36,5.73+1.89*j,.81,.81,angle=pi/4),.21)
        panel("ridge",8.11,[(x+s*u,z) for u,z in [(.91,4.41),(.47,6.46),(1.14,9.01),
              (1.74,8.93),(1.19,6.51),(1.56,4.41)]],.61)
    prism("glow",rect(x,6.51,1.21,1.21,angle=pi/4),8.16,.24)
    prism("void",rect(x,6.51,.51,.51,angle=pi/4),8.29,.16)
    for z in (4.26,9.21):
        prism("ridge",rect(x,5.89,5.19,4.72,.81),z,.52,"xy")
        prism("teal",rect(x,5.89,5.27,4.79,.83),z+.04,.16,"xy")
    loft([("shell",9.31,x,5.83,5.07,4.58,.89),("shell",10.27,x,5.96,2.59,2.53,.42),
          ("ridge",10.61,x,5.96,2.21,2.21,.44)],"xy")
    fang(x,5.83,10.39,.82,1.74,1.41,"ichor",1.46,.61)


def mistray(row):
    candy(row)
    loft([("shade",4.41,.18,1.39,1.67,1.28,.27),
          ("base",2.42,0,1.61,4.41,2.43,.61),
          ("base",.39,0,1.63,6.89,3.17,.74),
          ("base",-2.31,0,1.72,7.12,3.34,.74),
          ("base",-3.57,0,1.59,5.91,2.82,.58),
          ("light",-4.24,0,1.51,4.09,1.83,.48)])
    loft([("belly",3.31,.06,.93,2.63,.97,.31),
          ("belly",.31,0,.66,6.19,1.49,.48),
          ("belly",-2.71,0,.67,6.43,1.54,.52),
          ("belly",-4.31,0,1,4.17,1.32,.41),
          ("belly",-4.56,0,1.12,3.32,1.04,.31)])
    smile(-4.64,1.24,1.18)
    # Stepped mist banks cross the saddle between the eyes and the sting.
    for j,(y,w,z) in enumerate([(-1.38,4.02,3.34),(-.31,5.09,3.59),(1.01,3.41,3.31),(2.29,2.36,2.83)]):
        prism("shade",rect(0,y,w,1.68,.51),z-.34,.76,"xy")
        prism("light",rect(-.16,y,w-.18,1.58,.51),z,.41,"xy")
        prism("belly",rect(-.31,y,w-.62,1.21,.39),z+.22,.31,"xy")
    pearl(.04,-.61,4.09,.91,"gold","ice")
    for s in SIDES:
        loft([("shade",-1.37,s*1.98,2.51,2.36,1.84,.58),
              ("base",-2.64,s*1.77,2.81,2.86,2.66,.63),
              ("base",-3.82,s*1.53,2.94,2.59,2.76,.63)])
        eye(4,s,1.51,-3.96,3.17)
        badge("light",-4.22,rect(2.21*s,1.48,1.51,.81,.31),.96)
        blush(s,2.18,-4.14,1.51,1.11)
        for j in range(3):
            y = -3.16+j*.71
            web("belly",s,.43,.43,[(2.49,y),(3.66,y+.47),(3.41,y+.86),(2.28,y+.31)])
            web("shade",s,.22,.16,[(2.49,y+.16),(3.33,y+.42),(3.01,y+.46)])
        # Cant the entire wing stack together so the stripes wrap over its fold.
        first = {k:len(v) for k,(v,f) in parts.items()}
        web("shade",s,1.61,1.28,[(2.06,-3.12),(4.46,-2.91),(7.72,-1.09),(9.41,.71),
            (9.62,2.03),(7.08,1.51),(4.49,2.92),(1.38,3.19)])
        web("belly",s,1.06,.71,[(2.29,-3.14),(4.57,-2.95),(7.79,-1.16),(9.52,.83),
            (8.89,1.61),(6.59,.86),(4.39,2.49),(1.61,2.91)])
        web("base",s,2.09,.83,[(2.47,-3.23),(4.39,-3.09),(7.81,-1.13),(9.52,.81),
            (8.89,1.04),(6.52,.27),(4.51,1.71),(2.01,1.98)])
        web("light",s,2.47,.33,[(3.29,-2.86),(4.51,-2.88),(7.77,-.94),(8.86,.39),
            (6.49,-.79),(4.87,-1.56)])
        web("shade",s,1.76,1.43,[(6.26,-1.89),(7.78,-1.29),(9.96,.63),(10.37,1.66),
            (9.56,2.16),(8.44,.96)])
        web("gold",s,2.48,.21,[(7.18,-1.38),(7.91,-1.01),(9.93,1.19),(8.46,.09)])
        for j in range(3):
            x,y = 3.71+.94*j,.42-.26*j
            prism("belly",rect(s*x,y,.73,.72,.14,.58*s),2.53,.24,"xy")
            prism("gold",rect(s*x,y,.37,.37,angle=.58*s),2.69,.17,"xy")
            panel("shade",-3+j*.36,[(x-.45,1.97),(x+.31,1.77),(x+.54,1.09),(x-.15,1.39)],.56,s)
        for j in range(3):
            x = 4.71+j*1.39
            panel("light",1.24,[(x-1,1.04),(x+.66,.91),(x+1.87,2.01),
                  (x+.49,1.53)],1.09,s)
        web("ichor",s,1.38,3.86,[(1.31,-3.74),(5.22,-3.72),(8.71,-1.84),(11.58,.59),
            (12.41,3.81),(8.17,2.57),(5.53,4.97),(1.08,3.69)])
        web("shell",s,.77,2.16,[(5.41,-1.41),(8.48,-1.67),(11.41,.49),
            (11.96,3.51),(8.37,2.41),(6.11,3.29)])
        web("ridge",s,3.09,.68,[(2.89,-3.42),(5.47,-3.71),(9.67,-1.47),(13.43,2.19),
            (10.83,1.41),(8.43,-.71),(6.72,-.84)])
        web("teal",s,3.44,.16,[(4.21,-3.36),(5.49,-3.39),(9.69,-1.09),
            (12.43,1.61),(8.74,-1.07),(7.41,-1.37)])
        for j in range(3):
            x = 4.04+j*2.14
            web("shell",s,2.04,2.94,[(x-1,-1.54),(x+.79,-1.34),(x+2.21,1.06),
                (x+1.14,6.61-j*.69),(x-.21,3.04)])
            web("ridge",s,1.83,3.89,[(x+.01,1.76),(x+.91,1.89),(x+1.49,3.01),
                (x+1.31,6.84-j*.69),(x+.71,4.49)])
            web("teal",s,3.81,.17,[(x+.24,2.21),(x+.94,2.56),(x+1.24,5.93-j*.51)])
            web("glow",s,3.52,.13,[(x-.51,-.99),(x+.91,.41),(x+1.26,3.94),
                (x+.51,1.51),(x+.43,2.37)])
        for k,(verts,faces) in parts.items():
            for j in range(first[k],len(verts)):
                x,y,z = verts[j]
                t = abs(x)-3
                verts[j] = (x,y,z+.071*t*t-.13*t)
        # Each wing opens along the leading edge. Long teeth alternate with short inner hooks.
        def edge(u):
            return .071*(u-3)**2-.13*(u-3)
        def lip(role,y,d,low,high):
            stations = [2.94,4.07,5.86,7.84,9.71,11.46]
            pts = [(u,edge(u)+v) for u,v in zip(stations,low)]
            pts += [(u,edge(u)+v) for u,v in reversed(list(zip(stations,high)))]
            panel(role,y,pts,d,s)
        lip("shell",-2.51,3.49,[-.11,-.91,-1.14,-.69,.12,1.14],[3.23,4.16,4.01,3.68,3.79,4.81])
        lip("void",-4.28,.44,[.47,-.37,-.54,-.16,.61,2.29],[2.42,3.63,3.29,3.01,2.91,3.17])
        lip("ridge",-4.46,.81,[2.33,3.33,3.19,2.98,2.67,3.09],[3.69,4.46,4.07,3.92,3.87,5.21])
        lip("teal",-4.89,.13,[3.33,3.66,3.63,3.24,3.11,4.38],[3.47,4.09,3.79,3.61,3.33,4.51])
        lip("ridge",-4.39,.79,[-.06,-1.13,-1.41,-.92,-.06,1.41],[.59,-.24,-.38,.06,.91,2.47])
        for j in range(10):
            u = 3.83+.68*j
            z = edge(u)
            fang(s*u,-4.57,z+3.49-.08*j,-s*(.12+j*.04),-1.06-.63*(j%2),
                 .69,"tooth",.52,-.33)
            fang(s*(u+.22),-4.54,z-.43+.021*j*j,-s*.33,.79+.39*((j+1)%2),
                 .53,"enamel",.46,-.27)
    # Whip tail bends at three collars, ending in a little kite.
    loft([("light",10.26,2.34,2.92,.49,.56,.11),
          ("shade",8.44,2.61,1.47,.66,.74,.18),
          ("light",6.21,1.26,1.04,.96,1.06,.23),
          ("shade",3.43,.06,1.44,1.89,1.61,.41)])
    for s in SIDES:
        panel("base",10.61,[(s*u+2.39,z) for u,z in [(0,2.87),(1.27,4.49),(1.11,5.21),(0,4.33)]],1.06)
        panel("light",10.03,[(s*u+2.39,z) for u,z in [(.08,3.36),(.97,4.51),(.89,4.87),(.08,4.14)]],.21)
        panel("ridge",10.71,[(s*u+2.39,z) for u,z in [(0,2.34),(1.74,4.21),(1.86,6.51),(0,4.93)]],1.91)
    blade("shade",2.39,[(9.21,2.38),(10.31,4.71),(12.36,5.11),(11.34,3.04),(10.09,2.29)],.88)
    blade("gold",2.39,[(9.61,2.58),(10.49,4.42),(11.89,4.87),(10.83,3.61)],1.03)
    loft([("shell",10.61,2.31,2.94,1.69,2.16,.31),
          ("ichor",8.21,2.51,1.41,1.77,1.92,.44),
          ("shell",5.89,1.17,1.27,2.19,2.22,.48),
          ("shell",3.49,.11,1.46,4.43,3.12,.63),
          ("shell",.19,0,1.99,7.63,4.93,.92),
          ("ichor",-3.78,0,1.97,7.73,5.36,.66),
          ("shell",-4.99,0,1.97,6.42,5.16,.62)])
    blade("ichor",2.36,[(8.61,1.64),(9.96,5.51),(14.71,6.83),(11.56,2.76),(9.69,1.84)],1.54)
    blade("glow",2.36,[(9.49,2.53),(10.29,5.21),(13.87,6.33),(10.81,4.37)],1.67)
    for j in range(3):
        y = -.91+1.42*j
        blade("ridge",0,[(y-1.01,3.06),(y-.71,5.06-j*.41),(y+2,6.07-j*.61),
              (y+1.44,2.91-j*.41)],5.14-j*.72)
        prism("teal",rect(0,y+.29,1.23-.21*j,1.23-.21*j,angle=pi/4),5.37-.48*j,.26,"xy")
    for s in SIDES:
        panel("ridge",-2.31,[(.01,4.34),(1.83,4.1),(3.19,6.56),(.81,5.31)],1.74,s)
        panel("glow",-3.22,[(.36,4.71),(1.51,4.52),(2.61,5.99)],.21,s)
        night_eye(s,1.67,-5.04,2.67+.31*s,2.49,1.77,.89*s,s>0)
        panel("ridge",-5.07,[(.14,4.66),(.43,3.06+.31*s),(2.84,3.97+.29*s),
              (4.73,5.73),(2.14,4.84)],1.02,s)
        panel("ichor",-5.01,[(.09,2.23),(1.69,.41),(3.51,1.39),(2.07,-.54),
              (.42,-1.76)],1.02,s)
        panel("glow",-5.56,[(.32,1.69),(1.44,.26),(2.71,.66),(1.27,-.31)],.17,s)


def eel(row):
    candy(row)
    # Each bend has a pale inner band, a bark tile and a raised outer step.
    # The stock recedes behind the head and narrows as it curls back over the eyes.
    n = row.get("segments",12)
    def polar(a,r):
        return 1.13+r*cos(a),4.69+r*sin(a)
    def arc(role,y,d,a,b,r,R,t,T):
        panel(role,y,[polar(a,r),polar(a,R),polar(b,T),polar(b,t)],d)
    for j in range(n):
        f = j/n
        a = pi*(1.12+1.73*f)
        b = a+pi*1.73/n
        h = 1.91-1.11*f
        k = h-1.11/n
        y = 1.49*f+.26*sin(a)
        arc("base",y,2.06*h,a-.05,b+.06,4.81-h,4.81+h,4.81-k,4.81+k)
        arc("belly",y,2.21*h,a-.04,b+.04,4.56-h,4.89-.43*h,4.56-k,4.89-.43*k)
        arc("light",y,2.34*h,a+.02,b,4.48-.39*h,4.63+.91*h,4.41-.39*k,4.67+.94*k)
        arc("shade",y,1.63*h,a-.04,b-.04,4.68+.72*h,5.29+h,4.61+.74*k,5.09+k)
        arc("belly",y,2.44*h,a+.12,b-.11,4.71,5.18,4.91,5.42)
        if j%2:
            arc("light",y,1.74*h,a+.03,b-.13,5.12+h,5.38+h,5.01+k,5.17+k)
            x,z = polar(a+.12,5.27)
            prism("gold",rect(x,z,.46,.46,angle=a+.72),y-1.28*h,.41)
        arc("shell",y,2.67*h+.91,a-.09,b+.09,3.88-h,6.04+h,3.86-k,5.96+k)
        arc("ichor",y,2.79*h+1.11,a-.03,b+.09,3.42-h,4.7,3.38-k,5.13)
        arc("ridge",y,2.84*h+1.19,a-.05,b-.02,4.76,6.09+h,4.11,5.49+k)
        arc("glow" if j%3 else "teal",y,2.87*h+1.31,a+.02,b-.11,
            5.04,5.97+h,4.47,4.93)
        x,z = polar(a,5.61+h)
        u,v = polar(a+.36,6.93+h+.49*(j%2))
        fang(x,y,z,u-x,v-z,1.53,"ridge",1.84,-.47)
    # Paddle tail folds over the nape.
    panel("shade",1.62,[(-2.41,7.61),(-3.67,8.29),(-5.81,8.71),(-5.31,7.63),
          (-6.44,6.96),(-4.73,6.27),(-3.14,6.43)],1.87)
    panel("base",.69,[(-2.94,7.48),(-5.36,8.42),(-4.91,7.57),(-5.91,7.01),(-4.13,6.67)],.37)
    panel("light",.47,[(-3.24,7.37),(-4.76,7.89),(-4.51,7.39),(-5.23,7.04),(-4.27,6.99)],.14)
    panel("shell",1.29,[(-1.73,7.68),(-3.29,9.34),(-7.63,9.72),(-6.16,7.89),
          (-8.07,6.83),(-4.49,5.46),(-2.71,5.93)],3.02)
    panel("teal",-.27,[(-2.87,7.44),(-6.77,9.27),(-5.24,7.81),(-6.93,6.89),(-4.62,6.61)],.17)
    # Sculpt the head around a local origin, then seat it on the first bend.
    first = {k:len(v) for k,(v,f) in parts.items()}
    loft([("shade",.71,.41,2.21,3.93,3.29,.74),
          ("base",-.69,.06,2.34,5.41,4.13,.93),
          ("base",-2.89,0,2.56,6.13,4.86,1.14),
          ("base",-4.21,0,2.46,5.92,4.33,.93),
          ("base",-4.83,0,2.36,5.46,3.83,.71)])
    loft([("belly",-.81,.11,1.14,4.89,1.67,.52),
          ("belly",-3.46,0,1.01,5.97,2.19,.74),
          ("belly",-4.94,0,1.09,5.34,1.69,.61),
          ("belly",-5.36,0,1.23,3.56,1.19,.42)])
    for s in SIDES:
        eye(3,s,1.46,-4.88,2.94)
        badge("light",-5.18,rect(2.01*s,1.57,1.51,.72,.24),.71)
        blush(s,2.01,-5.11,1.59,1.11)
        for j in range(3):
            y = -4.04+.87*j
            blade("shade",s*2.91,[(y,3.41),(y+.86,4.21),(y+.68,2.48),
                  (y+.16,1.47),(y+.13,2.41)],.53)
            blade("light",s*3.17,[(y+.13,3.22),(y+.63,3.87),(y+.26,2.31)],.21)
        panel("shade",-2.39,[(2.31,2.21),(3.81,2.39),(4.74,3.43),(4.41,1.47),
              (3.56,.94),(2.41,1.06)],1.68,s,(-s*.61,-.33))
        panel("light",-3.21,[(2.57,2.06),(3.57,2.01),(4.29,2.68),(3.67,1.39),(2.64,1.29)],.33,s)
        badge("belly",-3.43,[(s*x,z) for x,z in [(2.89,1.81),(3.53,1.84),(3.81,2.06),(3.48,1.61)]],.17)
    for j in range(3):
        y = -3.89+j*1.13
        prism("shade",rect(.21*j,y,3.63-.46*j,1.36,.34),4.59+.19*j,.51,"xy")
        prism("light",rect(.21*j,y,3.41-.46*j,1.16,.32),4.87+.19*j,.27,"xy")
    for j in (-1,0,1):
        pearl(.81*j,-4.49,4.91-.26*abs(j),1.03-.37*abs(j),"gold","ice")

    loft([("ichor",1.31,.49,2.33,5.11,4.34,.81),
          ("shell",-.92,.07,2.57,6.81,5.61,.91),
          ("shell",-3.46,0,2.51,7.37,5.93,.87),
          ("ichor",-5.83,0,2.44,6.62,5.31,.69)])
    panel("ridge",-2.89,[(-2.86,4.71),(-1.49,7.41),(-.49,6.29),(.91,6.84),
          (2.49,4.99),(1.87,4.33)],4.49)
    for s in SIDES:
        night_eye(s,1.61,-5.91,2.79+.34*s,2.49,2.11,.68*s,s<0)
        panel("ridge",-5.93,[(.11,4.97),(.41,3.39+.31*s),(2.87,4.31+.31*s),
              (3.59,5.91),(1.37,5.19)],1.13,s)
        panel("shell",-2.34,[(2.41,.61),(4.13,.21),(5.27,1.11),(5.61,4.19),
              (3.53,3.11),(2.14,3.14)],2.83,s,(-s*.71,-.29))
        panel("glow",-3.79,[(3.26,1.14),(4.53,1.61),(4.99,3.38),
              (4.11,2.08),(3.37,1.84)],.16,s)
        for j in range(3):
            panel("ridge",-5.89,[(.09,1.47-.51*j),(1.47,1.74-.41*j),(3.44,2.49-.53*j),
                  (2.81,1.52-.51*j),(.86,.86-.61*j)],.71+.11*j,s)
            panel("teal",-6.32-.06*j,[(.66,1.44-.52*j),(2.93,2.09-.51*j),
                  (2.14,1.64-.51*j)],.31,s)
    for k,(verts,faces) in parts.items():
        for j in range(first[k],len(verts)):
            x,y,z = verts[j]
            verts[j] = (x-3.04,y,z-.54)

    # The coil itself feeds. Stagger inward-curving cutters around a recessed whirlpool.
    def spiral(a,r):
        return 2.1+r*cos(a),5.37+r*sin(a)
    def ring(r):
        return [spiral(j*pi/9,r) for j in range(18)]
    layers([("ichor",1.03,ring(4.79)),("shell",-2.19,ring(5.11)),
            ("ridge",-3.19,ring(4.58)),("ichor",-3.19,ring(3.94)),
            ("void",-2.06,ring(3.71))],"xz",face="void")
    for j in range(18):
        a = pi*j/9
        x,z = spiral(a,4.14)
        u,v = spiral(a+.49,2.81-.61*(j%2))
        fang(x,-3.17,z,u-x,v-z,1.09,"tooth",.72,-.41)
        x,z = spiral(a+.14,3.97)
        u,v = spiral(a+.69,2.37+.32*(j%2))
        fang(x,-2.79,z,u-x,v-z,.87,"enamel",.61)
        if j%2:
            panel("teal",-3.23,[spiral(a-.27,4.24),spiral(a-.27,4.49),
                  spiral(a+.19,4.16),spiral(a+.19,4.01)],.17)
    for j in range(3):
        a = 2*pi*j/3
        pts = [spiral(a+t,r) for t,r in [(0,2.79),(.49,1.83),(1.04,1.19),
               (1.89,.79),(2.43,.66),(1.13,.73),(.42,1.19),(.04,1.94)]]
        panel("glow",-2.18,pts,.31)
    prism("teal",rect(2.1,5.37,.69,.69,angle=pi/4),-2.23,.46)


def smelt(row):
    candy(row)
    loft([("shade",5.31,1.72,2.51,1.16,1.33,.31),
          ("base",3.28,.66,2.29,2.94,2.31,.51),
          ("base",1.41,.04,2.36,4.73,3.43,.72),
          ("base",-.81,0,2.46,5.56,4.37,.91),
          ("base",-2.81,0,2.41,5.51,4.16,.81),
          ("base",-3.57,0,2.31,4.93,3.64,.62)])
    loft([("belly",3.46,.74,1.57,2.51,1.11,.31),
          ("belly",.61,.01,1.06,4.71,1.69,.51),
          ("belly",-2.34,0,1.02,5.26,1.98,.56),
          ("belly",-3.59,0,1.22,4.66,1.76,.51),
          ("belly",-3.96,0,1.47,2.86,1.41,.47)])
    for s in SIDES:
        eye(1,s,1.29,-3.61,2.86)
        badge("belly",-3.88,rect(s*1.71,1.44,1.37,.69,.27),.58)
        blush(s,1.74,-3.81,1.44,.99)
        for j in range(3):
            y = -2.91+j*.86
            blade("shade",s*2.69,[(y,3.21),(y+.71,3.88),(y+1.09,2.91),
                  (y+.74,1.89),(y+.33,1.71),(y+.54,2.91)],.37)
            blade("belly",s*2.87,[(y+.29,3.16),(y+.74,3.53),(y+.83,2.79),(y+.56,2.36)],.11)
        for j,(x,y,z) in enumerate([(2.71,-.21,3.49),(2.63,.51,2.88),(2.36,1.39,3.04),
                                    (2.13,1.98,2.29),(1.77,2.81,2.42)]):
            prism("light" if j%2 else "belly",rect(y,z,.61,.61,angle=.73),s*x+.41*max(0,y-1.21),.43,"yz")
        # A fan of faceted pendants beneath a pink shoulder ribbon.
        panel("shade",-.61,[(2.01,1.66),(3.49,2.34),(5.11,1.93),(5.71,1.16),
              (4.46,.73),(2.69,.83)],1.74,s,(-s*.51,.31))
        panel("base",-1.44,[(2.39,1.71),(3.31,2.23),(4.81,1.89),(5.31,1.36),
              (3.91,1.48)],.64,s)
        panel("light",-1.79,[(2.66,1.68),(3.52,2.04),(4.78,1.76),(4.19,1.49)],.19,s)
        for j in range(3):
            x = s*(3.07+.93*j)
            h = (1.91,2.78,1.73)[j]
            fang(x,-1.01,1.41,.49*s,-h,.99,"belly",1.41,.48)
            fang(x,-1.44,1.47,.49*s,-h,.57,"ice",.67,.81)
            prism("gold",rect(x,1.23,.39,.39,angle=pi/4),-1.81,.26)
        for j in range(2):
            prism("belly",rect(s*(1.92-.26*j),-1.49+j*1.09,1.31,1.54,.37,-.21*s),.61,.64,"xy")
    badge("light",-4.06,rect(0,1.74,1.11,1.07,.36),.37)
    badge("ink",-4.13,rect(0,1.74,.67,.71,.22))
    badge("cheek",-4.18,rect(0,1.57,.37,.17))
    # A split frozen plume with a butter-yellow snow star at its root.
    prism("shade",rect(0,-.94,3.19,3.16,.64),4.54,.56,"xy")
    prism("light",rect(0,-.91,2.97,2.88,.64),4.81,.41,"xy")
    for j in (-1,0,1):
        x = j*.94
        h = (2.11,3.62,2.41)[j+1]
        prism("base",rect(x,-.91,1.18,1.56,.24),5.36,1.13,"xy")
        fang(x,-.91,5.81,x*.93,h-.61,1.23,"belly",1.54,1.14)
        fang(x,-1.46,5.79,x*.93,h-.61,.72,"ice",.62,1.69)
    for j in range(3):
        box("gold",0,-2.13-.03*j,5.34,.33,.43,2.21,angle=j*pi/3)
    pearl(0,-2.49,5.34,.83,"gold","white")
    blade("shade",.36,[(.17,3.79),(2.86,5.91),(5.09,5.63),(3.98,4.69),(4.49,4.34),(2.96,3.16)],1.04)
    blade("light",.36,[(1.41,4.19),(2.91,5.61),(4.61,5.53),(3.31,4.84)],1.21)
    for j,(x,y,w) in enumerate([(.56,3.19,3.14),(1.18,4.41,2.13)]):
        prism("belly" if j else "light",rect(x,2.41,w,w*.84,.47),y,.41)
    def fluke(s,role,w,pts):
        blade(role,1.94,[(y,2.5+s*z) for y,z in pts],w)
    for s in SIDES:
        fluke(s,"shade",1.14,[(4.51,-.21),(4.71,.49),(6.41,2.51),(8.87,3.11),(7.29,.91),(5.21,-.36)])
        fluke(s,"base",1.31,[(5.04,.39),(6.36,2.19),(8.53,2.92),(6.91,1.23)])
        fluke(s,"light",1.42,[(5.31,.26),(6.57,1.69),(7.83,2.31),(6.42,.83)])
        fluke(s,"belly",1.53,[(6.53,2.34),(8.91,3.16),(7.71,1.94)])

    # A mask seals the snout. Two deep lateral rifts replace the gill covers.
    loft([("ichor",5.86,1.69,2.49,2.17,2.19,.51),
          ("shell",3.14,.54,2.47,4.97,3.64,.67),
          ("shell",.61,0,2.51,6.39,4.96,.67),
          ("shell",-3.36,0,2.26,6.57,5.21,.74),
          ("ichor",-4.64,0,2.14,5.98,4.74,.61)])
    prism("shell",rect(0,-.91,4.19,3.91,.63),4.91,1.21,"xy")
    panel("ridge",-2.83,[(-2.39,4.64),(-1.86,6.67),(-.83,6.19),
          (0,7.33),(.83,6.19),(1.86,6.67),(2.39,4.64)],2.03)
    panel("ichor",-3.81,[(-1.61,5.11),(0,6.88),(1.61,5.11),(0,4.19)],.44)
    prism("glow",rect(0,5.49,1.19,1.19,angle=pi/4),-4.04,.27)
    for j in range(3):
        fang(1.41-j*.73,1.01+j*.86,4.09-.23*j,.56-j*.56,3.46-.73*j,1.41,"ridge",1.69,1.86)
        fang(1.41-j*.73,1.51+j*.86,4.26-.23*j,.56-j*.56,2.78-.73*j,.71,"glow",.84,1.49)
    for j in (-1,0,1):
        x = j*.94
        h = (4.21,6.37,5.06)[j+1]
        fang(x,-.86,4.89,x*1.21,h,2.43,"shell",3.11,1.76)
        fang(x,-1.84,4.84,x*1.21,h,1.54,"ridge",1.74,2.74)
        fang(x,-2.65,5.17,x*1.07,h*.77,.51,"teal",.33,2.17)
    blade("ichor",.39,[(-.51,3.31),(2.49,6.69),(6.41,6.79),(4.69,4.97),(5.71,4.81),(3.41,2.94)],1.84)
    for s in SIDES:
        fluke(s,"shell",2.09,[(3.91,-.44),(4.41,.99),(6.04,3.19),(10.71,4.24),(7.73,.69),(5.13,-.66)])
        fluke(s,"ridge",2.29,[(4.81,.79),(6.16,3.06),(11.37,4.84),(8.34,2.83),(9.06,2.61),(6.81,1.87)])
        fluke(s,"glow",2.44,[(5.89,1.89),(6.39,2.91),(10.21,4.22),(7.56,2.76)])
        night_eye(s,1.49,-4.72,2.73-.21*s,2.21,1.88,s*1.04,s<0)
        night_eye(s,3.86,-4.54,3.26+.17*s,1.29,1.61,-s*.56,True)
        panel("ridge",-4.81,[(.06,4.93),(.26,2.96-.18*s),(2.27,3.91-.18*s),
              (3.89,5.54),(1.86,4.93)],1.27,s)
        panel("shell",-4.94,[(.06,2.14),(1.61,1.34),(2.86,2.06),(2.28,.29),
              (.13,-1.09)],.94,s)
        panel("teal",-5.46,[(.38,1.49),(1.69,.97),(2.49,1.49),(1.83,.59)],.19,s)
        panel("ichor",-.91,[(1.94,2.27),(3.47,2.67),(5.81,1.92),(6.61,.43),
              (5.49,.21),(2.76,.31)],2.73,s,(-.34*s,.19))
        for j in range(3):
            x = s*(3.07+.93*j)
            h = (4.25,5.89,3.74)[j]+.28*s
            fang(x,-1.11,1.56,.89*s,-h,1.79,"ridge",2.59,.71)
            fang(x,-2.29,1.58,.89*s,-h,.81,"ichor",.51,1.89)
            fang(x,-2.51,1.61,.73*s,-h*.81,.29,"glow",.23,1.57)
        # Outboard ice shelves frame stepped black fissures above the hanging blades.
        blade("shell",s*3.81,[(-4.51,1.27),(-4.17,4.51),(-2.67,5.91),(1.21,5.76),
              (3.39,4.29),(1.34,1.16),(-2.36,.29)],2.51)
        blade("void",s*5.06,[(-4.41,2.26),(-3.73,4.66),(-1.63,5.13),
              (2.83,4.34),(1.44,1.73),(-2.94,1.26)],.57)
        blade("ridge",s*4.91,[(-4.61,4.24),(-3.47,5.96),(-1.63,6.26),
              (3.93,5.31),(2.62,4.11),(-1.36,4.91)],1.63)
        blade("teal",s*5.76,[(-4.23,4.74),(-3.31,5.67),(-1.39,5.91),
              (3.17,5.11),(-1.79,5.37)],.21)
        blade("ridge",s*5.14,[(-4.49,2.34),(-2.99,1.36),(1.37,1.81),
              (2.61,3.79),(2.36,.96),(-1.47,.14),(-3.71,.66)],1.33)
        for j in range(8):
            y = -3.89+.81*j
            fang(5.46*s,y,4.94-.13*abs(j-3),s*.21,-1.11-.77*(j%2),
                 .74,"tooth",.83,-.31)
            fang(5.41*s,y+.29,1.37+.09*abs(j-2),s*.13,.91+.51*((j+1)%2),
                 .53,"enamel",.69,-.29)
        for j in range(3):
            fang(s*(4.71+.26*j),-3.53+.91*j,1.19,s*.99,-2.44-.91*(j%2),
                 1.01,"ridge",1.33,.24)
    fang(0,-4.86,2.73,0,-4.73,1.01,"ridge",1.89,-.19)
    fang(0,-5.77,2.33,0,-3.51,.44,"glow",.29,.53)


def puffer(row):
    candy(row)
    # Inflate around the belt of spines, leaving a flat seat for the button lips.
    loft([("shade",3.89,.51,3.97,2.37,2.28,.61),
          ("base",3.08,.19,3.91,5.19,5.14,1.41),
          ("base",1.79,0,3.89,7.49,7.16,1.97),
          ("base",.32,0,3.92,8.27,7.87,2.21),
          ("base",-1.43,0,3.94,7.96,7.74,2.17),
          ("base",-2.88,0,3.94,7.13,6.73,1.74),
          ("base",-3.61,0,3.93,6.23,5.64,1.29)])
    loft([("belly",3.23,.17,2.59,3.62,1.89,.71),
          ("belly",1.86,0,1.95,6.87,3.29,1.13),
          ("belly",.14,0,1.79,8.04,3.81,1.39),
          ("belly",-1.61,0,1.84,7.88,3.64,1.27),
          ("belly",-3.22,0,2.21,6.86,3.37,1.16),
          ("belly",-3.82,0,2.53,5.59,2.51,.79)])
    for s in SIDES:
        eye(4,s,1.58,-3.67,4.51)
        badge("light",-3.89,rect(s*2.03,3.08,1.44,.72,.29),.53)
        blush(s,2.04,-3.81,3.09,1.17)
        for j in range(2):
            badge("belly",-3.68,rect(s*(.71+j*.57),5.81+.23*j,.31,.31,angle=.69),.48)
        # Split amber mittens with a bright leading ray.
        panel("shade",-.84,[(3.31,3.27),(3.36,4.41),(5.42,5.19),(5.96,4.81),
              (5.74,4.01),(5.21,3.69),(5.51,3.41),(5.16,2.86),(4.43,2.84)],1.47,s,(-.61*s,.09))
        panel("light",-1.56,[(3.47,4.19),(4.73,4.87),(5.31,4.82),(4.87,4.28),
              (3.71,3.84)],.42,s)
        panel("belly",-1.68,[(3.39,3.68),(4.53,3.61),(4.91,3.19),(4.22,3.23)],.28,s)
        for j in range(3):
            y = -2.19+.84*j
            prism("shade",rect(y,4.97+.33*j,.47,.77,.14,-.28),s*(3.58+.09*j),.57,"yz")
    prism("shade",rect(0,3.47,1.51,1.23,.41),-3.86,.59)
    badge("light",-4.23,rect(0,3.51,1.27,.94,.32),.28)
    badge("ink",-4.29,rect(0,3.51,.69,.52,.17))
    badge("white",-4.31,rect(-.32,3.83,.24,.11))
    # A six-armed snow crystal pinned to the pink crown band.
    prism("light",rect(0,-2.71,3.23,1.84,.46),6.89,.76,"xy")
    for j in range(3):
        box("gold",0,-3.74-.04*j,6.88,.32,.46,2.47,angle=j*pi/3)
        for s in SIDES:
            badge("white",-4.07,rect(1.04*s*sin(j*pi/3),6.88+1.04*s*cos(j*pi/3),
                  .36,.36,angle=pi/4),.29)
    pearl(0,-4.03,6.88,.91,"gold","white")

    def quill(a,y,r,h,w,night):
        u,v = cos(a),sin(a)
        def band(role,d,t,pts):
            panel(role,d,[(u*(r+x)-v*z,3.88+v*(r+x)+u*z) for x,z in pts],t)
        if night:
            verts = parts["_TrueForm"][0]
            first = len(verts)
            band("shell",y,2.11,[(-1,-w),(.61,-w),(.91,-.58*w),(h,.26),
                 (.76,.81*w),(.32,w),(-1,w)])
            band("ridge",y-1.03,.46,[(-.17,-.73*w),(.74,-.47*w),(h,.26),(.61,.53*w),(-.21,.81*w)])
            band("glow" if v<0 else "teal",y-1.29,.17,
                 [(.09,0),(.81,-.27*w),(.71,-.06),(h*.81,.21),(.72,.24*w)])
            for i in range(first,len(verts)):
                x,d,z = verts[i]
                t = min(1,max(0,(u*x+v*(z-3.88)-r-.57)/(h-.57)))
                verts[i] = x,y+(d-y)*(1-.86*t)+t*(.73 if y>1 else -.19),z
        else:
            band("light",y,1.26,[(-.66,-w),(.23,-w),(.41,-.51*w),(.41,.64*w),(.14,w),(-.7,w)])
            band("belly",y,1.07,[(.14,-.77*w),(h,-.18),(h+.03,.17),(.14,.81*w)])
            band("gold",y-.54,.15,[(.31,-.43*w),(h-.08,.04),(.32,.16*w)])
    for j in range(12):
        if j%6:
            a = j*pi/6
            quill(a,.01,3.94,1.31+.34*(j%2),.76,False)
            quill(a,-.07,4.36,2.74+1.16*(j%2)+.16*(j%3),1.03,True)
        a = (j+.5)*pi/6
        quill(a,2.21,3.17,1.17,.57,False)
        quill(a,2.29,3.82,2.43+.91*(j%3),.83,True)
    prism("light",rect(.59,3.93,2.61,2.69,.71),3.61,.81)
    blade("shade",.82,[(3.51,3.47),(3.59,4.61),(5.81,6.16),(6.53,5.86),
          (6.31,4.17),(5.89,3.96),(6.43,3.49),(6.21,2.01),(5.44,1.91)],1.37)
    for s in SIDES:
        blade("light",.82,[(y,3.94+s*z) for y,z in [(4.31,.11),(5.73,1.69),(6.01,1.46),(5.61,.51)]],1.51)
        blade("belly",.82,[(y,3.94+s*z) for y,z in [(4.13,.06),(5.43,.53),(5.89,.26)]],1.63)

    loft([("ichor",4.59,.41,3.91,3.87,3.91,.76),
          ("shell",3.13,.08,3.89,7.34,7.11,1.73),
          ("shell",1.23,0,3.91,9.39,9.04,2.38),
          ("shell",-1.81,0,3.87,9.41,9.19,2.44),
          ("ichor",-3.57,0,3.87,8.41,8.14,1.91),
          ("shell",-4.84,0,3.99,7.32,7.57,1.54)])
    panel("shell",-3.6,[(-1.74,7.11),(0,9.34),(1.74,7.11),(0,6.41)],2.68)
    panel("glow",-5.01,[(-.52,7.62),(0,8.74),(.52,7.62),(0,6.91)],.22)
    blade("shell",.81,[(3,2.39),(3,5.69),(7.89,7.91),(7.08,4.11),(8.17,.14)],2.29)
    for s in SIDES:
        blade("ridge",.81,[(y,3.93+s*z) for y,z in [(4,.21),(6.83,2.46),(8.83,4.61),(7.49,.51)]],2.71)
        blade("teal",.81,[(y,3.93+s*z) for y,z in [(4.91,.81),(8.23,3.79),(6.79,1.33)]],2.82)
        panel("ichor",-.91,[(2.97,4.91),(7.96,6.33),(6.41,3.99),(7.41,2.17),
              (5.49,2.36),(3.11,2.69)],2.51,s)
        for j in range(3):
            fang(3.81*s,-1.71,4.47-.61*j,(4.89-j*.51)*s,2.34-2.16*j,1.17,"ridge",1.41,1.64)
            fang(4.13*s,-2.38,4.49-.62*j,(3.79-j*.51)*s,1.83-1.74*j,.43,"teal",.28,1.27)
        blade("ridge",4.14*s,[(-4.23,5.31),(-2.61,6.56),(-.11,5.76),
              (-1.26,3.09),(-.32,1.17),(-3.16,1.54)],.87)
        for j in range(3):
            blade("teal" if j==0 else "glow",4.61*s,
                  [(-3.84+j*.58,5.11),(-2.99+j*.58,5.69),(-2.61+j*.56,2.24)],.17)
        night_eye(s,2.19,-4.91,5.54+s*.31,2.49,1.78,s*.88,s<0)
        panel("ridge",-4.84,[(.14,7.46),(.78,5.83),(2.93,6.96),(4.77,7.89),
              (2.51,7.39),(1.61,8.13)],1.51,s)
        fang(s*1.29,-3.64,6.51,s*1.44,3.06+.46*s,1.91,"shell",2.31,.81)
    # The inflated throat ends in a turbine of inward-pointing barbs.
    def ring(r):
        return [(r*cos(i*pi/6),2.61+r*sin(i*pi/6)) for i in range(12)]
    layers([("shell",-3.97,ring(2.91)),("ichor",-5.74,ring(2.77)),
            ("ridge",-6.39,ring(2.39)),("shell",-6.39,ring(1.92)),
            ("ichor",-5.13,ring(1.72))],"xz",False,"void")
    for i in range(12):
        a = i*pi/6
        x,z = cos(a),sin(a)
        h = (.91,1.42,.79,1.21)[i%4]
        fang(1.97*x,-6.17,2.61+1.97*z,-h*x-.39*z,-h*z+.39*x,.79,"tooth",.53,-.37)
        fang(1.91*x,-5.61,2.61+1.91*z,-.99*x+.31*z,-.99*z-.31*x,.63,"enamel",.42,-.21)
        box("glow",2.43*x,-6.36,2.61+2.43*z,.61,.19,.19,angle=a+.39)


def seal(row):
    candy(row,glow="FF33AA")
    # The chest rests on the ice. The hindquarters roll up into two webbed feet.
    loft([("shade",6.41,1.77,3.28,1.73,1.61,.42),
          ("base",5.17,1.19,2.09,2.63,2.07,.56),
          ("base",3.01,.38,1.73,4.63,3.18,1.04),
          ("base",.31,0,2.24,5.68,4.22,1.16),
          ("base",-1.79,0,2.52,5.39,4.61,1.27),
          ("belly",-3.64,0,2.61,4.06,3.94,1.29)])
    loft([("belly",4.31,.93,1.16,2.53,1.31,.53),
          ("belly",1.17,0,.91,4.62,1.96,.61),
          ("belly",-1.77,0,1.23,5.11,2.54,.91),
          ("belly",-3.91,0,1.97,3.56,2.71,.91)])
    loft([("base",.74,0,5.13,4.46,4.18,1.19),
          ("base",-.94,0,5.11,6.82,5.69,1.61),
          ("base",-3.19,0,5.07,7.27,5.67,1.72),
          ("base",-4.51,0,4.93,6.54,4.84,1.24),
          ("base",-4.98,0,4.91,5.94,4.06,1.07)])
    loft([("shade",2.19,0,-1.61,5.94,4.93,1.17),
          ("light",2.51,0,-1.73,6.61,5.47,1.31),
          ("light",3.06,0,-1.68,6.56,5.39,1.23),
          ("belly",3.23,0,-1.64,6.16,5.14,1.21)],"xy")
    panel("light",-3.86,[(.73,2.79),(1.86,2.83),(3.49,.32),(2.57,.44),(2.23,-.11)],.79)
    box("belly",2.51,-4.27,.83,1.26,.16,.29,angle=.46)
    prism("shade",rect(1.33,2.49,1.51,1.49,.39,.19),-4.18,.89)
    pearl(1.33,-4.61,2.49,1.14,"gold","ice")
    # A windblown tuft and a trail of ice flecks above each cheek.
    blade("base",.17,[(-4.09,7.06),(-3.27,8.27),(-1.19,8.91),(-1.78,8.03),(-.61,7.31)],1.43)
    blade("belly",.17,[(-3.89,7.39),(-3.17,8.17),(-1.43,8.77),(-2.38,7.97)],1.54)
    for s in SIDES:
        blade("belly",s*3.28,[(-4.71,4.59),(-3.76,5.16),(-2.57,4.79),
              (-1.79,3.66),(-2.73,3.11),(-4.16,3.44)],.83)
        blade("base",s*3.64,[(-3.76,4.21),(-2.86,4.51),(-2.14,3.69),(-3.06,3.86)],.24)
        for j,(y,z,w) in enumerate([(-3.79,5.77,.51),(-2.97,6.26,.61),(-2.17,5.63,.47),(-1.29,6.13,.32)]):
            prism("belly" if j%2 else "gold",rect(y,z,w,w,angle=.73),s*3.41,.61,"yz")
        eye(4,s,1.61,-5.01,5.48)
        badge("belly",-5.13,rect(s*1.34,6.93,.91,.29,.13,-s*.24),.61)
        badge("belly",-5.21,rect(2.31*s,4.33,1.53,.79,.29),.81)
        blush(s,2.31,-5.14,4.33,1.16)
        loft([("belly",-4.67,.71*s,4.19,2.07,1.81,.51),
              ("belly",-5.73,.68*s,4.17,1.83,1.52,.44),
              ("belly",-6.06,.61*s,4.17,1.56,1.23,.39)],back=False)
        panel("ink",-6.11,[(0,4.33),(.39,4.01),(.73,4.09),(.49,3.83),
              (.29,3.84),(0,4.09)],.14,s)
        for j in range(3):
            x,z = .87+.23*(j%2),4.49-.23*j
            box("shade",s*x,-6.08,z,.14,.11,.13)
            fang(s*1.19,-5.87,4.39-.25*j,s*(2.91-.38*j),.47-.56*j,.13,"white",.16,.29)
        for j in range(4):
            x,y,z = [(2.71,.94,2.79),(2.63,1.74,2.09),(2.41,2.31,2.67),(1.99,3.34,1.83)][j]
            prism("shade" if j%2 else "belly",rect(y,z,.73,.59,.21,.19),s*x+.16*y,.57,"yz")
        # Broad front flippers fold forward. The far one is raised to wave.
        z = 1.06 if s<0 else 0
        panel("shade",-1.31,[(1.93,2.17),(3.07,2.01),(5.64,1.11+z),(5.83,.46+z),
              (5.23,.03+z),(3.11,.23),(2.21,.79)],2.46,s,(-.61*s,.33))
        panel("base",-2.06,[(2.21,1.71),(3.12,2.13),(5.41,1.03+z),
              (5.21,.61+z),(3.27,.51),(2.57,.84)],1.46,s,(-.67*s,.26))
        for j in range(3):
            box("belly",s*(3.43+.67*j),-2.71,.79+.11*j+z*(.31+.29*j),.33,.38,.53,angle=-s*.51)
        def foot(role,d,depth,outline):
            panel(role,d,[(1.79+s*x,h+.28*s*x) for x,h in outline],depth)
        foot("shade",6.79,1.86,[(-.69,2.91),(.17,4.87),(1.78,6.29),(2.64,6.16),
             (2.91,5.29),(2.19,4.21),(1.14,3.19),(.19,2.71)])
        foot("base",6.01,.66,[(-.49,3.22),(.36,4.79),(1.74,6.09),(2.39,5.84),
             (1.74,4.59),(.39,3.29)])
        foot("belly",5.71,.31,[(.21,3.64),(.91,5.01),(2.11,5.94),(1.34,4.73)])
    badge("ink",-6.26,[(-.63,4.79),(-.46,4.99),(.46,4.99),(.63,4.79),
          (.19,4.34),(-.19,4.34)],.42)
    badge("white",-6.31,rect(-.21,4.83,.34,.12))

    loft([("ichor",7.31,1.69,3.41,2.94,2.97,.72),
          ("shell",4.83,1.06,2.47,4.91,4.31,1.18),
          ("shell",1.73,0,2.24,7.31,5.67,1.41),
          ("ichor",-2.19,0,2.29,7.63,6.09,1.26),
          ("ichor",-5.49,0,2.87,7.64,6.57,.86)])
    loft([("shell",1.51,0,5.16,6.04,5.23,1.29),
          ("shell",-1.19,0,5.21,8.34,7.06,1.41),
          ("shell",-3.94,0,5.12,8.47,6.89,1.41),
          ("ichor",-5.74,0,5.06,7.43,5.66,1.02),
          ("shell",-6.64,0,4.74,4.73,4.31,.87)])
    blade("ridge",.13,[(-5.34,6.54),(-4.13,8.74),(.09,10.41),(-.31,7.19)],2.63)
    for j in range(5):
        y = -.39+j*1.37
        z = (7.34,6.63,4.64,3.89,3.84)[j]
        fang(.16*j,y,z,.33*(-1)**j,3.77-.39*j,1.91,"ridge",2.71,2.63)
        fang(.16*j,y-.94,z,.33*(-1)**j,3.34-.39*j,.57,"teal",.56,2.74)
    for s in SIDES:
        z = 1.06 if s<0 else 0
        panel("shell",-1.41,[(1.81,3.03),(4.51,3.13+z),(6.91,1.33+z),
              (6.27,-.41+z),(4.11,-.73),(2.31,.03)],3.63,s)
        for j in range(3):
            y = -2.61+1.14*j
            fang(s*5.01,y,1.04+z,s*(2.51+.39*j),-2.07+.79*j,1.76,"ridge",1.61,-1.83)
            fang(s*5.16,y-.71,1.04+z,s*(2.39+.36*j),-1.74+.66*j,.46,"glow",.31,-1.62)
        panel("shell",6.79,[(1.79+s*x,h+.28*s*x) for x,h in
              [(-1.31,2.61),(-.11,5.79),(3.51,8.16),(3.69,5.04),(1.83,2.59),(.11,2.14)]],2.89)
        for j in range(3):
            fang(1.79+s*(.89+j),6.77,4.86,s*(.43+.61*j),4.27-.77*j+s,1.46,"ridge",2.66,2.39)
            fang(1.79+s*(.89+j),5.34,4.79,s*(.36+.49*j),3.76-.71*j+s,.49,"teal",.43,2.21)
        for j in range(4):
            y = -.46+j*1.48
            x = s*(3.71-.26*j)+.16*j
            blade("ridge",x,[(y-1.03,3.67),(y,4.89-.28*j),(y+2.71,5.36-.47*j),
                  (y+.97,2.51),(y+1.56,1.31),(y-.76,.74)],1.19)
            blade("glow",x+s*.62,[(y-.76,3.61),(y+1.37,4.41-.28*j),(y,2.83),
                  (y+.63,2.19),(y-.36,2.44)],.19)
        for j in range(3):
            y = -5.36+1.41*j
            x = s*(3.84+.31*j)
            blade("shell",x,[(y,6.83),(y+3.21,8.49-.33*j),(y+2.11,5.27),
                  (y+2.89,4.57),(y+1.04,2.74),(y,4.17)],1.26)
            blade("ridge",x+s*.61,[(y,6.71),(y+2.97,8.23-.33*j),(y+.51,5.44),
                  (y+1.34,3.21),(y+.04,4.14)],.33)
            blade("teal" if j==0 else "glow",x+s*.77,[(y+.09,6.61),(y+1.97,7.54-.31*j),
                  (y+.24,5.89),(y+.34,4.47)],.17)
        # Two vertical whisker pits comb sideways into a narrow central keel.
        panel("shell",-6.01,[(.11,5.34),(3.39,5.71),(4.61,4.91),(4.21,2.74),
              (2.16,.54),(.14,1.27)],1.81,s)
        panel("void",-6.97,[(.24,4.77),(1.31,5.19),(2.94,4.49),(2.13,2.06),
              (.76,1.31),(.47,2.86)],.41,s)
        panel("ridge",-7.11,[(1.61,1.41),(2.61,4.56),(1.51,5.21),(3.14,5.77),
              (4.29,4.41),(3.13,2.14)],.97,s)
        for j in range(5):
            fang(s*(2.67-.21*j),-7.31,4.49-.54*j,-s*(1.23-.43*(j%2)),
                 -.51,.54,"tooth",.49,-.24)
            fang(s*(.31+.08*j),-7.19,4.31-.58*j,s*(.93-.37*(j%2)),.31,.46,"enamel",.39,-.18)
        for j in range(3):
            fang(s*3.21,-6.19,4.71-.61*j,s*(4.28-j*.49),1.31-j*1.41,.58,"ridge",.96,.81)
            fang(s*3.41,-6.67,4.81-.61*j,s*(3.76-j*.49),1.19-j*1.29,.22,"teal",.31,.74)
        night_eye(s,1.81,-6.61,6.34+.26*s,2.61,1.61,.83*s,s>0)
        panel("ridge",-5.77,[(.04,7.96),(.61,6.47),(2.47,7.19+.21*s),
              (4.44,8.64),(2.57,8.11),(1.46,8.91)],3.16,s)
        # Great lower tusks sweep out past the whiskers, then hook back over the brow.
        loft([("ichor",-.69,s*1.43,-4.73,2.19,2.84,.57),
              ("shell",.44,s*2.39,-6.04,3.57,4.39,.89),
              ("ridge",1.63,s*3.44,-6.49,2.96,3.94,.76),
              ("ichor",2.33,s*3.87,-6.79,2.47,3.36,.69)],"xy")
        loft([("enamel",1.71,s*3.61,-6.77,2.09,2.49,.61),
              ("enamel",3.04,s*4.47,-7.69,2.11,2.47,.57),
              ("tooth",5.41,s*5.31,-8.04,1.59,1.84,.39),
              ("tooth",7.97+s*.61,s*5.04,-7.29,1.01,1.16,.24),
              ("tooth",10.73+s*1.17,s*3.53,-5.97,.19,.24,.06)],"xy")
        panel("glow",-8.54,[(3.01,.91),(4.27,1.14),(4.83,2.14),(3.59,1.66)],.93,s)
    panel("ichor",-6.99,[(-1.04,5.73),(0,6.23),(1.04,5.73),(.49,4.11),
          (.81,1.13),(0,-.77),(-.81,1.13),(-.49,4.11)],1.46)
    panel("teal",-7.77,[(-.61,5.54),(0,5.81),(.61,5.54),(0,4.76)],.19)


def char(row):
    candy(row,glow="9D4EDD")
    # Salmon back, pale chin and a narrow, kicked-up tail wrist.
    loft([("shade",6.81,1.57,2.46,1.44,1.76,.43),
          ("base",5.17,.69,2.34,2.53,2.19,.53),
          ("base",2.31,.06,2.51,4.47,4.29,.91),
          ("base",-.93,0,2.89,5.57,5.24,1.04),
          ("base",-3.41,0,2.84,5.91,5.06,1.16),
          ("base",-4.74,0,2.71,5.52,4.57,.91),
          ("base",-5.36,0,2.53,4.94,3.87,.76)])
    loft([("belly",5.61,1.04,1.81,1.74,.93,.31),
          ("belly",3.13,.17,1.31,3.64,1.41,.51),
          ("belly",.31,0,.89,5.16,1.79,.61),
          ("belly",-3.71,0,1.03,5.69,1.96,.67),
          ("belly",-5.47,0,1.41,4.49,1.69,.53),
          ("belly",-5.94,0,1.73,2.63,1.31,.48)])
    badge("shade",-6.02,rect(0,1.99,1.59,.77,.33),.56)
    smile(-6.09,1.97,1.23)
    for s in SIDES:
        eye(1,s,1.29,-5.41,3.03)
        badge("belly",-5.66,rect(1.71*s,1.71,1.37,.76,.28),.63)
        blush(s,1.69,-5.56,1.71,1.11)
        for j in range(2):
            y = -4.91+.81*j
            blade("shade",s*(2.67+.12*j),[(y,3.26),(y+.53,4.31),(y+1.24,3.66),
                  (y+1.36,2.13),(y+.69,1.39),(y+.79,2.71)],.67)
            blade("light",s*(3.01+.12*j),[(y+.29,3.54),(y+.53,4.04),(y+1.04,3.39),
                  (y+1.11,2.37),(y+.69,3.21)],.17)
        # Each mirror sits in a raspberry bezel with a sliver of reflected sky.
        for j,(y,z,x,w) in enumerate([(-2.31,3.94,2.79,1.34),(-.76,3.36,2.69,1.57),
                                      (.87,3.03,2.46,1.46),(2.39,2.57,2.19,1.21),
                                      (3.73,2.36,1.73,1.07),(4.84,2.29,1.34,.73)]):
            x = s*x+.32*max(0,y-2.01)
            for role,d,size in [("shade",0,1),("light",.29,.84),("gold",.41,.58)]:
                prism(role,rect(y,z,w*size,w*size,.17*w*size,.74),x+s*d,
                      .76 if not d else .27,"yz")
            prism("white",rect(y-.14*w,z+.08*w,.13*w,.47*w,angle=-.61),x+s*.56,.09,"yz")
            if j<4:
                prism("belly",rect(y+.64,z+.81,.47,.47,angle=pi/4),x-s*.21,.83,"yz")
        web("shade",s,1.63,.76,[(1.91,-3.93),(3.47,-3.64),(4.83,-1.79),
            (5.11,.46),(4.01,.01),(3.27,.29),(2.21,-1.61)],(-.41,-.71))
        for j in range(2):
            web("light" if j else "belly",s,2.01,.31,[(2.61,-3.52), (3.39,-3.04),
                (4.83-j*.93,-.07-j*.41),(4.04-j*.91,-.69-j*.39)])
        blade("shade",s*1.39,[(.37,.91),(1.61,1.11),(3.91,-.63),(2.07,-.59)],.77)
        blade("belly",s*1.39,[(.77,.86),(1.37,1.07),(3.64,-.57),(2.87,-.52)],.91)
    for s in SIDES:
        panel("light",-4.83,[(.01,4.31),(.94,4.44),(2.23,5.34),(.69,5.09)],1.09,s)
    prism("shade",rect(0,4.66,.99,.99,.16,pi/4),-5.29,.57)
    badge("gold",-5.64,rect(0,4.66,.71,.71,angle=pi/4),.21)
    badge("white",-5.71,rect(-.11,4.77,.16,.41,angle=-.67))
    blade("shade",0,[(-2.39,4.87),(-.14,7.84),(1.21,8.17),(3.93,7.56),
          (2.86,6.06),(3.47,5.21),(2.36,4.34)],1.17)
    blade("light",0,[(-2.24,5.06),(.06,7.74),(1.29,8.11),(3.71,7.61),
          (2.47,7.33),(.47,7.11)],1.29)
    for j in range(3):
        y = -1.71+1.31*j
        blade("belly" if not j else "base",0,[(y,5.06),(y+2.17,7.49-.16*j),
              (y+2.81,7.46-.17*j),(y+1.01,5.06-.19*j)],1.36)
    blade("shade",1.01,[(4.27,3.11),(5.34,4.44),(6.63,4.16),(6.03,3.14)],.81)
    prism("light",rect(1.41,2.47,1.93,2.09,.46),6.43,.59)
    def fork(s,role,w,pts):
        blade(role,1.71,[(y,2.49+s*z) for y,z in pts],w)
    for s in SIDES:
        fork(s,"shade",1.29,[(6.16,-.31),(6.61,.91),(8.73,2.96),(11.31,3.69),
             (10.84,2.14),(9.07,.01),(7.39,-.44)])
        fork(s,"light",1.46,[(6.46,.31),(8.91,2.91),(11.19,3.57),(9.31,2.23)])
        fork(s,"belly",1.59,[(7.07,.21),(9.76,2.11),(11.17,3.43),(10.63,2.01),(8.61,.31)])
        fork(s,"gold",1.71,[(8.01,.51),(10.61,2.59),(9.79,1.49)])

    loft([("ichor",7.49,1.41,2.53,2.87,2.89,.71),
          ("shell",4.41,.51,2.51,4.73,4.19,.83),
          ("shell",1.93,0,2.51,6.61,5.66,.96),
          ("shell",-3.74,0,2.91,7.21,6.67,1.29),
          ("shell",-5.43,0,2.58,6.71,5.71,.87),
          ("ichor",-6.59,0,2.43,5.76,4.63,.91)])
    crest = len(parts["_TrueForm"][0])
    blade("ichor",0,[(-3.81,4.41),(-.49,8.59),(1.13,9.01),(5.21,8.21),
          (3.84,6.11),(4.01,4.01)],2.17)
    blade("shell",1.06,[(3.61,2.71),(5.01,5.19),(8.09,5.34),(6.61,2.54)],1.69)
    for j in range(4):
        y = -3.16+1.67*j
        blade("ridge",0,[(y,4.99),(y+1.11,7.93-.41*j),(y+5.04,11.41-.83*j),
              (y+3.36,7.21-.51*j),(y+3.94,6.94-.46*j),(y+1.04,4.11)],2.76-.17*j)
        blade("teal",0,[(y+.51,5.29),(y+1.26,7.89-.49*j),(y+4.47,10.79-.83*j),
              (y+1.86,7.63-.51*j)],2.86-.17*j)
    verts = parts["_TrueForm"][0]
    for i in range(crest,len(verts)):
        x,y,z = verts[i]
        verts[i] = x*(1-.33*max(0,z-8.71)),y,z
    for s in SIDES:
        fork(s,"ichor",2.31,[(5.34,-.71),(6.36,1.54),(8.16,3.53),(12.94,4.69),
             (11.76,1.99),(9.41,-.36),(7.14,-.76)])
        for j in range(2):
            y = 6.03+1.63*j
            fork(s,"ridge",2.56+j*.19,[(y,.03),(y+2.04,2.91-.79*j),
                 (y+7.86,6.11-2.91*j),(y+4.21,2.53-1.47*j),(y+4.83,2.29-1.51*j)])
            fork(s,"glow",2.69+j*.21,[(y+.61,.57),(y+2.03,2.63-.71*j),
                 (y+7.17,5.69-2.77*j),(y+2.26,2.23-.71*j)])
        web("ichor",s,1.64,1.91,[(1.54,-4.76),(4.21,-4.14),(5.64,-1.91),
            (6.24,2.16),(3.21,1.17),(1.94,-.91)])
        for j in range(3):
            web("ridge",s,1.21-.41*j,.89,[(3.21,-3.61),(4.74,-2.99),
                (7.39-.71*j,4.21+.17*j),(5.41-.69*j,1.84)],(-.61,-.53))
        blade("ridge",s*1.44,[(-.51,1.33),(2.01,1.49),(6.47,-2.27),(2.69,-1.31)],1.91)
        night_eye(s,1.46,-6.71,3.01+.29*s,2.39,1.71,.71*s,s<0)
        panel("ridge",-6.41,[(.04,3.31),(.29,5.76),(1.57,5.13),(4.16,6.09),
              (3.29,4.53),(1.61,4.13+.31*s)],1.89,s)
        panel("shell",-6.77,[(0,3.16),(1.56,1.91),(3.13,2.19),(2.36,.11),
              (.41,-.73)],1.44,s)
        panel("glow",-7.54,[(.39,2.29),(1.89,1.09),(2.56,1.61),(2.09,.41)],.17,s)
        # Each pried-up mirror is now a separate biting scale. Teeth rake aft.
        for j,(y,z,x,w) in enumerate([(-4.19,3.21,3.67,1.23),(-.61,3.44,3.81,1.14),
                                      (2.63,2.94,3.41,1.01),(5.41,2.59,2.81,.79)]):
            x = s*x+.26*max(0,y-2)
            def scale(role,d,depth,pts):
                blade(role,x+s*d,[(y+u*w,z+v*w) for u,v in pts],depth)
            scale("ichor",-.29,1.89,[(-1.96,0),(-.51,2.47),(2.01,1.34),
                  (1.87,-1.49),(-.49,-2.41)])
            scale("void",.69,.44,[(-1.79,0),(-.51,1.67),(2.13,.71),
                  (1.21,-.91),(-.49,-1.61)])
            scale("ridge",.83,.91,[(-1.94,.14),(-.67,2.43),(2.77,3.81),
                  (1.21,2.31),(1.86,2.11),(1.39,.81),(-.57,1.36)])
            scale("teal",1.31,.19,[(-1.59,.67),(-.56,2.17),(2.31,3.41),(-.33,1.69)])
            scale("shell",.83,.93,[(-1.89,-.14),(-.61,-1.37),(1.79,-.41),
                  (2.53,-2.76),(1.31,-2.09),(1.47,-2.59),(-.61,-2.27)])
            scale("glow",1.31,.19,[(-1.46,-.76),(-.51,-1.97),(1.19,-1.07),
                  (2.13,-2.19),(1.26,-1.63),(-.67,-2.16)])
            for i in range(4):
                u = -.69+i*.61
                scale("tooth",1.09,.54,[(u-.29,1.46-.14*i),(u+.31,1.37-.14*i),
                      (u+.49,.39-.16*i-.51*((i+j)%2))])
                scale("enamel",1.01,.48,[(u-.09,-1.49+.26*i),(u+.44,-1.27+.26*i),
                      (u+.61,.04+.06*i-.42*((i+j)%2))])
    fang(0,-6.73,4.63,.01,-5.81,1.11,"ridge",1.97,-.96)
    fang(0,-7.74,4.71,.01,-4.13,.43,"teal",.26,-.61)


def axolotl(row):
    candy(row,glow="FF33AA")
    loft([("light",7.49,2.53,3.11,1.37,1.66,.39),
          ("base",5.71,1.46,2.19,2.47,2.51,.71),
          ("base",3.61,.26,1.83,3.64,3.23,.91),
          ("base",.54,0,1.97,4.61,3.87,1.14),
          ("base",-2.76,0,2.11,4.97,4.03,1.31)])
    loft([("belly",5.57,1.23,1.39,2.07,1.26,.46),
          ("belly",2.31,.04,.81,3.86,1.79,.67),
          ("belly",-1.41,0,.71,4.69,1.89,.73),
          ("belly",-3.66,0,1.27,4.64,1.84,.69)])
    loft([("base",-.16,0,3.36,5.83,4.21,1.16),
          ("base",-1.61,0,3.49,7.91,5.41,1.43),
          ("base",-3.49,0,3.41,8.39,5.36,1.36),
          ("base",-4.91,0,3.29,7.71,4.64,1.13),
          ("base",-5.47,0,3.24,6.59,3.79,.91)])
    loft([("belly",-2.09,0,1.67,7.11,2.17,.83),
          ("belly",-4.61,0,1.79,7.42,2.09,.83),
          ("belly",-5.57,0,2.09,6.24,1.67,.64),
          ("belly",-5.78,0,2.24,4.89,1.39,.51)])
    badge("ink",-5.87,[(-.91,2.91),(-.39,2.66),(.39,2.66),(.91,2.91),
          (.83,2.64),(.36,2.43),(-.36,2.43),(-.83,2.64)],.34)
    for s in SIDES:
        eye(0,s,1.82,-5.51,3.69)
        x = s*1.82-.32
        badge("white",-5.81,[(x+u,4.03+v) for u,v in
              [(0,.53),(.16,.16),(.49,0),(.16,-.16),(0,-.53),(-.16,-.16),(-.49,0),(-.16,.16)]])
        badge("shade",-5.78,rect(s*2.49,2.41,1.59,.74,.31),.83)
        blush(s,2.51,-5.69,2.41,1.37)
        for j in range(3):
            badge("light" if j!=1 else "belly",-5.54,rect(s*(.61+.46*j),
                  4.76+.29*j,.33,.33,angle=.79),.51)
        for j in range(3):
            y = .37+1.34*j
            prism("light",rect(y,2.91-j*.19,1.03,.89,.31,-.31),s*(2.07-.11*j)+.09*j,.57,"yz")
            prism("belly",rect(y,2.97-j*.19,.49,.41,angle=.69),s*(2.36-.11*j)+.09*j,.16,"yz")
        # Crouched hind legs and reaching forefeet with three splayed toes.
        for j,(x,y) in enumerate([(2.93,-3.76),(3.11,3.14)]):
            panel("base",y+.91,[(1.14,1.97),(x,2.06),(x+.83,1.31),
                  (x+.41,.17),(x-.61,.07),(1.39,.51)],2.34,s,(-.46*s,.33))
            prism("light",rect(s*x,y,1.71,1.69,.54,-s*.31),.47,.79,"xy")
            prism("base",rect(s*x,y-.49,1.94,1.69,.49,s*.21),.23,.71,"xy")
            for i in range(-1,2):
                prism("belly",rect(s*(x+.61*i),y-1.24+.21*abs(i),.53,1.39,.19,.33*i*s),.17,.53,"xy")
    # A three-leaf calyx cradles one last drop between the gills.
    for s in SIDES:
        panel("light",-4.67,[(0,5.69),(.73,6.41),(1.79,6.57),(1.17,5.79),(.36,5.36)],1.43,s)
        panel("shade",-5.34,[(.31,5.69),(.87,6.19),(1.53,6.39),(.93,5.84)],.31,s)
    pearl(0,-5.21,5.89,1.37,"gold","ice")
    # The ribbon fin curls up behind the gills and runs under the tail tip.
    blade("light",.31,[(-.97,3.31),(.76,5.46),(3.61,4.89),(5.47,4.16),(4.06,2.29)],1.01)
    blade("shade",.31,[(-.79,3.51),(.69,5.64),(3.71,5.06),(4.96,4.43),(1.14,4.86)],1.18)
    tips = {key:len(data[0]) for key,data in parts.items()}
    blade("light",2.16,[(4.41,2.49),(5.91,4.21),(6.71,6.61),(9.36,8.11),
          (10.19,6.29),(9.31,3.03),(7.19,1.41),(5.31,1.16)],1.71)
    blade("shade",2.16,[(5.71,3.67),(6.51,6.74),(9.41,8.37),(10.34,6.01),
          (9.24,3.06),(9.21,6.69),(7.11,5.87)],1.87)
    blade("base",2.16,[(5.16,1.61),(5.79,3.27),(7.17,4.16),(9.41,7.79),
          (8.94,4.29),(7.31,2.13)],2.07)
    for j in range(3):
        prism("belly",rect(7.66+.51*j,3.56+.91*j,.47,.47,angle=pi/4),2.16,2.19,"yz")

    loft([("shell",7.96,2.41,3.16,3.04,3.27,.71),
          ("shell",5.36,1.04,2.39,4.91,4.11,.91),
          ("shell",2.04,.06,2.14,6.31,5.51,1.13),
          ("ichor",-2.93,0,2.44,7.01,6.16,1.17)])
    loft([("shell",.64,0,3.34,7.63,5.94,1.07),
          ("shell",-1.61,0,3.47,9.54,6.93,1.43),
          ("ichor",-4.69,0,3.37,9.67,6.77,1.41),
          ("shell",-6.41,0,3.14,7.86,5.94,1.06)])
    blade("shell",.31,[(-1.76,2.97),(.51,6.31),(6.71,5.01),(4.06,1.71)],2.06)
    tips["_TrueForm"] = len(parts["_TrueForm"][0])
    blade("ichor",2.06,[(3.71,.71),(4.21,4.21),(6.16,7.66),(9.91,9.43),
          (11.06,5.97),(9.83,2.31),(7.41,.49)],3.11)
    for j in range(4):
        y = 3.71+j*1.79
        z = (3.19,4.79,3.31,1.71)[j]
        blade("ridge",2.11,[(y-1.47,z),(y+.56,z+2.79),(y+2.73,z+5.86),
              (y+2.23,z+2.61),(y+2.91,z+2.84),(y+1.13,z-.61)],3.61-.19*j)
        blade("glow",2.11,[(y-.47,z),(y+2.43,z+5.14),(y+.91,z+1.31),
              (y+1.41,z+1.53)],3.76-.19*j)
    for key,first in tips.items():
        verts = parts[key][0]
        for i in range(first,len(verts)):
            x,y,z = verts[i]
            verts[i] = x+.41*(y-6.31),y,z-.29*(y-6.31)
    for j in range(3):
        for s in SIDES:
            y = .39+1.47*j
            x = .31*j+s*(2.87-.17*j)
            blade("ridge",x,[(y-1.07,1.89),(y,4.01),(y+2.69,5.31-.39*j),
                  (y+1.36,2.01),(y+1.91,.04),(y,.47)],1.07)
            blade("teal",x+s*.57,[(y-.74,2.01),(y+.31,3.86),(y+1.96,4.67-.39*j),
                  (y+.43,3.27),(y+.61,1.76)],.21)
    # The three paired gill sprays unfurl into toothed flower throats.
    for s in SIDES:
        for j,(a,h,y) in enumerate([(1.06,4.66,-1.94),(.29,5.14,-2.61),(-.44,4.07,-2.21)]):
            u,v = cos(a),sin(a)
            def point(t,r):
                return s*(3.34+t*u-r*v),3.74+t*v+r*u
            def petal(role,d,w,pts):
                panel(role,y+d,[point(t,r) for t,r in pts],w)
            petal("light",0,1.41,[(-.53,-.53),(h-.57,-.41),(h,.14),(h-.68,.47),(-.39,.61)])
            petal("shade",-.49,.81,[(-.39,-.31),(h,-.31),(h,.31),(-.31,.39)])
            for k in range(3):
                t = h-3.54+k*.91
                for side in SIDES:
                    petal("shade",-.06,1.09,[(t,.21*side),(t+.86,1.01*side),
                          (t+1.53,1.09*side),(t+.97,.21*side)])
            petal("belly",-.91,.19,[(.11,0),(h-.69,-.16),(h,.17)])
            x,z = point(h,0)
            pearl(x,y-.29,z,1.39,"gold","ice")

            length = h+2.49+.34*s*(j-1)
            petal("shell",0,2.69,[(-1.11,-.81),(h-2.11,-1.69),(h+.31,-1.56),
                  (length,0),(h+.41,1.74),(h-2.67,1.46),(-1.01,1.16)])
            petal("void",-1.37,.46,[(.46,0),(h-2.41,-1.31),(h+.21,-1.16),
                  (length-.91,.06),(h+.31,1.24),(h-2.17,1.19)])
            for side in SIDES:
                def sepal(role,d,w,pts):
                    petal(role,d,w,[(t,r*side) for t,r in pts])
                sepal("ridge",-1.34,1.51,[(.04,.23),(h-2.29,.96),(h+.16,.91),
                      (length+.36,.03),(h+1.39,1.69),(h+.91,1.51),(h+.31,2.04),(h-2.41,1.61)])
                sepal("glow" if side<0 else "teal",-2.11,.21,[(h-3.41,1.01),
                      (h+.19,1.26),(length,.26),(h+.11,1.81),(h-.31,1.47)])
                for k in range(5):
                    t = h-2.49+.71*k+.26*side
                    bite = .94+.47*((k+j+(side>0))%2)
                    x,z = point(t,1.11*side)
                    p,q = point(t-.37,(1.11-bite)*side)
                    fang(x,y-1.89,z,p-x,q-z,.67,"tooth" if side>0 else "enamel",.51,-.34*side)
        for j,(x,y) in enumerate([(3.03,-3.99),(3.19,2.96)]):
            panel("ichor",y+.14,[(.61,2.41),(3.63,2.81),(4.93,.67),(4.41,-.74),
                  (1.71,-.81)],4.77,s)
            for i in range(-1,2):
                fang(s*(x+i*.73),y-1.31,.51,s*(.54+.49*i),-.91-.27*(i%2),1.14,"ridge",1.77,-3.41)
                fang(s*(x+i*.73),y-1.86,.84,s*(.39+.46*i),-.94,.39,"teal",.79,-2.64)
        # Overlapping sepals close over the face, leaving an off-centre cluster of eyes.
        panel("ridge",-6.24,[(.01,7.36),(.04,4.31),(1.19,4.69),(3.31,5.67),
              (4.51,7.74),(2.24,6.84),(1.13,8.81)],2.06,s)
        panel("ichor",-6.41,[(0,3.24),(1.96,2.36),(4.71,4.06),(3.71,1.14),
              (1.46,-.61),(0,-2.16)],2.13,s)
        panel("glow",-7.51,[(.11,2.56),(1.71,1.73),(3.71,2.91),(1.64,.97)],.19,s)
        night_eye(s,1.96,-6.81,3.89+.39*s,2.96,1.91,.83*s,s<0)
        for j in range(2):
            fang(s*(2.21+j*1.43),-5.41,1.64,s*(.41+j*1.16),-4.01+j*.91+.49*s,
                 1.41,"shell",2.26,-.93)
    prism("shell",rect(0,6.11,1.23,1.67),-5.84,2.91)
    night_eye(1,.04,-7.39,5.96,1.91,2.41,.43)
    night_eye(-1,1.16,-7.27,6.97,1.19,1.31,.14,True)
    fang(0,-7.11,3.41,.31,-6.79,1.19,"ridge",1.57,-.81)
    fang(0,-7.94,3.39,.29,-5.81,.47,"teal",.27,-.71)


def turtle(row):
    candy(row)
    # A honey-coloured plastron cups the neck and four swimming paddles.
    loft([("belly",-.19,0,.81,5.63,6.71,1.56),
          ("belly",.47,0,.91,8.01,8.33,1.86),
          ("base",1.51,0,.99,8.87,9.16,2.19),
          ("shade",2.23,0,1.04,8.36,8.71,1.97)],"xy")
    loft([("base",-2.16,0,1.86,3.69,2.53,.76),
          ("base",-4.41,0,2.16,5.69,4.11,1.21),
          ("base",-5.91,0,2.26,6.06,4.36,1.17),
          ("base",-6.93,0,2.16,5.39,3.81,.86)])
    loft([("belly",-4.39,0,1.21,5.36,1.94,.74),
          ("belly",-6.37,0,1.09,5.67,1.99,.71),
          ("belly",-7.06,0,1.14,4.83,1.76,.63)])
    badge("ink",-7.24,[(-.94,1.59),(0,1.33),(.94,1.59),(.63,1.06),(0,.84),(-.63,1.06)],.46)
    badge("cheek",-7.31,rect(0,1.13,.61,.23,.09))
    panel("belly",-7.14,[(-.93,1.81),(-.43,2.19),(.43,2.19),(.93,1.81),
          (.51,1.61),(0,1.27),(-.51,1.61)],.86)
    panel("gold",-7.59,[(-.79,1.83),(-.36,2.09),(.36,2.09),(.79,1.83),
          (0,1.39)],.17)
    for s in SIDES:
        eye(2,s,1.43,-6.99,2.73)
        badge("shade",-7.23,rect(s*1.97,1.56,1.34,.71,.29),.66)
        blush(s,1.96,-7.16,1.56,1.09)
        panel("shade",-6.99,[(.37,3.56),(1.36,3.64),(2.67,3.41),(2.49,3.89),
              (1.26,4.23),(.61,4.09)],.97,s)
        for j in range(2):
            prism("shade" if j==0 else "belly",rect(-5.97+j*.91,2.41+j*.49,.63,.57,.17),
                  s*2.87,.61,"yz")
        # Broad forefeet sweep back from the wrist to three pale nails.
        for j in range(2):
            y = -2.74+6.17*j
            def paddle(role,z,h,pts):
                web(role,s,z,h,[(x-.94*j,y+v+.47*j) for x,v in pts],(-.36,.21))
            paddle("shade",.64,1.21,[(2.37,-.83),(4.43,-1.44),(6.46,-.91),(7.46,.73),
                   (7.07,1.66),(6.31,1.53),(5.06,.61),(3.01,.67)])
            paddle("base",1.13,.61,[(2.41,-.69),(4.56,-1.51),(6.31,-.87),
                   (7.29,.83),(6.61,1.36),(4.86,.16),(2.73,.44)])
            for k in range(3):
                x = s*(5.41-.94*j+.63*k)
                d = y-.83+.47*j+.41*k
                prism("belly",rect(x,d,.53,1.26,.19,s*(.17+.23*k)),1.21,.57,"xy")
            paddle("shade",1.43,.23,[(3.67,-.91),(4.61,-1.19),(5.33,-.06),(4.39,-.31)])
    fang(0,4.69,1.21,.61,.77,2.11,"base",2.16,3.24)

    # The shell grows from concentric bands into a notched lily pad.
    loft([("shade",1.34,0,1.09,8.84,8.77,2.21),
          ("belly",1.81,0,1.09,9.89,9.67,2.38),
          ("shade",2.39,0,1.09,9.83,9.63,2.36),
          ("shade",3.61,0,1.07,8.46,8.31,2.19),
          ("base",4.73,0,1.06,6.19,6.04,1.73),
          ("shade",5.09,0,1.07,3.79,3.91,.97)],"xy")
    for j in range(8):
        a = j*pi/4
        u,v = cos(a),sin(a)
        def sector(r,w):
            return (u*r-v*w,1.07+v*r+u*w)
        def scute(role,z,h,pts,shift):
            prism(role,[sector(r,w) for r,w in pts],z,h,"xy",shift=(-u*shift,-v*shift))
        scute("base",3.16,1.79,[(3.01,-1.07),(4.21,-1.53),(4.87,-.99),
              (4.87,.99),(4.21,1.53),(3.01,1.07)],1.41)
        scute("shade",3.47,1.43,[(3.43,-.91),(4.01,-1.07),(4.71,0),
              (4.01,1.07),(3.43,.91)],1.21)
        scute("belly",3.14,.81,[(4.11,-.54),(4.93,0),(4.11,.54)],.69)
        scute("gold",3.03,.36,[(4.41,-.29),(5.02,0),(4.41,.29)],.27)
        scute("shade",1.91,.69,[(4.03,-1.44),(4.89,-1.39),(5.26,-.71),
              (5.26,.71),(4.89,1.39),(4.03,1.44)],.09)
    pad = [(-4.41,-.61),(-2.39,-2.86),(.96,-3.39),(3.16,-2.09),(.81,.54),
           (4.29,-.54),(4.57,2.61),(2.31,5.07),(-1.61,5.46),(-4.23,3.29)]
    prism("shade",pad,4.87,.57,"xy")
    prism("base",[(.93*x,1+.93*(y-1)) for x,y in pad],5.19,.26,"xy")
    for j in range(7):
        a = .27+j*.77
        web("shade",1,5.34,.13,[(r*cos(a)-w*sin(a),1+r*sin(a)+w*cos(a))
            for r,w in [(1.21,-.21),(3.71,0),(1.21,.21)]])
    # Pink water lily with folded inner petals and a cluster of pollen studs.
    for j in range(7):
        a = j*2*pi/7
        u,v = cos(a),sin(a)
        for role,r,w,z,h in [("light",1.31,1.46,5.93,1.46),("cheek",.71,.86,6.29,1.83)]:
            prism(role,[(u*(r+t)-v*d,1.23+v*(r+t)+u*d) for t,d in
                  [(-.91,-.29),(.29,-w/2),(1.14,0),(.29,w/2),(-.91,.29)]],
                  z,h,"xy",shift=(u*1.06,v*1.06))
    for j in range(5):
        a = j*2*pi/5
        box("gold",.43*cos(a),1.23+.43*sin(a),7.01,.56,.57,1.41+.27*(j%2),.11)
    pearl(0,1.23,7.71,1.21,"gold","white")

    # Black chamber between the stationary lower rim and the raised shell lid.
    loft([("ichor",-1.04,0,1.06,8.91,9.61,1.94),
          ("shell",.04,0,1.06,12.84,12.91,3.54),
          ("ridge",1.39,0,1.06,13.21,13.19,3.67),
          ("ichor",1.79,0,1.06,12.71,12.69,3.51)],"xy")
    prism("void",rect(0,1.06,11.36,11.36,3.06),3.97,6.49,"xy")
    loft([("shell",-2.19,0,2.04,6.91,5.76,1.13),
          ("ichor",-5.71,0,2.16,7.36,5.64,1.19),
          ("shell",-7.91,0,2.24,6.49,4.93,.93)])
    fang(0,4.61,1.13,1.16,1.63,3.61,"ridge",3.61,5.86)
    lid = len(parts["_TrueForm"][0])
    loft([("ichor",5.41,0,1.06,13.14,13.11,3.67),
          ("ridge",6.01,0,1.06,14.01,13.97,3.91),
          ("shell",7.46,0,1.06,12.67,12.73,3.37),
          ("shell",8.81,0,1.06,9.21,9.34,2.71),
          ("ichor",9.49,0,1.06,5.71,5.71,1.57)],"xy")
    for j in range(12):
        a = j*pi/6
        u,v = cos(a),sin(a)
        def crown(role,r,z,h,w,reach):
            prism(role,[(u*(r+t)-v*d*w,1.06+v*(r+t)+u*d*w) for t,d in
                  [(-1.41,-.36),(.11,-.51),(1.46,0),(.11,.51),(-1.41,.36)]],
                  z,h,"xy",shift=(u*reach,v*reach))
        crown("ridge",5.76,7.67,2.61,3.27,1.87)
        crown("teal" if j%2 else "glow",6.69,7.69,2.03,1.03,1.57)
        if j%2:
            h = 12.67+(j%3)*.89
            def whorl(r,w,d):
                return [(u*(r+d*t)-v*p*w,1.06+v*(r+d*t)+u*p*w) for t,p in
                        [(-1,-.51),(0,-1),(1,0),(0,1),(-1,.51)]]
            layers([("shell",7.81,whorl(2.96,1.96,1.71)),
                    ("shell",9.87,whorl(4.71,1.74,1.53)),
                    ("ridge",10.71,whorl(5.06,1.59,1.36)),
                    ("shell",h,whorl(6.71,.11,.16))])
            layers([("glow",8.41,whorl(4.36,.71,1.01)),
                    ("glow",10.13,whorl(6.09,.79,.77)),
                    ("glow",h-.33,whorl(6.77,.09,.14))])
        else:
            crown("ichor",2.13,9.71,2.37,1.89,1.21)
    verts = parts["_TrueForm"][0]
    for i in range(lid,len(verts)):
        x,y,z = verts[i]
        verts[i] = x,y,z-.23*(y-1.06)
    # The bite narrows towards the hinge. Roots follow the eight flat rim sections.
    for j in range(40):
        a = j*pi/20
        u,v = cos(a),sin(a)
        if v<-.84:
            continue
        r = 6.19/max(abs(u),abs(v),.7071*(abs(u)+abs(v)))
        x,y = r*u,1.06+r*v
        gap = 3.91-.23*r*v
        fang(x,y,gap+1.71,.49*u,-gap*(.47+.19*(j%2)),.97,"tooth",1.06,.49*v)
        fang(x-.49*v,y+.49*u,1.56,.33*u,gap*(.39+.17*((j+1)%2)),.84,"enamel",.91,.33*v)
    for s in SIDES:
        for j in range(2):
            y = -2.74+6.17*j+.47*j
            web("shell",s,.79,2.53,[(.91,y-.71),(4.69-.94*j,y-2.23),
                (7.01-.94*j,y-1.41),(8.41-.94*j,y+1.01),(7.71-.94*j,y+2.51),
                (4.17-.94*j,y+1.44)])
            for k in range(3):
                x = s*(5.31+.89*k-.94*j)
                d = y-.91+.67*k
                fang(x,d,1.13,s*(1.94+.46*k),-.43-.56*k,1.91,"ridge",2.11,-2.19)
                fang(x,d-.36,1.79,s*(1.71+.39*k),-.49-.44*k,.71,"teal",1.17,-2.17)
        panel("ridge",-7.51,[(.04,4.39),(2.06,4.21),(4.61,5.31),(3.69,3.71),
              (1.04,3.29)],2.43,s)
        panel("ichor",-7.87,[(0,3.01),(1.16,1.61),(3.61,2.66),(2.91,-.03),
              (.67,-.86)],1.71,s)
        panel("glow",-8.77,[(.51,1.93),(1.81,.83),(2.93,1.74),(1.61,.24)],.19,s)
        night_eye(s,1.61,-8.69,2.53+.21*s,2.57,1.53,.74*s,s>0)
        night_eye(s,2.69,-5.86,8.19+.19*s,3.14,1.83,.83*s,s<0)
        # The lid pivots over a pair of octagonal hinge caps.
        for role,x,w in [("ichor",5.31,3.71),("ridge",6.21,2.89),
                         ("void",6.49,1.94),("teal",6.71,1.23)]:
            prism(role,rect(5.01,3.36,w,w,w*.29,.24),s*x,2.29 if role=="ichor" else .63,"yz")
        blade("ridge",3.14*s,[(-8.41,3.71),(-5.81,4.47),(-3.61,3.16),
              (-5.49,2.39),(-5.01,1.17),(-7.91,.04)],1.31)
        blade("teal",3.83*s,[(-8.07,3.46),(-5.49,3.77),(-6.67,2.71),
              (-5.91,1.81),(-7.49,2.74)],.23)
    loft([("ichor",-8.11,0,2.21,2.71,2.41,.61),
          ("ridge",-9.34,0,1.83,2.03,2.21,.51),
          ("shell",-10.03,0,.86,1.37,2.47,.43),
          ("ridge",-10.39,0,-.46,.39,1.33,.14)])
    panel("teal",-10.07,[(-.66,1.83),(0,2.29),(.66,1.83),(0,.17)],.39)
    for j in range(-2,3):
        fang(.86*j,-5.31,6.96,.17*j,-1.23-.54*(j%2),.81,"tooth",1.29,-.91)


def crab(row):
    candy(row)
    # The split rim of the carapace sits over three tucked belly plates.
    loft([("belly",-.42,0,0,4.9,3.9,1.03),
          ("belly",.24,0,0,6.53,5.05,1.16),
          ("base",1.45,0,0,7.11,5.71,1.24),
          ("base",2.31,0,.07,7.45,5.88,1.33),
          ("base",3.16,0,.14,6.29,5.21,1.14),
          ("light",3.53,0,.33,4.58,4.12,.87)],"xy")
    for j in range(3):
        prism("belly",rect(0,.07+.56*j,3.51+.69*j,.78,.23),-2.32-.18*j,.77)
    badge("ink",-3.14,rect(0,1.51,1.35,.65,.27),.5)
    for s in SIDES:
        panel("base",-3.21,[(.8,1.92),(.22,1.84),(.09,1.55),(.32,1.08),
              (.36,1.44),(.81,1.53)],.46,s)
        # Leaf-shaped eye hoods sprout from short jointed stalks.
        box("base",s*1.65,-2.01,3.01,1.21,1.36,1.93,.16,s*-.16)
        prism("base",rect(s*1.77,3.62,2.56,2.53,.65),-2.41,1.41)
        panel("shade",-2.71,[(1.08,4.37),(1.9,5.16),(3.4,5.39),(3.03,4.51),
              (2.17,4.22)],.75,s)
        panel("light",-3.11,[(1.59,4.65),(2.09,4.99),(3.31,5.32),(2.41,4.66)],.2,s)
        eye(4,s,1.77,-3.11,3.57)
        blush(s,2.36,-3.03,2.03,1.28)
        for j in range(3):
            y = -.83+1.73*j
            x = 5.06+.76*(j==1)+.51*j
            def leg(role,pts,d):
                panel(role,y,pts,d,s)
            leg("base",[(2.26,.28),(2.7,1.18),(x,1.53),(x+.38,.99),(x-.22,.48)],1.06)
            leg("shade",[(x-.42,1.11),(x+.17,1.48),(x+1.04,.19),
                 (x+.85,-.92),(x+.39,-.69),(x+.21,.08)],.94)
            prism("light",rect(s*x,1.13,.89,1.01,.23,-.4*s),y,1.22)
            leg("belly",[(x+.35,-.3),(x+1,-.11),(x+.89,-.92),(x+.56,-.82)],1.01)
            leg("ichor",[(2,.13),(2.76,1.92),(x+.31,1.92),(x+1.5,.35),
                (x+1.61,-1.56),(x+.02,-1.11),(x-.17,.17)],1.44)
            leg("ridge",[(x-.8,.74),(x-.62,1.97),(x+.47,2.23),(x+1.36,.64),
                (x+.34,.21)],1.54)
            fang(s*(x+.88),y,-.56,s*(1.16+.37*j),-1.13,.82,"shell",1.39,-.51)
            box("teal",s*x,y-.79,1.42,.66,.17,.21,angle=-.49*s)
        # Two branches break out of each knotted bark mitten.
        panel("base",-1.91,[(2.77,.39),(4.68,1.09),(5.68,3.03),(4.67,3.51),
              (3.73,2.03),(2.53,1.81)],1.36,s)
        prism("shade",rect(s*4.84,2.41,1.83,1.25,.32,-.52*s),-2.02,1.69)
        palm = [(3.91,3.51),(4.86,2.46),(6.47,2.73),(7.09,3.72),(6.98,4.69),
                (5.33,5.08),(4.16,4.53)]
        prism("base",[(s*x,z) for x,z in palm],-2.43,2.31,bevel=.18)
        panel("shade",-2.41,[(5.46,3.78),(5.69,5.32),(5.22,6.54),(5.81,6.37),
              (6.27,6.86),(7.29,5.29),(7.02,3.69)],2.03,s)
        panel("light",-2.51,[(4.13,3.53),(3.74,4.57),(3.88,5.82),(4.56,5.36),
              (5.33,4.02)],1.86,s)
        for j in range(2):
            panel("light",-3.47,[(5.81+.53*j,4.31),(6+.54*j,5.24),
                  (5.79+.52*j,5.97),(6.34+.46*j,5.29),(6.17+.47*j,4.26)],.24,s)
        for r,w in [("belly",1.53),("base",1.12),("gold",.62)]:
            prism(r,rect(5.51*s,3.63,w,w,.26*w,.43*s),-3.78+.18*w,.43)
        for j in range(2):
            prism("shade",rect((.83+1.77*j)*s,.59,1.53,2.53,.44,s*-.21),
                  3.56-.37*j,.41,"xy")
            prism("light",rect((.83+1.77*j)*s,.58,1.21,2.21,.39,s*-.21),
                  3.77-.37*j,.24,"xy")
    loft([("ichor",-1.03,0,0,6.12,5.11,1.09),("shell",.54,0,0,8.31,7.12,1.42),
          ("ridge",2.43,0,0,8.63,7.44,1.32),("shell",3.78,0,0,7.21,6.73,1.08),
          ("ichor",4.42,0,0,5.01,5.09,.88)],"xy")
    for s in SIDES:
        panel("shell",-2.87,[(.14,2.22),(.41,4.74),(1.91,5.64),(3.96,6.03),
              (3.63,3.21),(2.34,1.89)],2.69,s)
        night_eye(s,1.79,-4.22,3.75,2.56,1.56,s*.91,s<0)
        panel("ridge",-3.76,[(.31,4.43),(2.28,5.59),(4.48,6.73),(3.09,4.83),
              (1.21,4.09)],1.04,s)
        fang(1.26*s,-3.74,2.41,-s*.89,-1.82,.89,"ichor",1.28,-.66)
        fang(1.22*s,-4.42,2.16,-s*.61,-1.21,.28,"glow",.19,-.45)
        for j in range(3):
            fang(s*(1.26+j*.9),1.87,3.23,s*(.84+.44*j),2.82-.53*j,1.5,"ridge",1.98,1.27)
        # The feeding chambers occupy the claws. The two cutting edges lean inward.
        panel("shell",-2.11,[(2.32,.08),(5.41,.62),(6.64,3.53),(4.15,4.03),
              (2.38,2.01)],2.12,s)
        panel("ichor",-2.46,[(3.26,3.48),(4.61,1.83),(6.96,2.24),(8.37,4.31),
              (7.56,6.08),(4.21,5.64)],3.28,s)
        panel("void",-2.62,[(3.52,3.76),(5.29,2.98),(7.42,3.59),(7.53,6.63),
              (6.13,8.03),(4.36,6.62)],3.43,s)
        panel("ridge",-2.71,[(3.23,3.47),(3.42,6.64),(4.94,8.21),(4.42,6.27),
              (4.88,4.11),(5.74,2.66)],3.85,s)
        panel("shell",-2.47,[(5.63,2.33),(7.03,4.41),(6.72,6.43),(5.3,9.47),
              (7.18,8.43),(8.87,5.89),(8.37,3.67),(7.11,2.26)],4.13,s)
        for j in range(3):
            fang(s*(8.08-.21*j),-3.48+1.27*j,4.77+.64*j,s*(1.67-.19*j),1.79,
                 1.18,"ridge",1.16,.49)
            fang(s*(8.36-.21*j),-3.96+1.27*j,5.09+.64*j,s*1.11,1.13,
                 .31,"teal",.28,.24)
        panel("glow",-4.58,[(7.19,3.6),(7.68,5.53),(6.44,8.31),(8.18,5.65),
              (7.96,4.66)],.24,s)
        for j in range(4):
            fang(s*(4.68-.12*j),-4.43,4.06+.91*j,s*(.78+.34*(j%2)),.45,.53,
                 "tooth",.61)
            fang(s*(6.98-.09*j),-4.46,4.42+.94*j,-s*(1.22-.46*(j%2)),-.36,.62,
                 "enamel" if j==1 else "tooth",.64)
        prism("ridge",rect(5.68*s,2.87,2.34,1.59,.41,.28*s),-4.23,1.03)
        badge("teal",-4.79,rect(5.68*s,2.87,.74,.74,angle=.78))

        for j in range(3):
            z = .14+.61*j
            panel("ichor",-3.61,[(0,z-.43),(2.59,z+.21),(2.24,z+.91),(0,z+.14)],.67,s)
            panel("teal" if j==1 else "ridge",-3.97,[(.41,z-.14),(2.14,z+.41),
                  (1.33,z+.07),(.49,z-.31)],.16,s)
        for j in range(2):
            blade("light",s*(7.04+.04*j),[(-3.28+1.01*j,4.29),(-2.76+1.01*j,4.21),
                  (-2.38+1.01*j,5.38),(-2.93+1.01*j,5.97)],.26)
        for j in range(3):
            web("ridge",s,3.94-.46*j,.94,[(.09,.03+j),(.93,-.97+j),(3.57,.04+j),
                (2.36,1.51+j),(.21,1.38+j)],(-.32,-.31))
            web("glow",s,4.39-.46*j,.16,[(.25,.17+j),(1.02,-.46+j),(2.71,.13+j),
                (1.07,-.12+j)])
        panel("shade",.68,[(.13,3.61),(.66,4.21),(1.36,4.28),(.97,3.77),
                  (.16,3.44)],.47,s,(-s*.24,.19))
        box("belly",s*1.68,-3.04,1.06,.86,.28,.24,angle=.23*s)
        # Scalloped bark runs around the backs of the pincers.
        for j in range(3):
            x = 4.48+.91*j
            prism("light" if j==1 else "shade",rect(s*x,3.81+.06*j,.91,
                  1.51+.21*j,.24,s*(.34-.31*j)),-1.41+.041*j,.54)
            prism("belly",rect(s*x,3.76,.38,.38,angle=.78),-1.11,.17)
            panel("ridge",-.39,[(x-.66,3.59),(x+.16,2.81),(x+.81,3.77),
                  (x+.47,5.29+.31*j),(x-.31,6.16+.31*j)],.91,s)
            fang(s*x,.06,3.64,-.41*s,1.99,.43,"glow",.17)
        for j in range(3):
            x = .71+j*1.01
            prism("light",rect(s*x,2.11,1.13,1.26,.22,.21*s),2.56-.29*j,.79)
            prism("base",rect(s*x,2.26,.79,.81,.18,.21*s),2.91-.29*j,.34)
            prism("ridge",rect(1.19*s*x,2.04,1.41,2.71,.39,.34*s),
                  3.21-.31*j,1.17)
            prism("teal",rect(1.19*s*x,2.09,.53,.53,angle=.78),3.81-.31*j,.21)
    pearl(0,.14,3.92,.97,"gold","white")
    prism("shell",rect(0,1.19,2.09,4.31,.61),4.35,.61,"xy")
    for j in range(3):
        prism("teal",rect(0,.06+1.13*j,.68,.68,angle=.78),4.67,.14,"xy")


def side_fang(s,x,y,z,dy,dz,w,role="tooth",depth=.51):
    # Rotate the tooth from the face plane onto a lateral jaw.
    verts = parts[group(role)][0]
    first = len(verts)
    fang(y,-s*x,z,dy,dz,w,role,depth)
    for j in range(first,len(verts)):
        u,v,h = verts[j]
        verts[j] = (-v,u,h)


def gar(row):
    candy(row)
    loft([("shade",7.11,0,2.22,1.54,1.71,.49),
          ("base",5.36,0,2.16,2.37,2.09,.56),
          ("base",2.67,0,2.14,4.32,3.77,.94),
          ("base",-.18,0,2.18,5.27,4.39,1.17),
          ("base",-2.59,0,2.21,5.61,4.26,.91),
          ("base",-3.39,0,2.17,4.89,3.67,.73)])
    loft([("belly",5.57,0,1.63,1.91,1.14,.37),("belly",1.47,0,.91,4.71,1.89,.62),
          ("belly",-2.41,0,.92,5.42,2.06,.61),("belly",-3.61,0,1.04,4.42,1.59,.52)])
    # Long, level bill with a button nose, pale lower lip and tiny milk teeth.
    loft([("belly",-3.09,0,1.08,3.23,1.28,.31),("belly",-6.96,0,.98,1.99,.91,.24),
          ("belly",-8.17,0,1.14,2.21,1.03,.32),("light",-8.56,0,1.17,1.94,.81,.22)])
    loft([("ink",-3.34,0,1.44,3.17,.49,.12),("ink",-7,0,1.36,2.07,.4,.1),
          ("ink",-8.47,0,1.51,2.23,.39,.13)])
    loft([("base",-3.03,0,1.99,3.64,1.68,.44),("base",-4.71,0,1.88,2.41,1.16,.29),
          ("base",-7.26,0,1.94,2.19,.93,.26),("light",-8.21,0,2.07,2.53,1.24,.37),
          ("base",-8.69,0,2.01,2.02,.91,.21)])
    for s in SIDES:
        box("ink",s*.62,-8.67,2.13,.29,.21,.21,angle=s*.17)
        for j in range(3):
            side_fang(s,1.31-.12*j,-4.36-1.27*j,1.65,.06,-.51,.35,"white",.22)
        prism("base",rect(s*1.57,3.04,2.46,2.61,.61),-2.91,1.58)
        eye(1,s,1.57,-3.72,3.06)
        blush(s,2.03,-3.61,1.64,1.17)
        badge("gold",-3.97,rect(s*1.57+.41,3.49,.26,.26,angle=pi/4))
        for j in range(2):
            y = -2.51+.87*j
            blade("shade" if j==0 else "light",s*(2.59+.071*j),[(y-.43,3.28),(y+.27,3.21),
                  (y+.78,1.86),(y+.41,.94),(y-.28,1.36),(y+.01,2.14)],.59)
        web("shade",s,1.29,.79,[(1.91,-1.38),(3.28,-.81),(4.87,1.19),
              (4.71,2.46),(3.64,1.68),(2.97,1.79),(2.04,.23)],(-.36,-.43))
        web("light",s,1.76,.31,[(2.09,-1.21),(3.21,-.74),(4.75,1.68),
              (3.51,.88),(2.27,.04)],(-.14,-.19))
        web("belly",s,1.64,.19,[(2.47,.16),(3.83,1.41),(3.31,1.26)])
        # The firefly lights sit in overlapping diamond scales.
        for j,(x,z) in enumerate([(2.51,2.79),(2.34,2.13),(2.14,2.56),(1.71,2.03),
                                  (1.31,2.34),(.98,2.06)]):
            y = -.34+1.19*j
            for role,w,d in [("shade",1.34,0),("base",1.04,.13),("gold",.57,.24)]:
                prism(role,rect(y,z,w,.91*w,angle=.72),s*(x+d),.46,"yz")
            prism("white",rect(y-.09,z+.11,.17,.17),s*(x+.49),.09,"yz")
            if j<4:
                prism("gold",rect(y+.26,z+.89,.34,.34,angle=.78),s*(x-.16),.72,"yz")
    for j in range(3):
        y = 1.32+j*1.21
        prism("light",rect(0,y,3.46-.52*j,.61,.17),4.04-.38*j,.54,"xy")
    for t in SIDES:
        def fin(role,pts,w):
            blade(role,0,[(y,2.18+t*h) for y,h in pts],w)
        fin("shade",[(2.83,1.11),(4.86,2.86),(6.52,3.11),(5.84,1.84),
              (6.31,1.44),(4.79,.74)],.82)
        fin("light",[(3.34,1.54),(4.83,2.89),(6.39,3.09),(5.01,2.19)],.94)
        fin("gold",[(4.39,1.53),(5.74,2.51),(5.27,1.71)],1.02)
        fin("ichor",[(2.21,.88),(5.16,4.06),(7.11,4.17),(6.37,2.01),
              (7.03,1.16),(4.83,.36)],1.48)
        fin("ridge",[(2.77,1.78),(4.81,4.19),(7.91,5.11),(5.47,2.56)],1.72)
        fin("teal",[(3.64,2.56),(4.96,4.07),(6.53,4.48),(5.21,3.53)],1.78)
        def tail(role,pts,w):
            fin(role,[(6.32+u*row.get("span",.49)/.49,h) for u,h in pts],w)
        tail("shade",[(-.32,.04),(.16,.87),(2.41,2.56),(3.71,2.33),
              (3.22,.86),(3.69,.26),(2.17,-.31)],1.11)
        tail("base",[(.34,.31),(2.39,2.24),(3.46,2.21),(2.87,1.11),(1.77,.34)],1.27)
        tail("light",[(1.26,.32),(2.83,1.79),(2.26,.69)],1.44)
        tail("shell",[(-.74,-.29),(-.21,1.19),(2.13,3.21),(4.81,3.72),
              (3.98,1.08),(4.46,.31),(2.51,-.47)],2.01)
        tail("ridge",[(.19,.48),(2.31,3.01),(5.41,4.29),(3.47,1.81)],2.04)
        tail("glow",[(.69,.48),(2.73,2.39),(4.16,3.01),(2.76,1.72)],2.14)
    # Low skull and a black throat running the length of the spear-shaped snout.
    loft([("ichor",7.59,0,2.18,2.57,2.84,.53),("shell",4.39,0,2.17,4.74,3.61,.61),
          ("shell",1.17,0,2.16,6.32,5.34,1.09),("ridge",-2.91,0,2.31,6.92,5.89,.94),
          ("ichor",-4.27,0,2.24,6.01,5.31,.63)])
    loft([("void",-3.21,0,1.58,4.31,3.63,.49),("void",-5.04,0,1.54,3.47,3.41,.41),
          ("void",-9.12,0,1.64,3.06,3.14,.34)])
    blade("shell",0,[(-3.67,4.19),(-6.84,3.78),(-9.92,3.71),(-11.41,2.61),
          (-8.91,2.84),(-5.17,2.69),(-3.51,2.84)],3.92)
    blade("ichor",0,[(-3.56,.59),(-8.66,.28),(-9.91,.44),(-11.06,1.19),
          (-10.19,-.87),(-7.46,-1.16),(-4.04,-.63)],3.67)
    for s in SIDES:
        prism("shell",rect(s*2.01,4.39,2.97,2.57,.56),-3.41,2.43)
        night_eye(s,2.11,-4.65,4.53,2.07,1.53,s*.71,s<0)
        blade("ridge",s*1.91,[(-5.09,5.19),(-3.36,5.98),(.34,6.77),
              (-1.39,4.77),(-3.66,5.26)],1.43)
        blade("glow",s*1.52,[(-10.63,3.41),(-8.67,3.72),(-5.34,3.74),
              (-6.94,3.48),(-9.29,3.29)],1.03)
        # Lower tusk rails split outward well beyond the nose.
        web("ridge",s,-.04,1.12,[(1.19,-3.86),(2.38,-4.24),(2.26,-8.87),
              (3.48,-11.88),(1.47,-10.49),(.93,-8.01)],(.19,-.68))
        fang(2.87*s,-10.73,.19,.81*s,2.42,.96,"shell",1.23,-1.71)
        fang(3.23*s,-11.17,.47,.59*s,1.71,.33,"teal",.78,-1.27)
        for j in range(7):
            side_fang(s,1.86,-4.93-.69*j,2.95,-.27,-(1.62 if j%3==0 else .93),.54)
            side_fang(s,1.94,-5.24-.69*j,.31,-.19,.78+.59*(j%2),.53,
                      "tooth" if j%3 else "enamel")
        web("ichor",s,1.36,1.76,[(1.64,-2.04),(3.91,-1.43),(5.51,.94),
              (5.79,3.71),(3.25,2.56),(1.53,.76)],(-.37,-.54))
        for j in range(3):
            web("ridge",s,2.11-.36*j,.62,[(2.47,-1.93+j*.56),(3.89,-1.28+j),
                (6.69-.41*j,3.21+j),(3.11,1.09+j)],(-.31,-.49))
        for j,x in enumerate([3.34,3.09,2.69,2.36,1.86,1.48]):
            y = -1.11+1.41*j
            z = 2.64-.09*j
            blade("ridge",s*x,[(y-.77,z+.81),(y+.01,z+1.61),(y+1.29,z+.77),
                  (y+.63,z-.84),(y+.08,z+.23),(y-.52,z-.56)],.84)
            blade("teal" if j%2 else "glow",s*(x+.46),[(y-.51,z+.79),(y+.08,z+1.27),
                  (y+.87,z+.68),(y+.07,z+.87)],.19)

        for j in range(3):
            y = -3.63+j*.74
            x = 3.29+j*.19
            blade("shell",s*x,[(y-.39,4.43-j*.33),(y+.67,4.69-j*.39),
                  (y+1.78,1.13-j*.4),(y-.12,1.86-j*.29)],.69)
            blade("teal",s*(x+.36),[(y+.18,3.89-j*.4),(y+.5,3.98-j*.4),
                  (y+1.31,1.91-j*.4)],.12)
            web("teal" if j==0 else "ridge",s,3.76+.075*j,.34,[(.07,-8.94+j*1.16),
                (1.32,-8.31+j*1.16),(1.61,-7.91+j*1.16),(.07,-8.46+j*1.16)])
            web("light",s,2.44+.02*j,.17,[(.07,-7.37+j*.91),(.71,-7.12+j*.91),
                (.51,-6.96+j*.91),(.03,-7.13+j*.91)])
        web("teal",s,2.45,.19,[(3.31,-.91),(4.09,-.42),(5.68,1.99),(3.71,.19)])
        for j in range(3):
            prism("gold",rect(s*(.52+.44*j),-2.38+.43*j,.39,.39,angle=.78),
                  4.31,.29,"xy")
            prism("gold",rect(6.32+2.18*row.get("span",.49)/.49,2.29+j*.54,
                  .32,.32,angle=.78),s*.71,.43,"yz")
        fang(1.36*s,-9.82,3.29,-.23*s,-1.39,.51,"tooth",.67,-.53)
        # Gold freckles and a second row of small belly scutes.
        for j,(x,y) in enumerate([(2.48,.04),(2.21,1.37),(1.86,2.69)]):
            blade("belly",s*x,[(y-.51,1.34),(y+.16,1.73),(y+.84,1.19),
                  (y+.14,.61)],.39)
            prism("gold",rect(y+.17,1.21,.32,.32,angle=.78),s*(x+.23),.17,"yz")
        blade("ichor",3.51*s,[(-4.21,5.13),(-3.14,5.66),(-2.34,4.91),
              (-2.41,3.56),(-3.61,3.81)],.66)
        blade("glow",3.87*s,[(-4.09,4.68),(-3.19,5.13),(-2.66,5.03),
              (-3.21,4.67),(-3.81,4.51)],.19)
        for j in range(2):
            side_fang(s,1.09,8.06+.71*j,2.11-.23*j,2.97,-1.91+.51*j,
                      1.06,"ridge",.69)
    for j in range(3):
        prism("base",rect(0,-1.29+j*.82,2.19,.99,.21),4.27,.41,"xy")
        prism("belly",rect(0,-1.4+j*.82,1.04,.41,.13),4.49,.14,"xy")
        prism("ridge",rect(0,-2.34+j*1.09,2.77,1.61,.41),5.03,.66,"xy",shift=(0,.47))
        prism("glow",rect(0,-2.16+j*1.09,.61,.61,angle=.78),5.39,.16,"xy")


def squid(row):
    candy(row,blue="61C8FF",violet="9686FF")
    # A pointed mantle grows above the short, flared collar.
    loft([("belly",-.51,0,0,5.13,4.17,1.04),("belly",.24,0,0,6.81,5.53,1.24),
          ("base",1.41,0,0,7.29,5.81,1.25),("base",3.39,0,0,6.91,5.63,1.11),
          ("shade",3.81,0,.12,6.47,5.11,1.04)],"xy")
    loft([("shade",3.23,0,.17,6.78,5.62,1.21),("light",3.91,0,.19,7.51,6.21,1.46),
          ("base",5.69,0,.39,5.61,4.93,1.16),("base",7.31,0,.61,3.08,3.06,.74),
          ("belly",8.61,.41,.77,.81,1.04,.26)],"xy")
    for s in SIDES:
        # The aurora wraps over the two swept mantle fins.
        panel("shade",.61,[(1.29,6.88),(3.01,6.61),(5.48,4.38),(5.73,2.96),
              (4.13,3.54),(2.61,3.37)],1.97,s)
        panel("violet",.42,[(1.71,6.84),(2.91,6.84),(5.49,4.61),(5.7,3.79),
              (3.81,4.38),(2.09,4.22)],2.04,s)
        panel("ice",.36,[(2.14,6.31),(2.94,6.49),(5.61,4.42),(4.09,4.91),
              (2.98,5.81)],2.23,s)
        for j,(role,y) in enumerate([("violet",-2.66),("blue",-2.41),("ice",-2.14)]):
            z = 3.54+j*.61
            panel(role,y,[(0,z), (1.41,z+.78),(3.53-.38*j,z+.26),
                  (3.22-.42*j,z+1.03),(1.36,z+1.44),(0,z+.59)],.86,s)
            blade(role,s*(3.38-.39*j),[(-2.12,z+.36),(-.21,z+.79),(2.17,z+.23),
                  (1.93,z+.91),(-.11,z+1.38),(-2.11,z+1.01)],.76)
        eye(4,s,1.61,-2.92,2.19)
        blush(s,2.24,-3.11,.97,1.29)
        badge("white",-3.14,[(s*1.61+u,2.19+v) for u,v in
              [(-.56,-.13),(-.31,-.43),(.22,-.43),(.57,-.14),(.46,-.45),
               (.21,-.61),(-.28,-.61),(-.56,-.34)]])
        for j in range(3):
            x = 1.02+j*1.04
            prism("shade",rect(s*x,.01,.91,.73,.21,s*.21),-2.61+.47*j,1.07)
            badge("gold",-3.19+.47*j,rect(s*x,.01,.34,.34,angle=.78))
        prism("gold",rect(1.66*s,5.51,.37,.46,angle=.72),-2.62,.41)
    pearl(0,-2.97,4.39,1.31,"violet","gold")
    # Three pairs of arms have different reach, bend and depth. Suckers follow the bend.
    arms = [
        (-1.58,[(1.04,.36),(1.31,-1.24),(.91,-3.11),(1.06,-5.21),
                (2.31,-6.37),(3.56,-6.01)]),
        (-.13,[(2.43,.69),(3.33,-.91),(5.33,-1.79),(7.11,-1.36),
                (7.82,.09),(7.29,1.49)]),
        (1.51,[(1.21,.18),(2.13,-1.14),(2.48,-2.43),(3.47,-3.13),
                (4.53,-3.03),(4.91,-2.44)])]
    for i in range(row.get("tentacles",6)):
        s = SIDES[i%2]
        y,path = arms[i//2%3]
        path = [(x,z+.071*s*j) for j,(x,z) in enumerate(path)]
        def ribbon(widths):
            left,right = [],[]
            for j,((x,z),w) in enumerate(zip(path,widths)):
                a,b = path[max(0,j-1)]
                c,d = path[min(5,j+1)]
                t = w/hypot(d-b,c-a)
                left.append((x-(d-b)*t,z+(c-a)*t))
                right.append((x+(d-b)*t,z-(c-a)*t))
            return left,right
        l,r = ribbon([.76,.61,.52,.48,.46,.27])
        for j,role in enumerate(("shade","base","light","base","shade")):
            panel(role,y,[l[j],l[j+1],r[j+1],r[j]],1.16-.07*j,s)
        for j in range(1,6):
            x,z = path[j]
            prism("belly" if j%2 else "light",rect(s*x,z,.74,.74,.19,.3*s),
                  y-.41,.56+.031*(j%2))
            badge("gold" if j==5 else "shade",y-.74,rect(s*x,z,.39,.39,.11))
        x,z = path[-1]
        prism("light",rect(s*x,z,.97,1.09,.31,.34*s),y,1.07)
        # Each black hook has a toothed seam below the raised cutting edge.
        l,r = ribbon([1.05,1.01,.91,.89,.86,.78])
        for edge in (l,r):
            for j,k in [(0,1),(-1,-2)]:
                edge[j] = tuple(.91*a+.09*b for a,b in zip(edge[j],edge[k]))
        panel("void",y,l+r[::-1],1.84+.03*(i//2),s)
        l,r = ribbon([1.13,1.09,.98,.97,.94,.86])
        for j in range(5):
            a,b = r[j]
            c,d = r[j+1]
            u,v = path[j]
            p,q = path[j+1]
            panel("ridge" if j%2 else "ichor",y,[(a,b),(c,d),(.37*c+.63*p,.37*d+.63*q),
                  (.37*a+.63*u,.37*b+.63*v)],2.29-.018*j,s)
            a,b = l[j]
            c,d = l[j+1]
            panel("shell",y,[(a,b),(c,d),(.59*c+.41*p,.59*d+.41*q),
                  (.59*a+.41*u,.59*b+.41*v)],2.21-.013*j,s)
            if j:
                fang(s*(.62*a+.38*u),y-1.09,.62*b+.38*v,
                     s*(u-a)*(.91 if j%2 else .65),(v-b)*.81,.43,"tooth",.37)
                box("glow" if j%2 else "teal",s*(1.53*u-.53*a),y-1.19,1.53*v-.53*b,
                    .38,.15,.38,angle=.68)
        prism("ichor",rect(s*x,z,1.71,1.73,.39),y,1.97)
        dx,dz = [(-1.09,2.81),(-2.41,1.13),(-1.34,2.21)][i//2%3]
        fang(s*x,y+.07,z,s*dx,dz,1.66,"ridge",2.13,-.39)
        fang(s*x,y-1,z,s*dx*.84,dz*.91,.57,"glow",.33,-.36)
    loft([("ichor",-1.14,0,0,6.23,5.68,1.07),("ridge",.19,0,0,8.79,7.11,1.22),
          ("shell",3.41,0,0,8.26,7.33,1.09),("ichor",4.21,0,0,8.77,7.44,1.39),
          ("shell",6.61,0,.08,6.29,6.24,1.17),("ridge",8.21,.09,.44,3.84,4.26,.72),
          ("ichor",10.31,.63,1.21,1.23,1.63,.41)],"xy")
    for s in SIDES:
        panel("ichor",.41,[(.53,6.01),(2.61,7.79),(4.17,7.07),(6.53,4.74),
              (6.96,1.83),(4.31,2.43),(2.07,3.41)],3.17,s)
        panel("ridge",.31,[(1.91,5.21),(4.09,8.29),(4.61,6.74),(6.53,5.49),
              (7.69,2.87),(5.18,4.11),(3.13,3.72)],3.49,s)
        panel("teal",.21,[(3.01,5.04),(4.03,7.07),(4.49,5.83),(6.37,4.99),
              (6.88,4.17),(4.36,5.19),(4.01,5.97)],3.79,s)
        fang(s*2.31,.36,6.04,s*1.34,4.17,2.04,"shell",2.71,1.37)
        for j in range(3):
            z = 3.49+j*1.11
            x = 4.2-.49*j
            y = -3.34+.29*j
            panel("ridge",y,[(-.18,z-.21),(x,z+.72),(x-.47,z+1.89),(-.18,z+.74)],1.42,s)
            panel("glow" if j!=1 else "teal",y-.73,[(.41,z+.21),(x-.3,z+.93),
                  (x-.44,z+1.31)],.16,s)
        night_eye(s,2.26,-3.69,2.27+.21*s,2.63,1.73,s*.81,s>0)
        panel("shell",-3.41,[(.29,1.97),(1.88,1.04),(3.71,1.33),
              (3.26,.04),(1.16,-.73)],1.49,s)
    # A split, downturned beak between the two longest arms.
    prism("void",rect(0,.21,2.23,3.09,.59),-3.41,1.34)
    for s in SIDES:
        fang(.69*s,-4.02,.99,-.43*s,-2.89,1.41,"ridge",1.17,-.52)
        fang(.81*s,-4.63,.79,-.48*s,-1.79,.28,"teal",.17,-.32)
    badge("glow",-4.16,rect(0,3.31,.79,.79,angle=.78),.66)


def shardshell(row):
    candy(row)
    loft([("belly",-.54,0,.97,6.09,6.51,1.53),("belly",.39,0,1,8.71,8.69,2.11),
          ("base",1.31,0,1,9.21,9.48,2.29),("shade",1.92,0,1,9.87,9.96,2.63),
          ("light",2.32,0,1,9.56,9.61,2.41),("shade",3.93,0,1,7.39,7.44,1.97),
          ("shade",4.91,0,1,4.61,4.87,1.01)],"xy")
    # A low, round hatchling head with a snowy brow and a two-piece beak.
    loft([("shade",-2.41,0,1.86,3.67,2.76,.71),("base",-4.64,0,2.28,5.91,4.29,1.23),
          ("base",-6.29,0,2.52,6.34,4.71,1.16),("base",-7.19,0,2.37,5.83,4.11,.91)])
    loft([("belly",-3.78,0,1.08,4.43,1.76,.51),("belly",-6.17,0,1.14,6.16,2.31,.72),
          ("belly",-7.36,0,1.13,5.09,1.87,.61)])
    prism("light",rect(0,1.51,1.78,1.09,.39),-7.39,.78)
    badge("ink",-7.82,[(-.92,1.84),(-.04,1.43),(.92,1.84),(.73,1.29),
          (0,1.02),(-.73,1.29)])
    panel("belly",-7.63,[(-.94,1.87),(-.41,2.26),(.41,2.26),(.94,1.87),
          (0,1.33)],.71)
    badge("gold",-8.06,[(-.73,1.91),(-.34,2.14),(.34,2.14),(.73,1.91),(0,1.47)])
    for s in SIDES:
        eye(4,s,1.57,-7.18,2.94)
        blush(s,2.09,-7.38,1.61,1.18)
        panel("belly",-6.98,[(.08,4.14),(1.49,3.99),(2.84,3.56),(2.44,4.26),
              (1.23,4.79),(.01,4.56)],.93,s)
        for j in range(3):
            prism("light" if j==1 else "belly",rect(-6.31+j*.77,2.47+.49*(j%2),
                  .67,.67,angle=.78),s*(3.07-.11*j),.54,"yz")
        # Squared swimming boots angle out under the shell rim.
        for rear in range(2):
            x = 5.04-.83*rear
            y = -2.54+7.16*rear
            a = .53-.91*rear
            web("base",s,.83,1.51,[(1.91,y-.47),(x-.43,y-1.29),(x+.93,y-.19),
                  (x+.84,y+1.16),(2.36,y+1.14)],(-.59,.21))
            prism("shade",rect(s*x,y,3.31,2.42,.61,s*a),.36,1.41,"xy",.16)
            prism("base",rect(s*x,y,2.94,2.21,.58,s*a),1.06,.81,"xy")
            for j in range(3):
                u = s*(x+.91*(j-1))
                v = y-.99+.46*(j-1)
                prism("belly",rect(u,v,.76,1.31,.23,.41*s),.21,.86,"xy",shift=(-.29*s,.34))
                prism("light",rect(u,v+.71,.61,.69,.17,.41*s),1.41,.29,"xy")
            web("shell",s,.61,2.41,[(1.51,y-1.53),(x+.04,y-2.91),(x+2.39,y-1.63),
                  (x+2.36,y+1.91),(x-.06,y+2.31),(1.46,y+1.71)],(-.31,.19))
            for j in range(3):
                u = x+.31+1.01*(j-1)
                fang(s*u,y-1.16,.61,s*(.91+.53*j),-1.36,1.34,"ridge",2.06,-3.14+.49*j)
                prism("teal",rect(s*u,y-.51,.58,1.76,angle=.49*s),1.86,.24,"xy")
    badge("ice",-7.57,rect(0,4.39,.77,.77,angle=.78),.96)
    fang(0,5,1.06,.91,.17,2.41,"base",2.76,3.14)
    fang(0,5.01,1.04,1.31,.21,4.31,"ichor",4.28,4.66)
    # Tilt each facet out from its socket. The upper cut catches a second colour.
    for j in range(8):
        a = pi*j/4
        u,v = cos(a),sin(a)
        def tile(role,r,z,w,d,h,shift):
            prism(role,rect(u*r,1+v*r,w,d,.26*min(w,d),a),z,h,"xy",shift=(u*shift,v*shift))
        tile("light",3.83,3.04,2.07,2.91,1.76,-1.3)
        tile("base",3.91,3.36,1.86,2.43,1.79,-1.36)
        tile("ice",4.28,3.28,1.27,1.41,1.27,-.97)
        tile("shade",4.81,1.69,.93,2.76,.84,0)
        tile("gold",5.26,1.84,.31,.81,.36,0)
        tile("ridge",4.83,3.83,2.31,3.61,2.63,-.93)
        tile("teal",5.93,3.67,.42,2.16,.51,-.21)
        tile("ichor",5.19,2.47,2.21,4.01,1.26,-.29)
        fang(u*4.29,1+v*4.29,4.11,u*2.86,3.14+1.71*(j%2),2.41,"shell",2.81,v*2.89)
    for x,y,z,w,lean in [(0,1.71,8.81,2.78,.27),(-1.98,1.33,7.13,1.93,-1.17),
                         (1.91,.91,6.69,1.91,1.31),(.06,-.81,6.41,1.83,-.23)]:
        loft([("shade",3.91,x,y,w,w,.24*w),("light",z-1.29,x+lean,y+.31,w,w,.23*w),
              ("belly",z,x+lean*1.21,y+.43,w*.26,w*.29,.07*w)],"xy")
        fang(x,y-.47*w,4.29,lean,z-5.61,w*.56,"ice",.38,.19)
        loft([("ichor",3.86,x,y,w+.97,w+1.14,.56),
              ("ridge",z-.37,x+lean,y+.29,w+.91,w+1.16,.53),
              ("shell",z+1.93,x+lean*1.96,y+1.56,.69,.76,.21)],"xy")
        fang(x+lean,y-.47*w-.26,z-.64,lean*.83,2.13,w*.54,"glow",.61,1.04)
    # The neck shoots forward from a low shell. Plates slide over one another.
    loft([("ichor",-1.27,0,1,8.39,8.81,2.14),("shell",.53,0,1,11.53,11.63,2.61),
          ("ridge",2.06,0,1,11.83,11.91,2.96),("shell",4.13,0,1,10.93,11.03,2.83),
          ("ichor",5.74,0,1,7.36,7.41,1.76)],"xy")
    loft([("shell",-2.17,0,2.31,7.39,5.96,1.24),("ichor",-5.88,0,2.42,7.61,6.09,1.14),
          ("shell",-8.47,0,2.19,6.81,5.96,.91),("ichor",-10.19,0,2.01,5.43,4.99,.83)])
    for j in range(3):
        prism("ridge",rect(0,2.41,8.41-.41*j,6.14,.91),-4.19-j*1.41,.94,
              shift=(0,-.49))
        prism("glow",rect(0,2.41,8.09-.41*j,6.14,1.03),-4.72-j*1.41,.26)
    # A deep V-shaped gape ends in a hooked snapping beak.
    blade("void",0,[(-8.89,.97),(-13.31,-.46),(-13.72,2.83),(-9.04,4.51)],4.86)
    loft([("shell",-8.37,0,3.61,6.67,3.46,.83),("shell",-10.73,0,3.76,6.81,3.14,.69),
          ("ridge",-13.64,0,3.01,4.09,1.59,.47),("ichor",-14.66,0,2.51,2.63,1.41,.39)])
    fang(0,-14.04,2.83,.09,-2.73,2.86,"ridge",1.49,-.74)
    blade("shell",0,[(-8.34,1.36),(-11.04,.39),(-13.26,-.26),(-14.34,.08),
          (-13.31,-1.31),(-10.21,-1.29),(-8.37,-.53)],5.54)
    for s in SIDES:
        prism("shell",rect(s*2.39,4.77,2.91,2.46,.61),-10.36,2.57)
        night_eye(s,2.49,-11.69,4.84,2.27,1.59,s*.61,s<0)
        blade("ridge",s*2.71,[(-12.36,5.46),(-9.34,6.64),(-6.17,6.98),(-8.71,5.21)],1.38)
        blade("teal",s*3.43,[(-11.91,5.59),(-9.17,6.51),(-7.38,6.64),(-9.16,6.11)],.14)
        for j in range(5):
            side_fang(s,2.69-.056*j,-10.06-.77*j,2.57,-.31,-1.19-.56*(j%2),.66)
            side_fang(s,2.63,-9.77-.79*j,.83-.23*j,-.48,.76+.67*(j%2),.54,
                      "tooth" if j%2 else "enamel")
        blade("glow",s*2.8,[(-10.01,-.19),(-13.86,-.17),(-12.91,-.78),(-11.91,-.41)],.19)
        fang(3.09*s,-8.41,2.61,1.44*s,1.24,1.93,"shell",1.91,2.84)

        for j in range(2):
            prism("gold",rect(s*(.67+.31*j),-6.33+j*.73,.51,.51,angle=.79),
                  4.76,.53,"xy")
            web("teal",s,4.66-.29*j,.23,[(.13,-11.19-j*.88),(1.56,-10.78-j*.88),
                (1.21,-11.27-j*.88),(.14,-11.59-j*.88)])
        fang(s*2.14,-13.23,-.52,-.53*s,1.49,.68,"enamel",.77,-.56)


def koi(row):
    candy(row,blue="FF924F",ice="FFF5AC",cheek="FF6996",glow="FF33AA")
    # A deep body with an upswept, laterally kicked tail stock.
    loft([("shade",7.04,2.21,3.46,2.13,2.04,.49),("light",5.43,1.09,3.16,3.24,3.31,.91),
          ("base",3.61,.19,2.97,5.33,4.79,1.19),("base",.84,0,3.14,7.31,6.19,1.37),
          ("base",-1.63,0,3.21,8.14,6.24,1.39),("base",-3.69,0,3.11,7.58,5.69,1.09),
          ("base",-4.46,0,2.99,6.51,4.86,.89)])
    loft([("belly",4.51,.41,1.77,3.46,1.63,.47),("belly",1.74,0,1.21,5.93,2.53,.77),
          ("belly",-1.91,0,1.17,7.47,2.89,.93),("belly",-3.91,0,1.41,7.01,2.49,.63),
          ("belly",-4.69,0,1.69,5.68,1.81,.67)])
    # A single coral spot wraps down over the brow. Two short barbels frame the O.
    prism("shade",rect(-.34,-2.03,4.33,3.69,.98,.13),6.04,.76,"xy")
    prism("light",rect(-.48,-2.06,3.29,3.17,.91,.13),6.47,.23,"xy")
    panel("shade",-4.13,[(-2.11,5.69),(-1.23,6.27),(.97,6.09),(1.66,5.51),
          (.63,4.63),(-.49,4.44),(-1.69,4.81)],.94)
    loft([("light",-4.29,0,2.19,1.94,1.73,.51),("shade",-4.96,0,2.11,1.56,1.48,.41),
          ("light",-5.14,0,2.09,1.41,1.29,.39)])
    badge("ink",-5.21,rect(0,2.09,.97,.92,.28))
    badge("cheek",-5.24,rect(0,1.84,.51,.21,.09))
    for s in SIDES:
        eye(2,s,1.93,-4.52,3.66)
        badge("ink",-4.98,[(s*x,z) for x,z in
              [(2.49,4.01),(3.16,4.14),(3.44,4.41),(3.31,3.98),(2.71,3.81)]],.43)
        blush(s,2.56,-4.64,2.41,1.31)
        panel("light",-4.83,[(.64,2.24),(1.46,2.07),(2.11,1.33),(3.41,1.11),
              (4.11,1.74),(3.73,.74),(2.57,.54),(1.84,.91),(1.13,1.67),(.56,1.74)],.54,s)
        pearl(s*4.01,-4.82,1.61,.81,"blue","gold")
        for j in range(2):
            y = -3.61+.86*j
            blade("shade" if j==0 else "belly",s*(3.69+.26*j),[(y-.39,4.42),
                  (y+.43,5.16),(y+1.19,3.01),(y+.57,1.66),(y-.22,2.14),(y+.13,3.26)],.61)
        # Each scale is a little hanging paper lantern with a cap and a tassel.
        for j,x in enumerate([3.94,3.73,3.31,2.62,1.91]):
            y = -1.46+1.48*j
            z = 3.51+.67*(j%2)
            x += s*(.61 if j==4 else .18 if j==3 else 0)
            for role,w,h,offset in [("shade",1.73,2.29,0),("light",1.51,1.91,.13),
                                    ("gold",1.09,1.59,.26)]:
                prism(role,rect(y,z,w,h,.34*w),s*(x+offset),.57,"yz")
            blade("white",s*(x+.57),[(y-.31,z+.36),(y-.11,z+.53),(y-.11,z-.21),
                  (y-.31,z-.06)],.14)
            box("shade",s*(x+.29),y,z+.91,.57,.79,.29)
            box("blue",s*(x+.29),y,z-.91,.43,.61,.23)
            side_fang(s,x+.31,y,z-.91,.31,-.81,.37,"gold",.34)
        # Swept, split pectoral fans with cream streamers.
        for j in range(3):
            x = 8.03-j*1.04
            y = 2.31+j*1.31
            z = 1.53-.31*j
            web("shade",s,z,.66,[(2.56,-2.31+j*.61),(x-.73,y-2.36),(x+.27,y-.81),
                  (x,y+.87),(x-.94,y+.13),(2.61,-.19+j*.74)],(-.41,-.29))
            web("belly" if j==0 else "light",s,z+.39,.31,[(3.06,-2.14+j*.61),
                (x-.84,y-2.17),(x+.11,y+.61),(x-.96,y-.69)],(-.17,-.09))
            web("shell",s,z,1.64,[(2.14,-3.11+j*.56),(x-.04,y-2.81),(x+1.16,y-.61),
                (x+.81,y+2.69),(x-1.81,y+1.31),(2.29,1.01+j*.94)],(-.47,-.38))
            web("ridge",s,z+.86,.61,[(2.33,-2.74+j*.47),(x-.21,y-2.71),(x+1.84,y+3.47),
                (x-.86,y+.13)],(-.28,-.21))
            web("teal" if j==0 else "glow",s,z+1.19,.17,[(3.54,-2.23+j*.56),
                (x-.51,y-2.41),(x+1.21,y+2.14),(x-.91,y-1.73)])
        # Short pelvic veils and a line of smaller scales below the tail root.
        web("shade",s,.66,.64,[(1.09,1.34),(2.43,1.78),(3.89,4.93),
            (3.61,6.64),(2.63,5.19),(2.36,5.74),(1.18,3.26)],(-.39,-.47))
        web("belly",s,1.06,.21,[(1.64,1.87),(2.47,2.19),(3.71,5.89),(2.83,4.54)])
        web("ichor",s,.67,1.46,[(.51,.84),(3.12,1.26),(4.63,4.91),(4.21,7.98),
            (2.83,6.49),(1.79,6.94),(.74,3.71)],(-.39,-.47))
        web("glow",s,1.44,.22,[(2.07,2.01),(3.26,2.84),(4.01,7.14)])
        for j in range(3):
            y = 3.91+j*.94
            x = 2.04-.39*j+s*(.37+.59*j)
            prism("belly",rect(y,2.41,.79,.79,angle=.78),s*x,.66,"yz")
            prism("gold",rect(y,2.43,.36,.36,angle=.78),s*(x+.33),.16,"yz")
        # A pair of pendant knots ties off the whiskers.
        box("blue",s*4.06,-4.81,1.06,.49,.51,.33)
        for j in SIDES:
            fang(s*(4.06+.12*j),-4.81,.99,s*(.43+.24*j),-1.09+.17*j,
                 .28,"shade",.36,-.17)
        panel("ichor",-4.99,[(3.31,1.41),(4.89,1.24),(5.37,-1.37),
              (4.43,-.91),(4.01,-1.16)],1.43,s)
        fang(4.36*s,-5.59,.91,s*.89,-2.77,.51,"glow",.49,-.41)
        for j in range(3):
            x = 2.21-.34*j
            y = -.96+1.47*j
            z = 6.03-.31*j
            prism("shade" if j!=1 else "light",rect(s*x,y,1.64,2.07,.51,-s*.21),
                  z,.59,"xy",shift=(-.31*s,.19))
            prism("gold",rect(s*x,y,.71,.71,angle=.78),z+.31,.21,"xy")
            prism("ichor",rect(s*x,y,2.53,2.76,.56,-s*.21),z+.51,1.43,"xy",
                  shift=(.29*s,.61))
            fang(s*x,y,z+.94,1.24*s,1.46-.26*j,1.37,"ridge",1.63,2.34)
            fang(s*x,y-.31,z+1.21,1.13*s,1.14-.21*j,.41,"teal",.47,2.01)
    # The caudal fin folds into two unequal silk ribbons.
    for s in SIDES:
        def train(role,w,pts):
            blade(role,2.51,[(6.21+u*row.get("span",.79)/.79,3.47+s*h*(1+.12*s))
                  for u,h in pts],w)
        train("shade",1.46,[(-.73,-.26),(.31,1.19),(2.49,3.93),(4.61,4.63),
              (6.57,4.34),(4.61,3.06),(5.71,2.78),(3.13,.61),(.61,-.34)])
        train("light",1.66,[(.14,.27),(2.59,3.53),(4.67,4.51),(6.23,4.39),
              (3.48,2.81),(2.49,.91)])
        train("belly",1.84,[(.49,.63),(2.41,3.26),(4.19,4.18),(2.76,2.93)])
        train("gold",1.71,[(2.01,.69),(4.86,2.68),(3.07,.74)])
        train("ichor",2.36,[(-1.39,-.24),(-.11,1.78),(2.31,4.58),(5.01,5.28),
              (8.04,5.06),(6.31,3.41),(6.84,2.29),(3.24,.03),(.32,-.71)])
        train("ridge",2.61,[(.03,1.26),(2.31,4.31),(5.46,6.13),(9.26,6.44),
              (5.09,4.31),(2.54,2.04)])
        train("teal",2.79,[(.61,1.61),(3.06,4.38),(7.73,5.97),(3.04,3.86)])
        train("glow",2.54,[(1.43,.41),(6.08,3.36),(4.21,1.21)])
    for j in range(3):
        y = -.46+1.63*j
        z = 5.69-.47*j
        blade("shade",0,[(y-1.09,z-.39),(y+.84,z+1.93),(y+2.89,z+2.29),
              (y+2.24,z+.74),(y+2.73,z-.79)],1.33)
        blade("belly",0,[(y-.47,z+.16),(y+.89,z+1.86),(y+2.39,z+2.11),
              (y+1.29,z+1.19)],1.49)
        blade("shell",0,[(y-1.54,z-.71),(y+.71,z+2.86),(y+3.91,z+3.43),
              (y+3.23,z+.31),(y+3.74,z-1.31)],2.11)
        blade("glow",0,[(y-.66,z+.64),(y+1.03,z+2.57),(y+3.21,z+3.13),
              (y+1.41,z+2.04)],2.31)
    pearl(-.34,-3.92,5.94,1.84,"blue","gold")
    # A midnight veil replaces the row of lanterns with slashed gill covers.
    loft([("ichor",7.69,2.19,3.47,3.51,3.24,.56),("shell",5.41,.97,3.24,5.39,4.63,.81),
          ("shell",2.94,.14,3.16,7.73,6.19,1.12),("ridge",-.97,0,3.17,9.73,7.69,1.24),
          ("shell",-3.94,0,3.13,8.93,7.63,1.11),("ichor",-5.47,0,3.01,7.81,6.89,.81)])
    for s in SIDES:
        for j,x in enumerate([4.67,4.37,3.93,3.43,2.89]):
            y = -2.01+j*1.59
            x += s*(.64 if j==4 else .18 if j==3 else 0)
            blade("ridge",s*x,[(y-1.09,4.71),(y+.73,6.07),(y+1.71,4.16),
                  (y+1.29,1.16),(y-.69,2.47)],1.26)
            blade("glow" if j%2 else "teal",s*(x+.67),[(y-.73,4.36),(y+.63,5.34),
                  (y+.91,2.41),(y+.23,4.31)],.23)
        night_eye(s,2.11,-5.51,3.74+.24*s,2.84,1.97,s*.86,s<0)
        panel("shell",-5.12,[(.29,4.61),(2.71,5.69),(5.14,7.34),(4.23,5.49),
              (2.91,4.81),(.54,4.04)],1.67,s)
        panel("ridge",-4.77,[(.21,2.71),(1.41,2.49),(3.09,1.59),(4.71,2.72),
              (4.69,.31),(2.31,-.19),(.44,1.17)],1.81,s)
        fang(s*4.03,-4.86,.81,s*2.14,3.51,1.56,"shell",1.84,-1.33)
        fang(s*4.06,-5.83,.84,s*1.96,3.06,.47,"teal",.31,-1.16)
        fang(s*1.13,-5.43,2.31,s*1.83,-3.03,1.31,"ichor",1.09,-1.79)
    # The lure arches clear of the eyes and suspends a lantern-shaped trap.
    blade("shell",0,[(.54,6.39),(-2.61,10.51),(-6.37,11.36),(-9.83,9.91),
          (-11.44,7.14),(-10.17,6.93),(-8.91,9.08),(-6.09,9.94),
          (-3.23,9.29),(-1.83,5.24)],1.53)
    blade("teal",0,[(-.36,6.91),(-2.86,10.17),(-6.31,10.99),(-9.41,9.71),
          (-10.91,7.23),(-9.14,9.36),(-6.23,10.57),(-3.04,9.84)],1.69)
    prism("ridge",rect(0,6.61,4.31,2.51,.61),-3.67,2.93)
    y = -10.96
    prism("void",rect(0,y,3.47,3.21,.81),4.93,4.74,"xy")
    for t in SIDES:
        z = 4.91+t*2.17
        prism("ridge",rect(0,y,4.44,4.06,1.04),z,.84,"xy")
        prism("glow",rect(0,y,4.14,3.81,1.01),z+t*.51,.27,"xy")
        prism("ichor",rect(0,y,3.36,3.14,.84),z+t*.84,.56,"xy")
        for j in range(5):
            fang(-1.28+j*.64,y-1.68,z,.13*t,-t*(1.14+.61*((j+(t>0))%2)),.51,
                 "enamel" if j==2 else "tooth",.57)
        for s in SIDES:
            for j in range(3):
                side_fang(s,1.84,y-.87+.86*j,z,.16,-t*(1.04+.64*(j%2)),.61)
    for s in SIDES:
        box("shell",s*1.71,y-1.37,4.91,.53,.57,4.24)
        fang(.56*s,y,1.93,.61*s,-1.76,.91,"glow",.83,-.24)
    for j in range(5):
        fang(-1.31+j*.66,y+1.69,7.06,-.13,-1.29-.51*(j%2),.49,"enamel",.56)
        fang(-1.26+j*.66,y+1.69,2.78,.11,1.46-.51*(j%2),.47,"tooth",.56)
    for s in SIDES:
        fang(1.73*s,y,7.27,1.51*s,2.06,.84,"ridge",1.06,.61)
        fang(1.87*s,y-.41,7.61,1.17*s,1.43,.31,"teal",.31,.47)
    badge("teal",y-1.69,rect(0,4.91,.71,.71,angle=.78))


def narwhal(row):
    candy(row,blue="52E9F7",ice="BAFFF2",violet="AC72FF")
    # High melon, short neck and a rising caudal peduncle.
    loft([("shade",7.41,1.63,5.29,2.16,1.61,.46),("base",5.84,1.14,4.22,2.91,2.38,.53),
          ("base",3.77,.29,3.23,4.77,3.93,1.03),("base",1.43,0,3.16,7.27,5.91,1.47),
          ("base",-1.41,0,3.37,8.23,6.69,1.39),("base",-3.79,0,3.39,7.88,6.28,1.37),
          ("base",-4.71,0,3.26,6.86,5.29,1.09)])
    loft([("belly",4.46,.54,2.24,3.46,1.36,.39),("belly",1.21,0,1.13,6.98,2.21,.74),
          ("belly",-2.91,0,1.14,8.01,2.73,.87),("belly",-4.83,0,1.49,6.74,2.41,.74),
          ("belly",-5.24,0,1.81,4.88,1.71,.46)])
    smile(-5.39,2.17,1.49)
    for i in range(3):
        w = 2.34+i*.51
        prism("light",rect(0,-3.97+i*.76,w,.41,.17),.16-.14*i,.34,"xy")
    for s in SIDES:
        eye(4,s,1.96,-4.77,3.57)
        for j,role in enumerate(("light","gold","blue")):
            badge(role,-5.01,rect(s*1.96+.31*(j-1),3.07+.09*abs(j-1),.28,.17),.08)
        blush(s,2.51,-4.93,2.29,1.31)
        panel("shade",-4.39,[(2.29,5.09),(3.13,5.17),(3.81,5.91),(2.83,5.71)],.69,s)
        # Two overlapping flipper bones with a split cuff.
        panel("shade",-.94,[(2.87,2.71),(4.19,3.06),(6.31,1.41),(7.19,-.21),
              (6.74,-.64),(5.17,-.13),(3.61,.91)],2.04,s,(-.79*s,.41))
        panel("base",-1.48,[(3.06,2.89),(4.37,2.81),(6.29,1.24),(5.81,.53),
              (4.16,1.01)],1.38,s,(-.49*s,.34))
        panel("light",-1.87,[(4.43,2.91),(5.11,2.39),(4.73,1.16),(4.17,1.29)],.81,s)
        panel("ice",-1.92,[(5.97,1.13),(6.87,-.21),(5.84,.17),(5.39,.66)],.54,s)
        panel("ichor",-.97,[(2.44,3.38),(4.67,3.58),(7.31,1.49),(8.64,-2.41),
              (5.57,-.69),(4.51,-1.04),(2.86,1.26)],3.12,s,(-.77*s,.47))
        panel("ridge",-2.29,[(3.36,3.23),(4.61,3.42),(7.13,1.67),(8.96,-2.86),
              (6.26,-.16)],.84,s)
        panel("teal",-2.74,[(4.16,3.01),(6.91,1.49),(8.39,-1.91),(6.43,.96)],.21,s)
        for j in range(2):
            x = 6.93-.91*j
            y = 1.61+j*.96
            web("shade",s,.47+.37*j,.97,[(3.06,-1.31),(x,-.71),(x+.47,y),
                (x-.09,y+.76),(x-1.67,y-.19),(2.71,.21)],(-.77,.17))
            web("light" if j else "base",s,.96+.37*j,.34,[(3.57,-.63),(x-.31,-.66),
                (x+.16,y+.49),(x-1.31,y-.16)])
            web("ichor",s,.39+.37*j,2.31,[(2.29,-1.84),(x+.91,-1.51),(x+1.31,y+.41),
                (x+.01,y+2.19),(x-2.19,y+.11),(1.91,.37)],(-.76,.11))
            web("glow",s,1.59+.37*j,.24,[(x-.49,-.49),(x+.71,y+.16),(x+.11,y+1.54)])
        # The bands arch over a constellation of little four-point stars.
        for i,role in enumerate(("shade","light","gold","blue")):
            y = -3.41+.38*i
            h = 5.89-.36*i
            blade(role,s*(3.76+.14*i),[(y,3.33),(y+.48,h-.91),(-1.21,h),
                  (.57-.36*i,h-.63),(1.86-.36*i,3.19),(.49-.36*i,3.11),
                  (-1.29,h-.54),(y+.31,3.21)],.74)
        for j,(x,y,z,r) in enumerate([(4.52,-1.71,3.97,.61),(3.59,1.51,4.09,.69),
                                      (2.97+s*.14,2.74,3.46,.47),(1.94+s*.47,4.31,4.38,.44)]):
            blade("white" if j%2==0 else "gold",s*x,[(y+r*u,z+r*v) for u,v in
                  [(0,1.21),(.31,.29),(1,0),(.31,-.29),(0,-1.21),(-.31,-.29),
                   (-1,0),(-.31,.29)]],.53)
        # A side gullet opens behind each eye. The flipper guards its lower hinge.
        blade("shell",s*4.54,[(-4.21,3.77),(-3.31,6.01),(-1.16,6.57),(2.69,4.93),
              (3.37,3.46),(.97,1.71),(-2.39,2.06)],1.69)
        blade("void",s*5.39,[(-3.46,4.61),(-1.79,5.64),(.81,5.21),(3.09,3.66),
              (1.07,3.09),(-1.81,3.39)],.29)
        blade("ridge",s*5.36,[(-3.86,4.54),(-2.11,6.24),(-.71,6.51),(3.73,4.49),
              (3.09,3.61),(.61,5.04),(-1.74,5.43)],.89)
        blade("ichor",s*5.41,[(-3.44,4.69),(-1.74,3.51),(1.11,3.24),(3.16,3.73),
              (1.43,2.24),(-1.23,2.51)],.77)
        blade("glow",s*5.83,[(-3.47,5.23),(-1.29,6.23),(2.89,4.57),(-1.39,5.76)],.19)
        for i in range(7):
            y = -2.47+.73*i
            side_fang(s,5.67,y,5.49-.32*abs(y+1.12),.19,-.67-.51*(i%2),.48)
            side_fang(s,5.61,y+.24,3.52-.09*y,-.13,.37+.41*((i+1)%2),.39,"enamel")
        for i in range(3):
            x,y,z = 2.21-.31*i,-2.94+1.59*i,6.34-.11*i
            prism("shade",rect(s*x,y,1.27,1.57,.33,s*.24),z,.45,"xy")
            prism("light",rect(s*x,y,1.11,1.37,.33,s*.24),z+.21,.29,"xy")
            prism("white",rect(s*x,y,.46,.46,angle=.78),z+.41,.17,"xy")
            prism("shell",rect(s*x,y,1.84,2.19,.44),z+.24,1.29,"xy")
            fang(s*x,y,z+.64,1.46*s,1.91-.21*i,1.24,"ridge",1.54,1.71)
            fang(s*x,y-.59,z+.87,1.26*s,1.51-.21*i,.34,"glow",.43,1.51)
    for j in range(3):
        x,y,z = .64+.39*j,4.43+.86*j,3.49+.51*j
        w = 4.19-.53*j
        prism("shade" if j!=1 else "light",rect(x,z,w,w*.74,.66),y,.46,shift=(-.19,-.21))
        prism("ridge",rect(x,z,w+.81,w*.74+.91,.84),y,.91,shift=(-.39,-.47))
        prism("teal" if j!=1 else "glow",rect(x,z,w+.89,w*.74+.99,.89),y,.24,shift=(-.09,-.13))
    # Flukes sweep out horizontally with the trailing edges tipped up.
    for s in SIDES:
        def fluke(role,h,w,outline):
            verts = parts[group(role)][0]
            first = len(verts)
            prism(role,[(1.57+s*u*row.get("span",.69)/.69,6.71+v) for u,v in outline],h,w,"xy")
            for i in range(first,len(verts)):
                x,y,z = verts[i]
                verts[i] = x,y,z+.36*abs(x-1.57)+.46*(y-6.71)
        fluke("shade",5.29,1.07,[(-.43,-.61),(2.73,-.43),(4.51,.51),(5.41,2.69),
              (3.29,1.93),(1.34,2.21),(-.29,1.01)])
        fluke("base",5.81,.64,[(0,-.37),(2.91,-.37),(4.43,.61),(5.27,2.49),(3.04,1.26),(.23,1.41)])
        fluke("light",6.14,.21,[(.11,-.19),(2.87,-.16),(4.01,.59),(2.43,.39)])
        fluke("ice",6.19,.17,[(3.21,.77),(4.49,.71),(5.21,2.47),(4.29,1.71)])
        fluke("ichor",5.43,2.54,[(-1,-1.37),(3.17,-1.33),(5.39,.19),(6.51,3.93),
              (3.27,2.89),(1.17,2.92),(-.96,2.01)])
        fluke("ridge",6.47,.77,[(-.71,-.73),(3.01,-.91),(5.44,.07),(7.14,4.61),(3.41,1.37)])
        fluke("teal",6.91,.21,[(.41,-.57),(3.29,-.59),(5.14,.16),(6.64,3.89),(4.47,.81)])
        fluke("shade",5.37,1.47,[(.14,-.29),(2.61,.29),(4.43,1.14),
              (4.13,2.11),(1.51,2.31),(.03,1.17)])
        fluke("belly",4.79,.47,[(.29,.16),(3.81,1.04),(3.96,1.94),(1.43,2.19)])
        fluke("ridge",5.04,1.41,[(.04,-.63),(4.87,.49),(5.19,3.03),(1.09,3.26)])
        fluke("glow",4.34,.24,[(.47,.07),(4.21,1.13),(4.83,2.61),(3.91,1.71)])
        fang(1.57+s*3.41,7.04,7.36,s*2.34,3.16,1.31,"shell",1.79,1.24)
        fang(1.57+s*3.56,6.41,7.49,s*2.13,2.96,.47,"teal",.43,1.74)
    # Tusk sections climb toward the camera. Rotating the bevels gives a spiral seam.
    loft([("shade",-3.09,0,5.69,3.39,2.39,.74),("light",-4.81,0,5.91,2.71,2.11,.64),
          ("belly",-5.36,0,6.21,2.13,1.94,.53)])
    bands = ("gold","ice","blue","violet","white","gold","ice","blue","violet","white")
    horn = []
    for i,role in enumerate(bands):
        r = 1.79-.18*i
        horn.append((role,-5.23-i*.59,0,6.21+i*.53,r,r,r*.28,i*.19))
    loft(horn)
    loft([("ichor",7.91,1.57,5.27,3.39,2.94,.67),("shell",5.41,.77,3.91,5.27,4.47,.84),
          ("shell",3.11,.29,3.41,7.19,5.79,1.31),("shell",.04,0,3.31,9.97,7.77,1.49),
          ("shell",-3.61,0,3.21,9.44,7.81,1.41),("ichor",-5.63,0,3.14,8.14,6.67,.97)])
    for s in SIDES:
        night_eye(s,2.21,-5.66,3.59+.24*s,3.01,1.84,s*.81,s<0)
        panel("ridge",-5.37,[(.11,4.76),(2.16,5.31),(4.44,6.73),(3.21,4.83),(.76,4.04)],1.51,s)
        panel("shell",-5.39,[(.06,2.36),(2.84,1.76),(4.39,2.61),(3.43,.39),(.69,-.84)],1.36,s)
        panel("glow",-6.13,[(.37,1.99),(2.84,1.49),(3.73,1.94),(2.84,1.13)],.21,s)
    # One fork socket feeds three long, back-barbed harpoons.
    loft([("shell",-2.94,0,5.91,6.91,3.47,.91),("ridge",-5.13,0,6.39,7.89,2.99,.73),
          ("ichor",-5.93,0,6.91,7.04,2.69,.67)])
    for s in (-1,0,1):
        x = s*3.06
        y = -10.13 if s else -11.79
        z = 6.89+(-y-5.93)*.89
        loft([("ridge",-4.79,x*.74,5.94,2.77,3.11,.66),
              ("shell",-6.46,x,7.34,2.29,2.47,.51),("ichor",y,x*1.27,z,1.14,1.47,.36)])
        for i in range(3):
            d = -6.73-i*1.14
            r = 2.29-i*.31
            prism("ridge" if i!=1 else "teal",rect(x*(1+.27*(d+6.46)/(y+6.46)),
                  7.57+i*1.01,r,r+.26,.44),d,.54,shift=(.04*s,.46))
        x *= 1.27
        first = len(parts["_TrueForm"][0])
        blade("ridge",x,[(y+1.77,z-.79),(y-.39,z+1.21),(y-2.46,z+2.26),
              (y-.57,z-.96),(y+.61,z-2.41),(y+.49,z-.97)],1.49)
        for t in SIDES:
            blade("teal" if s else "glow",x+t*.76,[(y+.91,z-.64),(y-2.31,z+2.11),
                  (y-.37,z+.13),(y+.36,z-1.74)],.23)
        verts = parts["_TrueForm"][0]
        for i in range(first,len(verts)):
            u,v,h = verts[i]
            verts[i] = x+(u-x)*min(1,max(.09,(v-y+2.52)*.61)),v,h
        fang(x,y-.71,z-1.04,.01,3.29,.63,"teal" if s else "glow",.59,-1.77)
        fang(x*.76,-6.17,6.46,x*.26,z-5.01,.47,"teal" if s else "glow",.41,y+4.39)


def crimson(row):
    candy(row,blue="FF9857",ice="FFF1B3",glow="FF33AA",cheek="FF638F")
    loft([("light",6.91,1.81,4.13,1.81,1.93,.51),("base",5.09,.89,3.27,3.11,3.39,.81),
          ("base",2.73,.11,3.06,5.79,5.37,1.11),("base",-.51,0,3.31,7.61,6.31,1.37),
          ("base",-2.87,0,3.11,7.53,5.77,1.29),("base",-4.19,0,2.93,6.64,4.78,.96)])
    loft([("belly",4.41,.54,1.76,3.51,1.47,.44),("belly",1.71,0,1.19,5.69,2.29,.79),
          ("belly",-1.84,0,1.27,7.54,2.89,.97),("belly",-4.46,0,1.59,6.33,2.31,.79)])
    # A heart-shaped cap and a short pair of curled gold barbels.
    for s in SIDES:
        prism("shade",rect(.99*s,-2.34,3.21,3.57,.89,-s*.29),5.96,.93,"xy")
        panel("shade",-4.01,[(0,5.47),(1.27,6.37),(2.39,5.99),(2.53,5.26),
              (.28,4.13),(0,4.31)],.79,s)
        eye(3,s,1.91,-4.26,3.39)
        badge("gold",-4.49,[(s*(1.91+u),3.39+v) for u,v in
              [(.64,.47),(.73,-.31),(.43,-.68),(-.11,-.73),(.27,-.49),(.51,-.19)]])
        blush(s,2.44,-4.47,2.04,1.17)
        panel("light",-4.49,[(.49,1.94),(1.07,1.91),(1.83,1.13),(3.27,.74),
              (4.03,1.26),(3.74,.37),(3.11,.24),(1.61,.71)],.44,s)
        panel("gold",-4.74,[(.61,1.89),(1.09,1.81),(1.76,1.07),(3.19,.54),
              (1.69,.83)],.13,s)
        pearl(s*3.93,-4.59,1.11,.69,"blue","gold")
        for j in range(2):
            y = -3.61+.59*j
            blade("shade" if j else "belly",s*(3.57+.27*j),[(y-.37,4.34),
                  (y+.47,4.94),(y+1.21,3.16),(y+.54,1.51),(y-.19,2.19),(y+.19,3.21)],.63)
        # Staggered enamel kites have contrasting halves and a gold keel.
        for j,(x,y,z) in enumerate([(3.73,-1.54,3.71),(3.67,.19,4.24),(3.17,1.91,3.89),
                                      (2.46,3.39,3.43),(3.51,-.51,2.39),(3.16,1.24,2.57)]):
            x += s*(.34 if j==3 else .06)
            def kite(role,d,w,h):
                blade(role,s*(x+d),[(y-w,z+.24),(y,z+h),(y+w,z+.14),(y+.21,z-h)],.61)
            kite("shade",0,1.16,1.41)
            kite("belly" if j in (0,3,5) else "light",.16,.89,1.16)
            blade("gold",s*(x+.49),[(y-.71,z+.26),(y,z+.96),(y+.13,z-.84)],.16)
            prism("white",rect(y+.19,z+.37,.34,.34,angle=.78),s*(x+.61),.17,"yz")
        # The pectoral veils fan out in long notched folds.
        for j in range(3):
            x,y,z = 8.34-j*1.74,2.37+j*1.57,1.71-.47*j
            web("shade",s,z,.74,[(2.54,-2.47+j*.74),(x-.47,y-2.61),(x+.36,y-.83),
                (x-.19,y+1.24),(x-.96,y+.19),(x-1.24,y+.69),(2.16,-.14+j*.91)],(-.54,-.29))
            web("belly" if j==1 else "light",s,z+.39,.31,[(3.01,-1.96+j*.73),
                (x-.79,y-2.36),(x+.01,y-.79),(x-.34,y+.94),(x-1.26,y-.29)],(-.26,-.21))
            web("gold",s,z+.57,.16,[(3.21,-1.73+j*.79),(x-.77,y-1.93),(x-.39,y+.41)])
            web("shell",s,z,1.96,[(1.59,-3.46+j*.69),(x+.11,y-3.37),(x+1.24,y-.89),
                (x+.01,y+3.47),(x-2.04,y+.93),(1.26,.79+j*.91)],(-.54,-.29))
            web("ridge",s,z+.91,.51,[(2.71,-2.16+j*.76),(x+.03,y-3.09),
                (x+.97,y-.81),(x+.09,y+3.69),(x-.91,y+.11)],(-.24,-.31))
            web("glow" if j!=1 else "teal",s,z+1.19,.19,[(3.19,-1.83+j*.74),
                (x+.36,y-1.39),(x+.21,y+3.01),(x-.11,y-.91)])
        panel("shell",-4.37,[(2.53,2.46),(4.91,2.04),(4.51,-.61),(2.39,-.34)],1.76,s)
        panel("ridge",-5.09,[(1.04,1.91),(3.71,.61),(5.01,1.87),(6.11,3.63),
              (5.79,.83),(4.19,-.91),(2.51,-.46)],1.01,s)
        panel("teal",-5.67,[(2.31,.91),(3.97,.14),(5.79,2.71),(5.06,.73),(4.04,-.31)],.26,s)
        for j in range(2):
            y = .83+1.07*j
            web("shade",s,.51-.23*j,.49,[(.89,y-.63),(2.64,y),(3.67,y+3.24),
                (3.31,y+4.26),(1.79,y+2.36)])
            web("belly",s,.74-.23*j,.24,[(1.51,y),(2.47,y+.14),(3.37,y+3.73)])
            web("ichor",s,.47-.23*j,1.24,[(.43,y-.96),(3.13,y-.46),(4.31,y+3.61),
                (3.76,y+5.61),(1.33,y+2.91)])
            web("teal",s,1.13-.23*j,.19,[(2.09,y),(3.77,y+2.76),(3.73,y+5.06)])
        for j in range(3):
            x,y,z = 2.09-.37*j,-.46+j*1.41,6.07-.36*j
            prism("belly" if j!=1 else "shade",rect(s*x,y,1.64,1.66,.41,s*.36),z,.63,"xy")
            prism("gold",rect(s*x,y,.69,.69,angle=.78),z+.34,.19,"xy")
        fang(s*1.09,-5.19,1.66,s*1.31,-2.91,1.16,"ridge",1.21,-1.91)
        fang(s*1.29,-5.84,1.61,s*1.07,-2.67,.37,"glow",.37,-1.31)
        # Veined tail lobes fold back on either side of a short central pennant.
        def veil(role,w,pts):
            blade(role,1.94,[(6.13+u*row.get("span",.81)/.81,4.06+s*v) for u,v in pts],w)
        veil("shade",1.29,[(-.71,.29),(1.11,2.11),(3.21,3.77),(6.34,4.61),
              (5.13,2.61),(6.73,2.64),(5.31,1.36),(2.91,.44),(.74,-.37)])
        veil("light",1.56,[(0,.43),(3.21,3.54),(6.01,4.39),(4.39,2.37),(1.41,.36)])
        veil("belly",1.74,[(1.13,1.39),(3.31,3.46),(5.94,4.31),(3.39,2.77)])
        veil("gold",1.63,[(1.31,.21),(6.36,2.53),(4.96,1.39)])
        veil("shell",2.37,[(-1.41,.41),(2.81,4.41),(7.91,5.63),(6.51,3.36),
              (8.61,3.61),(5.77,.91),(1.51,-.49),(-.79,-.71)])
        veil("ridge",2.63,[(.36,1.04),(3.31,4.39),(9.01,6.64),(6.16,3.54),(3.11,1.69)])
        veil("glow",2.84,[(1.51,2.09),(3.44,4.14),(8.24,6.21),(4.01,3.43)])
        veil("teal",2.56,[(2.09,.56),(7.91,3.29),(5.44,1.41)])
    blade("belly",1.94,[(5.93,4.14),(8.01,4.73),(11.21,4.04),(8.13,3.34)],1.66)
    blade("ichor",1.94,[(5.13,4.14),(7.91,5.59),(13.61,4.13),(8.41,2.61)],2.31)
    loft([("light",-4.24,0,1.83,1.84,1.07,.36),("belly",-4.87,0,1.91,1.54,.94,.29)])
    smile(-4.97,1.99,1.14)
    pearl(0,-4.44,5.14,1.23,"blue","gold")
    for j in range(4):
        y,z = -1.51+1.37*j,6.17-.26*j
        blade("shade",0,[(y-.74,z-.61),(y+.21,z+1.29),(y+1.81,z+2.29),
              (y+2.14,z+.81),(y+1.69,z-.79)],1.01)
        blade("belly",0,[(y-.43,z-.07),(y+.31,z+1.21),(y+1.71,z+2.14),(y+.96,z+.57)],1.29)
        blade("gold",0,rect(y+1.33,z+.73,.53,.53,angle=.78),1.37)
    loft([("ichor",7.61,1.79,4.09,3.31,3.26,.66),("shell",5.16,.71,3.53,5.89,4.89,.83),
          ("ridge",2.43,.09,3.26,8.93,6.99,1.19),("shell",-.57,0,3.33,9.67,7.81,1.17),
          ("shell",-3.69,0,3.11,9.11,7.47,1.27),("ichor",-5.13,0,2.91,7.37,6.23,.81)])
    for s in SIDES:
        night_eye(s,2.09,-5.21,3.31-.29*s,2.81,1.81,s*.97,s<0)
        panel("ridge",-4.91,[(.29,4.31),(2.14,5.46),(5.29,6.54),(3.36,4.76),(.46,3.69)],1.36,s)
        for j in range(4):
            x = [4.57,4.69,4.36,3.63][j]+s*.14*j
            y,z = -2.57+j*1.86,3.96+.37*(j%2)
            blade("ichor",s*x,[(y-1.11,z+.24),(y+.51,z+2.41),(y+1.59,z+.16),(y+.27,z-2.16)],1.04)
            blade("ridge",s*(x+.41),[(y-.86,z+.19),(y+.51,z+1.93),(y+1.36,z+.17),(y+.29,z-1.61)],.47)
            blade("teal" if j%2 else "glow",s*(x+.71),[(y-.47,z+.09),(y+.41,z+1.31),
                  (y+.16,z+.16),(y+.44,z-1.13)],.17)
    prism("ridge",rect(0,3.84,1.54,5.09,.69),-5.23,1.19)
    badge("glow",-5.89,[(0,5.81),(.43,4.27),(0,2.21),(-.43,4.27)])
    blade("ichor",0,[(-3.01,5.09),(-1.31,8.94),(3.41,8.47),(5.41,7.96),
          (5.11,4.13)],1.96)
    prism("shell",rect(0,1.21,4.81,4.67,1.34),7.26,2.91,"xy")
    # The dorsal fan unfurls into a feeding lotus. Tip the entire calyx toward the viewer.
    first = {k:len(parts[k][0]) for k in ("_TrueForm","_TrueForm_Teeth")}
    for j in range(10):
        a = j*pi/5
        h = 3.41+1.41*(j%2)+.91*sin(a)
        def petal(role,w,outline):
            prism(role,[(r,z*h) for r,z in outline],0,w)
        k = len(parts["_TrueForm"][0])
        petal("ichor",2.67,[(.51,-.37),(2.76,.17),(5.51,.29),(4.03,-.24),(1.64,-.64)])
        petal("glow",.44,[(2.09,-.53),(4.07,-.23),(5.51,.29),(3.91,-.14)])
        petal("shell",2.36,[(.41,-.49),(1.81,.23),(3.61,.63),(5.91,1.04),
              (5.16,.34),(3.21,-.16),(1.21,-.59)])
        petal("ridge",1.83,[(2.23,.11),(3.21,.61),(5.91,1.04),(4.21,.51),(2.51,.19)])
        petal("glow" if j%2 else "teal",.59,[(2.89,.51),(3.31,.67),(5.91,1.04),(3.09,.63)])
        verts = parts["_TrueForm"][0]
        for i in range(k,len(verts)):
            x,y,z = verts[i]
            y *= min(1,(6.11-x)*.54)
            verts[i] = (x*cos(a)-y*sin(a),y*cos(a)+x*sin(a),z)
    layers([(role,z+.89,[(r*cos(j*pi/8),r*sin(j*pi/8)) for j in range(16)]) for role,z,r in
            [("shell",-.91,1.91),("ridge",.87,3.04),("glow",1.19,3.14),("ichor",1.61,2.94),
             ("ridge",1.71,2.63),("void",.54,2.33)]])
    for j in range(16):
        a = j*pi/8
        r = 2.64
        d = 1.16+.54*(j%2)
        fang(r*cos(a),r*sin(a),2.43,-d*cos(a+.14),.91+.87*(j%2),.63,
             "enamel" if j%2 else "tooth",.66,-d*sin(a+.14))
    for key,k in first.items():
        verts = parts[key][0]
        for i in range(k,len(verts)):
            x,y,z = verts[i]
            verts[i] = (x,.96+y*cos(.77)-z*sin(.77),9.31+y*sin(.77)+z*cos(.77))


def thunder(row):
    candy(row,blue="FFA955",ice="CAFFF9",glow="9D4EDD")
    # The shoulders spread over a pinched waist and two folded hind legs.
    loft([("shade",-.39,0,1.01,6.04,5.73,1.37),("belly",.63,0,.79,7.59,6.89,1.44),
          ("base",2.31,0,.71,8.73,7.39,1.79),("base",3.61,0,-.19,9.77,7.91,1.76),
          ("base",4.94,0,-.36,9.39,7.69,1.54),("base",5.73,0,-.31,7.97,6.39,1.19),
          ("base",6.07,0,-.11,6.23,4.89,1.01)],"xy")
    loft([("belly",-1.23,0,1.91,7.47,5.37,1.39),("belly",-3.47,0,1.83,7.01,5.24,1.51),
          ("light",-4.76,0,1.87,5.86,4.67,1.21),("belly",-5.41,0,1.87,4.67,3.81,1.06),
          ("belly",-5.69,0,1.87,3.69,3.04,.87)])
    bolt = [(-.37,1.14),(.64,1.14),(.16,.31),(.93,.31),(-.49,-1.36),(-.19,-.24),(-.97,-.24)]
    for role,d,r in [("blue",-5.77,1.11),("gold",-5.87,.94)]:
        badge(role,d,[(x*r,1.93+z*r) for x,z in bolt])
    loft([("base",-3.47,0,4.53,7.71,2.01,.71),("base",-4.49,0,4.54,6.74,1.77,.59),
          ("belly",-4.86,0,4.39,4.33,1.34,.43)])
    smile(-5.01,4.39,3.29,True)
    for s in SIDES:
        # Heavy lids, crescent irises and cheek freckles.
        loft([("shade",.21,2.93*s,5.39,3.14,2.91,.77),("base",-1.71,3.19*s,6.04,3.84,3.97,1.01),
              ("base",-3.54,3.06*s,6.26,3.73,3.79,.94),("light",-4.24,2.94*s,6.14,3.31,3.27,.83)])
        eye(0,s,2.94,-4.29,6.23)
        badge("gold",-4.53,[(s*(2.94+u),6.23+v) for u,v in
              [(-.86,-.24),(-.49,-.71),(.36,-.77),(.83,-.31),(.49,-.91),(-.51,-.93)]])
        blush(s,3.09,-4.53,4.61,1.44)
        badge("ink",-4.93,rect(.61*s,4.87,.19,.28,angle=s*.39))
        for i in range(3):
            prism("shade" if i==1 else "light",rect(s*(2.17+.67*i),-2.14+.14*i,.66,.91,.19),
                  7.89-.14*abs(i-1),.41,"xy")
        # Bandaged front wrists over splayed toes with broad sticky tips.
        loft([("shade",-.61,s*4.11,-3.01,1.79,1.83,.49),("base",.41,s*4.29,-2.59,2.11,2.31,.59),
              ("base",1.81,s*4.51,-1.76,2.31,2.54,.77),("base",3.41,s*3.97,-1.11,2.06,2.29,.54)],"xy")
        prism("shade",rect(s*4.23,-2.71,2.57,2.64,.61),.36,.71,"xy")
        prism("light",rect(s*4.23,-2.71,2.66,2.74,.69),.43,.39,"xy")
        web("shade",s,-.63,.66,[(3.17,-2.74),(5.06,-2.21),(5.96,-4.47),
            (4.43,-4.94),(2.79,-4.63)])
        for j in (-1,0,1):
            x,y = 4.31+1.39*j,-4.94+.53*abs(j)
            prism("base",rect(s*(x-.24*j),y+.69,.89,2.34,.24,.41*j*s),-.46,.71,"xy")
            prism("light",rect(s*x,y,1.21,1.26,.36),-.36,.74,"xy")
            prism("gold",rect(s*x,y-.11,.67,.61,.17),.04,.17,"xy")
            fang(s*(4.31+1.39*j),y-.73,-.47,s*j*1.01,-1.29,.97,"enamel",.91,-2.41)
        # The heel points back, with a lightning stripe following the fold.
        loft([("shade",-.76,s*4.21,2.11,3.61,4.49,.96),("shade",.49,s*4.74,2.11,4.16,5.23,1.11),
              ("base",2.91,s*5.21,1.89,3.43,4.41,1.07),("base",4.09,s*4.93,1.41,2.91,3.61,.91),
              ("light",4.49,s*4.69,1.41,2.11,2.51,.59)],"xy")
        blade("light",s*6.67,[(.19,2.91),(1.34,3.21),(1.71,2.31),(3.21,2.71),
              (2.39,.43),(2.16,1.87),(.89,1.49)],.64)
        web("shade",s,-.56,.79,[(2.73,1.44),(5.31,1.84),(6.51,4.99),(5.11,5.76),
            (4.13,5.41),(3.11,5.71)])
        for i in range(3):
            prism("base",rect(s*(3.43+i*1.26),5.11-.31*abs(i-1),.94,2.17,.31,
                  s*(1-i)*.34),-.31,.71,"xy")
        for i in range(2):
            prism("shade",rect(s*(1.61+i*.61),1.99-i*.96,1.29,1.51,.37),5.86,.61,"xy")
            prism("light",rect(s*(1.61+i*.61),1.99-i*.96,.83,1.04,.24),6.21,.27,"xy")
        for i in range(2):
            x,y,z = s*(1.46+i*1.09),3.59-i*.31,4.53-i*.57
            prism("shade",rect(x,z,1.51,1.31,angle=s*.27),y,.73)
            prism("light",rect(x,z,.74,.74,angle=.78),y+.37,.19)
            prism("ridge",rect(x,z,1.97,1.84,angle=s*.27),y+.43,1.37)
            prism("glow",rect(x,z,.97,.97,angle=.78),y+1.14,.26)
        # Three-pronged spark crown with outward kicking tips.
        panel("light",-2.71,[(.03,5.66),(1.31,5.83),(2.17,8.94),
              (.94,8.14),(.69,7.11),(.07,7.54)],1.47,s)
        panel("gold",-3.47,[(.71,6.14),(1.19,6.21),(1.91,8.41),
              (1.11,7.91)],.23,s)
        pearl(s*1.96,-2.81,8.76,.83,"blue","gold")
    prism("shade",rect(0,-2.21,3.73,3.16,.79),6.09,.69,"xy")
    prism("light",rect(0,-2.27,3.54,3.16,.76),6.49,.37,"xy")
    panel("light",-2.61,[(x*1.46,8.17+z*1.54) for x,z in bolt],1.64)
    panel("gold",-3.51,[(x*1.11,8.31+z*1.26) for x,z in bolt],.31)
    pearl(0,-3.81,6.51,1.17,"blue","ice")
    loft([("ichor",-1.11,0,.17,8.36,7.36,1.21),("shell",1.43,0,.01,10.74,9.03,1.81),
          ("shell",4.21,0,-.29,11.74,9.76,2.34),("ridge",5.69,0,-.31,10.91,8.89,1.54),
          ("shell",6.91,0,-.14,8.11,7.33,1.06)],"xy")
    for s in SIDES:
        loft([("shell",1.04,3.01*s,5.51,4.11,4.27,.97),("ridge",-1.43,3.23*s,6.36,5.01,5.11,1.09),
              ("shell",-3.89,3.19*s,6.46,4.79,4.87,1.17),("ichor",-5.26,3.16*s,6.44,4.44,4.26,.93)])
        night_eye(s,3.19,-5.29,6.91+s*.26,3.31,1.93,s*1.09,s<0)
        panel("ridge",-4.86,[(1.13,7.21),(3.74,8.49),(6.94,10.54),(5.81,8.19),
              (4.51,7.92),(1.31,6.67)],1.79,s)
        panel("teal",-5.81,[(1.74,7.29),(4.53,8.69),(6.61,10.14),(5.39,8.74)],.23,s)
        loft([("ichor",-.81,s*4.34,-3.16,2.91,3.07,.59),("ridge",1.71,s*4.77,-2.33,3.41,3.56,.91),
              ("shell",3.89,s*4.51,-1.36,3.14,3.11,.67)],"xy")
        prism("ridge",rect(s*4.36,-2.94,3.47,3.39,.83),.44,1.19,"xy")
        prism("teal",rect(s*4.36,-2.94,3.53,3.47,.86),.47,.26,"xy")
        web("ichor",s,-.49,1.57,[(2.31,-2.09),(5.71,-1.71),(7.19,-5.69),
            (4.56,-6.41),(1.74,-5.79)])
        for j in (-1,0,1):
            x,y = 4.31+1.39*j,-4.94+.53*abs(j)
            prism("ridge",rect(s*x,y,1.47,2.31,.34,.34*j*s),-.46,1.34,"xy")
            fang(s*x,y,.11,s*j*.96,-1.34,1.13,"shell",1.14,-2.37)
        loft([("ichor",-1.29,s*4.33,2.36,5.61,6.83,1.04),("shell",1.37,s*5.19,2.13,5.46,6.66,1.26),
              ("ridge",3.67,s*5.26,1.84,5.07,5.83,1.34),("shell",5.21,s*4.87,1.51,4.11,4.67,1.18)],"xy")
        web("shell",s,-.41,1.71,[(1.67,1.16),(6.61,1.37),(7.64,6.24),
            (4.74,7.43),(2.04,6.66)])
        for j in range(3):
            x,y = 6.91-.21*j,.21+j*1.47
            fang(s*x,y,3.19,s*(2.29-.36*j),3.11-.39*j,1.74,"ridge",1.81,1.37)
            fang(s*(x+.51),y-.56,3.47,s*(1.69-.26*j),2.77-.39*j,.57,"glow",.51,1.64)
        blade("teal",s*7.71,[(.11,2.87),(2.41,3.41),(1.87,2.09),(4.11,2.49),
              (1.24,.09),(2.19,1.51),(.71,1.19)],.83)
        panel("shell",-2.29,[(.06,5.01),(2.66,5.39),(3.09,10.59),(2.43,9.94),
              (3.97,13.06),(.54,10.04)],3.47,s)
        panel("glow",-4.11,[(.61,6.79),(2.49,9.81),(1.76,9.51),(3.61,12.47),
              (.96,9.74),(1.56,9.81)],.37,s)
    prism("ichor",rect(0,8.21,3.74,4.84,.91),-2.54,4.47)
    badge("glow",-4.86,[(x*1.21,8.37+z*1.49) for x,z in bolt])
    # A hollow bass drum swallows the throat. Recess two rings of offset teeth.
    def rim(r):
        return [(r*cos(j*pi/10),1.84+r*sin(j*pi/10)) for j in range(20)]
    layers([(role,y,rim(r)) for role,y,r in [("shell",-2.91,3.63),("ridge",-4.91,4.11),
            ("ichor",-6.14,4.37),("glow",-6.49,4.43),("ridge",-6.71,4.39),
            ("shell",-7.11,3.94),("teal",-7.13,3.67),("ichor",-7.17,3.47),
            ("void",-6.17,3.11)]],"xz")
    for j in range(20):
        a = j*pi/10
        box("ridge",4.36*cos(a),-5.81,1.84+4.36*sin(a),.66,1.81,.81,angle=a)
        box("teal" if j%2 else "glow",4.37*cos(a),-6.76,1.84+4.37*sin(a),.34,.23,.36,angle=a)
        for i in (0,1):
            b = a+i*pi/20
            r = 3.39-i*.41
            d = 1.11+.77*((i+j)%2)
            fang(r*cos(b),-7.01+i*.71,1.84+r*sin(b),-d*cos(b+.17),-d*sin(b+.17),.81-i*.21,
                 "enamel" if i else "tooth",.61,-.41)
    badge("glow",-6.26,[(x*.76,1.84+z*.76) for x,z in bolt])


def stagfin(row):
    candy(row,blue="39BEEB",ice="BDFFF2")
    # The sturgeon's back runs up into the long upper lobe of the tail.
    loft([("shade",8.39,2.14,3.23,1.74,1.49,.41),("base",6.34,1.18,2.61,2.46,2.43,.63),
          ("base",3.21,.23,2.67,4.89,3.97,.93),("base",.11,0,2.97,6.71,5.41,1.14),
          ("base",-2.51,0,2.91,7.49,5.63,1.19),("base",-4.71,0,2.87,6.59,4.76,.97)])
    loft([("belly",5.29,.77,1.71,2.47,1.39,.41),("belly",1.23,0,1.19,5.79,2.11,.67),
          ("belly",-2.41,0,1.13,7.09,2.49,.86),("belly",-4.89,0,1.42,5.74,2.19,.69)])
    # A flattened tapered rostrum with four dangling sensory barbels.
    loft([("belly",-4.31,0,1.76,4.16,1.93,.51),("belly",-5.97,0,1.69,3.67,1.63,.46),
          ("belly",-7.43,0,1.91,2.13,.86,.26)])
    loft([("base",-4.19,0,2.71,3.44,2.59,.76),("base",-5.71,0,2.43,3.06,1.61,.54),
          ("base",-7.81,0,2.26,2.14,1.09,.39),("light",-8.57,0,2.44,1.31,.74,.23)])
    prism("belly",rect(0,1.61,1.96,.77,.24),-7.41,.91)
    badge("ink",-7.93,[(-.69,1.73),(0,1.61),(.69,1.73),(.39,1.41),(-.37,1.41)])
    for s in SIDES:
        eye(1,s,2.06,-4.76,3.19)
        blush(s,2.43,-4.91,1.79,1.14)
        panel("shade",-4.99,[(.96,4.49),(1.61,4.71),(3.09,4.64),(3.61,4.99),
              (3.19,4.31),(1.79,4.39),(1.23,4.09)],.54,s)
        for i in range(2):
            y,x = -6.31+i*.91,1.23+i*.51
            panel("light",y,[(x-.17,1.71),(x+.21,1.86),(x+.41,.69),(x+1.09,-.11-i*.77),
                  (x+.61,-.21-i*.77),(x-.01,.49)],.46,s)
            pearl(s*(x+.91),y,-.11-i*.77,.63,"blue","gold")
            fang(s*(x+.11),y,1.17,s*1.71,-3.31-i*.91,1.04,"ichor",.89,-1.86)
            fang(s*(x+.41),y-.34,.91,s*1.34,-2.96-i*.91,.36,"teal",.31,-1.73)
        for j in range(2):
            y = -4.49+.71*j
            blade("shade" if j==0 else "light",s*(3.31+.31*j),
                  [(y-.27,3.59),(y+.54,4.67),(y+1.21,2.91),(y+.51,1.31),
                   (y-.14,1.91),(y+.37,2.84)],.61)
        # Long, keeled scutes step down the lateral line.
        for j,(x,y,z) in enumerate([(3.71,-2.19,3.41),(3.43,-.61,3.26),(3.11,.99,3.04),
                                      (2.61,2.57,2.89),(1.99,4.03,2.71),(1.47,5.36,2.69)]):
            x += s*[0,0,.07,.19,.49,.89][j]
            r = 1.14-j*.067
            for role,w,d in [("shade",r,0),("belly",.83*r,.16),("light",.59*r,.31)]:
                blade(role,s*(x+d),[(y+w*u,z+w*v) for u,v in
                      [(-.81,.14),(-.31,.89),(.39,.61),(1.16,.07),(-.29,-.81)]],.54)
            blade("gold",s*(x+.61),[(y-.36,z+.07),(y+.53,z+.11),(y-.09,z+.34)],.14)
            x += .71
            blade("ridge",s*x,[(y-1.01,z+.63),(y-.31,z+2.11*r),(y+2.21,z+1.19*r),
                  (y+1.13,z+.21),(y+.31,z-1.31*r),(y-.83,z-.91*r)],1.14)
            blade("ichor",s*(x+.51),[(y-.71,z+.49),(y-.27,z+1.67*r),(y+1.96,z+1.11*r),
                  (y+.27,z-1.11*r)],.46)
            blade("teal" if j%2 else "glow",s*(x+.77),[(y-.54,z+.71),(y+1.54,z+1.03*r),
                  (y+.09,z+.51),(y+.31,z-.79*r)],.21)
        for j in range(2):
            x,y,z = 7.56-2.17*j,1.01+4.71*j,1.16-.49*j
            web("shade",s,z,.83,[(x*.39,y-4.23),(x-.46,y-1.26),(x+.39,y+1.71),
                (x-1.14,y+.86),(x-1.01,y+1.84),(x*.31,y-.27)],(-.71,-.26))
            web("base",s,z+.41,.36,[(x*.43,y-4.01),(x-.66,y-1.21),(x+.09,y+1.17),
                (x-1.36,y+.21)],(-.36,-.14))
            web("light",s,z+.61,.19,[(x*.53,y-3.61),(x-.74,y-1.31),(x-.11,y+.74),
                (x-1.16,y-1.16)])
            web("shell",s,z,1.91,[(x*.29,y-5.04),(x+.31,y-1.84),(x+1.41,y+3.23),
                (x-.21,y+2.31),(x-.81,y+3.46),(x*.17,y+.46)],(-.74,-.29))
            web("ridge",s,z+.91,.71,[(x*.37,y-4.41),(x+.19,y-1.76),(x+1.91,y+4.31),
                (x-1.31,y-.73)],(-.29,-.16))
            web("teal",s,z+1.29,.19,[(x*.41,y-4.14),(x-.14,y-1.64),(x+1.56,y+3.61),
                (x-.61,y-1.31)])
        for j in range(3):
            y = -2.39+1.51*j
            x = 3.26-.31*j
            prism("light",rect(y,1.57,.74,.74,angle=.78),s*x,.71,"yz")
            prism("ice",rect(y,1.57,.41,.41,angle=.78),s*(x+.37),.14,"yz")
        def fork(role,w,pts):
            blade(role,2.16,[(7.83+y*(1 if s>0 else .81)*row.get("span",.73)/.73,3.19+s*z*(1+.29*s)) for y,z in pts],w)
        fork("shade",1.26,[(-.76,.03),(.69,1.31),(3.26,3.24),(6.13,4.21),
              (4.61,2.11),(2.21,.14),(.76,-.39)])
        fork("base",1.47,[(-.34,.29),(3.29,3.26),(6.11,4.19),(3.37,1.73),(.79,.09)])
        fork("light",1.61,[(.01,.57),(3.23,3.29),(5.91,4.11),(3.37,2.74)])
        fork("ice",1.69,[(1.19,.79),(3.71,2.13),(2.49,.81)])
        fork("shell",2.34,[(-1.41,.14),(2.69,3.91),(7.97,5.09),(5.36,2.06),
              (2.16,-.49),(-.43,-.77)])
        fork("ridge",2.61,[(.47,1.46),(3.06,3.81),(9.01,6.31),(5.06,3.41),(1.19,.61)])
        fork("teal",2.81,[(1.21,1.79),(3.33,3.61),(8.46,5.99),(3.73,3.11)])
        fork("glow",2.47,[(1.19,.44),(5.73,2.84),(3.01,.51)])
    for j in range(5):
        y,z = -1.61+1.53*j,5.66-.19*j-.059*j*j
        x = .41 if j==4 else 0
        blade("shade",x,[(y-.89,z-.46),(y-.21,z+.83),(y+1.33,z+1.31),
              (y+1.03,z+.37),(y+1.47,z-.64)],1.46)
        blade("light",x,[(y-.56,z+.06),(y-.16,z+.71),(y+1.29,z+1.24),(y+.44,z+.13)],1.64)
        blade("ridge",x,[(y-1.46,z-.93),(y-.24,z+1.41),(y+2.41,z+2.41),
              (y+1.66,z+.81),(y+1.91,z-1.21)],2.41)
        blade("glow",x,[(y-.59,z+.71),(y-.04,z+1.26),(y+2.01,z+2.19),(y+.24,z+.94)],2.64)
    loft([("shell",9.17,2.09,3.19,3.19,2.97,.61),("shell",6.04,1.09,2.77,4.31,3.91,.86),
          ("shell",2.53,.14,2.84,6.71,5.41,1.09),("shell",-.69,0,3.06,8.71,6.61,1.27),
          ("ridge",-3.21,0,2.94,8.84,7.07,1.34),("ichor",-5.49,0,2.79,7.84,6.06,.91)])
    # A long saw-jaw hinges beneath the rostrum. Both tooth rows run nose to tail.
    loft([("ridge",-4.54,0,1.81,6.71,4.29,.86),("shell",-6.41,0,1.51,5.51,3.81,.69),
          ("shell",-9.11,0,2.11,3.84,2.39,.57),("ridge",-12.36,0,2.37,1.51,1.37,.34)])
    blade("void",0,[(-5.13,1.29),(-11.94,1.91),(-10.44,-1.47),(-5.26,-.84)],3.51)
    blade("ichor",0,[(-5.03,.47),(-6.31,-.71),(-10.39,-1.26),(-11.71,-.81),
          (-10.14,-2.46),(-6.44,-2.09),(-4.23,-.73)],3.86)
    for s in SIDES:
        blade("ridge",s*1.89,[(-5.13,2.69),(-9.41,2.87),(-13.41,3.44),
              (-11.71,1.37),(-8.43,.61),(-5.13,-.16)],1.33)
        blade("teal",s*2.61,[(-5.91,1.91),(-9.77,2.46),(-13.11,3.31),
              (-10.49,2.01),(-7.21,1.11)],.21)
        blade("ridge",s*2.06,[(-4.97,.21),(-6.51,-.39),(-9.96,-1.23),(-12.11,-.57),
              (-10.41,-2.46),(-6.19,-1.81)],1.01)
        blade("glow",s*2.61,[(-6.01,-.94),(-10.39,-1.71),(-11.47,-1.11),
              (-10.39,-2.09)],.19)
        for j in range(8):
            y = -6.36-.74*j
            side_fang(s,2.16,y,.19+.16*j,.29,-.69-.69*(j%2),.54)
            side_fang(s,2.04,y-.23,-.86 if j==7 else -.76-.12*j,.17,.41+.57*((j+1)%2),.47,"enamel")
        night_eye(s,2.49,-5.61,3.81+.21*s,2.71,1.84,s*.77,s<0)
        panel("shell",-5.24,[(.61,4.71),(2.69,5.67),(5.01,6.59),(3.67,4.84),
              (1.26,4.14)],1.57,s)
        # The hanging feelers disappear into hooked hinge plates.
        blade("shell",s*2.41,[(-4.39,1.19),(-6.43,1.04),(-7.14,.16),(-6.69,-1.36),
              (-5.36,-2.24),(-4.28,-1.23)],1.64)
        blade("ridge",s*3.16,[(-4.49,1.14),(-6.49,.71),(-6.61,-.67),(-5.79,-1.89),
              (-5.14,-.39)],.64)
        blade("teal",s*3.51,[(-4.93,.79),(-6.34,.39),(-5.87,-1.36),(-5.77,.06)],.26)
        fang(s*2.74,-5.61,-.61,s*1.53,-2.94,1.04,"ridge",1.01,-2.81)
        fang(s*3.06,-5.93,-.51,s*1.13,-2.81,.34,"glow",.37,-2.41)
        prism("ridge",rect(s*2.19,5.93,2.21,1.91,.51,s*.41),-4.36,1.44)
        badge("glow",-5.14,rect(s*2.19,5.93,1.07,1.07,angle=.78))
        badge("void",-5.19,rect(s*2.19,5.93,.36,.71,angle=s*.21))
        # Both sets of antlers rake aft with height, keeping the tines apart in profile.
        def rack(role,y,d,pts):
            verts = parts[group(role)][0]
            k = len(verts)
            panel(role,y,pts,d,s)
            for i in range(k,len(verts)):
                x,v,z = verts[i]
                verts[i] = x,v+.41*(z-5),z
        rack("shade",-3.11,1.94,[(1.01,4.93),(2.94,4.74),(3.71,6.39),(5.81,7.33),
              (6.71,9.11),(6.47,10.14),(5.11,8.37),(3.04,7.53)])
        rack("light",-3.39,1.79,[(1.46,5.07),(2.61,4.97),(3.61,6.74),(5.61,7.67),
              (6.44,9.24),(6.47,10.11),(4.99,8.23),(2.89,7.44)])
        for j in range(2):
            x,z = 2.61+j*1.64,6.39+j*1.21
            rack("light",-3.24,1.44,[(x-.31,z),(x+.64,z+.49),(x+.51,z+2.31),
                  (x-.31,z+3.17),(x-.53,z+1.61)])
            rack("gold",-4.01,.21,[(x-.21,z+.24),(x+.29,z+.61),(x+.29,z+2.19),(x-.19,z+2.86)])
            rack("ice",-3.24,1.49,[(x-.51,z+1.91),(x+.54,z+2.29),(x-.31,z+3.31)])
        rack("gold",-4.31,.17,[(1.81,5.49),(3.07,7.34),(5.09,8.11),(6.33,9.71),
              (5.37,7.81),(3.41,6.86),(2.31,5.41)])
        pearl(s*2.16,-4.19,5.79,1.21,"blue","gold")
        rack("ichor",-3.26,3.06,[(.41,4.19),(3.61,4.09),(4.41,5.84),(7.16,7.41),
              (9.69,12.63),(6.63,11.26),(5.04,9.29),(2.11,8.81)])
        rack("ridge",-4.49,1.07,[(.49,4.31),(3.19,4.39),(4.11,6.21),(6.96,7.57),
              (10.41,13.71),(6.36,9.31),(3.01,8.04)])
        rack("teal",-5.09,.26,[(1.33,4.96),(2.86,5.16),(3.81,6.71),(6.71,8.01),
              (9.86,12.96),(6.31,8.71),(3.11,7.19)])
        for j in range(3):
            x,z = 2.61+1.79*j,6.09+1.04*j
            rack("shell",-3.14,2.83,[(x-1.14,z),(x+1.09,z+.51),(x+.81,z+3.59),
                  (x-1.56,z+5.77),(x-.96,z+3.07)])
            rack("glow",-4.61,.29,[(x-.39,z+1.11),(x+.39,z+3.44),
                  (x-1.37,z+5.51),(x-.36,z+3.13)])
        fang(5.76*s,-2.51,7.41,4.64*s,1.34,1.64,"shell",1.91,.41)
        fang(5.81*s,-3.47,7.51,4.39*s,1.21,.54,"glow",.41,1.24)


def sparkle(x,z,r):
    return [(x+r*u,z+r*v) for u,v in [(0,1.26),(.3,.32),(1,0),(.3,-.32),
            (0,-1.26),(-.3,-.32),(-1,0),(-.3,.32)]]


def bank(start_at,root,slope):
    # Fold the whole fin assembly, including its inlays and reveal, along the same spar.
    for key,index in start_at.items():
        verts = parts[key][0]
        for i in range(index,len(verts)):
            x,y,z = verts[i]
            verts[i] = (x,y,z+slope*(abs(x)-root))


def spine(path):
    # Stations run from neck to tail. Keep the belly stripe on the lower three facets.
    for dark in (False,True):
        rows = []
        for y,x,z,w in reversed(path):
            r = w*(1.32 if dark else 1)
            rows.append(("shell" if dark else "base",y,rect(x,z,r,r*.89,r*.21)))
        faces = parts["_TrueForm" if dark else ""][1]
        first = len(faces)
        layers(rows,"xz")
        for i in range(len(rows)-1):
            for j in (7,0,1):
                for k in (0,1):
                    index = first+6+16*i+2*j+k
                    faces[index] = (faces[index][0],"ichor" if dark else "belly")


def orca(row):
    candy(row,ice="B3FCFF",glow="9D4EDD")
    # Blunt melon, countershaded chin and an upswept tail stock.
    loft([("shade",8,0,5.3,1.85,1.64,.41),("base",6.2,0,4.1,2.62,2.53,.61),
          ("base",3.6,0,3.2,4.78,4.22,1),("base",1.6,0,3.24,7.42,5.63,1.27),
          ("base",-1.9,0,3.36,8.62,6.54,1.45),("base",-3.84,0,3.31,8.12,6.12,1.38),
          ("base",-4.92,0,3.15,7.11,5.32,1.04),("base",-5.27,0,3.07,6.62,4.42,.83)])
    loft([("belly",5.4,0,2.71,2.88,1.23,.41),("belly",2.21,0,1.24,6,2.15,.81),
          ("belly",-2.31,0,1.1,8.17,2.45,.84),("belly",-4.94,0,1.33,6.91,2.38,.74),
          ("belly",-5.68,0,1.86,5.51,1.79,.6)])
    loft([("base",-5.07,0,2.82,3.71,1.83,.61),("base",-5.81,0,2.83,3.12,1.32,.47)])
    badge("ink",-5.93,[(-1.16,2.81),(-.59,2.53),(.46,2.53),(1.16,2.81),
          (.91,2.39),(.52,2.28),(-.61,2.28),(-.96,2.44)],.24)
    for i in range(3):
        prism("light",rect(0,-3.93+1.34*i,3.12+i*.41,.76,.22),.06-.1*i,.41,"xy")
    loft([("ichor",8.61,0,5.52,2.64,2.81,.61),("shell",6.33,0,4.31,4.32,4.31,.91),
          ("shell",3.62,0,3.26,8.16,6.32,1.21),("shell",1.56,0,3.22,9.14,7.82,1.46),
          ("shell",-2.96,0,3.14,10.04,8.32,1.51),("shell",-5.96,0,3.14,9.26,7.52,1.21),
          ("ichor",-6.41,0,2.86,6.61,5.31,.94)])
    for j in range(3):
        x,y,z = .71+j*.71,-2.14+.13*j,6.46-.27*j
        for s in SIDES:
            prism("shade",rect(x*s,y,.94,1.34,.24,-s*.37),z,.49,"xy")
            prism("light",rect(x*s,y,.72,.94,.21,-s*.37),z+.21,.24,"xy")
            fang(x*s,y,z+.21,.59*s,2.14-.34*j,1.11,"ridge",1.54,.51)
            fang(x*s,y-.61,z+.51,.49*s,1.71-.34*j,.41,"glow",.51,1.03)
    # The ice shelf supports one tall swept peak and two smaller calved slabs.
    prism("shade",rect(0,.23,5.16,4.74,.76),6.1,1.01,"xy")
    prism("light",rect(0,.22,4.77,4.21,.69),6.68,.48,"xy")
    blade("shade",0,[(-1.71,6.52),(-.53,9.83),(1.42,12.25),(2.53,12.41),
          (2.14,9.38),(2.68,6.24)],2.07)
    blade("light",0,[(-1.81,6.63),(-.62,9.96),(1.39,12.33),(1.17,9.78),(.11,6.6)],2.21)
    blade("white",0,[(-.64,9.91),(1.31,12.42),(2.63,12.51),(2.38,10.81),
          (1.46,11.11),(.71,9.48),(.21,10.03)],2.32)
    # The dorsal itself splits into a pair of serrated vertical ice jaws.
    blade("ichor",0,[(-3.12,5.21),(-2.11,9.23),(.82,13.21),(3.91,14.84),
          (3.37,9.96),(4.03,5.17)],3.07)
    for s in SIDES:
        blade("void",1.57*s,[(-2.43,6.26),(-1.54,9.22),(1.27,12.81),
              (3.12,13.99),(2.24,10.53),(3.31,6.11)],.29)
        blade("ridge",s*1.69,[(-3.67,5.76),(-2.47,9.55),(-.49,11.93),(3.94,15.54),
              (1.21,12.34),(-1.22,9.14),(-1.74,6.12)],1.06)
        blade("shell",s*1.74,[(2.73,6.12),(1.94,10.67),(4.63,15.39),
              (3.63,10.82),(5.31,5.72)],1.16)
        blade("teal",s*2.24,[(-3.11,6.77),(-2.24,9.47),(1.48,13.28),
              (-1.93,9.23),(-2.31,7.11)],.22)
        blade("glow",s*2.36,[(3.46,6.18),(2.64,10.62),(4.11,13.79),(3.21,10.41),(4.76,6.28)],.21)
        for j in range(7):
            z = 7.65+j*.76
            side_fang(s,2.1,-1.71+max(0,z-8.79)*.78,z,1.46+.74*(j%3==0),.51,.64)
            side_fang(s,2.08,2.04+abs(z-10.51)*.26,z+.29,-1.14-.81*(j%2),-.38,.53,"enamel")
        for i in range(2):
            x,y = s*(1.29+i*.49),2.16-i*2.79
            h = 8.47-i*.87
            loft([("shade",6.26,x,y,1.81,1.67,.36),("shade",h-.41,x+.24*s,y+.49,1.28,1.34,.27),
                  ("light",h,x+.31*s,y+.57,1.01,1.14,.24)],"xy")
            prism("white",rect(x+.31*s,y+.57,1.09,1.21,.23),h,.24,"xy")
            fang(x,y,6.31,2.38*s,3.49-.96*i,2.36,"ridge",2.47,1.41)
            fang(x,y-.92,6.68,2.26*s,3.21-.96*i,.64,"teal",.66,1.25)
            box("shell",x,y+.23,7.21-.38*i,2.27,2.62,2.94-.74*i)
        # White eye blazes wrap from the brow onto each flank.
        panel("belly",-5.17,[(.98,3.61),(1.43,4.84),(2.93,5.48),(3.62,5.11),
              (3.54,3.96),(2.73,3.27),(1.46,3.19)],.49,s)
        blade("belly",s*4.01,[(-4.61,3.86),(-3.83,5.11),(-1.62,5.43),
              (-.93,4.78),(-1.69,3.94),(-3.68,3.5)],.66)
        blade("white",s*4.36,[(-3.97,4.19),(-3.42,4.88),(-1.59,5.11),(-2.36,4.47)],.17)
        blade("belly",s*3.52,[(-.61,1.02),(.61,2.26),(2.54,3.57),
              (3.16,3.27),(2.04,1.47),(.43,.68)],.81)
        eye(4,s,2.04,-5.49,3.8)
        blush(s,2.59,-5.56,2.52,1.18)
        badge("gold",-5.81,sparkle(2.96*s,4.77,.37),.46)
        for j in range(3):
            blade("gold" if j==1 else "ice",4.19*s,sparkle(-.34+.72*j,4.26-.41*j,.34),.51)
        panel("light",-4.36,[(.31,5.57),(.61,6.18),(1.19,6.11),(.86,5.62)],.71,s)
        badge("white",-4.76,rect(.68*s,5.86,.33,.28,angle=s*.31))
        badge("shade",-5.86,rect(.67*s,3.14,.32,.15,angle=.22*s))
        badge("white",-5.83,rect(2.87*s,2.57,.12,.17,angle=-.32))
        for j in range(3):
            y = -1.28+1.4*j
            prism("belly",rect(2.27*s,y,.94,1.29,.28),6.36,.46,"xy")
            prism("ice",rect(2.27*s,y,.68,.87,.18),6.63,.18,"xy")
        blade("white",s*1.14,sparkle(.52,8.81,.46),.16)
        blade("ice",s*1.15,sparkle(.97,8.05,.26),.16)
        # A broken mask and a keel of hooked ice guard the blunt snout.
        night_eye(s,2.38,-6.22,4.34+.33*s,2.92 if s>0 else 1.73,1.51,.86*s,s<0)
        panel("ridge",-6.09,[(.33,5.09),(2.78,6.61),(5.47,7.42),(4.36,5.68),(1.18,4.66)],1.43,s)
        panel("teal",-6.84,[(.85,5.13),(3.27,6.52),(5.16,7.16),(3.74,6.29)],.2,s)
        panel("shell",-6.11,[(.09,3.42),(2.73,2.82),(4.91,3.67),
              (4.03,.41),(2.22,-.94),(.13,.36)],1.49,s)
        panel("glow",-6.91,[(.16,2.61),(2.61,1.73),(4.47,3.18),(2.96,.84)],.25,s)
        fang(s*3.38,-6.26,1.74,-1.31*s,-3.46,1.33,"ridge",1.43,-1.12)
        fang(s*3.43,-6.97,1.74,-1.34*s,-3.51,.4,"teal",.24,-.48)
        for j in range(3):
            panel("ridge",-6.47,[(.21,3.79-j*.64),(1.23,3.07-j*.64),
                  (.32,2.39-j*.64)],1.11,s)
        for i in range(3):
            y = -4.61+i*1.51
            blade("ridge",s*4.83,[(y,5.27),(y+.74,6.21),(y+2.41,6.91),
                  (y+1.51,4.67),(y+.43,3.01)],.81)
            blade("teal" if i==0 else "glow",s*5.27,[(y+.19,5.31),(y+1.97,6.46),
                  (y+.92,5.13),(y+.52,3.74)],.23)
        start_at = {k:len(v) for k,(v,f) in parts.items()}
        web("base",s,2.01,1.27,[(2.91,-3.12),(5.31,-2.72),(7.34,-1.11),
            (8.21,1.67),(7.56,2.17),(5.11,1.37),(3.19,-.16)])
        web("shade",s,2.62,.46,[(3.58,-2.97),(5.26,-2.87),(7.48,-1.21),
            (8.32,1.78),(6.44,.36)])
        web("light",s,2.89,.26,[(4.77,-2.76),(5.43,-2.56),(6.23,-.17),(5.41,-.68)])
        web("belly",s,1.46,.61,[(3.42,-2.77),(6.49,-1.32),(7.84,1.76),(5.11,1.07)])
        web("ichor",s,2.01,2.54,[(2.46,-3.82),(5.78,-3.67),(8.61,-1.17),
            (9.71,4.28),(6.89,2.82),(2.32,.81)])
        for j in range(3):
            x,y = 8.91-j*1.49,4.31-.51*j
            web("ridge",s,3.23,.68,[(3.57,-3.61),(x-.47,-2.41+j*.86),
                (x+.92,y),(x-1.27,y-1.36)])
            web("glow" if j%2 else "teal",s,3.61,.19,[(x-1.53,-1.92+j*.84),
                (x-.62,-1.61+j*.89),(x+.71,y-.49)])
        web("light",s,2.9,.28,[(6.87,-1.62),(7.59,-.89),(8.29,1.72),(7.34,.57)])
        web("teal",s,2.06,1.27,[(7.82,-1.58),(8.69,-1.14),(9.49,2.77),(8.39,.74)])
        for j in range(2):
            x,y = 5.46+j*1.41,-1.63+j*1.06
            prism("white",sparkle(x*s,y,.42),2.97,.71,"xy")
            web("ridge",s,3.66,.33,[(x-.51,y),(x+.21,y-.87),(x+1.17,y+.26),(x+.27,y+.31)])
        bank(start_at,3.31,-.68)
        start_at = {k:len(v) for k,(v,f) in parts.items()}
        web("base",s,5.16,1.02,[(0,7.13),(2.77,7.14),(5.73,8.23),(6.47,10.26),
            (4.32,9.61),(2.11,9.66),(0,8.62)])
        web("shade",s,5.68,.45,[(.13,7.21),(2.91,7.03),(5.79,8.26),(6.49,10.29),(4.46,8.89)])
        web("light",s,5.94,.24,[(1.06,7.48),(2.89,7.21),(5.86,8.49),(4.51,8.51)])
        web("ice",s,5.94,.31,[(4.71,8.11),(5.89,8.31),(6.53,10.38),(5.64,9.63)])
        web("shell",s,5.29,2.23,[(-.29,6.71),(3.28,6.41),(6.42,7.81),(7.91,12.44),
            (4.42,10.32),(2.21,11.46),(-.31,9.16)])
        web("ridge",s,6.43,.46,[(.13,6.97),(3.21,6.21),(6.46,7.67),(7.93,12.51),(5.32,9.34)])
        web("teal",s,6.71,.22,[(1.01,6.91),(3.19,6.53),(6.27,7.88),(7.48,11.46),(5.86,8.46)])
        web("belly",s,4.69,.37,[(.31,7.81),(3.64,7.76),(5.89,9.83),(2.14,9.11)])
        web("ridge",s,6.44,.47,[(.31,7.07),(4.31,8.69),(3.01,12.84),(2.11,10.33)])
        web("glow",s,6.71,.23,[(1.31,7.93),(3.64,8.97),(3.04,12.22),(2.93,9.66)])
        bank(start_at,0,.31-s*.34)
        # Sweep both lobes back to clear the silhouette of the ice cap.
        for key,first in start_at.items():
            verts = parts[key][0]
            for i in range(first,len(verts)):
                x,y,z = verts[i]
                verts[i] = (x,y+.39*abs(x),z)
        for j in range(3):
            y = .14+1.54*j
            x = 4.31-.31*j
            blade("shell",x*s,[(y-1.14,4.06),(y+.49,5.97),(y+2.61,6.79),
                  (y+.97,3.11),(y-.24,2.51)],1.18)
            blade("glow",s*(x+.61),[(y-.61,4.26),(y+1.97,6.27),
                  (y+.77,4.59),(y+.24,3.24)],.21)
        blade("teal",2.26*s,sparkle(.74,7.21,.81),.44)
        blade("void",2.49*s,rect(.74,7.21,.39,.39,angle=.78),.17)
    for j in range(2):
        y,z,w = 5.24+j*1.15,3.81+j*.68,3.91-j*.71
        prism("light",rect(0,z,w,w*.81,.63),y,.59,shift=(0,-.41))
        prism("ridge",rect(0,z,w+1.01,w*.81+1.01,.81),y,.98,shift=(0,-.54))
        prism("teal",rect(0,z,w+1.13,w*.81+1.13,.81),y,.26,shift=(0,-.16))


def willow(row):
    candy(row,ice="DFFFF4",glow="FF33AA")
    # The first bend ducks under the chin. The second lifts the lantern above the head.
    path = [(-1,0,3.47,5.61),(1,-1.24,2.59,5.02),(3,-1.43,1.69,4.27),
            (5,.34,1.52,3.91),(7,3.71,1.94,3.56),(9,5.41,3.24,3.27),
            (11,5.26,5.11,2.91),(13,3.39,6.26,2.61),(15,.81,6.47,2.16),
            (17,-.41,7.24,1.83),(19,.57,8.91,1.64),(21,2.43,9.63,1.39)]
    spine(path)
    for i in range(1,len(path)-1):
        y,x,z,w = path[i]
        _,a,b,_ = path[i-1]
        _,c,d,_ = path[i+1]
        # Split cuffs follow the local tangent, with a drifting ribbon off each knot.
        if i%2:
            for role,depth,f in [("light",.62,1.13),("ice",.24,1.16),
                                 ("ridge",.88,1.62),("glow",.27,1.65)]:
                r = w*f
                prism(role,rect(x,z,r,r*.91,.21*r),y,depth,shift=((a-c)*depth/4,(b-d)*depth/4))
            s = 1 if i in (5,9) else -1
            u = x+s*.41*w
            for role,h,t,scale in [("shade",.71,0,1),("light",.37,.41,.96),("gold",.28,.67,.91),
                                   ("shell",2.47,.14,1.08),("teal",.31,1.4,1.11)]:
                outline = [(-.51,-.31),(1.31,.29),(2.47,1.85),(4.61,2.16),(3.27,2.84),
                           (1.79,2.61),(.71,1.43),(-.31,.91)]
                if role=="shell":
                    outline = [(-.76,-.67),(1.63,.01),(2.54,1.36),(5.56,1.87),
                               (3.19,3.21),(1.39,2.79),(.31,1.48),(-.77,1.21)]
                first = len(parts[group(role)][0])
                prism(role,[(u+s*p*scale,y+q*scale+.11*t) for p,q in outline],z+t,h,"xy")
                verts = parts[group(role)][0]
                for j in range(first,len(verts)):
                    a,b,c = verts[j]
                    distance = max(0,s*(a-u)-2)
                    if role=="shell":
                        c = z+(c-z)*(1-.19*max(0,distance-2.54))
                    verts[j] = (a,b,c+distance*.54)
            fang(u+s*2.66,y+2.39,z+1.17,s*3.97,2.83,1.54,"ridge",1.39,.36)
            fang(u+s*3.14,y+1.83,z+1.46,s*3.31,2.41,.46,"glow",.37,.87)
        else:
            prism("ridge",rect(x,z,w*1.42,w*1.37,.27*w),y,1.52)
            for s in SIDES:
                prism("belly",rect(x+s*w*.26,y,w*.34,1.12,0,.33*s),z+w*.44,.32,"xy")
                if i in (4,6,8):
                    blade("light",x+s*w*.43,rect(y,z,.24*w,.24*w,angle=.78),w*.21)
                    blade("teal",x+s*w*.69,rect(y,z,.32*w,.32*w,angle=.78),.29)
                fang(x+s*w*.29,y,z+w*.4,s*1.51,2.31-.09*i,1.31,"ridge",1.63,1.63)
                fang(x+s*w*.34,y-.56,z+w*.49,s*1.38,2.11-.09*i,.46,"teal",.61,2.09)
    prism("shell",rect(2.38,9.63,2.89,2.61,.56),20.79,1.43)
    loft([("shade",1.28,-.46,3.26,4.81,4.42,1.26),("base",-.61,0,3.84,7.66,6.13,1.32),
          ("base",-3.24,0,3.94,8.31,6.38,1.39),("base",-4.61,0,3.74,7.56,5.69,1.23),
          ("base",-5.14,0,3.61,6.79,4.71,.91)])
    loft([("belly",.46,-.37,1.73,5.68,2.31,.67),("belly",-3.69,0,1.76,7.68,2.74,.86),
          ("belly",-5.34,0,2.17,6.21,2.19,.61),("belly",-5.59,0,2.37,4.83,1.47,.47)])
    loft([("ichor",1.97,-.71,3.47,7.26,6.47,1.29),("shell",-.41,0,3.84,9.74,8.13,1.61),
          ("shell",-3.64,0,3.81,10.27,8.54,1.79),("shell",-5.91,0,3.68,9.29,7.49,1.42)])
    for s in SIDES:
        eye(1,s,1.86,-5.17,4.26)
        blush(s,2.49,-5.46,2.89,1.26)
        badge("gold",-5.6,sparkle(2.63*s,4.97,.32),.21)
        badge("shade",-5.68,rect(s*.49,2.77,.18,.16,angle=-.43*s))
        panel("light",-4.98,[(.41,5.27),(1.13,6.46),(2.77,6.71),(1.72,5.82)],.69,s)
        # Swept ear fins taper into curling mist streamers.
        for j in (0,2):
            x,y,z = 3.29+.26*j,-3.49+1.21*j,4.81-.77*j
            def plume(role,depth,width,scale,lift):
                panel(role,y+depth,[(x+u*scale,z+v*scale+lift) for u,v in
                      [(-.72,-.51),(.71,-.96),(2.13,-.11),(2.42,1.27),(3.37,2.13),
                       (1.83,1.93),(.44,.78),(-.46,.81)]],width,s)
            plume("shade",0,.92,1,0)
            plume("base",-.39,.44,.86,.13)
            plume("light",-.62,.23,.61,.13)
            badge("gold",y-.81,sparkle(s*(x+.66),z+.38,.39))
            panel("ichor",y,[(x+u,z+v) for u,v in [(-1,-1.26),(.91,-1.53),(2.71,-.24),
                  (4.68,3.06),(1.49,2.41),(-.91,1.36)]],2.11,s)
            plume("ridge",-.89,.51,1.44,.21)
            fang(s*(x+.41),y-1.16,z+.21,3.74*s,2.63,1.16,"shell",.87,.1)
            fang(s*(x+.57),y-1.61,z+.21,3.61*s,2.51,.43,"glow",.23,.27)
        for j in range(3):
            # The scarf conceals the mouth and trails around the neck.
            y,z = -5.53+.27*j,1.81-.46*j
            panel(("shade","light","gold")[j],y,[(0,z+.16),(1.04,z-.27),(3.29,z+.51),
                  (4.69,z+1.49),(4.21,z+.21),(2.16,z-.77),(0,z-.57)],.64,s)
        panel("shell",-5.23,[(-.31,2.51),(3.16,3.47),(5.62,4.11),(4.63,.17),
              (1.86,-.81),(-.41,-.47)],2.01,s)
        night_eye(s,3.65,-6.46,5.86+.23*s,2.43 if s>0 else 1.41,1.39,.93*s,s<0)
        panel("ridge",-5.93,[(1.41,6.52),(4.24,7.76),(6.17,9.51),(5.61,6.93),(3.71,6.16)],1.12,s)
    # A single serrated whorl winds into a blind pit, following a shrinking radius.
    prism("ichor",rect(0,2.84,7.67,7.57,2.16,.24),-6.07,1.49)
    prism("void",rect(0,2.84,7.11,7.12,2.21,.24),-6.86,.29)
    def coil(i,offset):
        t = 2*pi*i/13+.39
        r = 4.21-.143*i+offset
        return r*cos(t),2.84+r*sin(t)
    y = -7.38
    for role,first,last,depth,width,h in [("ridge",0,25,y,.91,.38),
                                          ("teal",0,13,y-.47,.16,.103),
                                          ("glow",13,25,y-.47,.16,.103)]:
        steps = list(range(first,last+1))
        if role=="teal":
            steps[0] += .06
        if role=="glow":
            steps[-1] -= .06
        panel(role,depth,[coil(i,h) for i in steps]+[coil(i,-h) for i in reversed(steps)],width)
    for i in range(25):
        x,z = coil(i+.46,-.19)
        t = 2*pi*(i+.46)/13+.39
        length = (1.53 if i%3==0 else 1.07)*(1-.016*i)
        fang(x,y,z,-length*cos(t-.47),-length*sin(t-.47),.91-.026*i,
             "tooth" if i%3 else "enamel",.48)
    badge("glow",-7.18,sparkle(0,2.84,.38),.29)
    # Matching will-o'-the-wisps on the forehead and tail, each with a floating ember.
    for x,y,z,r in [(0,-3.56,6.19,.75),(2.39,20.74,9.19,1.23)]:
        def flame(role,dy,scale,depth,shift):
            panel(role,y+dy*r,[(x+r*u*scale,z+r*(v*scale+shift)) for u,v in
                  [(-.89,.21),(-1.41,1.31),(-1.13,2.38),(-.34,2.01),(.64,3.83),
                   (.39,5.03),(1.53,3.81),(1.11,2.51),(1.72,1.81),(1.32,.53),(.44,-.19)]],r*depth)
        flame("shade",0,1,1.46,0)
        flame("gold",-.69,.83,.54,.17)
        flame("ice",-.96,.51,.21,.24)
        badge("light",y-1.16*r,sparkle(x,z+1.31*r,.57*r),.35*r)
        panel("shell",y,[(x+r*u,z+r*v) for u,v in [(-1.52,-.68),(-2.36,1.14),
              (-1.98,4.36),(-.57,3.64),(.24,6.46),(2.31,4.71),(2.57,.76),(1,-.71)]],r*2.91)
        flame("glow",-1.36,1.21,.56,-.36)
        flame("void",-1.68,.91,.31,-.14)
        night_eye(1,x,y-1.81*r,z+1.89*r,1.47*r,1.81*r,-.43)
        for s in SIDES:
            panel("light",y,[(x+r*(u*s),z+r*v) for u,v in
                  [(1.41,2.39),(1.94,2.83),(1.81,3.57),(1.39,3.06)]],.51*r)
            fang(x+s*1.53*r,y,z+.91*r,s*1.74*r,4.91*r,1.92*r,"ridge",1.82*r,.61*r)
            fang(x+s*1.91*r,y-.71*r,z+1.64*r,s*1.28*r,3.95*r,.46*r,"teal",.54*r,1.11*r)


def manta(row):
    candy(row,ice="FFFFD5",violet="AF89FF")
    # A broad forehead narrows to a low diamond keel between the wings.
    loft([("shade",6.93,0,2.71,1.46,1.21,.36),("base",4.52,0,2.84,4.57,2.37,.68),
          ("base",1.48,0,3.19,8.66,3.71,1.02),("base",-1.61,0,3.31,9.71,4.89,1.23),
          ("base",-3.83,0,3.17,8.88,4.72,1.21),("base",-4.54,0,3.01,7.91,4.06,.89)])
    loft([("belly",5.17,0,2.32,2.93,1.17,.39),("belly",1.51,0,1.79,7.89,2.09,.81),
          ("belly",-3.31,0,1.46,9.06,2.13,.76),("belly",-4.72,0,1.97,7.48,1.69,.62)])
    loft([("ichor",7.53,0,2.83,2.69,2.67,.67),("shell",4.69,0,3.06,6.41,4.14,1.01),
          ("shell",1.44,0,3.11,10.62,5.72,1.49),("shell",-2.19,0,3.37,11.43,6.42,1.43),
          ("shell",-5.39,0,3.08,9.54,5.91,1.27)])
    # The lunar diadem cups a four-point star.
    def crescent(role,y,z,r,d):
        panel(role,y,[(u*r,z+v*r) for u,v in [(-1,.92),(-1.13,-.19),(-.71,-.84),
              (0,-1.09),(.71,-.84),(1.13,-.19),(1,.92),(.63,.01),(0,-.37),(-.63,.01)]],d)
    crescent("light",-3.79,5.76,1.59,1.34)
    crescent("gold",-4.46,5.76,1.43,.33)
    badge("white",-4.71,sparkle(0,6.06,.61),.94)
    crescent("ichor",-3.74,6.34,2.61,2.49)
    crescent("ridge",-4.89,6.34,2.67,.68)
    crescent("teal",-5.27,6.34,2.46,.21)
    prism("shell",rect(0,6.47,3.82,3.96,1.09),-4.04,2.01)
    prism("void",rect(0,6.62,3.23,3.27,.91),-5.09,.44)
    badge("glow",-5.43,sparkle(0,6.61,1.27),.21)
    badge("void",-5.51,rect(0,6.61,.52,.53,angle=.79))
    for s in SIDES:
        eye(2,s,2.07,-4.59,3.54)
        blush(s,2.42,-4.79,2.31,1.34)
        panel("shade",-4.53,[(.82,4.33),(1.68,4.96),(3.94,5.02),(3.24,4.61),(1.69,4.48)],.59,s)
        badge("gold",-4.99,sparkle(s*3.12,4.58,.32),.31)
        # Paired rolled feeding horns, with a stripe running around the lip.
        loft([("shade",-3.74,s*3.86,2.14,1.98,2.41,.49),
              ("base",-5.31,s*4.44,1.82,1.86,1.99,.47),
              ("base",-6.71,s*4.62,2.21,1.58,1.67,.41),
              ("light",-7.19,s*4.31,2.74,1.51,1.49,.41)])
        badge("belly",-7.28,rect(s*4.31,2.74,1.26,1.24,.36))
        badge("shade",-7.36,rect(s*4.31,2.74,.81,.78,.23))
        badge("gold",-7.41,rect(s*4.32,2.59,.52,.14))
        loft([("shell",-3.31,s*3.78,2.29,3.31,3.71,.74),
              ("ichor",-5.49,s*4.47,1.91,2.94,3.51,.74),
              ("ridge",-7.64,s*4.54,2.54,2.62,3.06,.61),
              ("shell",-8.71,s*3.69,4.06,1.74,2.42,.43),
              ("shell",-9.54,s*2.13,5.06,.41,.57,.11)])
        fang(s*4.91,-7.73,2.21,-s*2.69,2.76,.73,"teal",.85,-1.81)
        fang(s*4.96,-6.11,2.33,s*1.81,3.21,1.39,"ridge",1.44,-1.18)
        panel("glow",-8.32,[(2.21,5.34),(3.11,3.94),(4.58,3.03),
              (5.29,3.21),(3.76,4.37)],.42,s,(s*2.02,-1.64))
        panel("teal",-8.47,[(2.11,5.29),(3.42,3.91),(4.87,3.56),(3.64,4.36)],.23,s,(-.39*s,.33))
        panel("ridge",-5.46,[(.11,4.19),(1.76,4.83),(4.69,5.77),
              (4.37,4.61),(2.51,4.41),(.74,3.67)],.69,s)
        panel("glow",-5.87,[(.34,4.18),(3.76,5.33),(2.36,4.54)],.21,s)
        night_eye(s,1.68,-5.42,3.47+s*.34,2.37 if s<0 else 1.59,1.47,.69*s,s>0)
        for j in range(3):
            y = -2.67+j*1.41
            web("shade",s,1.03+.17*j,.44,[(1.08,y),(3.91,y+.21),(3.63,y+.71),(1.37,y+.34)])
        for j in range(3):
            y,z,w = -1.37+1.73*j,5.69-.48*j,2.19-.51*j
            web("shade",s,z,.39,[(-.19,y-.91),(w,y-.46),(w*.73,y+.49),(0,y+1.31)])
            web("belly",s,z+.23,.24,[(-.16,y-.51),(w*.83,y-.21),(0,y+.76)])
            web("ridge",s,z+.51,1.21,[(-.36,y-1.36),(w+.71,y-.76),(w+.51,y+.91),(-.16,y+1.96)])
            web("teal",s,z+1.14,.21,[(0,y-.51),(w,y-.49),(0,y+.89)])
        # Wing roots, scalloped trailing veil and a swept leading spar.
        start_at = {k:len(v) for k,(v,f) in parts.items()}
        web("belly",s,2.67,.91,[(2.64,-3.71),(6.09,-3.38),(10.84,-.61),(13.52,2.46),
            (9.67,2.27),(6.58,3.39),(2.31,4.72)])
        web("shade",s,3.21,.91,[(2.23,-3.91),(6.44,-3.34),(11.57,-.57),
            (13.79,2.68),(10.26,2.23),(6.41,3.97),(2.34,4.91)])
        web("base",s,3.69,.49,[(3.51,-3.86),(6.58,-3.34),(11.79,-.61),(13.82,2.73),
            (10.13,1.52),(7.61,1.61),(3.29,3.71)])
        web("belly",s,3.92,.34,[(3.69,-3.91),(6.58,-3.49),(11.91,-.68),(13.46,1.89),
            (11.39,.18),(6.31,-2.89)])
        for j in range(3):
            x,y = 4.19+2.11*j,5.79-1.07*j
            web("shade",s,2.76,.96,[(x-.94,.36),(x+3.34,.73),(x+1.81,y-.64),
                (x+.71,y+.31),(x+.44,y-.96),(x-.56,y-.38)])
            web("violet",s,3.26,.31,[(x-.68,2.41-j*.51),(x+2.67,1.41-j*.31),
                (x+1.69,y-1.03),(x+.76,y-.24)])
            web("belly",s,3.41,.23,[(x+.21,2.69-j*.53),(x+2.19,2.07-j*.49),(x+.94,y-.86)])
        # The moon waxes from a slim crescent at the shoulder to full at the tip.
        for j in range(3):
            x,y,r = 5.42+j*2.47,.37-.77*(j==1),1.06-.13*j
            prism("light",rect(s*x,y,r*2,r*2,.56*r),4.01,.34,"xy")
            prism("gold",rect(s*x,y,r*1.76,r*1.76,.5*r),4.21,.23,"xy")
            if j<2:
                web("base",s,4.34,.21,[(x+r*u+j*.46,y+r*v) for u,v in
                    [(-.44,-.33),(.11,-.91),(.81,-.81),(1.09,.21),(.59,.94),(.04,.87),(-.44,.31)]])
            prism("white",sparkle(s*(x-1.14),y+1.07,.33),4.01,.39,"xy")
        web("ichor",s,3.24,3.13,[(1.79,-4.31),(6.91,-4.23),(12.71,-1.13),(15.71,3.61),
            (11.81,4.51),(8.23,5.51),(4.09,7.41),(1.61,5.74)])
        # Each wing opens along its dorsal seam. Teeth lie across the membrane.
        web("void",s,4.86,.32,[(3.81,-1.51),(7.57,-2.71),(12.28,-.29),(14.34,2.73),
            (10.64,2.09),(6.51,3.68),(4.12,2.51)])
        web("ridge",s,4.86,.91,[(3.02,-4.38),(6.77,-4.51),(12.79,-1.39),(15.71,3.71),
            (11.67,-.09),(7.31,-2.17),(3.91,-.79)])
        web("teal",s,5.34,.26,[(4.18,-3.84),(6.81,-4.07),(12.69,-1.01),(14.61,2.16),
            (12.14,-.61),(6.97,-3.43)])
        for j in range(8):
            x = 5.71+j*.94
            for upper in (False,True):
                y = 2.96-.24*(x-6) if upper else -2.26+.46*abs(x-7.26)
                first = len(parts["_TrueForm_Teeth"][0])
                fang(s*(x+.33*upper),-5.19,y,s*(.46 if upper else -.36),
                     (-1 if upper else 1)*(1.13+.81*((j+upper)%3==0)),.81,
                     "enamel" if upper else "tooth",.61)
                verts = parts["_TrueForm_Teeth"][0]
                for i in range(first,len(verts)):
                    u,v,w = verts[i]
                    verts[i] = (u,w,-v)
        # Luminous nodes and narrow connecting bars trace a crooked star chart.
        stars = [(3.44,2.26),(5.26,4.14),(7.69,3.11),(9.61,3.67),(11.37,2.39),(14.16,3.51)]
        for j,(x,y) in enumerate(stars):
            if j:
                u,v = stars[j-1]
                web("ridge",s,4.91,.89,[(u-.49,v-.87),(x+.36,y-.71),(x+.71,y+1.46),(u-.11,v+1.11)])
                web("glow",s,5.41,.21,[(u,v-.14),(x,y-.14),(x,y+.14),(u,v+.14)])
            prism("teal" if j%2 else "glow",sparkle(s*x,y,.62+.29*(j%2)),5.49,.38,"xy")
            prism("void",rect(s*x,y,.42,.42,angle=.78),5.74,.19,"xy")
        for j in range(3):
            x,y = 4.71+j*2.83,8.51-j*1.44
            web("shell",s,3.36,2.41,[(x-1.42,2.46),(x+3.54,1.71),(x+.43,y),(x-.14,y-2.16)])
            web("glow",s,4.61,.34,[(x+.61,3.59),(x+1.74,3.14),(x+.47,y-.69)])
        # A second constellation crosses the leading edge, visible from below.
        nodes = [(5.31,-4.54,2.94),(6.87,-4.42,4.06),(9.18,-3.21,3.12),(11.64,-1.97,4.17)]
        for j,(x,y,z) in enumerate(nodes):
            if j:
                a,b,c = nodes[j-1]
                first = len(parts["_TrueForm"][0])
                panel("glow",b-.27,[(a,c-.13),(x,z-.13),(x,z+.13),(a,c+.13)],.23,s)
                verts = parts["_TrueForm"][0]
                for i in range(first,len(verts)):
                    u,v,h = verts[i]
                    verts[i] = (u,v+(y-b)*(s*u-a)/(x-a),h)
            panel("ridge",y,rect(x,z,1.43,1.38,.37),.81,s)
            badge("teal" if j%2 else "glow",y-.51,sparkle(s*x,z,.69),.29)
        bank(start_at,4,.33)
        panel("shade",2.09,[(11.41,5.51),(13.07,6.86),(14.81,9.67),
              (14.39,6.17),(13.57,5.21)],1.36,s,(-.74*s,.16))
        panel("gold",1.38,[(12.66,6.37),(14.44,9.31),(13.81,6.37),(13.09,5.83)],.39,s)
        panel("shell",2.11,[(10.81,5.11),(13.21,8.73),(16.97,12.39),
              (15.61,7.18),(16.84,5.22),(12.68,4.34)],2.91,s)
        panel("teal",.61,[(12.98,7.61),(16.61,11.89),(14.84,7.93),(15.86,5.86)],.29,s)
    # Forked sting on a whipping, jointed tail.
    loft([("shade",16,2.91,6.36,.71,.74,.16),("shade",13,2.21,4.61,.93,.94,.21),
          ("base",10,.31,3.47,1.11,1.08,.21),("base",6.11,0,2.73,1.72,1.31,.27)])
    loft([("ridge",16.73,3.09,6.58,1.71,1.87,.37),("shell",13,2.21,4.61,1.96,2.11,.47),
          ("shell",10,.31,3.47,2.31,2.29,.47),("shell",5.81,0,2.73,2.72,2.61,.48)])
    for s in SIDES:
        prism("light",[(2.91+s*u,y) for u,y in [(-.21,15.37),(1.67,14.01),(1.24,16.71),
              (0,18.51)]],6.42,.64,"xy")
        prism("ridge",[(2.91+s*u,y) for u,y in [(-.51,14.71),(2.71,12.91),(1.79,17.11),
              (-.19,20.61)]],6.46,1.69,"xy")
        fang(2.91+s*.68,15.91,6.66,s*2.49,2.56,1.01,"ridge",1.31,3.56)
        fang(2.91+s*.71,15.37,6.86,s*2.38,2.35,.42,"teal",.41,4.01)
    for x,y,z in [(.17,8.57,3.24),(1.04,11.14,3.91),(2.41,13.47,4.89)]:
        prism("light",rect(x,z,1.51,1.46,.32),y,.61,shift=(-.27,-.26))
        prism("ridge",rect(x,z,2.61,2.39,.49),y,1.13,shift=(-.48,-.51))
        prism("teal",rect(x,z,2.72,2.51,.51),y,.36,shift=(-.16,-.18))
    prism("gold",sparkle(2.91,16,.88),6.81,.21,"xy")
    prism("glow",sparkle(2.91,16.16,1.56),7.33,.41,"xy")


def wyrm(row):
    candy(row,ice="ABFFF7",blue="4AD4FF",violet="D69BFF",glow="9D4EDD")
    # An arched spine carries a curtain of overlapping aurora vanes.
    n = row.get("segments",12)
    bend = row.get("bend",.19)
    path = []
    for i in range(n+1):
        t = i/n
        x = 19*bend*sin(2*pi*t-.61)
        z = 4.31-2.87*sin(3*pi*t+.41)+2.76*t
        path.append((21*t-.91,x,z,5.13-3.68*t))
    spine(path)
    for i,(y,x,z,w) in enumerate(path[1:-1],1):
        t = i/n
        h = z+w*.36
        rise = 2.14+2.17*sin(t*pi)**2+.41*(i%2)
        def vane(role,depth,outline):
            blade(role,x,[(y+u,h+v*rise) for u,v in outline],depth+.04*(i%2))
        vane("shade",1.09,[(-.81,-.19),(-.31,.63),(1.81,1),(1.09,.34),(1.27,-.19)])
        vane("light",1.21,[(-.63,.16),(-.38,.69),(1.91,1.01),(.71,.41)])
        vane("ice" if i%2 else "blue",1.31,[(-.31,.62),(-.37,.73),(1.97,1.06),(1.21,.77)])
        vane("shell",1.91,[(-1.31,-.34),(-.71,.91),(3.41,1.67),(1.81,.54),(1.89,-.23)])
        vane("ridge",2.09,[(-.83,.19),(-.79,.94),(3.51,1.72),(.61,.44)])
        vane("teal" if i%2 else "glow",2.21,[(-.83,.69),(-.86,.97),(3.11,1.57),(.41,.77)])
        if i%2:
            for s in SIDES:
                # Each flank scale is a bent kite tucked under the one ahead.
                for role,f,d,p,height in [("shade",.38,.46,1,.36),("belly",.56,.22,.68,.24),
                                          ("ridge",.47,.91,1.41,.56),("glow",.89,.14,.78,.37)]:
                    r = w*height
                    blade(role,x+s*w*f,[(y-.71*p,z),(y,z+r),(y+1.31*p,z+.26*r),
                          (y+.61*p,z-.71*r)],d*w)
    # The terminal vane forks into two streamers and a tall central pennant.
    y,x,z,w = path[-1]
    prism("shell",rect(x,z,4.47,3.61,.81),y,2.81)
    for s in (-1,0,1):
        h = 4.96 if not s else 2.89
        def streamer(role,depth,width,k):
            panel(role,y+depth,[(x+s*(u+v*1.41)*k+a*k,z+h*v*k) for a,u,v in
                  [(-.69,.11,-.14),(-.91,.81,.42),(-.46,1.01,.81),(.09,.96,1.16),
                   (.74,.91,.61),(.67,1.01,.21),(.56,.19,-.11)]],width)
        streamer("shade",0,1.31+.07*s,1)
        streamer("light" if s else "violet",-.69,.41+.07*s,.83)
        panel("shell",y,[(x+u+s*v*2.31,z+v*h) for u,v in
              [(-1.31,-.21),(-1.62,.59),(-1.07,1.17),(.23,1.64),
               (1.31,.91),(1.64,.41),(1.34,-.21)]],2.55+.06*s)
        fang(x+.52*s,y-1.33,z+.24,3.09*s,h*1.39,1.04,"teal" if s else "glow",.39,-.02)
    loft([("shade",1.86,-1.19,3.86,5.81,4.76,1.14),("base",-.74,0,4.09,8.41,6.84,1.51),
          ("base",-3.38,0,4.31,8.56,6.67,1.49),("base",-4.81,0,4.02,7.49,5.69,1.13)])
    loft([("belly",.71,-.63,2.17,6.06,2.94,.91),("belly",-3.31,0,1.84,7.91,2.56,.81),
          ("belly",-4.96,0,2.14,6.94,2.67,.91)])
    loft([("light",-4.67,0,2.69,4.04,1.81,.56),("belly",-5.96,0,2.47,3.69,1.96,.59),
          ("belly",-6.39,0,2.46,3.13,1.54,.44)])
    badge("ink",-6.47,[(-1.23,2.51),(-.69,2.32),(0,2.46),(.69,2.32),(1.23,2.51),
          (.91,2.14),(.57,2.08),(0,2.23),(-.57,2.08),(-.91,2.14)])
    loft([("ichor",2.36,-1.26,3.83,7.49,6.41,1.46),("shell",-.91,0,4.01,10.41,8.46,1.79),
          ("shell",-3.84,0,4.16,10.01,8.21,1.68),("ichor",-5.66,0,3.93,8.97,7.61,1.64)])
    loft([("ridge",-4.96,0,2.16,6.51,4.09,1.16),("shell",-6.91,0,2.16,4.86,3.34,.84),
          ("ichor",-7.54,0,2.09,3.61,2.27,.71)])
    eye(4,1,0,-4.73,6.47)
    night_eye(1,0,-5.82,6.51,2.13,2.47,-.26)
    for s in SIDES:
        eye(3,s,2.14,-4.89,4.38)
        blush(s,2.78,-5.07,2.87,1.24)
        badge("shade",-6.49,rect(s*.74,2.86,.37,.21,angle=-.34*s))
        badge("gold",-5.26,sparkle(s*2.96,5.33,.32),.24)
        # Bifurcated whiskers emerge below the rosy pads.
        for j in range(2):
            def whisker(role,y,width,scale):
                panel(role,y,[(1.31+u*scale,1.88+v*scale-.63*j) for u,v in
                      [(-.16,.29),(1.18,.09),(2.38,-.84),(3.74,-1.06-.69*j),
                       (4.78,-.41-1.29*j),(4.07,-1.61-.91*j),(2.39,-1.38),
                       (.91,-.31),(-.14,-.24)]],width,s)
            whisker("light" if j else "shade",-5.37+.31*j,.51,1-.19*j)
            whisker("gold" if j else "blue",-5.62+.31*j,.19,.96-.19*j)
        panel("ridge",-5.23,[(1.06,2.71),(2.91,2.51),(4.91,1.34),(7.04,2.17),
              (6.06,-.17),(4.54,-1.91),(2.11,.64)],1.52,s)
        panel("glow",-6.03,[(2.17,2.27),(4.64,1.11),(6.67,1.86),
              (5.01,.21),(4.51,-1.27)],.27,s)
        # Swept horns have two distinct steps in the outer edge.
        panel("shade",-2.46,[(1.31,6.13),(2.82,8.36),(3.06,10.71),(3.98,9.41),
              (4.93,10.13),(4.49,7.84),(3.01,6.19)],1.71,s,(-.61*s,-.51))
        panel("light",-3.29,[(1.61,6.26),(2.57,8.21),(2.91,10.44),(3.56,9.38),
              (3.26,7.41),(2.56,6.51)],.64,s)
        panel("ice",-3.56,[(2.64,8.87),(2.81,10.54),(3.64,9.24),(3.44,8.41)],.32,s)
        panel("ichor",-2.57,[(.43,5.53),(1.96,8.59),(2.51,12.91),(4.29,10.57),
              (6.71,12.49),(5.41,7.64),(3.21,5.09)],3.06,s)
        panel("ridge",-4.01,[(.91,6.61),(2.21,8.81),(2.47,13.51),
              (3.86,10.06),(3.04,7.81)],.84,s)
        panel("teal",-4.49,[(1.47,7.27),(2.39,9.53),(2.56,12.61),(3.31,9.76)],.21,s)
        night_eye(s,2.57,-5.71,4.69+.39*s,2.67 if s<0 else 1.64,1.37,.87*s,s>0)
        panel("ridge",-5.74,[(.96,5.36),(2.56,6.46),(5.96,7.56),(4.33,5.51),(2.41,5.49)],.94,s)
        panel("glow",-6.29,[(1.36,5.49),(3.21,6.39),(5.41,7.16),(3.64,6.11)],.21,s)
        panel("ridge",-6.26,[(.74,3.71),(4.13,3.93),(3.21,1.09),(1.73,-1.91),
              (1.87,1.37)],1.13,s)
        fang(3.14*s,-6.74,3.57,-1.43*s,-5.61,.76,"teal",.42,-.04)
        badge("void",-7.59,rect(s*.79,2.49,.86,.46,.16,-s*.36))
        panel("void",-7.64,[(0,2.11),(1.86,1.68),(1.39,1.16),(0,1.57)],.26,s)
        panel("glow",-7.82,[(0,1.96),(1.64,1.56),(1.39,1.37),(0,1.74)],.16,s)
        # Radial gills spread into four feeding bays between the bony frill rays.
        def fan(role,y,d,polar):
            panel(role,y,[(2.41+r*cos(t),4.21+r*sin(t)) for r,t in polar],d,s)
        for j in range(4):
            a = -.99+j*.51
            b = a+.51
            r = (5.26,6.47,6.87,5.83)[j]
            fan("shade",-1.81,1.46,[(.61,a),(r*.79,a-.09),(r,a+.21),
                (r*.76,b+.07),(.51,b)])
            fan("base",-2.54,.61,[(.71,a),(r*.66,a),(r*.93,a+.21),(r*.69,b),(.71,b)])
            fan("light",-2.91,.24,[(1.31,a+.21),(.71*r,a+.09),(.91*r,a+.21),(.61*r,b-.06)])
            fan("violet",-3.06,.17,[(.51*r,a+.23),(.8*r,a+.17),(.71*r,a+.31)])
            R = r+2.33
            fan("shell",-1.84,3.14,[(.11,a-.11),(R*.81,a-.14),(R,a+.17),
                (R*.79,b+.16),(.09,b+.13)])
            fan("void",-3.46,.41,[(1.71,a),(R*.78,a),(R*.94,a+.19),
                (R*.76,b),(1.76,b)])
            for k in range(4):
                for lower in (False,True):
                    t = a+.04 if lower else b-.04
                    q = 2.34+k*(R*.78-2.54)/3+.37*lower
                    length = q*(.31 if (k+lower)%2 else .19)
                    angle = t+(1 if lower else -1)*1.97
                    fang(s*(2.41+q*cos(t)),-3.96,4.21+q*sin(t),s*length*cos(angle),
                         length*sin(angle),.79,"tooth" if lower else "enamel",.54)
        for j in range(5):
            t = -.99+j*.51
            r = (7.91,9.21,10.71,10.06,8.81)[j]
            fan("ridge",-3.71,1.19,[(1.46,t-.21),(r*.73,t-.07),(r,t+.09),
                (r*.67,t+.09),(1.41,t+.24)])
            fan("teal" if j%2==0 else "glow",-4.34,.23,[(2.37,t),(r*.71,t-.03),
                (r*.94,t+.08),(r*.69,t+.04)])


def eclipse(row):
    candy(row,ice="FFF1CD",violet="C5A6FF",glow="FF33AA")
    # A rising S with gold collars and a trail of little sunset sails.
    n = row.get("segments",12)
    bend = row.get("bend",-.21)
    path = []
    for i in range(n+1):
        t = i/n
        path.append((18*t-.5,25*bend*sin(2*pi*t)-18*bend*t**5,4.6-3.06*sin(3.24*pi*t)+3.3*t+2.51*t**4,5.3-3.84*t))
    spine(path)
    for i,(y,x,z,w) in enumerate(path[1:-1],1):
        h = z+w*.35
        r = 1.41+.51*(i%3)
        def sail(role,d,outline):
            blade(role,x,[(y+u,h+r*v) for u,v in outline],d)
        sail("shade",1,[(-.73,-.25),(-.5,.63),(.51,1),(1.7,1.09),(.77,.47),(.72,-.22)])
        sail("light",1.12,[(-.63,.41),(-.48,.71),(.57,1.05),(1.78,1.15),(.71,.78)])
        sail("shell",1.64,[(-1,-.41),(-.91,.91),(.27,1.35),(3,1.57),(1.35,.47),(1.22,-.41)])
        sail("glow" if i%2 else "teal",1.75,[(-.66,.51),(-.56,.93),(2.78,1.51),(.33,.84)])
        if i%2:
            prism("shade",rect(x,z,w*1.14,w*1.04,w*.24),y,.64)
            prism("light",rect(x,z,w*1.18,w*1.08,w*.25),y,.32)
            prism("ridge",rect(x,z,w*1.51,w*1.43,w*.31),y,1.16)
            for s in SIDES:
                fang(x+s*w*.52,y-.46,z,s*w*.51,.66,.86,"ichor",1.1,1.81)
                fang(x+s*w*.66,y-.43,z,s*w*.41,.64,.32,"teal",.36,1.74)
        else:
            for s in SIDES:
                for role,f,d,k in [("shade",.42,.42,1),("belly",.63,.12,.72),
                                   ("shell",.49,.84,1.57),("glow",.86,.13,.83)]:
                    blade(role,x+s*w*f,[(y+u*k,z+v*w*k) for u,v in
                          [(-.84,.13),(-.11,.29),(1.28,.11),(.31,-.27),(-.59,-.16)]],d*w)
    # The tail curls around a suspended sun bead.
    y,x,z,w = path[-1]
    def hook(role,d,depth,points):
        panel(role,y+d,[(x+u*row.get("span",.54)/.54,z+v) for u,v in points],depth)
    hook("shade",0,1.62,[(-.71,-.63),(-2.33,.61),(-2.87,2.84),(-1.71,4.83),
         (.86,5.67),(-.51,4.09),(-.87,2.54),(.16,1.31),(1.66,1.18),(2.97,2.51),
         (2.41,.42),(.72,-.61)])
    hook("light",-.81,.41,[(-.39,-.29),(-2.14,.84),(-2.57,2.79),(-1.54,4.69),
         (.86,5.67),(-.97,3.87),(-1.41,2.47),(-.17,.81),(1.71,.86),(2.97,2.51),(1.86,.24)])
    pearl(x+.92,y,z+3.11,1.56,"gold","ice")
    prism("shell",rect(x,z,2.67,2.36,.48),y,2.21)
    hook("ichor",0,2.53,[(-.92,-1.16),(-3,.24),(-3.62,3.14),(-2.04,5.61),
         (3.67,6.98),(1.31,5.29),(2.21,3.04),(4.71,4.92),(3.06,-.04),(.71,-1.18)])
    hook("ridge",-1.31,.72,[(-.62,-1.13),(-3.26,.19),(-3.84,3.48),(-2.07,5.87),
         (4.08,7.19),(-.46,4.61),(-1.61,2.14),(.24,.51),(4.71,4.92),(2.96,.09)])
    hook("glow",-1.74,.23,[(-2.81,.69),(-3.42,3.46),(-1.86,5.69),(3.71,7),
         (-1.44,5.03),(-2.96,3.17)])
    hook("teal",-1.76,.31,[(-1.14,-.69),(-2.31,1.06),(-1.06,.43),
         (.29,.07),(3.97,3.81),(2.57,.29)])
    night_eye(1,x+.41,y-1.33,z+3.23,2.31,2.16,.51)
    loft([("shade",2.1,-1,4.61,5.93,4.77,1.12),("base",.41,0,4.72,8.77,6.46,1.47),
          ("base",-2.67,0,4.64,9.02,7.13,1.52),("base",-4.37,0,4.57,7.57,5.83,1.14)])
    loft([("belly",.34,0,2.58,6.93,2.67,.87),("belly",-3.29,0,2.48,8.19,2.91,1.04),
          ("belly",-4.53,0,2.76,6.71,2.29,.78)])
    loft([("light",-4.11,0,3.57,3.49,1.92,.66),("belly",-5.31,0,3.39,2.83,1.47,.48)])
    for s in SIDES:
        eye(4,s,2.06,-4.42,4.84)
        blush(s,2.53,-4.64,3.39,1.34)
        badge("shade",-5.39,rect(.61*s,3.68,.31,.19,angle=-.34*s))
        panel("light",-4.26,[(2.89,4.09),(3.83,4.84),(5.03,5.14),
              (4.36,4.11),(3.31,3.77)],.63,s)
        badge("gold",-4.61,sparkle(s*4.03,4.46,.31))
        # Hooked ear fins frame the eclipsed forehead jewel.
        panel("shade",-2.24,[(1.47,6.76),(3.62,7.88),(4.37,10.21),(5.42,8.98),
              (5.39,7.16),(4.51,5.51),(3.06,5.26)],1.62,s)
        panel("light",-3.14,[(2.38,6.93),(3.97,7.98),(4.36,10.22),(5.09,8.68),
              (4.91,7.57),(3.72,6.19)],.41,s)
        badge("gold",-3.41,sparkle(4.37*s,8.01,.47))
        for j in range(2):
            y = -1.81+j*1.84
            blade("shade",4.23*s,[(y-.86,5.49),(y+.36,5.16),(y+1.31,3.81),
                  (y-.21,3.96),(y-.91,4.61)],.73)
            blade("violet",4.61*s,rect(y,4.64,.71,.71,angle=.71),.19)
    for i in range(2):
        y = -2.83+i*1.72
        prism("shade",rect(0,y,4.07-i,1.73,.47),7.66-.19*i,.71,"xy")
        prism("light",rect(0,y,3.41-i,1.51,.39),8.04-.19*i,.36,"xy")
        prism("gold",rect(0,y,.91,.91,angle=.79),8.24-.19*i,.21,"xy")
        fang(0,y,7.71,1.49-2.98*i,3.71,3.57,"shell",2.67,1.81)
        fang(0,y-.61,8.01,1.49-2.98*i,3.41,.81,"teal",.91,2.37)
    prism("light",rect(0,6.93,2.52,2.52,.74),-4.21,1.14)
    badge("gold",-4.84,rect(0,6.93,2.16,2.16,.61))
    badge("shade",-4.91,rect(.22,7.12,1.79,1.79,.54))
    badge("white",-5,sparkle(-.36,7.31,.28))
    loft([("ichor",2.74,-1,4.4,8.41,6.21,1.11),("shell",.94,0,4.54,10.56,8.46,1.61),
          ("shell",-3.39,0,4.69,10.89,8.96,1.84),("ichor",-5.17,0,4.66,8.82,8.21,1.56)])
    for s in SIDES:
        panel("ichor",-2.07,[(2.04,5.44),(2.86,9.12),(4.49,12.89),(5.04,10.31),
              (6.74,11.19),(5.99,7.01),(4.29,4.97)],3.61,s)
        fang(4.42*s,-3.94,7.84,.12*s,4.74,1.24,"ridge",.69,.41)
        fang(4.39*s,-4.29,8.31,.15*s,4.17,.41,"glow",.27,.41)
    # The corona bites inward and outward across an annular black trench.
    def orbit(a,r):
        return (r*cos(a),4.61+r*sin(a))
    def disk(r):
        return [orbit(i*pi/8,r) for i in range(16)]
    layers([("shell",-1.04,disk(5.38)),("shell",-3.16,disk(6.94)),
            ("ridge",-6.02,disk(6.77)),("ridge",-6.02,disk(6.18)),
            ("ichor",-5.54,disk(6.07))],"xz",face="void")
    for i in range(16):
        a = i*pi/8
        r = (10.41,8.36,9.62,8.41)[i%4]
        def ray(role,y,d,points):
            panel(role,y,[orbit(a+t,q) for q,t in points],d)
        ray("shell",-3.11,2.91,[(4.91,-.26),(7.44,-.19),(r,.13),(7.49,.11),(5,.25)])
        ray("ridge",-4.73,.83,[(6.39,-.19),(7.47,-.17),(r,.13),(7.49,.03)])
        ray("glow" if i%2 else "teal",-5.24,.24,[(6.93,-.12),(7.48,-.13),(r-.26,.1),(7.44,-.01)])
        for inner in (False,True):
            t = a+.19*inner
            x,z = orbit(t,3.21 if inner else 6.18)
            length = (1.26+.51*(i%3==1)) if inner else -1.84-.54*(i%2)
            fang(x,-6.09,z,length*cos(t+.23),length*sin(t+.23),.73 if inner else 1.02,
                 "enamel" if inner else "tooth",.69,-.44)
    loft([("shell",-5.21,0,4.61,6.31,6.38,1.87),("ichor",-6.57,0,4.61,5.83,5.96,1.84),
          ("shell",-7.24,0,4.54,4.97,4.91,1.39)])
    for s in SIDES:
        night_eye(s,1.23,-7.27,4.91+.26*s,2.11 if s<0 else 1.31,1.46,.94*s,s>0)
        panel("ridge",-7.12,[(.13,5.17),(1.61,6.68),(3.57,7.14),(2.31,5.96),(.57,5.01)],1,s)
        panel("glow",-7.71,[(.21,5.21),(1.72,6.61),(3.41,7.07),(1.61,6.22)],.29,s)
        fang(1.37*s,-7.16,3.79,-.71*s,-3.24,1.22,"ridge",1.14,-.56)
        fang(1.31*s,-7.81,3.61,-.64*s,-2.86,.41,"teal",.29,-.56)
    badge("glow",-7.51,sparkle(0,3.52,.64),.41)


def mudcrown(row):
    candy(row,ice="ABFFE5",blue="30DBC1",glow="9D4EDD")
    # Deep carp shoulders taper to a kicked, split fan.
    loft([("shade",7.71,1.31,4.29,1.87,2.36,.44),("light",5.81,.47,3.94,3.47,4.01,.91),
          ("base",3.19,0,4.14,7.16,6.66,1.49),("base",.52,0,4.43,9.26,8.37,1.94),
          ("base",-2.73,0,4.29,9.06,8.14,1.71),("base",-4.61,0,4.04,7.61,6.74,1.21),
          ("light",-5.22,0,3.87,6.98,5.67,1.01)])
    loft([("belly",4.64,0,2.87,4.69,1.92,.68),("belly",.24,0,1.76,8.54,3.61,1.31),
          ("belly",-3.12,0,1.83,8.53,3.42,1.19),("belly",-5.36,0,2.54,6.27,2.68,.81)])
    loft([("ichor",8.31,1.34,4.31,3.68,4.17,.74),("shell",5.89,.36,4.06,6.39,6.21,1.37),
          ("shell",2.66,0,4.17,9.81,9.16,1.66),("shell",.13,0,4.41,11.17,10.13,2.13),
          ("shell",-3.14,0,4.21,10.87,9.87,1.79),("ichor",-5.96,0,4.07,9.17,8.08,1.54)])
    for s in SIDES:
        def fan(role,w,points):
            blade(role,1.32,[(6.86+u,4.21+s*v*row.get("span",.85)) for u,v in points],w)
        fan("shade",1.34,[(-.44,-.39),(.44,1.42),(2.61,4.16),(5.31,5.21),(5.01,2.73),
            (4.36,1.61),(2.21,.06),(.11,-.52)])
        fan("light",1.47,[(.41,.86),(2.56,4.19),(5.41,5.26),(4.87,4.13),(2.86,3.24)])
        fan("ice",1.57,[(1.31,.41),(4.97,3.81),(4.29,2.31),(2.63,.76)])
        fan("shell",2.11,[(-1,-.61),(.11,2.21),(2.33,5.31),(7.31,7.76),(5.43,4.19),
            (6.41,3.24),(3.11,.17),(.06,-.89)])
        fan("ridge",2.29,[(.31,.61),(2.19,5.31),(7.63,7.94),(3.64,4.21)])
        fan("teal",2.47,[(1.06,2.43),(2.56,5.11),(6.61,7.31),(3.14,4.58)])
        fan("glow",2.38,[(1.41,.19),(6.26,3.26),(4.24,1.41)])
        eye(4,s,2.04,-5.23,4.58)
        blush(s,2.57,-5.41,3.14,1.32)
        badge("gold",-5.46,rect(1.84*s,4.01,.32,.19,angle=.24*s))
        night_eye(s,2.41,-6,4.71-.43*s,2.96 if s==1 else 1.77,1.64,.96*s,s<0)
        panel("ridge",-6.12,[(.44,4.96),(1.96,5.89),(5.17,7.39),(4.49,5.56),(2.04,5.13)],1.14,s)
        panel("teal",-6.75,[(.79,5.11),(2.21,5.84),(5.01,7.23),(3.43,5.91)],.21,s)
        # Curled barbels harden into root hooks.
        panel("shade",-5.64,[(.56,3.31),(1.97,2.81),(3.17,1.01),(4.63,1.31),(4.06,.43),
              (2.77,.24),(1.49,2.31),(.61,2.54)],.59,s)
        panel("light",-5.96,[(.71,3.11),(1.81,2.64),(3.04,.79),(4.37,1.09),
              (3.12,.41),(1.69,2.38)],.21,s)
        pearl(s*4.36,-5.69,1.13,.92,"gold","ice")
        panel("ichor",-5.81,[(.41,4.04),(2.71,3.21),(3.64,2.01),(6.87,3.47),
              (5.83,.11),(3.51,-2.31),(1.71,.06),(.36,2.61)],1.89,s)
        panel("ridge",-6.81,[(.64,3.74),(2.47,3.14),(3.57,.94),(6.91,3.61),
              (5.11,.06),(3.49,-2.61),(2.44,-.36)],.67,s)
        panel("glow",-7.24,[(1.36,3.17),(3.44,.27),(6.66,3.36),(3.49,-1.91)],.27,s)
        # Overlapping scales along the lateral line, with a second row under the gill.
        for j in range(6):
            y = -2.51+1.52*(j%3)+.69*(j//3)
            z = 5.66-1.56*(j//3)
            for role,x,d,k in [("light",4.36,.91,1),("base",4.78,.38,.78),
                               ("ridge",5.31,1.17,1.26),("ichor",5.86,.62,.97)]:
                blade(role,s*x,[(y+u*k,z+v*k) for u,v in
                      [(-.91,.73),(.43,.84),(1.17,.17),(.78,-.57),(.04,-.93),(-.81,-.49)]],d)
            blade("gold" if j%2 else "ice",5*s,rect(y+.29,z,.56,.56,angle=.78),.14)
            blade("teal" if j%2 else "glow",6.23*s,[(y-.44,z+.49),(y+1.09,z+.09),(y+.16,z-.39)],.19)
        fin = {key:len(v) for key,(v,f) in parts.items()}
        web("shade",s,3.14,.87,[(3.46,-2.91),(5.61,-2.47),(7.57,-.66),(8.11,1.84),
            (6.87,1.26),(6.11,2.04),(4.11,.31)])
        web("belly",s,3.61,.29,[(4.14,-2.71),(5.53,-2.43),(7.51,-.67),(7.94,1.51),(6.66,-.11)])
        web("ice",s,3.67,.23,[(4.29,-1.81),(6.36,-.61),(6.74,1.01)])
        web("ichor",s,3.21,1.83,[(3,-3.76),(6.04,-3.14),(8.67,-.71),(10.46,4.36),
            (7.86,2.49),(7.46,4.19),(3.39,.94)])
        web("ridge",s,4.14,.54,[(4.17,-3.46),(6.21,-3.17),(8.77,-.86),(10.69,4.69),(7.24,.26)])
        web("teal",s,4.44,.21,[(5.19,-3.17),(8.39,-.69),(10.41,4.21),(7.91,-.27)])
        bank(fin,4,-.49)
    loft([("light",-5.11,0,3.16,2.54,1.89,.57),("base",-6.06,0,3.09,2.26,1.44,.51),
          ("cheek",-6.46,0,3.21,1.63,1.24,.39)])
    badge("ink",-6.56,rect(0,3.21,.91,.53,.19))
    badge("white",-6.59,rect(-.39,3.59,.28,.14),.21)
    loft([("shell",-5.71,0,3.17,3.71,3.09,.81),("ichor",-7.37,0,2.86,2.64,2.41,.67),
          ("ridge",-7.81,0,2.59,1.51,2.07,.49)])
    badge("void",-7.91,rect(0,2.66,.94,1.41,.36))
    badge("glow",-8,sparkle(0,2.66,.34))
    for s in SIDES:
        for i in range(2):
            badge("belly",-5.31,rect((.76+1.01*i)*s,6.24-.12*i,.51,.51,angle=pi/4),.42)
        panel("shade",-4.54,[(.61,8.56),(1.29,9.63),(1.99,8.56)],.71,s)
        panel("glow",-6.73,[(.21,8.14),(1.31,10.56),(0,14.46),(.53,10.43)],.51,s)
        for i in range(2):
            y = .61+i*1.46
            blade("shade",.54*s,[(y,7.61),(y+.61,9.31),(y+2.71,10.24-i),
                  (y+1.71,7.11),(y+1.06,6.69)],.93)
            blade("belly",1.03*s,[(y+.31,8.34),(y+.56,9.31),(y+2.71,10.24-i)],.21)
            blade("shell",.64*s,[(y-.51,6.63),(y+.11,10.13),(y+4.51,11.81-i),
                  (y+2.56,8.29),(y+1.93,5.81)],1.61)
            blade("glow",1.51*s,[(y+.31,9.94),(y+4.19,11.54-i),(y+.56,9.33)],.24)
    badge("gold",-5.37,sparkle(0,6.46,.46),.51)
    # Stepped bands cinch the caudal stock behind the last pair of scales.
    for i in range(2):
        y = 4.21+i*1.53
        x = .21+i*.34
        w = 6.21-1.89*i
        prism("shade",rect(x,4.09,w,w+.24,1.14),y,.76)
        prism("light",rect(x,4.09,w+.17,w+.36,1.16),y,.39)
        prism("ridge",rect(x,4.09,w+1.54,w+1.47,1.41),y,1.16)
        prism("teal",rect(x,4.09,w+1.64,w+1.61,1.46),y,.23)
        for s in SIDES:
            fang(x+s*w*.51,y,4.09,s*2.11,1.86,1.69,"ichor",1.11,2.06)
            fang(x+s*w*.59,y-.61,4.09,s*1.67,1.71,.56,"glow",.31,2.31)
    # A band of river stones, three gilded points and a pair of cattails.
    prism("shade",rect(0,-1.37,6.16,5.33,1.37),8.04,.86,"xy")
    prism("light",rect(0,-1.37,6.47,5.61,1.31),8.46,.41,"xy")
    panel("light",-3.69,[(-3.07,8.14),(-3.79,11.51),(-1.47,9.91),(0,12.86),
          (1.47,9.91),(3.79,11.51),(3.07,8.14)],1.21)
    for i in (-1,0,1):
        x = i*2.66
        z = 9.43 if i else 10.31
        prism("shade",rect(x,z,1.04,1.71 if i else 2.56,angle=-i*.44),-4.36,.29)
        pearl(x,-4.63,z,1.07 if i else 1.52,"gold","ice")
    for s in SIDES:
        for j in range(3):
            prism("shade" if j%2 else "belly",rect(-2.66+j*1.49,8.23,1.51,1.24,.37,.26*s),
                  s*2.86,1.16,"yz")
        box("shade",s*3.31,-.71,9.61,.46,.59,4.39,angle=-s*.43)
        prism("base",rect(s*4.41,11.93,1.12,2.54,.37,-s*.43),-.71,1.06)
        box("gold",s*4.59,-1.29,12.23,.29,.17,.94,angle=-s*.43)
        panel("shade",-.37,[(2.38,8.36),(3.39,9.91),(5.84,10.16),(4.47,8.66)],.89,s)
    # The crown opens upward. Two opposed ranks of teeth sit inside its castellated rim.
    loft([("ichor",6.51,0,-1.83,8.14,6.27,1.26),("ridge",8.41,0,-1.83,10.61,8.24,1.64),
          ("shell",9.61,0,-1.83,10.21,8.21,1.37),("ichor",10.06,0,-1.83,9.46,7.49,1.36)],"xy")
    prism("void",rect(0,-1.81,9.21,7.36,1.37),10.07,.34,"xy")
    for s in SIDES:
        panel("ichor",-.64,[(2.37,8.46),(3.47,13.81),(5.21,15.57),(5.73,12.19),
              (7.74,11.16),(5.61,8.29)],3.29,s)
        panel("ridge",-2.26,[(3.91,8.84),(4.19,13.43),(5.34,15.92),(5.26,11.87),
              (7.81,11.27),(5.31,9.19)],.86,s)
        panel("teal",-2.77,[(4.39,9.36),(4.61,13.39),(5.21,15.21),(4.97,11.37),
              (6.84,11.13)],.24,s)
    panel("shell",-4.34,[(-4.64,8.94),(-4.61,13.24),(-1.76,11.39),(0,14.74),
          (1.76,11.39),(4.61,13.24),(4.64,8.94)],3.07)
    for j in range(12):
        a = j*pi/6
        x,y = 4.81*cos(a),-1.81+3.61*sin(a)
        h = (6.67 if j%2==0 else 4.31)+.52*sin(3*a)
        if j in (8,9,10):
            continue
        fang(x*.86,y,8.36,x*.56,h,2.86,"shell",2.86,1.21*sin(a))
        fang(x*.94,y-.59,8.49,x*.55,h,1.84,"ridge",1.96,1.19*sin(a))
        fang(x,y-1.47,8.67,x*.47,h*.94,.74,"glow" if j%2 else "teal",.43,1.77*sin(a)+.71)
    for s in SIDES:
        for i in range(10):
            x = -3.69+.81*i+.23*s
            fang(x,-1.84+s*(2.71-.07*x*x),10.06,-.27*x,1.76+.61*(i%3)+.39*s,
                 .81,"tooth" if s<0 else "enamel",.81,-s*1.74)
        for i in range(4):
            fang(s*3.91,-3.51+i*1.16,10.09,-1.61*s,1.46+.89*(i%2),1.01,"tooth",1.01)
    # Three black clefts split the front points down to the diadem.
    for j in (-1,0,1):
        h = 3.94 if j else 5.51
        x = 2.67*j
        def cleft(role,y,d,k):
            panel(role,y,[(x+k*u+j*v*1.67,8.49+v*h) for u,v in
                  [(-1.16,.06),(-1.28,.39),(0,1),(1.28,.39),(1.16,.06),(0,-.17)]],d)
        cleft("ridge",-5.97,.84,1.27)
        cleft("void",-6.42,.24,1)
        for s in SIDES:
            for i in range(5):
                t = .11+.151*i+.051*s
                u = x+j*t*1.67+s*(1.17-max(0,t-.39)*1.94)
                fang(u,-6.57,8.49+t*h,-s*(1.16-.39*t+.31*(i%2)),.37+.21*s,
                     .49 if j else .71,"tooth" if s>0 else "enamel",.49,-.14)
        fang(x+j*1.47,-6.52,8.49+h*.84,j*.61,h*.31,.51,"glow",.31)
    panel("ridge",-5.94,[(-4.91,9.74),(-2.14,8.61),(0,9.16),(2.14,8.61),(4.91,9.74),
          (3.43,7.27),(0,6.11),(-3.43,7.27)],.81)
    badge("void",-6.41,rect(0,7.81,1.94,1.94,angle=pi/4))
    badge("teal",-6.53,sparkle(0,7.81,.87))


def whale_tail(row,y,z,slope):
    # Fold both lobes at the caudal stock. The outer fingers break past the notch on reveal.
    span = row["span"]
    prism("shade",rect(0,z,3.06,2.57,.66),y-.61,.91)
    prism("light",rect(0,z,2.84,2.54,.71),y-.14,.41)
    prism("ridge",rect(0,z,3.93,3.41,.83),y-.49,1.89)
    first = {key:len(v) for key,(v,f) in parts.items()}
    for s in SIDES:
        def lobe(role,h,d,points):
            web(role,s,z+h,d,[(u*span,y+v) for u,v in points])
        lobe("shade",0,1.12,[(0,-.57),(2.84,-1.21),(4.86,-.36),(6.32,1.81),
             (4.37,1.49),(2.31,2.53),(1.26,2.31),(0,1.14)])
        lobe("base",.47,.63,[(.11,-.41),(2.73,-1.03),(4.76,-.31),(6.29,1.86),
             (4.14,1.01),(1.76,1.84)])
        lobe("belly",-.53,.34,[(.26,-.19),(3.36,-.51),(5.91,1.56),(4.43,1.21),(2.33,2.23)])
        lobe("light",.81,.19,[(.71,-.51),(2.81,-1.14),(4.83,-.36),(6.33,1.89),
             (4.36,.14),(2.61,-.46)])
        lobe("ice",.84,.17,[(1.41,.17),(3.51,.46),(2.16,1.37)])
        lobe("ichor",.06,2.11,[(0,-.96),(3.01,-1.81),(5.61,-1.04),(8.51,3.16),
             (5.46,2.14),(6.01,3.61),(3.96,2.81),(2.01,3.76),(0,1.66)])
        lobe("ridge",1.01,.71,[(.14,-1.04),(3.13,-1.94),(5.81,-1.06),(8.76,3.39),
             (5.21,.86),(2.61,.31)])
        lobe("teal",1.41,.26,[(1.09,-1.06),(3.17,-1.66),(5.36,-.89),(8.43,3.11),
             (5.04,-.14)])
        lobe("glow",1.19,.27,[(1.46,.26),(4.46,1.54),(2.09,3.41)])
    bank(first,0,slope)
    for key,index in first.items():
        verts = parts[key][0]
        for i in range(index,len(verts)):
            x,v,h = verts[i]
            verts[i] = x,v,h+.69*(v-y)


def fogwarden(row):
    candy(row,ice="DAFFFC",blue="6FC6FE",glow="9D4EDD")
    # Round melon, deep throat pleats and a high, arching tail.
    loft([("shade",9.81,0,7.24,2.21,2.16,.61),("base",7.74,0,4.91,3.43,3.09,.79),
          ("base",5.64,0,3.74,5.71,4.81,1.14),("base",2.51,0,3.86,8.94,7.27,1.63),
          ("base",-.61,0,4.17,10.49,8.29,1.96),("base",-3.31,0,4.19,10.16,8.01,1.93),
          ("base",-5.21,0,4.16,8.91,6.87,1.54),("base",-5.91,0,4.07,7.77,5.16,1.14)])
    loft([("belly",6.71,0,3.29,3.47,1.79,.59),("belly",3.21,0,1.96,7.36,2.67,.91),
          ("belly",-.87,0,1.61,9.94,3.36,1.31),("belly",-3.93,0,1.79,9.34,3.06,1.12),
          ("belly",-5.96,0,2.54,7.64,2.04,.73),("belly",-6.41,0,2.71,6.61,1.37,.54)])
    loft([("ichor",10.69,0,7.34,3.71,3.94,.69),("shell",7.71,0,5.21,5.66,5.21,1.06),
          ("shell",5.06,0,3.93,8.11,7.31,1.53),("shell",2.36,0,4.17,11.41,9.19,1.87),
          ("shell",-1.14,0,4.03,12.01,10.14,1.81),("shell",-4.21,0,4.07,11.61,9.84,1.77),
          ("ichor",-6.74,0,4.11,9.91,7.97,1.39),("shell",-7.14,0,3.71,8.41,6.43,1.41)])
    whale_tail(row,9.61,7.21,.31)
    for i in range(-2,3):
        x = 1.16*i
        blade("shade",x,[(-5.79,2.31),(-4.26,.73),(-1.16,.11),(1.14,.21),
              (-1.16,-.18),(-4.36,.49)],.29)
    for s in SIDES:
        panel("ice",-6.44,[(-.06,3.11),(1.54,2.79),(3.31,3.01),(4.21,3.91),
              (3.69,2.89),(2.96,2.36),(1.44,2.26),(-.06,2.61)],.37,s)
        panel("white",-6.67,[(.69,2.84),(2.04,2.66),(3.33,2.91),(2.43,2.51),(1.57,2.47)],.14,s)
        eye(1,s,2.41,-5.99,4.82)
        blush(s,2.96,-6.13,3.39,1.37)
        badge("gold",-6.26,rect(2.41*s,4.29,.61,.23,.09))
        badge("white",-6.31,sparkle(3.16*s,5.71,.34))
        night_eye(s,2.43,-7.17,4.31+.46*s,3.16 if s<0 else 2.31,1.71,-.61*s,s>0)
        # Hooded lanterns hang from the brow, trailing below the chin.
        panel("ridge",-7.21,[(.29,5.41),(2.46,6.04),(5.37,5.17),(5.61,2.91),
              (4.31,4.14),(2.41,5.31)],.91,s)
        panel("teal",-7.73,[(.71,5.51),(2.49,5.97),(5.19,5.07),(5.51,3.26),
              (4.73,4.84),(2.44,5.63)],.23,s)
        panel("ichor",-6.94,[(3.31,3.71),(4.81,4.06),(4.61,1.19),(6.14,-2.81),
              (4.29,-1.43),(3.06,1.41)],1.19,s)
        fang(4.01*s,-7.61,3.41,1.41*s,-5.66,.64,"glow",.41)
        for j in range(2):
            fang((1.61+j*.97)*s,-6.51,2.14,(-1.16+j*2.13)*s,-4.67+j*.79,1.34,"ridge",1.31,.91)
            fang((1.61+j*.97)*s,-7.19,2.14,(-1.16+j*2.13)*s,-4.41+j*.79,.31,"teal",.31,.91)
        fin = {key:len(v) for key,(v,f) in parts.items()}
        web("shade",s,2.84,1.06,[(4.07,-3.17),(6.21,-2.61),(8.14,-.51),
            (9.26,2.71),(8.94,3.74),(6.16,2.41),(4.11,.26)])
        web("base",s,3.26,.57,[(4.41,-3.11),(6.31,-2.56),(8.21,-.41),
            (9.29,2.86),(7.61,1.04),(5.83,-.44)])
        web("light",s,3.57,.26,[(6.17,-2.61),(8.31,-.41),(9.31,2.91),(7.86,.21)])
        web("ice",s,3.48,.31,[(5.31,-1.41),(7.41,.39),(6.31,.06)])
        web("shell",s,2.86,1.96,[(3.61,-4.01),(7.31,-3.24),(9.41,-.69),(11.81,6.49),
            (9.31,4.37),(9.13,5.61),(5.44,3.06),(3.77,.71)])
        for j in range(3):
            u = 6.54+j*1.46
            web("ridge",s,3.91+.07*j,.69,[(u-1.69,-2.79+j*.74),(u,-2.41+j*.94),
                (u+2.86,5.11+.91*j),(u+.14,2.61)])
            web("teal" if j%2 else "glow",s,4.31+.07*j,.21,
                [(u-.91,-2.41+j*.86),(u-.16,-2.11+j*.94),(u+2.74,4.86+.91*j)])
        bank(fin,4.31,-.69)
        # Rolling mist wraps around each cheek, then splits into long streamers.
        for j in range(2):
            y,z = -3.91+j*2.07,5.71-j*1.91
            x = 4.89+.42*j
            def curl(role,d,w,pts):
                blade(role,s*(x+d),[(y+u,z+v) for u,v in pts],w)
            curl("belly",0,1.04,[(-.37,-.31),(.16,.91),(1.21,1.43),(2.56,1.19),
                 (3.41,.26),(5.61,.17),(7.57,1.21),(6.39,-.21),(3.67,-.91),
                 (1.41,-1.21),(.19,-.97)])
            curl("white",.54,.29,[(-.31,-.27),(.26,.89),(1.31,1.37),(2.57,1.06),
                 (3.29,.16),(5.57,.03),(7.21,1.01),(5.36,-.43),(2.87,-.49),(1.86,.57),
                 (.91,.51),(.54,-.23),(1.41,-.43),(1.36,.01),(2.26,-.37),(1.71,-.94),(.26,-.81)])
            curl("shell",.29,2.37,[(-1.31,-.36),(-.19,1.64),(1.54,2.16),(3.91,1.14),
                 (5.61,.84),(10.26,3.06),(7.41,-.21),(3.34,-1.76),(.11,-1.87)])
            curl("glow",1.51,.36,[(.11,1.11),(3.16,.73),(5.43,.51),(9.64,2.67),
                 (6.31,.14),(3.49,-.69)])
        # A long side intake opens underneath the outer scroll.
        blade("ichor",s*6.84,[(-5.41,4.31),(-4.11,7.11),(-2.36,7.77),(1.41,6.11),
              (5.89,6.24),(2.71,3.86),(-2.97,2.21)],1.39)
        blade("void",s*7.61,[(-4.97,4.21),(-4.06,6.79),(-2.61,7.39),(1.41,5.86),
              (5.39,6.11),(2.41,4.29),(-2.71,2.61)],.27)
        for i in range(9):
            y = -4.04+i*.91
            top = 7.19-.31*abs(y+2.61)
            low = 2.91+.31*abs(y+2.71)
            side_fang(s,7.84,y,top,.49,-(top-low)*(.43+.31*(i%2)),.74)
            side_fang(s,7.91,y+.39,low,-.46,(top-low)*(.61-.26*(i%2)),.69,"enamel")
        blade("ridge",s*7.81,[(-5.41,5.11),(-4.11,7.11),(-2.36,7.91),(1.41,6.31),
              (6.66,6.69),(1.49,5.61),(-2.49,7.01),(-4.01,6.41)],.61)
        blade("teal",s*8.19,[(-4.29,6.84),(-2.44,7.71),(1.47,6.16),(5.71,6.54),
              (1.41,5.94),(-2.47,7.39)],.24)
        for i in range(3):
            x,y,z = s*(3.64+.41*i),-3.39+i*1.24,6.86+1.31*(i%2)
            pearl(x,y,z,.86+.34*(i%2),"gold" if i%2 else "blue","ice")
            fang(x,y,z-1.26,2.17*s,2.56,1.96,"ridge",2.21,1.31)
            fang(x+s*.69,y-.69,z-.79,1.64*s,2.06,.51,"teal",.59,1.41)
        panel("ridge",-7.11,[(.39,3.31),(2.71,3.56),(3.46,2.41),(2.19,.11),
              (1.66,1.41),(.91,.31)],.91,s)
        panel("teal",-7.66,[(.71,3.06),(2.34,3.19),(2.83,2.61),(1.99,.86),
              (2.17,2.67)],.27,s)
    badge("light",-6.07,sparkle(0,5.34,1.01),.41)
    badge("gold",-6.17,sparkle(0,5.34,.61))
    badge("void",-7.31,sparkle(0,4.14,1.23),.31)
    badge("glow",-7.44,sparkle(0,4.14,.69),.23)
    # A spout suspends a tilted, segmented halo. Its underside grows a curtain of teeth.
    prism("shade",rect(0,-.91,3.84,3.61,.91),8.21,.64,"xy")
    for s in SIDES:
        panel("belly",-.91,[(.01,8.39),(.51,10.61),(1.89,11.74),(3.04,11.43),
              (2.14,10.81),(1.19,8.31)],1.46,s)
        pearl(2.66*s,-.96,10.74,1.31,"blue","ice")
        panel("shell",-.91,[(-.24,8.03),(-.24,11.26),(2.11,12.81),(4.64,12.41),
              (3.89,9.71),(1.41,7.61)],2.87,s)
        fang(.69*s,-.91,7.41,1.81*s,5.91,3.06,"ichor",3.41)
        fang(.81*s,-2.61,8.17,1.76*s,4.94,.61,"glow",.41)
    first = {key:len(v) for key,(v,f) in parts.items()}
    for i in range(12):
        a = i*pi/6
        def arc(role,z,h,pts):
            prism(role,[(r*sin(a+t),-1.71-r*cos(a+t)) for r,t in pts],z,h,"xy")
        arc("light",11.61,.76,[(3.49,-pi/12),(4.79,-pi/12),(4.79,pi/12),(3.49,pi/12)])
        arc("gold",12.01,.26,[(3.71,-.21),(4.56,-.21),(4.56,.21),(3.71,.21)])
        a += pi/12
        arc("ichor",11.69,1.89,[(2.86,-pi/12),(5.67,-pi/12),(5.67,pi/12),(2.86,pi/12)])
        arc("ridge",11.74,2.41,[(5.41,-.27),(6.26,-.21),(6.81,.14),(5.49,.27)])
        arc("void",11.69,2.01,[(3.09,-pi/12),(5.37,-pi/12),(5.37,pi/12),(3.09,pi/12)])
        arc("glow" if i%2 else "teal",11.81,2.56,[(5.84,-.19),(6.31,-.11),(6.87,.14),(6.21,.06)])
        for j in range(2):
            t = a+j*pi/12
            fang(4.47*sin(t),-1.71-4.47*cos(t),10.84,.86*sin(t),-1.74-j*.99,
                 .83,"tooth" if j else "enamel",.87,-.86*cos(t))
        fang(5.97*sin(a),-1.71-5.97*cos(a),12.34,1.41*sin(a),1.47+1.31*(i%2),
             1.34,"ridge",1.51,-1.41*cos(a))
        fang(6.51*sin(a),-1.71-6.51*cos(a),12.47,1.01*sin(a),1.17+1.31*(i%2),
             .49,"teal" if i%2 else "glow",.57,-1.01*cos(a))
    for key,index in first.items():
        verts = parts[key][0]
        for i in range(index,len(verts)):
            x,y,z = verts[i]
            verts[i] = x,y,z+.23*x+.19*(y+1.71)


def titan(row):
    candy(row,ice="E8FFFF",blue="59DCFF",glow="FF33AA")
    # Heavy square brow, undercut chin and a low tail stock.
    loft([("shade",10.24,0,4.06,2.47,2.01,.51),("base",7.46,0,3.07,4.26,3.36,.71),
          ("base",4.56,0,3.31,8.63,5.64,1.36),("base",1.47,0,4.31,11.16,7.99,1.84),
          ("base",-2.41,0,4.57,12.07,8.61,1.79),("base",-5.47,0,4.51,11.14,8.11,1.47),
          ("base",-6.41,0,4.53,9.49,6.67,1.17)])
    loft([("belly",5.37,0,1.98,5.97,2.27,.69),("belly",1.53,0,1.46,10.11,3.06,1.21),
          ("belly",-3.04,0,1.77,11.81,3.57,1.36),("belly",-5.89,0,2.03,10.34,3.17,1.04),
          ("belly",-6.74,0,2.61,8.93,2.01,.71)])
    loft([("ichor",10.91,0,4.17,3.83,3.29,.73),("shell",7.56,0,3.14,6.38,5.36,1.11),
          ("shell",4.76,0,3.43,10.67,7.74,1.51),("shell",.96,0,4.27,13.43,10.47,2.04),
          ("shell",-3.46,0,4.19,14.06,10.83,1.89),("shell",-6.31,0,4.37,12.89,9.77,1.44),
          ("ichor",-7.39,0,4.43,11.86,8.41,1.36)])
    whale_tail(row,10.06,4.01,.59)
    for s in SIDES:
        # Snow goggles tucked beneath a faceted heart clasp.
        panel("shade",-6.37,[(0,5.91),(1.74,6.54),(3.51,6.56),(5.59,7.27),
              (5.11,4.37),(4.19,3.27),(2.06,3.17),(0,4.61)],.97,s)
        panel("ice",-6.89,[(.11,5.59),(1.74,6.41),(3.61,6.41),(5.61,7.34),
              (4.84,6.03),(2.21,6.06),(.09,5.26)],.21,s)
        eye(3,s,2.91,-6.91,4.96)
        badge("gold",-7.21,sparkle(3.34*s,5.31,.39))
        badge("ice",-7.07,rect(3.66*s,3.39,1.69,.84,.29),.69)
        blush(s,3.63,-7.13,3.41,1.36)
        for j in range(3):
            x = 1.19+j*1.46
            h = 1.96-.36*j
            panel("shade",-5.91,[(x-.77,2.19),(x+.74,2.16),(x+.49,.63),(x,.67-h),(x-.46,.39)],1.11,s)
            panel("belly",-6.46,[(x-.71,1.94),(x+.61,1.87),(x,.71-h)],.36,s)
            panel("gold",-6.71,[(x-.23,1.41),(x+.16,1.57),(x,.94-h)],.21,s)
            panel("ichor",-6.14,[(x-1.14,1.96),(x+1.19,1.91),(x+.71,-.94),(x-.11,-2.74+.51*j),
                  (x-.81,-.69)],2.84,s)
            fang(s*x,-6.11,2.16,s*(.29+j*.46),-5.21+.53*j,2.14,"shell",2.71,-.11)
            fang(s*x,-7.51,2.61,s*(.36+j*.44),-5.84+.61*j,1.66,"ridge",1.24,-.37)
            fang(s*x,-8.14,2.14,s*(.39+j*.44),-5.21+.61*j,.49,"glow" if j==1 else "teal",.31,-.09)
        # A row of hexagonal glacier plates stretches back from each temple.
        for j in range(4):
            y = -4.16+j*1.86
            x = 5.59+.16*(j%2)
            z = 5.11+.39*(j%2)
            for role,d,w,k in [("shade",0,.96,1),("belly",.53,.34,.84),
                               ("shell",.94,2.34,1.31),("ridge",2.14,.41,1.14)]:
                blade(role,s*(x+d),[(y+u*k,z+v*k) for u,v in
                      [(-1.09,1.04),(.16,1.84),(1.26,1.01),(.94,-.86),(-.23,-1.81),(-.93,-1.04)]],w)
            blade("blue" if j%2 else "light",s*(x+.74),sparkle(y,z,.69),.17)
            blade("teal" if j%2 else "glow",s*(x+2.43),
                  [(y-.94,z+1.11),(y+.61,z+.14),(y-.13,z-1.61),(y+.07,z-.14)],.23)
        # Broad flippers break into three independently raked ice blades.
        first = {key:len(v) for key,(v,f) in parts.items()}
        web("shade",s,2.96,1.41,[(4.59,-3.84),(7.51,-4.11),(10.09,-2.57),
            (11.04,.46),(9.46,2.46),(7.11,1.11),(5.11,-.64)])
        web("shell",s,2.94,2.49,[(4.17,-4.51),(7.81,-4.93),(11.04,-3.39),
            (12.94,1.17),(9.36,3.79),(6.06,2.17),(4.61,-.14)])
        for j in range(3):
            y = -3.41+1.77*j
            x = 10.76+1.36*(j%2)
            def shard(role,z,h,w,length):
                web(role,s,z,h,[(6.16,y-.81*w),(x-.46,y-.69*w),(length,y+.91),
                    (x-.21,y+1.01*w),(7.84,y+1.24*w)])
            shard("base",3.41+.12*j,1,1,x+1.39)
            shard("ice",3.91+.12*j,.36,.79,x+1.41)
            shard("ridge",3.51+.16*j,2.26,1.64,x+3.94)
            shard("teal" if j%2 else "glow",4.64+.16*j,.31,.59,x+3.81)
        bank(first,5,.29)
        # A fan of frost crystals arcs out of the shoulders.
        for j in range(3):
            x,y = 2.41+.94*j,-2.74+j*2.61
            h = (11.54,13.37,10.36)[j]
            loft([("shade",6.21,s*x,y,2.84,3.06,.69),
                  ("base",h-2.19,s*(x+.51),y+.86,2.61,2.19,.64),
                  ("belly",h,s*(x+1.44),y+1.54,.87,.91,.24)],"xy")
            fang(x*s,y-.96,7.31,1.41*s,h-7.41,.94,"gold" if j==1 else "ice",.74,1.94)
            panel("ichor",y+.77,[(x-2.21,5.41),(x-1.46,h-.61),(x+2.61,h+2.11),
                  (x+2.41,h-.46),(x+4.31,h+.37),(x+2.91,6.11)],4.41,s)
            fang(s*x,y-1.57,7.21,2.66*s,h-4.61,2.61,"ridge",1.54,.91)
            fang(s*x,y-2.36,7.86,2.57*s,h-5.41,.69,"teal" if j==1 else "glow",.51,1.03)
            blade("ridge",s*(x+2.71),[(y-.76,7.11),(y-.91,h-1.36),(y+2.61,h+1.46),
                  (y+.91,h-1.36),(y+1.21,7.16)],.74)
            blade("teal",s*(x+3.11),[(y-.54,8.46),(y-.71,h-1.46),(y+2.36,h+1.16),
                  (y-.31,h-1.54)],.19)
        # The cutting edge of each flipper carries a pink seam between the ice layers.
        panel("shade",-3.91,[(5.11,3.19),(7.51,3.06),(10.41,4.54),(11.87,5.49),
              (10.11,4.99),(7.46,3.97),(5.41,4.11)],.73,s)
        panel("light",-4.31,[(5.71,3.71),(7.46,3.46),(10.91,5.04),
              (7.66,3.77)],.21,s)
        panel("ichor",-4.23,[(4.96,3.71),(7.34,2.04),(10.41,3.14),(15.47,7.16),
              (10.49,5.97),(6.01,5.39)],1.76,s)
        panel("glow",-5.17,[(6.09,3.71),(7.41,2.67),(10.31,3.74),(15.19,7.04),
              (10.31,4.43),(7.41,3.46)],.26,s)
        for i in range(3):
            fang((7.61+1.71*i)*s,-4.66,3.54+.71*i,.69*s,-2.51+.51*i,
                 1.11,"ridge",.84,.41)
            fang((7.61+1.71*i)*s,-5.14,3.54+.71*i,.69*s,-2.51+.51*i,
                 .51,"teal",.23,.81)
        for i in range(2):
            badge("blue",-6.88,rect((1.69+i*.61)*s,3.39-.41*i,.41,.41,angle=.79),.34)
    for i in range(3):
        y = 1.31+i*2.31
        z = 8.31-i*1.31
        w = 5.31-.94*i
        prism("shade",rect(0,y,w,2.16,.51),z-.51,1.54,"xy")
        prism("belly",rect(0,y,w-.56,1.74,.49),z+.23,.43,"xy")
        prism("light",rect(0,y,.91,.91,angle=.79),z+.46,.19,"xy")
        prism("ridge",rect(0,y,w+1.51,3.14,.74),z-.19,2.41,"xy")
        prism("teal",rect(0,y,w-.51,.67),z+1.06,.31,"xy")
        fang(0,y,z+.69,1.11*(-1)**i,3.67-.56*i,2.91,"ichor",2.34,2.21)
        fang(0,y+.81,z+1.21,1.11*(-1)**i,3.11-.56*i,1.11,"glow",1.01,1.51)
    def heart(role,y,d,r):
        panel(role,y,[(u*r,6.96+v*r) for u,v in
              [(0,.64),(.41,1),(.81,1),(1.14,.66),(1.14,.11),(0,-1.11),
               (-1.14,.11),(-1.14,.66),(-.81,1),(-.41,1)]],d)
    heart("shade",-6.56,1.23,1.94)
    heart("light",-7.23,.51,1.64)
    heart("gold",-7.57,.27,1.16)
    badge("white",-7.77,sparkle(-.46,7.41,.42))
    # Two hinged halves of a toothed visor meet at a broken keystone.
    for s in SIDES:
        def visor(role,y,d,points):
            panel(role,y,[(x,z+.39*x) for x,z in points],d,s)
        visor("shell",-7.49,2.06,[(0,2.14),(5.94,1.06),(8.14,2.84),(9.91,7.49),
              (5.81,6.69),(2.21,7.16),(0,8.61)])
        visor("void",-8.56,.46,[(0,3.26),(1.46,2.19),(6.81,2.16),(8.94,6.54),
              (4.21,5.69),(1.36,6.21),(0,5.37)])
        visor("ridge",-8.76,1.24,[(0,5.61),(3.41,8.51),(5.11,6.84),(10.61,7.86),
              (7.31,5.76),(4.61,5.34),(1.81,5.77)])
        visor("teal",-9.47,.31,[(.31,5.94),(3.39,8.19),(5.01,6.41),(10.09,7.71),
              (5.14,5.91),(3.21,7.19)])
        visor("ridge",-8.66,.91,[(0,1.86),(3.41,.44),(6.61,1.14),(8.91,3.44),
              (5.21,2.07),(1.36,2.56)])
        visor("glow",-9.21,.36,[(.31,1.86),(3.41,.86),(6.31,1.31),(8.49,3.14),
              (5.91,1.76),(3.76,1.37)])
        for j in range(9):
            x = 1.01+.79*j
            z = .39*x
            fang(x*s,-9.14,5.74+z,-.51*s,-1.31-.71*(j%3==1),.67,"enamel",.71,-.19)
            fang((x-.36)*s,-9.03,2.04+z,.39*s,1.09+.51*(j%2),.64,"tooth",.63,-.16)
        night_eye(s,3.81,-9.24,5.41+s*.41,4.69 if s==1 else 2.81,1.43,1.51*s,s<0)
        fang(7.14*s,-8.61,7.91,4.81*s,6.19,2.26,"ichor",2.39,1.46)
        fang(7.09*s,-9.86,7.89,4.81*s,6.11,.81,"glow",.69,2.37)
    panel("ichor",-7.94,[(-2.81,9.71),(0,8.76),(2.81,9.71),(1.26,6.01),
          (0,1.16),(-1.26,6.01)],3.34)
    badge("ridge",-9.74,[(0,8.11),(2.36,9.33),(.84,6.16),(0,1.36),(-.84,6.16),(-2.36,9.33)])
    badge("glow",-9.91,[(-1.71,8.69),(0,7.69),(1.71,8.69),(.13,6.94),(.51,5.76),
          (0,3.29),(-.13,5.61),(-.56,6.86)],.23)


def night_band(steps):
    # Close the cross section around an open bore, including the rear annulus.
    verts,faces = parts[group(steps[0][0])]
    n = len(steps[0][2])
    base = len(verts)
    for role,y,profile in steps:
        assert len(profile)==n and group(role)==group(steps[0][0])
        verts.extend((x,y,z) for x,z in profile)
    for j,(role,_,_) in enumerate(steps):
        a,b = base+(j-1)%len(steps)*n,base+j*n
        for i in range(n):
            k = (i+1)%n
            faces.extend([((a+i,a+k,b+k),role),((a+i,b+k,b+i),role)])


def chimsy(row):
    candy(row,ice=row["palette"]["Glow"][1:])
    # A rippling sole curls up at the tail. The head lifts clear of the shell skirt.
    loft([("shade",6.17,.88,1.13,.81,.63,.17),("belly",4.89,.51,.81,3.21,1.49,.42),
          ("base",2.53,0,.83,5.12,1.86,.54),("base",-1.53,0,1.03,5.52,2.26,.58),
          ("base",-3.93,0,1.53,5.33,3.01,.78),("base",-4.84,0,1.51,4.91,2.64,.69),
          ("belly",-5.23,0,1.41,4.08,2.01,.52)])
    loft([("light",5.64,.76,.78,1.39,.53,.19),("belly",3.42,0,.33,4.79,.84,.31),
          ("belly",.24,0,.22,5.83,.85,.29),("light",-3.77,0,.38,5.52,1.01,.32),
          ("light",-5.19,0,.62,4.04,.84,.29)])
    for s in SIDES:
        for j in range(5):
            y = -3.31+j*1.68
            x = (2.43,2.64,2.73,2.61,2.17)[j]
            prism("belly" if j%2 else "light",rect(y,.51,1.84,.94,.31,.13*s),
                  s*x,.74,"yz")
            prism("shade",rect(y+.12,.61,.49,.27,angle=.22),s*(x+.38),.14,"yz")
        # Shell flecks continue down the neck toward the sole.
        for j in range(3):
            y,z = -3.81+j*.84,1.83-.27*j
            prism("belly",rect(y,z,.62-.08*j,.53-.06*j,.14,.21),s*2.58,.38,"yz")
        panel("base",-4.02,[(.77,2.31),(1.73,1.95),(2.51,3.92),(1.31,4.26)],1.45,s)
        panel("belly",-4.72,[(1.04,2.02),(1.74,2.09),(2.14,3.66),(1.32,3.51)],.29,s)
        loft([("shade",-3.19,1.84*s,3.96,1.69,1.67,.49),
              ("base",-3.71,1.81*s,4.01,2.67,2.63,.69),
              ("base",-4.78,1.81*s,4.01,2.62,2.64,.66),
              ("belly",-5.06,1.81*s,4.01,2.37,2.37,.52)])
        eye(4,s,1.81,-5.02,4.01)
        badge("belly",-5.28,rect(1.68*s,1.92,1.33,.87,.31),.53)
        blush(s,1.69,-5.21,1.96,1.08)
        for j in range(2):
            badge("light",-5.29,rect(s*(.97+.36*j),2.26+.17*j,.19,.18),.4)
    smile(-5.33,1.93,1.27)
    pearl(0,-5.29,1.01,.83,"gold","white")
    # The bell flares twice below the moss cap. Its glowing lip wraps all four sides.
    loft([("base",1.29,0,1.39,6.17,5.93,1.36),("light",1.67,0,1.39,6.86,6.42,1.57),
          ("base",2.36,0,1.39,6.77,6.31,1.56),("base",3.05,0,1.39,5.57,5.39,1.31),
          ("base",4.98,0,1.39,5.01,4.92,1.21),("shade",5.93,0,1.39,4.11,4.03,.97),
          ("belly",6.37,0,1.39,2.71,2.94,.68)],"xy")
    loft([("ice",1.87,0,1.39,6.94,6.53,1.59),("ice",2.22,0,1.39,6.89,6.47,1.58)],"xy")
    prism("light",rect(0,1.39,5.69,5.49,1.34),3.14,.24,"xy")
    for s in SIDES:
        for j in range(3):
            y = 1.39+(j-1)*1.24
            z = 4.11+.27*(j%2)
            prism("shade",rect(y,z,1.31,1.92,.41),(2.41+.04*(j%2))*s,.66,"yz")
            prism("base",rect(y,z-.04,1.14,1.69,.37),2.69*s,.23,"yz")
            prism("ice",rect(y,z-.16,.59,.59,angle=pi/4),2.84*s,.18,"yz")
            prism("light",rect(y,2.07,.51,.74,.13),3.37*s,.31,"yz")
        panel("shade",-.91+.04*s,[(.09,5.94),(1.17,6.09),(1.63,5.64),(1.32,4.69),
                  (.89,4.97),(.55,4.56),(.17,5.11)],.81,s,shift=(s*.24,-.27))
        panel("belly",.91,[(.33,5.88),(1.44,6.31),(2.39,6.19),(2.61,5.29),
              (1.88,5.51),(1.72,5.04),(.81,5.52)],2.83,s)
        panel("shade",.84,[(.28,6.32),(1.72,6.59),(2.64,6.16),(2.31,5.61),
              (1.44,5.89),(.82,5.41)],2.56,s)
        panel("belly",1.32,[(.43,6.13),(1.89,7.17),(2.72,7.09),(2.23,6.53),(.92,6.04)],.64,s)
        panel("ice",-1.41,[(.38,3.78),(1.19,4.69),(1.71,4.12),(1.09,3.53)],.32,s)
    night_band([(role,y,rect(0,6.97,w,h,c)) for role,y,w,h,c in [
        ("base",1.94,2.18,2.27,.56),("light",.83,2.18,2.27,.56),
        ("light",.83,1.09,1.22,.29),("shade",1.94,1.09,1.22,.29)]])
    prism("base",rect(0,1.39,2.81,2.97,.64),6.31,.53,"xy")
    prism("ice",rect(0,1.39,2.58,2.68,.61),6.65,.29,"xy")

    # A matching chime seal faces back over the tail.
    prism("light",rect(0,4.26,2.39,2.32,.61),3.89,.53)
    prism("base",rect(0,4.26,2.01,1.93,.49),4.13,.34)
    prism("ice",rect(0,4.26,1.14,1.14,.16,pi/4),4.31,.23)
    for s in SIDES:
        panel("shade",4.19,[(.34,4.66),(1.37,5.69),(2.04,5.84),(1.83,5.11),(.93,4.84)],.39,s)

    # The crown rolls forward, leaving a split yoke above the strike plate.
    loft([("ichor",-.52,0,.11,5.91,10.81,1.21),("shell",.73,0,.17,8.14,12.92,1.73),
          ("shell",2.69,0,-.09,8.06,12.31,1.51),("ichor",4.72,0,-.47,7.41,10.97,1.33),
          ("shell",6.44,0,.29,6.94,8.61,1.47),("shell",7.37,0,.61,5.91,6.27,1.04),
          ("ridge",8.43,0,.79,3.59,4.38,.71)],"xy")
    for s in SIDES:
        panel("ichor",-1.16,[(.74,7.33),(1.19,9.74),(2.76,10.51),(2.34,8.74),
              (3.36,7.14),(2.59,5.41)],3.53,s,shift=(s*.31,-.74))
        panel("ridge",-3.14,[(.91,7.37),(1.23,9.43),(2.74,10.48),(1.94,8.54),(2.14,7.36)],.52,s)
        for j in range(4):
            y = -3.74+j*2.31
            z = 6.46+.38*j
            blade("ridge" if j%2 else "ichor",s*(3.32+.063*(j%2)),[(y-1.01,z),(y+.72,z+.31),
                  (y+1.47,2.41),(y+1.18,.41),(y-.68,-.74),(y-.61,1.41),(y-1.14,2.18)],1.58)
            prism("shell",[(y-.87,z-.38),(y+.48,z-.14),(y+1.17,2.47),(y+.07,1.13),
                  (y-.56,2.28)],4.12*s,.37,"yz")
            blade("glow" if j%2 else "teal",4.31*s,[(y-.51,z-.93),(y+.46,z-1.39),
                  (y+.17,4.21),(y+.64,4.43),(y+.24,2.03),(y-.32,4.76),(y-.04,4.59)],.14)
        panel("shell",-5.28,[(.12,7.71),(2.66,7.31),(4.57,4.96),(4.99,2.21),
              (3.94,1.61),(3.54,3.62),(.07,4.18)],3.48,s)
        panel("ridge",-6.81,[(.08,7.23),(2.33,7.93),(4.73,5.37),(5.44,3.18),
              (3.16,5.29),(.17,5.17)],.98,s)
        night_eye(s,2.27,-7.25,5.58+s*.31,2.53 if s>0 else 1.98,1.57,s*.83,s<0)
        panel("ichor",-7.37,[(.67,5.98),(2.74,6.49+s*.4),(4.64,7.42),
              (3.68,6.09+s*.4),(1.31,5.44)],.83,s)
        panel("teal",-7.83,[(1.04,5.92),(3.99,7.01+s*.21),(3.09,6.32+s*.29)],.18,s)
        panel("ichor",4.72,[(.06,6.31),(2.36,5.69),(3.48,.12),(2.71,-.83),
              (1.46,.21),(.13,-.41)],1.91,s,shift=(0,1.66))
        panel("ridge",5.61,[(.03,5.43),(2.27,4.31),(3.01,.81),(1.18,1.73),
              (.48,.27)],.79,s,shift=(0,1.31))
        panel("glow",6.04,[(.41,4.46),(1.34,3.61),(1.06,3.56),(1.93,1.66),
              (.81,2.94),(1.03,3.02)],.22,s)
    # Suspended clapper rebounds between the eyes.
    blade("ichor",0,[(-7.99,6.67),(-7.23,6.39),(-3.31,8.53),(-4.24,9.43)],.84)
    prism("ridge",rect(0,6.38,1.91,2.02,.47,.18),-7.81,1.44)
    prism("glow",rect(0,6.38,1.36,1.42,.33,.18),-8.49,.36)
    for s in SIDES:
        panel("teal",-8.13,[(.68,7.12),(1.34,8.91),(1.41,7.97),(2.28,8.23)],.31,s)
    # Hinges flank a dark throat slung between the bell lip and a swinging shovel.
    blade("void",0,[(-7.87,4.48),(-5.67,5.24),(-5.48,-.73),
          (-9.29,-2.52),(-10.11,-1.94),(-7.04,-.09)],7.73)
    blade("ichor",0,[(-10.91,-1.31),(-9.24,-1.72),(-5.33,.24),
          (-4.21,-.56),(-8.93,-3.49),(-10.72,-2.87)],7.18)
    for s in SIDES:
        blade("shell",s*3.81,[(-10.88,-1.38),(-8.62,-1.12),(-5.39,2.94),
              (-3.13,1.29),(-7.17,-2.82),(-9.88,-3.47)],1.29)
        prism("ridge",rect(-5.21,1.84,3.21,3.14,.83),s*4.34,.84,"yz")
        prism("teal",rect(-5.21,1.84,1.75,1.75,.43),s*4.79,.23,"yz")
        prism("ichor",rect(-5.21,1.84,.93,.94,.21),s*4.94,.22,"yz")
        for j in range(3):
            fang(s*3.69,-9.51+j*1.19,-1.67+.61*j,-s*.41,1.36+.71*(j%2),.81,"enamel",.99,-.34)
    panel("shell",-10.42,[(-4.23,-1.04),(-2.09,-1.84),(1.91,-1.84),(4.23,-1.04),
          (3.71,-3.09),(1.62,-3.91),(-1.62,-3.91),(-3.71,-3.09)],1.91)
    panel("ridge",-11.37,[(-2.43,-2.03),(0,-2.82),(2.43,-2.03),(1.14,-4.13),(-1.14,-4.13)],.51)
    panel("glow",-11.68,[(-1.47,-2.61),(0,-3.18),(1.47,-2.61),(0,-3.72)],.14)
    prism("ichor",rect(0,4.46,8.47,.94,.29),-7.44,1.69)
    for j in range(-4,5):
        x = j*.86
        fang(x,-7.89,4.11,-.12*x,-(1.17,2.48,1.52,1.91,2.79)[abs(j)],.82,"tooth",.71,-.43)
        fang(x*.96,-10.39,-1.98+.14*abs(j),-.11*x,(1.27,1.88,1.05,2.12)[j%4],.76,"tooth",.68,-.49)
        if j<4:
            fang(x+.4,-7.29,4.13,-.08*x,-1.36-.53*(j%2),.72,"enamel",.52,-.33)


def mittmoth(row):
    candy(row,ice=row["palette"]["Glow"][1:],blue="8CE9CC")
    # Fuzzy thorax over a striped, hanging abdomen and paired slippers.
    loft([("base",-.42,0,1.29,1.54,1.62,.47),("shade",.22,0,1.02,2.86,2.91,.77),
          ("base",1.31,0,.54,4.21,3.74,.97),("base",3.71,0,0,4.81,4.53,1.05),
          ("belly",4.64,0,.19,3.37,3.58,.86)],"xy")
    for j in range(3):
        prism("belly" if j!=1 else "light",rect(0,.83-.31*j,3.49+.53*j,3.39+.46*j,.91),
              .74+.81*j,.41,"xy")
    loft([("base",1.79,0,4.52,4.24,3.16,.89),("base",.76,0,4.61,6.23,4.62,1.21),
          ("base",-1.56,0,4.68,6.51,4.58,1.24),("base",-2.48,0,4.58,5.92,4.01,1.02),
          ("belly",-2.91,0,4.42,5.44,3.23,.83)])
    for s in SIDES:
        loft([("base",.48,1.46*s,.66,1.57,1.76,.43),("base",-1.26,1.48*s,.62,1.89,1.42,.41),
              ("belly",-1.97,1.71*s,.49,1.56,1.16,.33),("light",-2.21,1.71*s,.53,1.21,.93,.23)])
        panel("base",-1.09,[(.34,6.27),(.81,7.91),(2.11,8.76),(1.37,7.51),(1.24,6.31)],.55,s)
        prism("belly",rect(1.89*s,8.34,1.04,2.29,.44,-s*.69),-1.21,.81)
        for j in range(3):
            x,z = 1.29+.44*j,7.93+.41*j
            panel("light",-1.49-.041*j,[(x-.32,z-.43),(x-.43,z+.64),(x+.19,z+.21),
                  (x+.84,z+.28),(x+.31,z-.26)],.46,s)
        # Tufts overlap the wing cuffs, with a second row framing the chin.
        for j in range(3):
            x,z = .59+1.09*j,2.51+.21*j
            panel("belly",-1.18+j*.34+.03*s,[(x-.89,z+.59),(x+.91,z+1.09),(x+1.39,z+.32),
                  (x+.82,z+.23),(x+1.19,z-.68),(x+.13,z-.49),(x-.43,z-1.14)],2.92,s)
            panel("light",-2.54+.22*j+.03*s,[(x-.83,z+.45),(x+.34,z+.82),(x+.97,z+.07),
                  (x+.54,z+.09),(x+.84,z-.71),(x-.21,z-.42),(x-.47,z-.93)],.73,s)
        prism("base",rect(s*2.31,1.98,1.04,2.07,.42,-s*.67),-2.58,1.09)
        prism("belly",rect(s*1.93,1.46,1.06,1.12,.37),-3.02,.74)
        eye(2,s,1.51,-2.98,4.79)
        blush(s,2.04,-3.06,3.59,1.17)
        panel("base",-2.79,[(0,6.53),(2.26,6.42),(1.18,5.76),(.89,6.01),(.19,5.43)],.66,s)
        badge("light",-3.18,rect(s*.48,6.11,.33,.64,angle=-s*.56),.41)
    # A curled drinking straw overlaps the cream bib.
    prism("ink",rect(0,3.89,.97,.65,.23),-3.02,.39)
    panel("shade",-3.47,[(-.26,4.01),(.23,4.01),(.23,3.63),(.92,3.44),
          (1.22,2.76),(.82,2.01),(-.39,1.97),(-.98,2.62),(-.72,3.29),
          (.14,3.29),(.47,2.67),(-.08,2.66),(-.32,2.91),(-.48,2.64),
          (-.19,2.39),(.58,2.44),(.73,2.86),(.46,3.16),(-.26,3.49)],.61)
    box("light",.07,-3.81,2.19,.26,.11,.46)
    box("light",.95,-3.81,2.79,.49,.11,.24,angle=.13)

    # Mittens open out from thick cuffs. Each thumb occupies its own depth plane.
    for s in SIDES:
        first = {k:len(v) for k,(v,f) in parts.items()}
        mitt = [(1.63,2.67),(3.26,6.39),(3.31,9.11),(4.54,10.76),(6.67,11.29),
                (8.24,10.49),(8.94,8.98),(8.72,6.09),(8.07,4.18),(5.08,1.64),(3.33,1.26)]
        for role,y,d,k in [("base",1.34,1.56,1),("light",.49,.53,.94),("shade",.16,.42,.87)]:
            panel(role,y,[(5.68+(x-5.68)*k,6.52+(z-6.52)*k) for x,z in mitt],d,s)
        panel("blue",-.13,[(3.69,6.07),(3.93,8.94),(5.01,10.17),(6.77,10.48),
              (7.93,9.41),(8.24,7.67),(7.46,5.72),(5.66,4.19)],.31,s)
        panel("base",.61,[(6.27,3.54),(8.56,6.12),(9.76,6.03),(10.36,4.98),
              (9.92,3.72),(7.27,1.61),(4.51,1.37)],1.51,s)
        panel("shade",-.31,[(5.02,1.83),(8.64,5.74),(9.53,5.59),(9.98,4.92),
              (9.54,3.91),(7.12,2.06)],.54,s)
        panel("blue",-.65,[(6.62,2.61),(8.91,5.32),(9.57,4.84),(9.11,3.92)],.21,s)
        panel("base",.41,[(1.63,3.51),(3.94,4.21),(6.51,1.77),(5.09,.03),
              (3.69,-.28),(1.41,1.11)],2.91,s)
        panel("belly",-1.11,[(2.17,3.13),(3.69,3.77),(6.04,1.51),(4.81,.36),
              (3.72,.17),(1.81,1.33)],.52,s)
        for j in range(3):
            x,z = 3.38+.72*j,2.42-.57*j
            prism("light",rect(s*x,z,.49,1.89,.19,-s*.71),-1.43,.31)
            badge("base",-.43,rect(s*(4.58+1.38*j),8.91+.53*(j%2),.44,.91,.16,-s*.29),.31)
        x = s*5.96
        loft([("light",.11,x,6.87,4.11,3.72,1.09),("light",-.48,x,6.87,3.92,3.61,1.03),
              ("base",-.62,x,6.87,3.41,3.14,.92)])
        prism("ice",rect(x,6.87,2.79,2.71,.81),-.69,.28)
        prism("iris",rect(x,6.87,1.39,1.91,.51,-s*.22),-.84,.24)
        badge("white",-1.01,rect(x-.39,7.31,.58,.59,angle=pi/4))
        badge("white",-1.01,rect(x+.38,6.52,.26,.26))
        for j in range(3):
            badge("light",-.41,rect(s*(4.83+j*.93),4.57-.31*(j%2),.49,.49,angle=pi/4),.53)

        # On the reverse the spots close into little sleeping eyes.
        panel("shade",2.13,[(2.11,2.37),(3.78,6.89),(3.79,9.13),(4.78,10.39),
              (6.51,10.87),(7.91,10.21),(8.61,8.81),(8.32,6.19),(7.09,4.08),(4.38,2.09)],.47,s)
        panel("blue",2.37,[(3.57,4.04),(4.24,8.53),(5.17,9.96),(6.91,10.26),
              (7.97,8.94),(7.69,5.94),(6.19,4.81)],.34,s)
        prism("light",rect(x,7.47,3.23,3.22,.88),2.59,.41)
        prism("base",rect(x,7.47,2.71,2.68,.77),2.81,.27)
        panel("ice",2.98,[(4.79,7.94),(5.94,7.29),(7.11,7.94),(6.61,7.07),
              (5.94,6.76),(5.23,7.06)],.21,s)
        panel("shade",1.43,[(6.91,2.21),(8.93,5.67),(9.93,5.23),(9.14,3.72)],.47,s)
        for j in range(3):
            prism("light",rect(s*(4.17+j*.81),3.61+.37*j,.41,1.61,.17,-s*.49),2.39,.54)
        # The two wing edges interlock down the forehead of a single false face.
        panel("ichor",.78,[(.03,2.11),(.37,7.76),(2.53,10.08),(6.14,12.21),
              (10.26,13.51),(9.71,10.42),(11.51,11.03),(10.53,7.03),
              (11.91,5.71),(10.31,2.28),(5.11,-1.53),(2.21,-.93)],4.11,s)
        panel("shell",-1.18,[(.13,5.41),(2.74,9.98),(6.41,11.91),(10.57,14.33),
              (9.31,9.46),(11.69,10.54),(9.21,5.31),(7.32,2.43),(4.91,1.63)],2.63,s)
        for j in range(3):
            x,z = 7.18+j*1.06,10.73-j*2.34
            panel("ridge",-2.48,[(x-2,z-.63),(x+2.94,z+2.89),(x+1.81,z-.46),
                  (x+.42,z-1.79),(x+.77,z-.69),(x-2.33,z-2.68)],.91,s)
            panel("glow",-2.99,[(x-.48,z-.39),(x+2.37,z+2.06),(x+.71,z-.51),
                  (x+.98,z+.27)],.19,s)
        for j in range(3):
            x,z = 5.27+1.76*j,1.27+j*1.36
            panel("shell",-1.43+.08*j,[(x-2,z+1.46),(x+1.51,z+2.6),(x+1.49,z-.41),
                  (x-.71,z-3.54),(x-.18,z-1.19),(x-2.64,z-1.61)],2.61,s)
            panel("teal",-2.82,[(x-.72,z-.46),(x+1.02,z+1.78),(x+.41,z-.73),(x+.44,z+.21)],.19,s)
        panel("shell",2.83,[(.93,3.07),(3.18,9.81),(9.57,12.43),(8.81,8.31),
              (10.21,7.41),(7.73,3.91),(4.81,1.29)],1.39,s)
        for j in range(4):
            x,z = 2.81+1.67*j,7.11+.77*j
            panel("ridge",3.59-.11*j,[(x-1.19,z-3.73),(x-.87,z+.83),(x+1.51,z+2.19),
                  (x+.84,z-1.38),(x-1.11,z-4.79)],.79,s)
            panel("glow" if j%2 else "teal",4.04-.11*j,[(x-.87,z-3.07),(x+.17,z+.21),
                  (x+.91,z+1.19),(x+.11,z-1.32),(x+.17,z-.71)],.24,s)
        for k,(v,f) in parts.items():
            for i in range(first[k],len(v)):
                x,y,z = v[i]
                v[i] = (x,y+.24*(abs(x)-3),z)

    loft([("shell",-.97,0,.51,6.61,6.21,1.31),("ichor",2.37,0,.21,9.17,7.36,1.59),
          ("shell",7.21,0,-.03,9.47,7.24,1.41),("shell",9.88,0,.09,6.57,6.53,1.07),
          ("ridge",10.91,0,.21,3.31,3.64,.68)],"xy")
    prism("void",rect(0,2.74,13.69,6.32,2.47),-3.19,2.33)
    for s in SIDES:
        panel("shell",-3.43,[(.03,5.13),(.31,9.49),(4.29,10.74),(8.13,10.63),
              (8.71,7.14),(6.21,4.37),(3.27,5.12)],2.97,s)
        night_eye(s,3.78,-4.96,7.42-.41*s,6.41 if s<0 else 5.93,4.69 if s<0 else 3.83,s*1.48,s>0)
        if s>0:
            prism("glow",rect(3.84,7.04,.86,1.27,.29,.22),-5.19,.23)
            for j in range(2):
                prism("teal",rect(4.91+j*.71,7.17+.48*j,.32,.32,angle=.79),-5.21,.19)
        panel("ridge",-5.11,[(.21,8.91),(3.92,10.81),(8.17,11.49),(6.29,9.51),
              (3.27,9.43),(.86,7.62)],1.29,s)
        panel("teal",-5.82,[(.92,8.58),(3.73,10.21),(6.87,10.91),(4.01,9.81)],.17,s)
        panel("ichor",-4.84,[(.01,4.81),(2.11,5.74),(4.56,5.21),(7.92,6.46),
              (6.81,4.79),(4.21,4.38),(2.16,4.81)],1.44,s)
        panel("shell",-4.21,[(3.92,.31),(5.69,1.91),(7.83,5.71),(8.72,4.23),
              (6.51,.17),(3.77,-1.46)],2.01,s)
        panel("ridge",-5.21,[(4.21,.14),(7.67,3.81),(7.12,1.41),(4.01,-1.61)],.57,s)
        for j in range(3):
            fang(s*(5.01+.61*j),-4.73,1.27+.91*j,-1.43*s,.59,.71,"tooth",.61,-.51)
    panel("ridge",-4.32,[(-5.21,.87),(-2.19,-.02),(2.48,-.02),(5.21,.87),
          (4.03,-1.41),(1.77,-2.09),(-2.19,-1.91),(-4.81,-1.12)],2.31)
    panel("ichor",-5.47,[(-1.41,10.12),(.49,11.64),(.31,10.13),(1.38,9.61),
          (.57,8.16),(1.01,7.51),(-.39,5.36),(-.17,7.81),(-1.13,8.74)],1.14)
    panel("glow",-6.09,[(-.79,9.43),(.39,9.93),(-.07,8.77),(.54,8.12),(-.19,6.41),
          (.03,7.96),(-.61,8.68)],.21)
    for j in range(-5,6):
        x = j*.91
        fang(x,-5.02,4.77+.19*(j%2),-.16*x,-(1.01,1.74,2.13,1.43)[j%4],.86,"tooth",.61,-.43)
        fang(x+.13,-4.93,-.11+.04*x*x,-.14*x,1.41+.57*(j%3),.79,"tooth",.74,-.51)
        if j<5:
            fang(x+.43,-4.59,4.83,-.12*x,-1.34-.41*(j%2),.67,"enamel",.43,-.24)
    # Two feathery antennae meet over the seam.
    for s in SIDES:
        panel("ichor",-.91,[(.29,9.81),(1.14,12.19),(3.81,13.74),(4.51,13.67),
              (2.08,11.61),(1.73,9.78)],1.69,s)
        for j in range(3):
            x,z = 1.61+.89*j,11.43+.61*j
            panel("ridge",-1.76-.09*j,[(x-.44,z-.07),(x-.63,z+1.78),(x+.41,z+.94),
                  (x+1.69,z+.97),(x+.67,z+.07)],.74,s)
            panel("teal",-2.16-.09*j,[(x-.19,z+.19),(x-.41,z+1.16),(x+.24,z+.67),
                  (x+.82,z+.69)],.18,s)
        panel("shell",-5.34,[(.04,-.01),(2.81,-.07),(4.21,.59),(3.11,-1.54),
              (1.24,-2.43)],.74,s)
        panel("glow",-5.77,[(.49,-.31),(2.01,-.68),(3.13,-.39),(1.29,-1.58)],.23,s)
    # Uncoiled party horn curves toward the camera, then flares to one side.
    loft([("ichor",-4.12,-.41,2.27,1.51,1.49,.36),("glow",-5.94,-.31,2.02,1.21,1.26,.33),
          ("ichor",-6.91,.31,1.74,1.29,1.29,.34),("teal",-7.52,1.24,1.51,1.39,1.38,.36),
          ("shell",-8.57,3.54,1.29,1.51,1.47,.43),("glow",-9.02,4.83,1.39,1.86,1.68,.49),
          ("ridge",-10.21,7.03,1.93,4.29,3.67,1.01)])
    layers([("shell",-9.83,rect(6.89,1.91,4.53,3.92,1.04)),
            ("teal",-10.68,rect(7.17,1.98,4.83,4.22,1.13)),
            ("teal",-10.68,rect(7.17,1.98,3.91,3.41,.96)),
            ("ichor",-10.29,rect(7.02,1.94,3.26,2.79,.81))],"xz",face="void")


def gulp_gap(row):
    candy(row,ice=row["palette"]["Glow"][1:])
    # Through-hole with a masonry barrel, a recessed moonlit bevel and a luminous sill.
    def rim(r):
        return [(r*cos(a),7+r*sin(a)) for a in [(j+.5)*pi/8 for j in range(16)]]
    def well(steps):
        night_band([(role,y,rim(r)) for role,y,r in steps])
    well([("base",1.91,5.58),("base",1.41,6.04),("base",-1.42,6.04),
          ("belly",-1.94,5.71),("base",-2.07,4.29),("light",-1.91,3.74),
          ("belly",-1.37,3.41),("base",1.44,3.41),("light",1.91,3.86)])
    well([("ice",-1.86,4.41),("ice",-2.26,4.39),("ice",-2.28,3.87),("ice",-1.82,3.79)])
    # Each voussoir spans one joint. Small gaps expose the indigo underlayer.
    def block(role,a,r,y,d,outline):
        points = [((r+v)*cos(a)-u*sin(a),7+(r+v)*sin(a)+u*cos(a)) for u,v in outline]
        if d<1 and y<0:
            badge(role,y-d/2,points,d)
        else:
            prism(role,points,y,d)
    for j in range(16):
        a = j*pi/8
        block("base" if j%2 else "belly",a,5.16,.03,4.34,
              [(-.73,-.72),(.73,-.72),(1.12,.71),(.87,1.02),(-.87,1.02),(-1.12,.71)])
        block("light" if j%2==0 else "belly",a,5.16,-2.19,.41,
              [(-.61,-.61),(.61,-.61),(.94,.61),(.61,.83),(-.61,.83),(-.94,.61)])
        if j%2:
            block("base",a,5.16,-2.41,.23,rect(0,0,.91,.89,angle=pi/4))
            block("ice",a,5.16,-2.56,.18,rect(0,0,.51,.51,angle=pi/4))
        else:
            block("shade",a,5.16,-2.39,.21,[(-.71,.41),(.71,.41),(.51,.09),(0,-.21),(-.46,.11)])
    # Moss roots wind around the outer stones. Two little shoots lift off the top.
    for j in (0,3,4,5,8,9,15):
        a = j*pi/8
        block("shade",a,6.08,.04,4.61+.07*(j%2),[(-1.26,-.27),(1.23,-.24),(1.06,.32),
              (.31,.57),(-.91,.47)])
        block("shade",a,5.91,-2.36,.49,[(-1.19,.29),(-.64,.51),(.91,.36),
              (1.17,-.27),(.54,-.11),(.29,-.79),(-.21,-.31),(-.81,-.52)])
        block("belly",a,6.34,-1.83,1.31,rect(.22,.19,1.21,.47,angle=.11))
    for s in SIDES:
        panel("shade",.08,[(.21,13.07),(.91,14.14+s*.29),(2.37,14.28+s*.32),
              (1.89,13.51),(1.14,13.01)],1.34,s)
        panel("light",-.62,[(.51,13.21),(1.17,13.82+s*.24),(2.07,14.11+s*.29),
              (1.46,13.48)],.21,s)
        # Eyes rise from the lower rim, leaving the center open to the sky.
        x = s*1.58
        loft([("base",.63,x,4.31,2.29,2.61,.62),("base",-.74,x,4.71,2.86,3.07,.79),
              ("base",-1.92,x,4.74,2.87,3.16,.77),("belly",-2.37,x,4.76,2.67,2.94,.69),
              ("light",-2.61,x,4.91,2.53,2.54,.59)])
        eye(0,s,1.58,-2.69,4.91)
        prism("base",rect(s*2.37,3.41,1.79,1.04,.39,.16*s),-2.57,.59)
        blush(s,2.37,-2.82,3.42,1.31)
        for j in range(2):
            y = -1.34 if j==0 else 1.41
            u = s*(2.72+.63*j)
            loft([("base",-.37,u,y,2.19,1.92,.51),("belly",.04,u,y,2.43,2.31,.54),
                  ("base",1.29,u-s*.28,y+.21,1.46,1.42,.39)],"xy")
            prism("shade",rect(u,y+.12,2.01,1.98),.96,.41,"xy")
            for k in SIDES:
                prism("light",rect(u+k*.44,.31,.74,.69),y-.94,.83)
    prism("base",rect(0,3.19,2.19,1.39,.49),-2.46,.69)
    smile(-2.91,3.23,1.46)
    # A wish hangs from the keystone.
    box("light",0,-1.61,10.01,.23,.43,1.64)
    prism("base",rect(0,9.12,1.59,1.59,.17,pi/4),-1.64,.84)
    prism("ice",rect(0,9.12,1.21,1.21,angle=pi/4),-2.09,.29)
    badge("white",-2.27,rect(-.11,9.31,.38,.41,angle=pi/4))

    # The well telescopes forward, with two vanishing rings deep inside the pit.
    layers([(role,y,rim(r)) for role,y,r in [
        ("ichor",3.27,5.43),("shell",2.69,7.14),("shell",-.93,7.46),
        ("ichor",-3.19,7.16),("ridge",-4.59,6.87),("ichor",-5.19,5.89),
        ("void",-4.08,5.47),("void",-3.37,4.16)]],"xz",face="void")
    well([("ichor",-3.33,2.39),("ichor",-3.54,2.39),("ichor",-3.54,2.25),("ichor",-3.33,2.25)])
    prism("shell",rect(0,13.47,4.62,3.41,.87),.14,3.19)
    for j in range(16):
        a = j*pi/8
        k = (j*3)%5
        # Interleaved broken stones twist clockwise, like the blades of an iris.
        block("shell" if j%2 else "ichor",a,6.67,.09,5.84+.13*(j%2),
              [(-1.08,-.53),(.91,-.84),(1.71,.54),(1.04,1.16),(-.79,1.01),(-1.51,.39)])
        block("ridge" if j%2 else "shell",a,6.51,-3.84,3.71+.21*k,
              [(-1.33,-.89),(.71,-.84),(1.74,.42),(1.36,1.19+.39*k),(.09,.81),(-.78,1.41)])
        block("ichor",a,6.41,-5.63-.11*k,.69,
              [(-1.04,-.67),(.64,-.81),(1.47,.49),(1.11,1.01+.23*k),(.17,.47),(-.63,.71)])
        block("glow" if j%3 else "teal",a,6.41,-6.02-.11*k,.21,
              [(-.84,-.42),(.27,.03),(.04,.31),(1.23,.89+.18*k),(.49,.27),(.67,-.13)])
        if j%2:
            block("ridge",a,7.29,-.31,2.53,[(-1.17,-.33),(.71,-.39),
                  (2.13,2.11+.31*k),(.23,1.18),(-.44,1.67)])
            block("teal",a,7.36,-1.61,.31,[(-.37,.09),(1.47,1.69+.24*k),(.54,.31)])
        # Tangential offset puts the inner row halfway between the large wedges.
        for i in range(2):
            t = a+i*pi/16
            u,v = cos(t),sin(t)
            reach = (1.51,2.33,1.41,2.61,1.91)[(j+i)%5]
            fang(5.87*u,-5.21-.27*i,7+5.87*v,-reach*u-.48*v,.48*u-reach*v,
                 1.17,"tooth",.91,-.77+.46*i)
            if i:
                continue
            t += pi/32
            u,v = cos(t),sin(t)
            fang(5.31*u,-4.13,7+5.31*v,-1.49*u+.39*v,-.39*u-1.49*v,
                 .89,"enamel",.71,-.67)
    for s in SIDES:
        for j in range(2):
            x,y = 3.01+.69*j,-1.43+3.01*j
            panel("ichor",y,[(x-1.91,2.81),(x+.97,3.49),(x+2.37,.09),
                  (x+1.84,-1.41),(x-.98,-1.62),(x-1.69,-.51)],3.37,s)
            panel("shell",y-1.49,[(x-1.31,1.11),(x+.91,2.11),(x+2.39,.81),
                  (x+1.64,-1.21),(x-.87,-1.44)],1.29,s)
            for k in range(3):
                fang(s*(x-.61+k*.94),y-1.97,-.57,s*(k-1)*.54,-1.23-.46*(k%2),
                     1.01,"ridge",1.19,-1.33)
        # Two side-swept brows flank the cracked keystone.
        panel("ichor",-3.17,[(.19,12.71),(2.04,15.77),(5.31,16.94),
              (4.87,14.81),(7.21,14.96),(5.72,12.49),(3.49,11.49)],5.39,s)
        panel("ridge",-5.94,[(.41,13.39),(2.08,15.87),(6.14,17.59),
              (4.71,15.48),(6.97,15.32),(4.38,13.37)],1.71,s)
        night_eye(s,3.44,-6.83,14.13+s*.29,4.39 if s>0 else 3.46,2.19,s*1.27,s<0)
        panel("shell",-7.07,[(.96,14.28),(3.37,15.43+s*.29),(6.19,16.61),
              (5.51,15.34),(1.81,13.97)],1.14,s)
        if s<0:
            night_eye(s,6.48,-6.43,11.57,1.93,1.47,-.61,True)
    # A tiny moss-capped skip stone flies out on a broken arc of spray.
    for x,y,z,w in [(.21,-4.03,6.87,.27),(.63,-5.87,7.14,.39),(.83,-7.41,7.69,.52)]:
        prism("teal",rect(x,z,w,w,angle=.71),y,w)
    prism("ridge",rect(1.37,8.73,1.91,1.51,.44,-.33),-8.94,1.49)
    prism("shell",rect(1.39,8.71,1.57,1.24,.39,-.33),-9.71,.42)
    prism("teal",rect(1.53,9.29,1.39,.41,.13,-.33),-9.42,1.19)
    for s in SIDES:
        box("glow",1.39+.34*s,-9.98,8.64-.11*s,.19,.19,.36,angle=-.33)


def tippy_tuft(row):
    candy(row,ice=row["palette"]["Glow"][1:])
    # A jointed twig carries the whole bird on a single splayed foot.
    panel("base",-.31,[(-.53,.31),(.14,1.81),(-.62,3.89),(.44,4.21),
          (.91,1.71),(.39,.29)],.97)
    panel("shade",-.81,[(-.27,.44),(.39,1.82),(-.39,3.68),(.13,3.71),
          (.71,1.77),(.17,.46)],.32)
    prism("light",rect(.43,1.81,1.06,.63,.19,.21),-.31,1.18)
    for s in SIDES:
        web("shade",s,.24,.61,[(0,.26),(.41,.28),(1.79,-1.46),(1.61,-1.94),
            (1.03,-1.91),(.02,-.97)])
        prism("light",rect(s*1.39,.16,.73,.51,.14),-1.89,.61)
    blade("shade",0,[(-2.69,.36),(-1.06,.83),(.41,.57),(1.99,.36),
          (1.47,-.09),(-2.21,-.13)],.76)
    prism("light",rect(0,.17,.79,.57,.14),-2.48,.61)
    panel("shade",-.51,[(.43,1.83),(1.14,2.54),(1.89,2.43),(1.23,1.84)],.51)
    # Plump pear body with a bib of overlapping scalloped feathers.
    loft([("shade",3.01,0,.11,3.04,3.19,.93),("base",3.79,0,.14,5.62,4.83,1.27),
          ("base",5.26,0,.11,7.63,6.07,1.58),("base",8.41,0,0,8.01,6.03,1.54),
          ("base",9.63,0,.14,6.81,5.41,1.21),("shade",10.12,0,.17,4.53,3.92,.91)],"xy")
    loft([("belly",-.79,0,5.09,6.42,4.01,1.16),("belly",-2.41,0,5.04,5.84,3.57,1.14),
          ("belly",-3.16,0,5.19,4.36,2.96,.91)])
    for j in range(3):
        for i in range(j+1):
            x,z = (i-j*.5)*1.23,4.41+.63*j
            panel("light" if j%2==0 else "shade",-3.19-.09*j,[(x-.61,z+.41),
                  (x+.61,z+.41),(x+.51,z-.13),(x,z-.46),(x-.54,z-.14)],.49)
            if j==2:
                badge("belly",-3.69,rect(x,z+.08,.39,.39,angle=pi/4))
    for s in SIDES:
        # Swept shoulders end in three quills of different length.
        blade("base",s*3.72,[(-1.91,7.31),(.63,7.69),(2.66,6.28),(3.91,3.19),
              (1.14,3.83),(-.14,3.57),(-2.21,5.41)],1.61)
        for j in range(3):
            y = -1.59+1.31*j
            z = 5.21-.38*j
            blade("shade",s*(4.11-.11*j),[(y-.66,z+.61),(y+.21,z+1.91),(y+1.43,z+.56),
                  (y+1.92,z-1.41),(y+.29,z-.81)],1.29)
            blade("belly",s*(4.74-.11*j),[(y-.31,z+.53),(y+.29,z+1.31),(y+1.24,z+.01),
                  (y+1.44,z-.79),(y+.46,z-.34)],.21)
        # Stacked facial discs share a heart-shaped inner edge.
        x,z = s*1.87,7.62+.06*s
        loft([("shade",-1.53+.05*s,x,z,4.31,4.28,1.21),("shade",-2.89,x,z,4.39,4.41,1.29),
              ("belly",-3.34,x,z,4.18,4.16,1.19),("light",-3.68+.04*s,x,z,3.87,3.94,1.13)])
        prism("base",rect(x,z,3.37,3.43,.94),-3.74,.42)
        prism("ice",rect(x,z,3.01,3.08,.83),-4.01,.29)
        eye(4,s,1.87,-4.19,7.67)
        prism("light",rect(2.81*s,6.37,1.67,.91,.36,.18*s),-4.08,.69)
        blush(s,2.81,-4.34,6.39,1.21)
        panel("base",-3.36,[(.01,8.31),(1.39,9.49),(3.34,9.83),(1.97,10.31),(.01,10.11)],.93,s)
        panel("belly",-3.92,[(.11,8.88),(.39,9.78),(1.84,10.03),(.81,9.48)],.26,s)
        # Willow boughs hook up, fold over and trail outside the shoulders.
        panel("base",-.47,[(1.68,9.36),(2.91,11.38),(4.36,11.81),(5.76,10.91),
              (6.21,8.91),(5.77,7.13),(4.77,8.71),(4.21,9.86),(2.69,9.06)],2.29,s)
        panel("shade",-1.69,[(2.21,9.51),(3.27,11.34),(4.43,11.49),(5.64,10.64),
              (6.07,8.81),(5.73,7.41),(5.07,8.93),(4.39,10.26),(3.59,10.09)],.68,s)
        for j in range(2):
            u,h = 4.09+j*.91,9.94-.71*j+s*.27
            panel("shade",-1.03+j*.88,[(u-.21,h+.91),(u+.83,h+.31),(u+1.06,h-1.64),
                  (u+.41,h-3.03),(u-.31,h-1.28)],2.06,s)
            panel("belly",-2.11+j*.88,[(u+.01,h+.59),(u+.57,h+.19),(u+.86,h-1.31),
                  (u+.43,h-2.63),(u-.06,h-1.09)],.31,s)
            panel("ice",-2.31+j*.88,[(u+.23,h+.12),(u+.59,h-.94),(u+.43,h-2.31),
                  (u+.19,h-1.31)],.19,s)
        # A folded fan hangs below the mantle, each vane tipped in moon cream.
        for j in range(3):
            x,z = .59+1.12*j,3.43+.43*j
            panel("base",2.42-.24*j+.019*s,[(x-.56,z+2.71),(x+.76,z+2.13),(x+.91,z-.41),
                  (x+.31,z-1.23),(x-.56,z-.49)],2.39,s,shift=(-s*.39,1.11))
            panel("light",3.56-.24*j,[(x-.36,z+.47),(x+.87,z+.81),(x+.91,z-.47),
                  (x+.27,z-1.49),(x-.51,z-.61)],.69,s)
            panel("shade",3.84-.24*j,[(x-.43,z+1.44),(x+.78,z+1.07),(x+.67,z-.29),
                  (x+.31,z-.91),(x-.29,z-.49)],.33,s)
            u,h = .64+1.18*j,7.89-.39*j
            panel("shade",2.93-.31*j,[(u-.61,h+1.87),(u+.64,h+1.41),(u+1.24,h-.71),
                  (u+.74,h-2.14),(u-.39,h-1.21)],1.49,s)
            panel("belly",3.69-.31*j,[(u-.36,h+.61),(u+.44,h+.29),(u+.84,h-.77),
                  (u+.64,h-1.31),(u-.06,h-.71)],.31,s)
            panel("base",3.87-.31*j,[(u-.21,h+.93),(u+.39,h+1.31),(u+.76,h-.26),
                  (u+.51,h-.71)],.21,s)
        panel("light",-2.22,[(2.84,10.19),(3.41,11.14),(4.31,11.31),(4.81,10.89),
              (3.96,10.96)],.34,s)
        for j in range(2):
            prism("ice",rect(s*(3.71+.46*j),10.46+.09*j,.27,.27,angle=pi/4),-2.31,.28)
    prism("base",rect(0,6.88,1.71,1.51,.53),-3.92,1.03)
    loft([("shade",-4.18,0,6.91,1.69,1.34,.39),("light",-4.81,0,6.93,1.39,1.11,.36),
          ("light",-5.31,.06,6.39,.52,.67,.21)])
    panel("shade",-4.93,[(-.44,6.44),(.49,6.43),(.11,5.84)],.41)

    # The reflection rises on a hooked stilt, spreading long flight feathers.
    panel("ichor",-.31,[(-1.17,-.67),(-.57,1.56),(-1.91,4.41),(1.61,4.83),
          (2.26,2.31),(.91,.46),(1.11,-.74)],2.01)
    prism("shell",rect(0,-.41,4.73,2.19,.49),-.31,5.89)
    for j in range(-1,2):
        fang(j*1.39,-2.79,-.39,j*.87,-1.34+.24*j,1.39,"ridge",1.46,-2.14)
    loft([("ichor",2.23,0,.41,7.51,6.57,1.17),("shell",3.41,0,.21,9.63,8.61,1.51),
          ("shell",7.21,0,.19,11.24,8.24,1.91),("ichor",10.07,0,.13,10.21,8.51,1.43),
          ("shell",11.87,0,.21,7.91,6.14,1.41)],"xy")
    for s in SIDES:
        panel("ichor",.14,[(2.56,3.47),(2.97,11.69),(6.51,13.36),(6.17,10.89),
              (7.19,9.41),(6.41,5.36),(4.93,2.08)],8.36,s)
        for j in range(4):
            x,z = 4.23+.93*j,3.01+1.16*j
            h = 13.63+.92*j+.63*s
            panel("shell" if j%2 else "ridge",.91*j-1.69,[(x-1.39,z+2.54),(x+.16,z-.61),
                  (x+1.74,z+2.46),(x+2.41,h),(x+.47,h-2.79),(x-.14,h-5.37)],3.36,s,
                  shift=(.44*s,-.74))
            panel("ichor",.91*j-3.37,[(x-.39,z+2.14),(x+.24,z+.13),(x+1.47,z+2.81),
                  (x+2.14,h-1.29),(x+.78,h-3.44)],.76,s)
            panel("teal" if j%2 else "glow",.91*j-3.78,[(x+.14,z+1.41),(x+.89,z+3.47),
                  (x+.76,z+2.34),(x+1.81,h-2.81),(x+1.36,z+3.01)],.21,s)
        # Long split plumes fan down the back of the reflected bird.
        for j in range(3):
            x,h = .79+1.81*j,10.81-.31*j
            z = .03+1.04*j
            panel("ichor",3.43+.21*j+.024*s,[(x-.76,h+.47),(x+.91,h-1.11),(x+1.86,z+2.71),
                  (x+.79,z+3.31),(x+.49,z-.91),(x-.71,z+1.49)],2.77,s,shift=(-.21*s,1.24))
            panel("ridge",4.74+.21*j,[(x-.61,h-.61),(x+.94,h-2.17),(x+1.11,z+4.24),
                  (x+.47,z+1.11),(x-.31,z+4.91)],.91,s)
            panel("glow",5.23+.21*j,[(x-.37,h-2.01),(x+.61,h-2.91),(x+.41,z+2.64),
                  (x+.21,z+5.34),(x-.11,z+4.91)],.23,s)
        panel("shell",-3.66,[(.03,7.27),(.31,10.71),(4.36,11.97),(7.11,14.21),
              (6.07,9.89),(5.64,5.93),(4.33,3.01),(2.43,4.31)],3.44,s)
        panel("ridge",-5.31,[(.23,9.86),(3.06,11.21),(7.61,14.81),(6.21,10.67),
              (4.01,8.46),(1.19,8.23)],1.21,s)
        night_eye(s,3.47,-5.99,9.21-.43*s,4.69,3.41 if s>0 else 2.71,s*1.71,s<0)
        panel("ichor",-6.21,[(.29,10.39),(3.01,10.81),(6.89,13.36),(5.41,10.81),
              (2.14,9.41),(.81,9.39)],1.19,s)
        panel("glow",-6.87,[(1.31,10.03),(3.97,10.91),(5.11,11.79),(3.23,10.21)],.19,s)
        for j in range(3):
            x,z = 4.13+.77*j,5.16+.91*j
            panel("ridge",-5.39+.21*j,[(x-.61,z+1.16),(x+1.13,z+2.31),
                  (x+.86,z-.19),(x-.13,z-2.61)],1.21,s)
            panel("teal",-6.06+.21*j,[(x-.21,z+.91),(x+.64,z+1.74),(x+.01,z-.83)],.18,s)
    # Four sharp bill edges split around a recessed diamond-shaped gape.
    prism("void",[(0,.61),(4.71,4.54),(3.78,6.74),(0,9.41),(-3.78,6.74),(-4.71,4.54)],-4.69,2.83)
    for s in SIDES:
        panel("shell",-6.23,[(.01,8.04),(.01,10.03),(2.67,8.01),(4.96,5.81),
              (4.73,4.09),(3.41,5.79)],2.03,s)
        panel("ridge",-7.17,[(0,8.14),(0,9.71),(3.27,7.23),(4.39,5.54),(2.09,7.14)],.69,s)
        panel("shell",-5.96,[(.01,.06),(.01,1.83),(4.91,5.24),(4.36,2.76),
              (2.91,1.31)],2.23,s)
        panel("ridge",-7.01,[(0,-.51),(0,1.39),(4.36,4.13),(3.36,2.03)],.73,s)
        for j in range(5):
            x = .47+.77*j
            fang(s*x,-6.91,8.41-.69*x,-s*.48,-1.29-.74*(j%2),.93,"tooth",.84,-.46)
            fang(s*(x+.16),-6.66,1.46+.71*x,-s*.49,1.03+.69*((j+1)%2),.86,"tooth",.79,-.61)
            fang(s*x,-6.29,8.19-.63*x,-s*.94,-1.47,.67,"enamel",.53,-.06)
    prism("ridge",[(0,10.51),(1.74,8.82),(0,7.53),(-1.74,8.82)],-7.44,1.74)
    panel("teal",-8.38,[(0,10.46),(1.14,8.81),(0,8.17),(-1.14,8.81)],.31)
    panel("glow",-7.51,[(-1.01,1.87),(0,1.24),(1.01,1.87),(0,.01)],.31)
    # The smaller upside-down owl drops bill first onto its reflection.
    loft([("shell",10.84,0,-4.31,4.49,4.31,1.17),("shell",12.21,0,-4.16,6.69,5.57,1.31),
          ("ichor",14.71,0,-3.68,6.29,5.14,1.21),("ridge",16.17,0,-3.24,3.53,3.69,.81)],"xy")
    for s in SIDES:
        panel("shell",-4.11,[(1.94,12.21),(3.63,13.64),(4.19,16.71),
              (2.54,15.83),(1.53,14.54)],3.71,s)
        panel("ridge",-6.06,[(2.11,12.49),(3.41,14.01),(3.86,16.31),
              (2.24,14.66)],.73,s)
        panel("ichor",-6.36,[(.19,12.54),(2.21,11.34),(3.89,10.71),
              (2.77,13.41),(1.21,14.41)],1.64,s)
        night_eye(s,1.56,-7.14,12.97+.16*s,2.54,2.24,-s*.79,s>0)
        panel("glow",-7.48,[(.49,12.01),(2.44,11.29),(3.36,11.19),(1.67,12.04)],.21,s)
        panel("shell",-3.51,[(.18,15.64),(.89,16.91),(.63,17.97),
              (1.67,17.43),(1.51,16.47),(1.07,15.39)],1.37,s)
        # The inverted bird's toes curl away from the collision.
        for j in range(2):
            fang(s*(1.21+.14*j),-3.49,17.46,s*(.91-j*1.74),.98+.41*j,
                 .71,"ridge",.97,-1.31)
        panel("ridge",-6.23,[(.04,14.31),(1.91,14.66),(1.06,15.79)],1.14,s)
        panel("teal",-6.84,[(.53,14.58),(1.41,14.79),(1.07,15.31)],.22,s)
    prism("ridge",[(0,10.46),(1.04,11.91),(0,12.53),(-1.04,11.91)],-7.59,1.47)
    panel("glow",-8.39,[(0,10.46),(.71,11.87),(0,12.17),(-.71,11.87)],.29)
    for s in SIDES:
        panel("teal",-8.18,[(.57,10.49),(1.61,10.91),(1.31,10.51),(2.13,10.17)],.34,s)


def moon_colors(row):
    candy(row,ice=row["palette"]["Glow"][1:])
    palette["ink"] = palette["iris"]
    palette["iris"] = palette["shade"].rstrip("*")


def moon_eye(kind,s,x,y,z,w,h):
    # Scale the entire socket, including the two reflections, around its lens.
    offsets = {key:len(parts[key][0]) for key in ("","_Glow")}
    eye(kind,s,0,0,0)
    for key,start_at in offsets.items():
        verts = parts[key][0]
        for i in range(start_at,len(verts)):
            u,v,t = verts[i]
            verts[i] = (s*x+w*u,y+v*min(w,h),z+h*t)


def swaykin(row):
    moon_colors(row)
    # Three bowed roots share a knot. The far foot trails the other two.
    for s in SIDES:
        y = -.61-.84*s
        lift = .43 if s<0 else 0
        loft([("shade",lift,s*5.46,y-.28,1.79,2.18,.49),
              ("base",lift+.61,s*5.37,y-.27,2.09,2.34,.56),
              ("base",1.56,s*5.01,y,1.19,1.21,.33),
              ("base",4.83,s*5.36,y,1.37,1.56,.37),
              ("shade",7.19,s*4.91,y+.21,1.87,1.91,.41),
              ("base",9.17,s*3.43,y+.37,1.96,1.83,.44),
              ("base",10.41,s*.63,-.11,2.19,1.93,.46)],"xy")
        for j in range(2):
            x = s*(5.02+.94*j)
            prism("belly",rect(x,lift+.41,.93,.81,.19),y-1.23+.26*j,1.34)
            prism("light",rect(x,lift+.31,.64,.44,.11),y-1.89+.26*j,.27)
        for x,z,d in [(5.13,2.31,1.69),(4.91,7.16,2.19)]:
            prism("belly",rect(s*x,y+.09,z*.06+d-.33,d+.16,.29),z,.59,"xy")
            prism("light",rect(s*x,y+.09,z*.06+d-.21,d+.26,.31),z+.11,.21,"xy")
        panel("shade",y-.69,[(4.93,2.54),(5.17,4.64),(4.61,6.89),
              (5.29,6.93),(5.77,4.74),(5.26,2.56)],.42,s)
        panel("light",y-.94,[(5.32,3.34),(5.29,4.97),(5.51,5.39),(5.61,4.63)],.17,s)
        panel("base",y,[(5.01,5.96),(6.13,6.24),(7.01,7.51),(6.83,5.96),
              (5.03,4.63)],.94,s)
        for j in range(2):
            x,z = 6.28+.65*j,6.31+.66*j
            panel("shade",y-.37*j,[(x-.23,z),(x+.69,z-.29),(x+.99,z-1.11),
                  (x+.66,z-2.18+.39*j),(x-.06,z-1.47)],.91,s)
            panel("belly",y-.49-.37*j,[(x,z-.23),(x+.61,z-.66),
                  (x+.61,z-1.78+.37*j),(x+.14,z-1.11)],.21,s)
        panel("shade",y-.55,[(.26,9.69),(2.71,10.17),(4.76,8.71),
              (5.16,7.34),(4.17,7.67),(3.24,8.76)],.73,s)
        panel("belly",y-.97,[(2.09,9.71),(3.27,9.59),(4.76,7.84),(3.44,8.84)],.27,s)
        prism("ice",rect(s*3.96,8.81,.46,.46,angle=pi/4),y-1.14,.21)
    loft([("shade",.01,-.81,4.36,2.54,2.97,.64),("base",.86,-.59,4.47,2.56,2.88,.51),
          ("base",2.18,0,4.84,1.31,1.61,.33),("shade",6.47,.39,4.13,1.84,1.93,.51),
          ("base",8.38,.21,2.67,2.01,2.42,.43),("base",10.32,0,.41,2.24,2.37,.51)],"xy")
    for z,y in [(1.49,4.67),(5.74,4.26)]:
        prism("belly",rect(.21,y,2.37,2.41,.47),z,.51,"xy")
    for s in SIDES:
        panel("shade",.69-.81*s,[(.23,9.79),(2.91,9.83),(4.79,8.34),
              (5.03,7.63),(3.04,8.69)],1.91,s)
        panel("belly",1.69-.81*s,[(1.09,9.66),(2.89,9.47),(4.43,8.21)],.27,s)
        panel("shade",5.34,[(.03,2.07),(.67,2.74),(1.27,5.81),(.26,5.16)],.74,s)
        panel("light",5.77,[(.21,2.69),(.53,3.14),(.97,5.16)],.27,s)
        prism("belly",rect(-.81+.64*s,.47,1.13,.87,.24),3.11,1.14)
    # The crown sprouts above a brass swivel.
    for s in SIDES:
        panel("shade",.31,[(0,9.71),(2.03,10.19),(3.36,12.18+.51*s),
              (1.27,11.98+.41*s),(.19,11.09)],1.49,s)
        panel("belly",-.48,[(.34,10.09),(1.36,11.61+.34*s),(2.91,11.98+.42*s),
              (1.81,10.74)],.21,s)
        panel("light",-.62,[(.61,10.28),(1.31,11.19),(2.26,11.67+.34*s)],.17,s)
    prism("base",rect(0,10.21,3.11,1.79,.47),-.23,2.77)
    prism("belly",rect(0,10.23,2.19,1.36,.38),-1.67,.51)
    prism("ice",rect(0,10.24,.81,.81,angle=pi/4),-1.99,.39)
    # Tilt just the hanging seed. The upper eye sits between the two lower corners.
    offsets = {k:len(parts[k][0]) for k in ("","_Glow")}
    box("light",0,-.53,8.81,.63,.72,2.21)
    prism("shade",rect(0,8.52,1.19,.47,.14),-.53,1.32)
    loft([("shade",1.41,0,-.59,2.46,2.24,.54),("base",2.21,0,-.59,5.13,4.16,1.14),
          ("base",3.49,0,-.58,6.23,4.87,1.09),("base",5.37,0,-.58,5.87,4.64,.93),
          ("shade",6.84,0,-.53,4.11,3.69,.86),("belly",7.46,0,-.56,2.67,2.43,.49)],"xy")
    loft([("ice",-1.69,0,4.43,6.06,5.46,1.56),("ice",-2.83,0,4.41,5.87,5.24,1.41),
          ("ice",-3.21,0,4.34,5.29,4.85,1.27)])
    loft([("belly",6.76,0,-.67,4.91,4.16,.79),("light",7.11,0,-.67,5.13,4.36,.83),
          ("shade",7.69,0,-.61,3.19,2.91,.71),("base",7.83,0,-.61,1.89,1.91,.41)],"xy")
    for s in SIDES:
        blade("ice",s*2.77,[(-1.86,3.19),(-1.81,5.27),(-.54,6.24),(.61,5.36),
              (1.16,3.71),(-.51,2.63)],.76)
        prism("light",rect(s*2.86,4.37,.34,3.41,.11,-s*.09),-1.96,.67)
        prism("light",rect(s*1.39,4.11,2.54,2.47,.69),-3.19,.42)
        moon_eye(4,s,1.39,-3.42,4.14,.94,.93)
        blush(s,1.87,-3.29,2.96,.93)
        panel("light",-3.26,[(.91,6.13),(1.36,6.59),(2.33,6.89),(1.97,6.18),
              (1.28,5.66)],.42,s)
        for j in range(2):
            prism("white",rect(s*(1.43+.53*j),5.59-.16*j,.24,.24,angle=pi/4),-3.33,.24)
        panel("ice",1.79,[(.24,2.12),(1.84,3.37),(1.74,5.13),(.21,6.59)],.73,s)
        panel("light",2.21,[(.39,2.91),(1.49,3.91),(.39,5.81)],.27,s)
    prism("belly",rect(0,5.96,2.01,1.91,.54),-3.27,.39)
    moon_eye(0,1,0,-3.51,5.97,.69,.68)
    smile(-3.37,3.04,1.13)
    prism("light",rect(0,-.81,4.43,4.38,.89),2.01,.49,"xy")
    prism("shade",rect(0,-.84,3.74,3.74,.67),1.56,.54,"xy")
    prism("ice",rect(0,1.06,.94,.94,angle=pi/4),-.97,1.21)
    for k,first in offsets.items():
        verts = parts[k][0]
        for i in range(first,len(verts)):
            x,y,z = verts[i]
            verts[i] = (x*.995+(9.61-z)*.098,y,9.61+(z-9.61)*.995+x*.098)

    # The cast shadow stands up behind the lamp, walking on its knuckles.
    loft([("ichor",-.46,-.57,4.19,4.31,4.63,.81),("shell",3.69,0,4.39,3.71,4.31,.69),
          ("ichor",8.67,0,2.29,6.43,6.91,1.11),("shell",11.19,0,1.46,9.37,7.43,1.33),
          ("shell",14.71,-.61,1.06,6.31,5.79,1.38)],"xy")
    for s in SIDES:
        y = -.63-.86*s
        panel("ichor",y+.59,[(3.57,-.44),(7.59,-.51),(6.91,3.27),(8.64,4.19),
              (8.01,8.31),(5.31,11.46),(.31,12.11),(.41,8.39),(3.49,6.21)],5.77,s)
        for j in range(3):
            x = 4.11+1.48*j
            z = .54+.37*(j%2)
            prism("shell",rect(s*x,z,1.81,2.41,.48,-s*.14),y-1.61,3.14)
            fang(s*x,y-2.71,z+.18,s*(j-1)*.73,-1.69,1.46,"ridge",1.29,-2.09)
            panel("glow",y-3.24,[(x-.43,z+.91),(x+.31,z+.84),(x+.11,z+.26)],.24,s)
            x,h = 5.21+j*1.06,8.66+j*1.11+.44*s
            panel("shell" if j!=1 else "ridge",y-1.73+j*.41,[(x-.94,1.31+j),
                  (x+.41,2.11+j),(x+1.13,h-2.41),(x+1.91,h),(x+.19,h-1.63),
                  (x-.51,h-1.36)],2.63,s)
            panel("teal" if j%2 else "glow",y-3.14+j*.41,[(x-.46,2.53+j),
                  (x+.36,h-2.29),(x+1.33,h-.96),(x+.71,h-2.66)],.19,s)
        panel("shell",.19,[(.13,9.67),(4.73,10.61),(6.96,14.61+.87*s),
              (4.27,13.53),(3.66,16.97-.91*s),(1.79,14.31),(.17,14.03)],4.61,s)
        panel("ridge",-2.19,[(1.07,11.04),(3.63,12.34),(6.36,14.14+.79*s),
              (4.69,11.33),(2.47,10.51)],.71,s)
        panel("glow",-2.61,[(1.73,11.11),(3.71,12.19),(5.53,13.37+.64*s),
              (3.78,11.71)],.23,s)
    prism("ichor",rect(-.34,12.47,7.69,5.61,1.59,.08),-1.44,4.69)
    night_eye(-1,1.97,-3.84,12.47,3.53,3.11,-1.37)
    night_eye(1,1.67,-3.84,13.12,2.27,1.91,.49,True)
    night_eye(1,.19,-3.86,14.44,1.43,1.11,.28,True)
    for s in SIDES:
        panel("shell",-4.11,[(0,13.38),(1.67,14.64),(4.43,15.81+.89*s),
              (3.71,13.97+.76*s),(.14,12.91)],1.16,s)
        panel("ridge",-4.71,[(.13,13.19),(2.61,14.61+.47*s),(3.69,14.86+.67*s),
              (2.41,13.93+.41*s)],.28,s)
    # Split bark ridges continue over the shoulder blades and down the back.
    for s in SIDES:
        for j in range(3):
            x,z = 1.04+1.54*j,7.46-.87*j
            y = 5.61-.92*j
            panel("shell",y,[(x-.89,z-2.31),(x+.91,z-.24),(x+1.61,z+2.61),
                  (x+1.39,z+6.96+.54*s),(x-.39,z+4.81)],2.11,s)
            panel("ridge",y+1.16,[(x-.43,z-1.21),(x+.79,z+.61),
                  (x+1.21,z+6.13+.51*s),(x-.14,z+4.46)],.61,s)
            panel("teal" if j==1 else "glow",y+1.54,[(x-.21,z-.41),(x+.51,z+1.34),
                  (x+.86,z+5.19+.43*s)],.29,s)
        blade("ridge",s*6.91,[(-1.53,2.71),(1.53,3.14),(3.76,8.13),
              (1.61,7.19),(.61,9.37)],1.89)
        blade("glow",s*7.94,[(-.91,3.19),(1.14,4.03),(3.14,7.61),(.69,5.84)],.36)
        panel("ridge",6.19,[(.03,.31),(1.66,1.63),(2.03,5.64),(.14,4.43)],1.31,s)
        panel("glow",6.94,[(.31,.97),(1.36,2.31),(1.61,4.81)],.29,s)
    # Hinges remain high as the trapdoor falls away from the black throat.
    prism("shell",rect(.29,5.31,8.71,9.49,1.41),-.69,6.93)
    prism("void",rect(.34,4.66,8.24,8.71,1.18),-3.91,1.54)
    loft([("ridge",8.31,.19,-1.17,9.61,7.91,1.16),("shell",9.31,0,-1.19,10.46,8.31,1.37),
          ("ichor",10.57,0,-1.16,6.71,6.96,1.09)],"xy")
    for s in SIDES:
        panel("ichor",-4.93,[(3.26,1.03),(4.71,.37),(5.31,8.71),
              (3.29,9.06),(3.96,5.84)],2.23,s)
        panel("ridge",-6.01,[(3.66,1.46),(4.09,6.03),(3.59,8.51),(4.98,8.91),
              (4.69,5.24)],.72,s)
        panel("teal",-6.44,[(4.16,3.67),(4.46,6.16),(4.01,8.23),(4.63,7.86),
              (4.63,5.73)],.21,s)
        prism("shell",rect(s*4.26,8.47,2.51,2.67,.51),-5.41,2.74)
        prism("glow",rect(s*4.26,8.47,1.36,1.36,.33),-6.84,.35)
        prism("void",rect(s*4.26,8.47,.81,.81,.21),-7.06,.21)
        for j in range(4):
            fang(s*3.89,-5.49,2.51+1.37*j,-s*(.71+.56*(j%2)),.39*s,.91,
                 "enamel",.69,-.29)
    prism("shell",rect(.21,.43,9.73,2.37,.61,.09),-3.19,7.59)
    prism("ridge",rect(.29,.33,8.41,1.77,.49,.09),-6.81,1.26)
    panel("glow",-7.49,[(-3.17,.34),(.16,-.43),(3.67,.91),(.21,.26)],.21)
    prism("shell",rect(0,8.91,8.13,1.76,.46),-5.41,2.21)
    for j in range(-4,5):
        x = j*.83
        fang(x,-5.87,8.31,-x*.14,-1.67-.89*(j%2)-.31*sin(j),.91,"tooth",.97,-.81)
        fang(x+.22,-6.44,1.31+.09*x,-.23,1.31+.96*((j+1)%2),.83,"tooth",.94,-.61)
        fang(x,-5.06,8.13,.11,-2.19-.49*cos(j),.69,"enamel",.61,-.19)
    # A swallowed spark bounces back out in three hiccups.
    for j in range(3):
        x,z = .31+.61*j,3.11+1.21*j
        a = 1.07-.24*j
        prism("glow",rect(x,z,a,a,.21*a,.49),-6.61-.54*j,a)
        prism("teal",rect(x,z,a*.56,a*.56,angle=.49),-6.74-.54*j-a*.49,.31)
    for s in SIDES:
        panel("teal",-6.57,[(.31,8.71),(1.71,9.31),(2.36,9.01),(3.61,9.73),
              (2.39,8.63),(1.69,8.91)],.26,s)


def yawn_ferry(row):
    moon_colors(row)
    # Planks bend up at both ends. Leave a well between the two gunwales.
    loft([("light",-.63,0,0,8.11,2.49,.61),("belly",.07,0,0,11.41,4.06,1.09),
          ("shade",1.19,0,0,12.64,4.17,1.39),("base",2.31,0,0,15.23,5.21,1.73),
          ("base",2.71,0,0,15.61,5.39,1.71)],"xy")
    loft([("shade",-.71,0,0,8.19,2.61,.49),("base",-.46,0,0,9.69,3.34,.71),
          ("base",.26,0,0,12.23,4.61,1.27),("shade",.91,0,0,13.41,4.81,1.26)],"xy")
    for t in SIDES:
        panel("light",t*2.36,[(-6.37,1.61),(-3.63,.39),(3.63,.39),(6.37,1.61),
              (5.61,.47),(3.46,-.16),(-3.46,-.16),(-5.61,.47)],.31)
        for j in range(-2,3):
            prism("ice",rect(1.21*j,.81,.81,.24,.09),t*2.63,.31)
        y = t*2.43
        panel("base",y,[(-7.11,2.11),(-7.46,4.37),(-4.31,3.71),(4.31,3.71),
              (7.46,4.37),(7.11,2.11),(4.67,1.24),(-4.67,1.24)],.89)
        panel("shade",y+t*.38,[(-6.73,3.64),(-4.17,3.23),(4.17,3.23),(6.73,3.64),
              (6.11,3.03),(3.94,2.69),(-3.94,2.69),(-6.11,3.03)],.33)
        panel("light",y,[(-6.89,4.71),(-4.21,4.01),(4.21,4.01),(6.89,4.71),
              (6.81,4.24),(4.09,3.53),(-4.09,3.53),(-6.81,4.24)],1.19)
        panel("belly",y+t*.31,[(-5.71,1.96),(-2.94,1.51),(2.94,1.51),(5.71,1.96),
              (4.13,1.01),(2.46,.62),(-2.46,.62),(-4.13,1.01)],.39)
        for i in range(-3,4):
            x = i*1.54
            prism("ice" if i%2 else "light",rect(x,2.13+.07*abs(i),.54,.54,angle=pi/4),
                  y+t*.51,.31)
    for i in (-1,1):
        prism("shade",rect(i*2.71,0,1.63,4.26,.34),3.01,.71,"xy")
        prism("belly",rect(i*2.71,0,1.81,4.47,.39),3.41,.29,"xy")
        prism("light",rect(i*2.71,0,.31,4.46),3.57,.11,"xy")
    for s in SIDES:
        # Scroll tips roll inward around luminous portholes.
        panel("base",0,[(4.24,1.21),(6.36,1.21),(8.67,2.24),(9.86,4.49),(9.77,6.79),
              (8.38,8.21),(6.29,8.21),(4.71,6.81),(4.71,5.21),(6.17,3.39)],4.77,s)
        panel("shade",0,[(5.61,1.44),(8.69,2.71),(9.41,4.56),(9.41,6.66),
              (8.06,7.91),(6.39,7.91),(5.01,6.63),(5.16,5.04),(7.63,4.31),
              (7.71,3.41)],5.18,s)
        panel("belly",0,[(5.91,1.51),(8.44,2.93),(9.11,4.49),(8.87,6.86),
              (7.69,7.69),(6.28,7.46),(5.41,6.46),(6.09,5.03),(7.91,4.89),
              (8.04,3.79)],5.51,s)
        panel("light",0,[(7.09,2.51),(8.51,4.17),(8.71,6.36),(7.79,7.33),
              (6.36,7.29),(5.61,5.94),(6.39,4.71),(7.89,4.46)],5.74,s)
        prism("base",rect(s*6.81,5.77,3.96,3.83,1.08),-2.78,.81)
        prism("ice",rect(s*6.81,5.77,3.59,3.53,1.03),-3.23,.34)
        moon_eye(4,s,6.81,-3.44,5.74,1.35,1.31)
        prism("light",rect(s*7.89,4.13,1.97,.99,.39,.23*s),-3.29,.84)
        blush(s,7.91,-3.59,4.14,1.47)
        prism("shade",rect(s*6.91,5.84,2.68,2.56,.77),2.96,.36)
        prism("ice",rect(s*6.91,5.84,1.73,1.71,.49),3.18,.24)
        panel("base",3.34,[(6.31,6.34),(7.17,6.54),(7.64,6.01),(7.24,5.46),
              (6.81,5.77),(7.19,5.96)],.21,s)
        blade("shade",s*9.69,[(-2.17,4.31),(-1.76,6.81),(.06,7.61),
              (1.69,6.79),(2.19,4.34),(.01,2.39)],.91)
        blade("light",s*10.21,[(-1.91,4.47),(.01,7.13),(1.89,4.41),(.01,2.91)],.29)
        blade("ice",s*10.39,[(-1.21,4.56),(.01,6.41),(1.19,4.51),(.01,3.54)],.21)
        # Paired willow sprigs and moonlit leaves decorate the oarlocks.
        for j in range(2):
            x,z = 7.67+.86*j,7.69-.81*j
            panel("shade",-.14+j*.47,[(x-.31,z-.41),(x+.53,z+1.26),(x+2.21,z+1.84-.79*j),
                  (x+1.19,z+.21)],1.66,s)
            panel("ice" if not j else "light",-.98+j*.47,[(x,z-.11),(x+.69,z+1.04),
                  (x+1.88,z+1.63-.77*j),(x+.86,z+.34)],.33,s)
        box("belly",s*2.91,-3.49,3.74,.59,1.14,4.16,angle=s*.89)
        prism("light",rect(s*1.41,4.99,1.17,.91,.31,-s*.43),-3.51,1.31)
        prism("shade",rect(s*3.21,3.61,1.66,1.66,.43),-3.17,2.11)
        prism("light",rect(s*3.21,3.61,1.14,1.14,.31),-4.34,.46)
        prism("ice",rect(s*3.21,3.61,.64,.64,angle=pi/4),-4.66,.29)
        leaf = [(3.76,3.16),(5.91,3.11),(8.07,1.83),(9.81,-.53),
                (7.06,-.83),(5.11,-.04),(4.16,1.31)]
        panel("base",-4.01,leaf,.94,s)
        panel("shade",-4.51,[(3.96,3.01),(5.86,2.89),(7.96,1.66),(9.43,-.36),
              (7.09,-.56),(5.31,.16),(4.37,1.43)],.34,s)
        panel("ice",-4.74,[(4.27,2.76),(5.91,2.54),(7.66,1.51),(9.16,-.27),
              (7.11,-.27),(5.56,.36),(4.61,1.56)],.19,s)
        panel("light",-4.87,[(4.01,3.06),(6.33,1.56),(8.86,-.09),
              (6.49,1.04),(4.37,2.34)],.16,s)
        for j in range(3):
            x,z = 5.31+.81*j,2.04-.51*j
            panel("shade",-4.94,[(x,z),(x+.14,z+.56),(x+.41,z-.21),
                  (x+.19,z-.96)],.14,s)
    # A sleepy little yawn in the center of the bow.
    prism("belly",rect(0,2.37,2.38,1.94,.66),-3.01,.51)
    prism("ink",rect(0,2.41,1.21,1.39,.43),-3.31,.29)
    badge("cheek",-3.49,rect(0,2.06,.73,.39,.14))
    badge("white",-3.51,rect(-.29,2.79,.24,.16,angle=.41))

    # The keel unhinges in a long scoop below the passengers.
    loft([("ichor",-.91,0,-.36,13.61,6.49,1.41),("shell",1.19,0,-.39,18.36,8.31,1.69),
          ("shell",4.61,0,-.26,18.91,8.61,1.33),("ridge",5.39,0,-.21,17.43,8.41,1.11)],"xy")
    prism("void",rect(.11,1.06,17.81,9.31,2.16),-3.79,2.46)
    panel("ichor",-2.56,[(-9.81,3.54),(-7.06,-3.53),(-4.91,-4.81),(4.91,-4.81),
          (7.41,-3.33),(9.81,3.54),(6.14,-1.97),(3.91,-2.64),(-4.29,-2.64),
          (-6.16,-1.81)],7.91)
    panel("shell",-6.49,[(-9.13,2.01),(-6.93,-3.51),(-4.13,-4.47),(4.03,-4.47),
          (7.07,-3.27),(9.19,2.11),(6.23,-1.53),(3.76,-2.59),(-4.24,-2.59),
          (-6.11,-1.69)],1.84)
    panel("ridge",-7.47,[(-6.61,-2.54),(-3.21,-3.09),(3.61,-3.09),(6.57,-2.37),
          (4.31,-4.14),(-4.81,-4.14)],.53)
    for s in SIDES:
        panel("glow",-7.81,[(.11,-3.76),(2.81,-3.33),(5.91,-2.86),(4.11,-3.69)],.24,s)
        # Prows uncurl into hooked beaks above two uneven eye sockets.
        panel("ichor",0,[(4.06,2.46),(4.09,8.43),(6.81,10.37),(8.36,11.89+.67*s),
              (11.49,10.19),(12.37,7.31),(10.81,8.41),(10.39,1.49),(7.36,-.46)],7.81,s)
        panel("shell",-3.67,[(4.63,3.46),(4.71,7.19),(8.39,11.76+.66*s),
              (11.04,9.84),(12.43,6.76),(9.81,8.31),(8.66,5.51),(9.31,2.71)],2.91,s)
        panel("ridge",-5.17,[(4.11,5.61),(6.43,9.77),(8.61,11.97+.61*s),
              (11.61,9.41),(9.01,10.11),(7.36,6.71)],1.11,s)
        night_eye(s,7.16,-5.61,6.79+s*.47,4.19,3.19-s*.61,s*1.81,s<0)
        panel("ichor",-6.09,[(4.34,6.93),(6.63,8.14+.61*s),(9.73,10.26+.49*s),
              (8.26,8.17+.61*s),(5.91,6.87+.49*s)],.91,s)
        panel("teal",-6.59,[(5.49,7.39+.43*s),(9.26,9.77+.54*s),(7.61,8.14+.46*s)],.24,s)
        # The oars fold into a fan of fingers gripping the lower rail.
        panel("ichor",-4.39,[(.69,5.69),(2.31,6.14),(7.44,4.43),(11.91,.67),
              (10.34,-1.99),(6.89,-2.09),(6.48,2.37),(1.03,4.41)],2.23,s)
        for j in range(3):
            x,h = 6.91+1.41*j,4.87-.34*j
            panel("shell",-5.43+.26*j,[(x-1.31,h-.19),(x+.44,h+.47),(x+1.87,h-2.34),
                  (x+1.51,-1.04),(x-.36,-2.26-.61*(2-j)),(x+.09,.89)],2.41,s)
            panel("ridge",-6.71+.26*j,[(x-.87,h-.33),(x+.39,h+.07),(x+1.48,1.69),
                  (x+.79,-.77),(x+.23,1.69)],.64,s)
            panel("glow" if j%2 else "teal",-7.11+.26*j,[(x-.26,h-.56),
                  (x+.19,h-.47),(x+1.19,1.73),(x+.96,.69)],.21,s)
            fang(s*(x+.71),-6.17+.26*j,-.61,-1.41*s,-2.61+.41*j,1.11,"ridge",1.49,-1.41)
        for j in range(4):
            x = 5.13+1.47*j
            panel("ridge",3.94+.11*j,[(x-1.23,3.16),(x+.61,4.19),(x+1.49,8.49+.43*j),
                  (x+.26,7.04),(x-.31,8.19)],1.01,s)
            panel("glow",4.51+.11*j,[(x-.41,4.29),(x+.41,5.04),(x+.21,6.87)],.31,s)
    prism("shell",rect(0,4.71,14.63,2.31,.51),-5.63,2.44)
    panel("ridge",-6.86,[(-7.01,5.61),(-3.46,4.31),(2.61,4.09),(7.21,5.39),
          (4.81,5.81),(-3.91,5.96)],.71)
    for j in range(-7,8):
        x = .84*j
        fang(x,-6.29,3.94+.04*abs(j),-.07*x,-1.31-.93*(j%2)-.34*sin(j),.94,"tooth",1.04,-.84)
        fang(x+.19,-6.81,-2.84+.54*max(0,abs(j)-4),-.11*x,1.13+.96*((j+1)%2),
             .86,"tooth",.87,-.69)
        fang(x,-5.59,3.71,-.29,-1.74-.66*cos(j),.86,"enamel",.71,-.39)
        if j%2:
            prism("teal",rect(x,5.16,.57,.57,angle=.71),-7.29,.26)
    # Three passengers caught at different points of the same sleepy flop.
    for j,(x,h,a) in enumerate([(-3.51,8.26,.58),(-.36,10.56,-.09),(3.26,8.74,-.67)]):
        y = -1.83+.44*j
        loft([("shell",4.94,x,y,3.89,3.96,.81),("ichor",6.01,x,y,3.67,3.43,.63),
              ("void",h-.31,x+sin(a),y,2.16,2.44,.51)],"xy")
        prism("ichor",rect(x,h,3.61,4.37,1.04,a),y,3.53,bevel=.29)
        prism("void",rect(x,h,3.14,3.71,.89,a),y-1.81,.57)
        for s in SIDES:
            u,z = x+.73*s*cos(a),h+.39+s*.73*sin(a)
            prism("glow" if j==1 else "teal",rect(u,z,.87,.19,angle=a+s*.24),y-2.14,.21)
            u = x+s*1.43
            prism("void",rect(u,6.26,1.03,2.37,.29,.39*s),y-1.16,1.69)
            prism("ridge",rect(u+.21*s,5.61,1.19,1.01,.27),y-2.17,1.39)
            for k in range(2):
                box("ichor",u+.21*s+.46*k-.23,y-2.91,5.49,.36,.36,.89,angle=.11*s)
        prism("ridge",rect(x+.53*sin(a),h-.59,.91,1.16,.31,a),y-2.17,.31)
        prism("void",rect(x+.53*sin(a),h-.59,.61,.84,.24,a),y-2.37,.21)
        # A tiny square snore bubble swells on the nose of the upright sleeper.
        if j==1:
            for k in range(2):
                w = 1.09-.46*k
                u,z = x+1.21+k*.76,h+1.16+1.39*k
                prism("teal",rect(u,z,w,w,w*.27),y-2.41,.59)
                prism("ichor",rect(u,z,w*.69,w*.69,w*.16),y-2.76,.21)
                box("teal",u-.17*w,y-2.91,z+.19*w,.29*w,.19,.23*w)


def skidbit(row):
    moon_colors(row)
    # One steel-blue runner curls up at the toe. Two short posts share its edge.
    panel("shade",-.43,[(-4.21,1.94),(-3.96,.71),(-2.73,.06),(2.49,.06),
          (3.81,.54),(4.23,1.23),(2.74,.94),(-2.33,.94),(-3.31,1.39),(-3.69,2.13)],1.04)
    panel("light",-.43,[(-4.21,1.91),(-4.03,.66),(-2.86,-.16),(2.54,-.16),
          (3.91,.43),(4.33,1.26),(3.44,.73),(2.41,.26),(-2.64,.26),(-3.69,.89)],1.21)
    for s in SIDES:
        panel("base",-.41,[(.83,.76),(1.24,1.51),(1.07,2.19),
              (2.39,2.66),(2.04,1.41),(2.41,.71)],1.03,s)
        prism("belly",rect(1.61*s,1.21,1.17,.43,.14),-.41,1.21)
        prism("ice",rect(1.64*s,.63,.54,.39,.11),-.98,.21)
    loft([("shade",1.66,0,-.29,4.34,2.64,.59),("base",2.11,0,-.09,6.24,3.94,.91),
          ("base",3.27,0,.06,8.71,5.46,1.24),("shade",3.83,0,.09,8.91,5.66,1.33),
          ("light",4.01,0,.09,8.37,5.21,1.29)],"xy")
    # Repeating flutes extend around the underside of the cupped lower valve.
    for j in range(-2,3):
        x,y,z = j*1.41,-2.49+.31*abs(j),2.61+.26*abs(j)
        panel("belly",y,[(x-.81,z+.91),(x+.81,z+.91),(x*.74+.61,z-.49),
              (x*.74,z-.83),(x*.74-.61,z-.49)],.97,shift=(.19*j,.29))
        panel("light",y-.47,[(x-.39,z+.53),(x+.49,z+.53),(x*.77,z-.51)],.26)
    loft([("ice",3.69,0,.01,8.84,5.91,1.29),("ice",4.44,0,-.21,9.47,6.14,1.43),
          ("ice",5.06,0,-.16,8.84,5.71,1.24)],"xy")
    # A pair of shells meet along a bowed violet seam.
    loft([("base",4.84,0,.21,8.96,5.96,1.48),("base",5.57,0,.41,9.06,5.88,1.34),
          ("base",7.04,0,.57,7.71,4.93,1.13),("shade",7.76,0,.66,5.81,3.41,.83)],"xy")
    for j in range(-3,4):
        x = j*1.34
        z = 8.49-.17*j*j
        y = -1.59+.11*abs(j)
        rib = [(.59*x-.57,4.91),(.59*x+.57,4.91),(x+.93,z-.69),
               (x+.54,z-.04),(x-.41,z+.16),(x-.91,z-.41)]
        panel("base",y+1.29,rib,3.94,shift=(.09*j,-.19))
        panel("shade",y-.71,[(.64*x-.41,5.13),(.64*x+.43,5.13),(x+.91,z-.77),
              (x+.39,z-.14),(x-.36,z+.01),(x-.76,z-.51)],.57)
        panel("belly" if j%2 else "light",y-1.04,[(.71*x,5.37),(x+.59,z-.76),
              (x+.29,z-.36),(x-.26,z-.24),(x-.49,z-.61)],.24)
        panel("shade",2.76-.16*abs(j),[(.41*x-.29,4.11),(.41*x+.36,4.11),
              (x+.79,z-.84),(x+.41,z-.33),(x-.36,z-.21),(x-.71,z-.67)],1.27)
        panel("light",3.44-.16*abs(j),[(.46*x,4.83),(x+.41,z-.81),(x-.34,z-.69)],.31)
    panel("ice",-3.01,[(-4.51,4.31),(-4.07,5.01),(-1.73,4.59),(0,4.47),
          (1.73,4.59),(4.07,5.01),(4.51,4.31),(2.24,3.51),(0,3.07),(-2.24,3.51)],.89)
    for s in SIDES:
        for j in range(2):
            x,y,z = 1.11+2.09*j,-3.51+.09*j,4.69+.36*j
            w = 2.36-.21*j
            prism("ice",rect(s*x,z,w,w,.67),y+.16,.69)
            prism("light",rect(s*x,z,w-.23,w-.21,.54),y-.19,.31)
            moon_eye(4,s,x,y-.36,z,.82-.09*j,.87-.11*j)
        prism("shade",rect(s*3.51,3.83,1.71,.87,.29,s*.26),-3.41,.91)
        blush(s,3.53,-3.83,3.84,1.09)
        for j in range(2):
            prism("ice",rect(s*(1.36+j*1.51),6.89-.56*j,.36,.36,angle=.79),-2.64+j*.09,.53)
        blade("shade",s*4.46,[(-1.41,5.11),(-.86,6.01),(.63,6.76),
              (1.74,6.14),(1.86,5.21),(.49,4.91)],.87)
        blade("light",s*4.94,[(-.91,5.26),(.69,6.43),(1.53,5.86),(.46,5.31)],.23)
        panel("shade",2.37,[(.17,2.41),(2.36,2.79),(4.11,3.91),
              (3.41,2.61),(1.09,1.89)],1.06,s)
        panel("belly",2.96,[(.61,2.49),(2.44,2.96),(3.51,3.46),(2.74,2.69)],.27,s)
        prism("light",rect(1.07*s,4.31,1.63,1.37,.41),3.32,1.39)
        prism("ice",rect(1.07*s,4.31,.91,.87,.23),4.06,.27)
    prism("base",rect(0,4.21,.94,1.69,.23),3.81,1.01)
    smile(-3.59,3.47,1.46)
    # The dark valve slams down, leaving only a crooked flash of violet.
    loft([("ichor",1.23,0,-.11,6.26,4.29,.71),("shell",2.71,0,-.29,10.31,7.21,1.39),
          ("ichor",4.31,0,-.21,11.11,8.59,1.24),("shell",6.51,0,.03,10.61,8.26,1.19),
          ("shell",8.01,0,.11,8.46,7.97,1.11),("ridge",9.14,0,.14,4.91,7.54,.76)],"xy")
    prism("ichor",rect(0,4.91,9.64,3.93,.93),-3.69,2.03)
    for j in range(-3,4):
        x,z = j*1.57,10.14-.23*j*j+.41*sin(j*2)
        y = -3.43+.13*abs(j)
        panel("shell" if j%2 else "ichor",y,[(x*.54-.79,4.63+.05*j),(x*.54+.79,4.63+.05*j),
              (x+1.26,z-.61),(x+.51,z-.91),(x-.26,z+.71),(x-1.03,z-1.71)],2.47)
        panel("ridge",y-1.34,[(x*.59,5.14),(x+.74,z-1.47),(x+.11,z-1.61),
              (x-.27,z+.13),(x-.67,z-1.91)],.51)
        panel("glow" if j%2 else "teal",y-1.67,[(x*.69,5.64),(x+.26,z-1.94),
              (x-.24,z-.67),(x-.39,z-2.04)],.24)
        panel("ichor",3.67-.11*abs(j),[(x*.64-.71,3.81),(x*.64+.81,3.81),
              (x+1.06,z-1.16),(x-.39,z),(x-.93,z-1.79)],1.46)
        panel("ridge",4.51-.11*abs(j),[(x*.74,4.14),(x+.69,z-1.43),(x-.43,z-.47)],.41)
        panel("glow" if j%2 else "teal",4.79-.11*abs(j),
              [(x*.81,4.93),(x+.31,z-1.59),(x-.21,z-1.04)],.26)
    for s in SIDES:
        for j in range(3):
            x,h = 1.11+1.67*j,2.11+.46*j
            panel("ridge",3.93-.29*j,[(x-1.01,h+1.07),(x+.96,h+1.67),
                  (x+.71,h-.31),(x-.29,h-1.46)],1.54,s)
            panel("glow",4.79-.29*j,[(x-.51,h+.96),(x+.61,h+1.19),
                  (x-.21,h-.91)],.21,s)
        blade("ichor",s*5.11,[(-2.76,3.19),(-3.11,6.91),(.21,8.06),
              (3.31,6.91),(3.69,4.41),(.73,2.91)],1.09)
        blade("ridge",s*5.71,[(-2.33,4.21),(-2.61,6.46),(.41,7.44),
              (2.94,6.34),(.36,5.91)],.29)
        blade("teal",s*5.91,[(-2.04,4.86),(-1.97,6.34),(1.03,6.87)],.23)
    prism("ichor",rect(0,3.17,5.76,3.41,.83),3.31,2.56)
    prism("ridge",rect(0,3.84,2.04,2.13,.54),4.61,.79)
    prism("glow",rect(0,3.84,1.01,1.01,angle=.79),5.09,.31)
    panel("void",-4.74,[(-5.34,5.39),(-2.46,4.41),(.31,4.11),(4.86,4.81),
          (4.03,3.06),(.01,2.71),(-4.21,3.64)],1.01)
    for s in SIDES:
        panel("shell",-4.83,[(.01,2.94),(.01,1.19),(3.34,1.61),(5.63,4.29),
              (3.14,3.11)],1.86,s)
        panel("ridge",-5.84,[(0,2.76),(3.16,2.94),(4.91,3.81),
              (3.01,2.06),(0,1.64)],.47,s)
        panel("glow",-6.11,[(0,2.53),(3.21,2.61),(.61,2.11)],.24,s)
        panel("ichor",-5.09,[(.01,3.71),(3.73,4.19),(5.61,4.86),
              (5.64,6.69),(.01,5.31)],1.89,s)
        panel("glow",-6.11,[(0,3.71),(3.87,4.24),(5.31,4.91),(3.63,4.53),
              (0,4.01)],.24,s)
    for j,(x,z,w,h,a) in enumerate([(-4.16,6.37,1.84,2.03,-.89),(-1.29,5.87,3.21,2.21,-.16),
                                      (1.64,6.21,1.43,1.34,.36),(3.83,5.89,2.16,1.73,.91)]):
        night_eye(1,x,-6.07,z,w,h,a,j!=1)
    for j in range(-5,6):
        x = .79*j
        fang(x,-5.58,3.87+.16*abs(x),.13,-.74-.37*(j%2),.71,"enamel",.63,-.31)
    panel("shell",-.56,[(-5.74,2.86),(-4.71,-.16),(-2.64,-.61),(3.04,-.61),
          (5.39,1.01),(4.69,2.69),(-2.41,2.46)],3.01)
    panel("ridge",-2.14,[(-5.71,2.84),(-4.57,-.36),(-2.61,-.84),(3.26,-.81),
          (5.83,1.26),(2.89,.51),(-3.34,.71)],.67)
    panel("teal",-2.57,[(-5.39,2.19),(-4.49,-.19),(-2.34,-.53),(3.07,-.51),
          (5.43,1.03),(2.86,-.11),(-3.71,.04)],.28)
    # A crack in the ice races in from behind and bites the heel of the runner.
    panel("void",-4.11,[(1.09,-2.17),(5.68,-2.87),(8.49,-1.71),(9.01,.47),
          (7.91,2.14),(3.64,2.43),(5.79,.19)],3.86)
    panel("ichor",-3.81,[(2.54,2.44),(5.39,4.07),(6.14,6.54),(7.31,4.46),
          (9.71,5.74),(9.04,2.89),(10.31,.91),(8.24,-2.41),(7.71,.71)],4.69)
    panel("shell",-5.79,[(1.94,2.41),(4.91,4.21),(6.37,5.63),(7.11,4.11),
          (9.44,5.16),(8.44,2.59),(9.46,.37),(7.29,-1.61),(7.16,1.34),(5.91,2.11)],1.87)
    panel("ridge",-6.84,[(1.71,2.21),(4.14,3.87),(7.51,4.46),(6.53,2.84),
          (8.06,1.13),(5.51,2.31)],.69)
    night_eye(1,6.79,-7.21,3.23,2.53,1.71,1.01)
    panel("shell",-3.57,[(-.41,-1.41),(3.66,-1.91),(6.47,-1.11),(8.71,.11),
          (10.89,-.41),(8.29,-2.87),(4.74,-3.74),(1.47,-3.01)],5.91)
    panel("ridge",-6.64,[(-.61,-1.19),(3.84,-1.91),(7.29,-1.01),(10.36,-.69),
          (7.09,-2.44),(3.81,-3.31),(1.37,-2.39)],.71)
    panel("glow",-7.09,[(.44,-1.73),(3.63,-2.41),(8.63,-1.34),(5.87,-2.36),
          (3.64,-2.89)],.31)
    for j in range(8):
        x = 1.01+.81*j
        fang(x,-6.09,-1.91+.19*abs(x-3.67),-.41,1.13+.81*(j%2),.91,"tooth",.84,-.69)
        fang(x+.21,-5.57,-2.01+.19*abs(x-3.67),-.41,1.56,.67,"enamel",.73,-.14)
        if j>=1:
            fang(x+.41,-6.47,2.59-.41*max(0,x-5.19),-.69,-1.17-.71*(j%2),
                 .81,"tooth",.87,-.61)
    for j in range(3):
        x,z = 7.99+.49*j,1.96-1.06*j
        panel("ridge",-5.61+.41*j,[(x-.36,z-.81),(x+.41,z+.86),
              (x+3.11-.39*j,z+1.81),(x+1.09,z-.37)],1.37)
        panel("teal",-6.36+.41*j,[(x,z-.47),(x+.57,z+.59),(x+2.53-.33*j,z+1.51)],.26)


def nodloo(row):
    moon_colors(row)
    # The ears bow inward above a low, broad head. Leave daylight under the ice.
    for s in SIDES:
        loft([("base",5.89,2.43*s,.06,2.61,2.81,.66),
              ("base",8.06,3.04*s,.16,2.39,2.63,.54),
              ("base",11.83,3.73*s,.41,3.13,2.94,.66),
              ("shade",14.01,3.26*s,.56,2.87,2.61,.59),
              ("base",15.41,2.29*s,.71,1.63,1.84,.41)],"xy")
        panel("belly",-1.13,[(2.69,7.09),(2.51,9.23),(2.81,12.14),(2.24,14.91),
              (3.97,13.79),(4.71,11.69),(3.86,8.91)],.89,s)
        panel("light",-1.61,[(2.91,7.69),(2.87,11.06),(3.11,12.39),(2.74,14.29),
              (3.89,13.01),(4.31,11.56)],.34,s)
        panel("ice",-1.86,[(3.09,8.39),(3.16,11.71),(2.89,13.67),
              (3.71,12.23),(3.97,11.01)],.26,s)
        panel("shade",1.54,[(2.31,7.11),(2.79,10.81),(2.19,14.96),(3.86,13.97),
              (4.49,11.31),(3.69,8.47)],1.04,s)
        panel("belly",2.09,[(2.69,8.09),(3.19,11.71),(2.74,14.14),(4.07,11.66)],.31,s)
        for j in range(2):
            x,z = 4.31+.24*j,11.86-1.51*j
            panel("shade",-.31+j*.41,[(x-.43,z-.83),(x+.13,z+1.34),
                  (x+1.43,z+2.16-.44*j),(x+1.19,z+.29),(x+.34,z-.99)],1.51,s)
            panel("light",-1.11+j*.41,[(x,z-.43),(x+.39,z+1.07),
                  (x+1.24,z+1.89-.44*j),(x+.81,z+.29)],.34,s)
    arch = [(-4.29,12.31),(-4.16,14.36),(-2.39,16.01),(2.39,16.01),(4.16,14.36),
            (4.29,12.31),(2.17,13.76),(1.41,14.06),(-1.41,14.06),(-2.17,13.76)]
    prism("shade",arch,.11,3.34)
    prism("ice",[(x*.96,z+.26) for x,z in arch],-.09,3.79)
    for s in SIDES:
        panel("light",-2.04,[(.31,15.91),(2.27,15.93),(3.86,14.46),
              (2.26,15.31),(.31,15.41)],.29,s)
        for j in range(2):
            x,z = 1.81+.91*j,14.43-.66*j
            prism("ice",rect(s*x,z,.74,2.14-.36*j,.21,-s*.16),-.43,1.91)
            fang(s*x,-.46,z-.77,-s*.16,-.96+.21*j,.69,"ice",1.64)
            prism("white",rect(s*x,z,.24,.83,angle=-s*.16),-1.49,.27)
    # A snow crystal pins the keystone of the arch.
    prism("shade",rect(0,15.24,2.16,2.16,.41,.79),-1.91,.87)
    for a in (0,pi/3,-pi/3):
        box("light",0,-2.39+.057*a,15.24,.41,.49,3.17,angle=a)
    prism("ice",rect(0,15.24,1.21,1.21,angle=pi/4),-2.71,.44)
    prism("white",rect(0,15.24,.51,.51,angle=pi/4),-2.99,.21)
    # Compact haunches surround a pale bib and a tufted pompom.
    loft([("shade",.49,0,.89,5.39,5.71,1.26),("base",1.74,0,1.01,8.13,6.91,1.49),
          ("base",3.94,0,.86,8.44,7.21,1.61),("base",5.61,0,.67,6.11,5.33,1.11)],"xy")
    loft([("belly",-1.31,0,2.36,5.91,3.81,1.03),("belly",-2.91,0,2.39,5.36,3.77,1.19),
          ("light",-3.39,0,2.36,4.11,3.17,.91)])
    loft([("shade",1.39,0,4.67,2.07,2.17,.49),("belly",2.47,0,5.24,3.61,3.24,.86),
          ("light",4.16,0,5.33,3.21,2.96,.79),("light",4.79,-.21,5.16,1.74,1.74,.43)],"xy")
    for s in SIDES:
        loft([("base",.24,3.59*s,1.36,3.11,3.97,.89),
              ("shade",1.46,3.81*s,1.51,3.67,4.31,1.01),
              ("base",3.16,3.67*s,1.69,3.19,3.64,.93),
              ("base",4.24,3.14*s,1.39,2.21,2.59,.54)],"xy")
        # Splayed snowshoes with a raised rim, three toe pads and crossed bindings.
        x,y = s*3.84,-2.43-.39*s
        for role,w,d,z,h in [("shade",4.64,6.43,.21,.56),("belly",4.53,6.39,.61,.41),
                             ("base",4.06,5.89,.86,.37)]:
            prism(role,rect(x,y,w,d,1.33,s*.21),z,h,"xy")
        for j in range(-1,2):
            u,v = x+1.26*j,y-2.23+.27*abs(j)+s*.21*j
            prism("light",rect(u,v,1.23,1.84,.46,s*.23),1.14,.86,"xy")
            prism("belly",rect(u,v-.17,.74,.99,.29,s*.21),1.61,.14,"xy")
        for a in (-.63,.63):
            prism("ice",rect(x,y-.29,.47,3.26,angle=a+s*.21),1.69+.041*a,.27,"xy")
        loft([("belly",1.04,x,y+.79,3.01,3.24,.74),("light",1.83,x,y+.81,2.94,3.06,.69),
              ("shade",2.91,s*3.46,y+1.33,2.16,2.21,.49)],"xy")
        prism("shade",rect(s*2.13,2.77,1.67,2.57,.54,s*.36),-3.21,1.77)
        prism("light",rect(s*1.96,2.03,1.69,1.64,.53,s*.34),-3.69,1.76)
        for j in range(2):
            box("belly",s*(1.69+.49*j),-4.61,1.87+.11*j,.21,.16,.51,angle=s*.31)
    loft([("shade",3.01,0,-.34,6.37,5.01,1.31),("base",4.49,0,-.41,9.67,6.83,1.51),
          ("base",6.14,0,-.24,9.26,6.49,1.49),("base",7.49,0,-.09,7.44,5.81,1.14),
          ("shade",8.03,0,.17,4.69,4.11,.86)],"xy")
    for s in SIDES:
        panel("shade",-2.46,[(2.67,3.27),(2.21,5.81),(5.37,6.31),
              (4.84,5.31),(5.81,5.13),(4.69,3.86)],2.59,s)
        panel("belly",-3.81,[(1.43,3.43),(1.94,5.44),(4.94,5.81),
              (4.29,5.06),(5.33,4.79),(3.71,3.63)],.61,s)
        prism("light",rect(1.11*s,3.99,2.69,1.94,.66,s*.16),-4.04,1.24)
        prism("light",rect(3.16*s,4.76,2.21,1.26,.46,s*.19),-4.11,.79)
        blush(s,3.11,-4.43,4.76,1.49)
        for j in range(2):
            box("light",s*4.57,-4.19,4.16-.46*j,2.66,.29,.19,angle=s*(.21-.31*j))
        panel("shade",-3.13,[(.16,7.31),(.71,8.36),(2.21,8.63),(1.71,7.83)],.91,s)
        prism("shade",rect(s*.41,3.07,.84,1.27,.14),-4.36,.71)
        prism("white",rect(s*.39,3.14,.69,1.19,.11),-4.69,.39)
    prism("belly",rect(0,6.19,5.58,3.97,1.33),-3.61,1.19)
    prism("ice",rect(0,6.17,5.17,3.71,1.23),-4.24,.31)
    moon_eye(0,1,0,-4.44,6.19,1.91,1.31)
    panel("ink",-4.94,[(-.97,3.91),(-.53,3.69),(0,3.93),(.53,3.69),(.97,3.91),
          (.81,3.51),(.49,3.39),(0,3.61),(-.49,3.39),(-.81,3.51)],.66)
    prism("shade",rect(0,4.29,1.24,.86,.29),-4.89,.73)
    panel("cheek",-5.31,[(-.57,4.49),(-.31,4.64),(.33,4.64),(.57,4.49),(0,3.97)],.23)
    badge("white",-5.47,rect(-.16,4.43,.24,.13))

    # A second, fractured arch frames the bounding giant's silhouette.
    loft([("ichor",-.43,0,.29,9.31,10.63,1.33),("shell",2.63,0,.56,11.67,11.81,1.71),
          ("shell",5.04,0,2.03,10.33,11.34,1.46),("ichor",8.46,0,.73,8.01,7.41,1.36)],"xy")
    for s in SIDES:
        panel("ichor",.51,[(.76,5.39),(1.49,12.41),(.11,15.71),(3.71,18.97+.64*s),
              (7.34,16.89),(6.67,8.61),(5.21,5.71)],6.07,s)
        panel("shell",-1.69,[(1.41,7.69),(2.17,13.67),(1.91,16.09),(5.51,19.91-.86*s),
              (5.14,16.49),(8.19,18.09),(6.37,11.04),(4.14,7.03)],3.63,s)
        panel("ridge",-3.61,[(2.16,9.81),(2.71,14.43),(4.96,18.86-.79*s),
              (4.67,15.56),(7.49,17.16),(5.09,11.23)],.93,s)
        panel("glow",-4.16,[(2.86,11.11),(3.21,14.48),(4.61,17.71-.66*s),
              (4.19,14.19),(6.07,15.61),(4.31,11.11)],.23,s)
        for j in range(3):
            x,z = 5.17+.31*j,7.61+1.54*j
            panel("shell",1.39+j*.56,[(x-1.29,z),(x+1.04,z+2.44),(x+3.36,z+3.19),
                  (x+1.59,z+.19),(x+.91,z+.69),(x+.17,z-1.74)],3.06,s)
            panel("teal",-.24+j*.56,[(x-.23,z-.31),(x+1.37,z+1.91),
                  (x+2.69,z+2.66),(x+1.64,z+1.16)],.43,s)
    prism("shell",rect(0,15.24,6.01,4.09,.89),-.16,6.67)
    # A small broken arc of aurora remains visible above the forehead.
    for s in SIDES:
        panel("teal",-3.59,[(0,16.94),(2.43,16.39),(3.14,15.01),(1.93,15.84),
              (.71,15.21)],.39,s)
        panel("ridge",3.21,[(.31,6.94),(2.21,15.13),(5.31,17.39),(4.29,11.41),
              (3.03,6.39)],1.56,s)
        panel("glow",4.06,[(1.01,8.47),(2.41,14.46),(4.66,16.46),(2.89,13.09)],.34,s)
    loft([("ichor",.91,0,5.31,3.61,3.81,.91),("shell",2.43,0,5.79,5.63,5.16,1.31),
          ("ridge",4.69,0,5.46,5.11,4.77,1.24),("ichor",6.14,0,4.94,2.63,3.04,.69)],"xy")
    for s in SIDES:
        panel("shell",7.81,[(.01,1.34),(2.19,2.11),(3.07,5.69),
              (1.17,4.44),(.17,6.49)],1.37,s)
        panel("glow",8.58,[(.34,1.81),(1.94,2.53),(2.74,5.03),(1.04,3.03)],.29,s)
        for j in range(3):
            u,h = 3.41+.49*j,3.19+1.71*j
            panel("ridge",6.03-.71*j,[(u-.79,h-1.61),(u+.91,h-.31),
                  (u+2.31,h+2.01),(u+.03,h+.71)],1.94,s)
            panel("teal",7.09-.71*j,[(u-.29,h-.71),(u+.49,h+.27),(u+1.71,h+1.47)],.31,s)
    # One paw has already passed through. The other is still pushing off.
    for s in SIDES:
        y,z = -3.16-s*1.69,2.44+s*1.29
        prism("ichor",rect(4.17*s,1.71,6.19,5.31,.97),-1.61,10.93)
        prism("shell",rect(5.66*s,z,6.17,6.71,1.56,-s*.29),y,7.44)
        prism("ridge",rect(5.66*s,z,5.94,6.44,1.41,-s*.29),y-3.91,1.07)
        prism("ichor",rect(5.66*s,z,5.26,5.73,1.34,-s*.29),y-4.49,.61)
        prism("glow",rect(5.81*s,z+.46,2.97,2.76,.81,-s*.29),y-4.86,.46)
        prism("void",rect(5.81*s,z+.46,2.23,2.14,.69,-s*.29),y-5.13,.29)
        for j in range(3):
            x,h = 4.39+j*1.63,z-1.36-.39*j
            prism("shell",rect(s*x,h,1.87,2.44,.46,-s*.21),y-4.51,2.29)
            fang(s*x,y-5.14,h-.47,s*(j-.71)*.71,-1.97-.81*(j%2),1.41,"ridge",1.46,-1.97)
            panel("teal",y-5.73,[(x-.57,h+.71),(x+.54,h+.33),(x+.19,h-.34)],.21,s)
    loft([("ichor",2.69,0,7.49,10.46,9.39,1.86),("shell",-.91,0,7.89,13.41,11.41,2.21),
          ("shell",-4.79,0,8.03,13.89,11.84,2.29),("ichor",-6.54,0,7.96,11.07,10.71,1.89)])
    for s in SIDES:
        panel("shell",-5.61,[(2.41,4.31),(4.01,10.73),(7.61,11.89),(6.93,9.66),
              (9.41,9.71),(6.87,7.61),(7.14,6.09),(4.94,4.17)],3.99,s)
        for j in range(3):
            z = 6.11+j*1.07
            panel("ridge",-7.66+.19*j,[(3.91,z-.74),(5.37,z+.79),(8.89-.41*j,z+1.39),
                  (6.11,z-.29),(4.39,z-1.31)],.76,s)
            panel("glow" if j==1 else "teal",-8.11+.19*j,[(4.33,z-.67),
                  (5.81,z+.56),(8.29-.41*j,z+1.19),(5.77,z+.11)],.23,s)
        panel("ridge",-6.49,[(.09,10.34),(1.61,13.67),(6.41,15.36),
              (4.77,12.84),(5.61,11.61),(3.21,9.74)],2.11,s)
        night_eye(s,2.86,-7.49,10.67+.47*s,4.84-.81*s,3.37-.61*s,s*1.86,s>0)
        panel("ichor",-7.91,[(.11,11.41),(2.67,12.69+.63*s),(6.21,14.26+.66*s),
              (4.16,12.07+.69*s),(.49,10.61)],1.11,s)
        panel("glow",-8.54,[(.34,11.09),(3.64,12.87+.54*s),(5.81,13.87+.69*s),
              (3.16,12.06+.51*s)],.21,s)
    # Long incisors slide down twin rails and stop just above the chin.
    prism("void",rect(0,4.21,8.91,8.79,2.09),-6.11,3.29)
    prism("shell",rect(0,.19,7.37,2.71,.93),-6.31,5.31)
    prism("ridge",rect(0,.09,5.86,1.94,.54),-9.14,1.09)
    for s in SIDES:
        panel("shell",-7.79,[(2.14,-.74),(4.31,1.16),(5.19,6.26),
              (4.31,8.03),(3.61,5.91),(2.84,1.46)],2.26,s)
        panel("ridge",-8.97,[(2.61,.31),(4.04,2.47),(4.71,6.84),(3.83,5.17)],.49,s)
        prism("shell",rect(s*1.97,7.91,4.67,3.29,1.01,s*.14),-8.09,2.94)
        prism("ridge",rect(s*1.67,7.76,3.41,2.44,.79,s*.14),-9.61,.71)
        for j in range(5):
            fang(s*(3.16+.21*j),-8.46,1.64+j*1.16,-s*(1.01+.69*(j%2)),.41-.16*j,
                 1.17,"tooth",.91,-.74)
        for j in range(3):
            fang(s*(.53+.93*j),-8.61,.97,-s*.14,1.11+.39*(j%2),.84,"enamel",.83,-.56)
        h = 1.81+.44*s
        panel("enamel",-9.49,[(.09,7.21),(2.13,7.36),(1.96,h+.41),(.26,h)],1.81,s)
        panel("tooth",-10.46,[(.11,6.91),(1.89,7.06),(1.71,h+.31),(.31,h-.07)],.61,s)
        box("enamel",1.47*s,-10.84,5.53,.19,.21,2.61,angle=-s*.04)
    prism("ichor",rect(0,8.51,3.74,2.64,.81),-9.79,2.33)
    panel("glow",-11.03,[(-1.46,8.84),(-.86,9.29),(.86,9.29),(1.46,8.84),(0,7.61)],.43)
    for s in SIDES:
        # A sneeze sends two branching sprays of pixel snow past the teeth.
        panel("teal",-11.19,[(.66,8.26),(2.14,7.07),(3.19,7.11),(4.47,5.79),
              (2.86,6.41),(1.94,6.33)],.51,s)
        for j in range(4):
            x,z = 3.24+1.31*j,5.51-.46*j+s*.39
            w = .61+.24*(j%2)
            prism("teal" if j%2 else "glow",rect(s*x,z,w,w,angle=.39*j),-11.43-.57*j,w)
            box("teal",s*(x+.11),-11.74-.49*j,z-1.03,.36,.41,.39,angle=.61)
        u = 6.01*s
        for a in (.29,1.86):
            box("teal",u,-12.81+.056*a,7.31+.61*s,.39,.39,1.94,angle=a)
        box("glow",u,-13.14,7.31+.61*s,.74,.41,.74,angle=.29)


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
    assert length > .000001
    return tuple(v/length for v in n)


def uv(p,n):
    x,y,z = p
    axis = max(range(3),key=lambda i: abs(n[i]))
    if axis == 2:
        return x,y
    return (y if n[0]>0 else -y,z) if axis == 0 else (x if n[1]<0 else -x,z)


# Builder and camera angles in degrees (cute yaw, reveal yaw, elevation).
BUILDERS = {
    "252_swaykin": (swaykin,-26,16,10),
    "253_yawn_ferry": (yawn_ferry,18,13,22),
    "351_skidbit": (skidbit,16,14,11),
    "352_nodloo": (nodloo,16,18,12),
    "151_chimsy": (chimsy,38,29,15),
    "152_mittmoth": (mittmoth,13,16,10),
    "153_gulp_gap": (gulp_gap,14,17,11),
    "251_tippy_tuft": (tippy_tuft,19,17,10),
    "903_eclipse_serpent": (eclipse,33,24,14),
    "110_mudcrown": (mudcrown,35,31,23),
    "210_fogwarden": (fogwarden,33,32,21),
    "310_hoarfrost_titan": (titan,31,30,17),
    "308_bergback_orca": (orca,43,57,22),
    "109_willowisp_serpent": (willow,32,27,16),
    "209_moonveil_manta": (manta,14,12,36),
    "309_borealis_wyrm": (wyrm,41,28,15),
    "307_prism_narwhal": (narwhal,32,34,18),
    "901_crimson_koi": (crimson,39,28,24),
    "108_thunderbelly_toad": (thunder,23,17,15),
    "208_stagfin_sturgeon": (stagfin,35,38,16),
    "205_barkclaw_crab": (crab,21,19,21),
    "206_glimmer_gar": (gar,42,44,18),
    "305_aurora_squid": (squid,18,16,11),
    "306_shardshell_turtle": (shardshell,32,39,20),
    "107_pondlight_koi": (koi,43,45,21),
    "302_snowball_puffer": (puffer,23,19,14),
    "303_rime_seal": (seal,28,24,14),
    "304_glint_char": (char,44,48,14),
    "105_dewfin_axolotl": (axolotl,21,17,17),
    "106_lilyshell_turtle": (turtle,31,34,24),
    "104_reedsnap_pike": (pike,36,28,16),
    "202_lantern_tadpole": (tadpole,29,24,14),
    "203_mistray": (mistray,17,13,25),
    "204_hollow_eel": (eel,20,14,13),
    "301_icicle_smelt": (smelt,36,39,14),
    "101_mossback_minnow": (minnow,31,24,15),
    "102_puddle_newt": (newt,26,29,18),
    "103_bubble_toad": (toad,21,16,16),
    "201_fogfin_perch": (perch,32,43,15),
    "207_hush_jelly": (jelly,20,20,12),
    "902_bloodfin_shark": (shark,24,47,15),
}


def check_shell(key):
    # Signed crossings add in overlapping solids. Skew the ray off the stud axes.
    def project(p):
        x,y,z = p
        return y+.137451*x,z+.371223*x,x
    verts,faces = parts["_TrueForm"]
    projected = list(map(project,verts))
    triangles = []
    for ids,_ in faces:
        a,b,c = (projected[i] for i in ids)
        area = turn(a,b,c)
        if abs(area) > 1e-12:
            xs,ys,_ = zip(a,b,c)
            triangles.append((min(xs),max(xs),min(ys),max(ys),a,b,c,area))
    for suffix in ("","_Glow"):
        for vertex in set(parts[suffix][0]):
            p = project(vertex)
            x,y,z = p
            winding = 0
            for l,r,bottom,top,a,b,c,area in triangles:
                if not (l <= x <= r and bottom <= y <= top):
                    continue
                u,v = turn(b,c,p)/area,turn(c,a,p)/area
                if min(u,v,1-u-v) < -1e-10:
                    continue
                depth = u*a[2]+v*b[2]+(1-u-v)*c[2]
                if depth > z:
                    winding += 1 if area>0 else -1
            if not winding:
                raise ValueError(f"{key}{suffix} outside TrueForm at {vertex}")


# Grok fix (night-species v1): a dark cap around the lowest cute part, so the foot never shows through the reveal.
FOOT_CAP = {"251_tippy_tuft": 1.2}


def foot_cap(key, height):
    cute = parts[""][0]
    zmin = min(v[2] for v in cute)
    low = [v for v in cute if v[2] <= zmin + height]
    pad = 0.04
    x0,x1 = min(v[0] for v in low)-pad, max(v[0] for v in low)+pad
    y0,y1 = min(v[1] for v in low)-pad, max(v[1] for v in low)+pad
    z0,z1 = zmin - 0.02, zmin + height + pad
    vertices,faces = parts["_TrueForm"]
    roles = {}
    for ids,r in faces:
        roles[r] = roles.get(r,0)+1
    role = max(roles, key=roles.get)
    base = len(vertices)
    box = [(x0,y0,z0),(x1,y0,z0),(x1,y1,z0),(x0,y1,z0),(x0,y0,z1),(x1,y0,z1),(x1,y1,z1),(x0,y1,z1)]
    quads = [(0,3,2,1),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]
    vertices = list(vertices) + box
    faces = list(faces)
    for a,b,c,d in quads:
        faces.append(((base+a,base+b,base+c),role))
        faces.append(((base+a,base+c,base+d),role))
    parts["_TrueForm"] = (vertices,faces)


def setup(key,row):
    builder = BUILDERS[key][0]
    if builder in (jelly,shark):
        builder()
    else:
        builder(row)
    if key in FOOT_CAP:
        foot_cap(key, FOOT_CAP[key])
    limit = 5000 if row["rarity"] in ("Common","Uncommon") else 6000
    counts = [len(f) for v,f in parts.values()]
    count = sum(counts)
    if count>limit:
        raise ValueError(f"{key} has {count} triangles, limit {limit}")
    for suffix,(vertices,faces) in parts.items():
        if not 1 <= len({r for ids,r in faces}) <= 6:
            raise ValueError(f"Bad material count for {key}{suffix}")
        for ids,r in faces:
            normal(vertices,ids)
    check_shell(key)
    print(f"{key} {counts} {count}/{limit} triangles",flush=True)


def framing(key,reveal):
    _,cute,true,elevation = BUILDERS[key]
    angle = math.radians(true if reveal else cute)
    pitch = math.radians(elevation - (4 if reveal else 0))
    right = (cos(angle),sin(angle),0)
    view = (sin(angle)*cos(pitch),-cos(angle)*cos(pitch),sin(pitch))
    up = cross(view,right)
    coords = [(dot(p,right),dot(p,up)) for suffix,(v,f) in parts.items()
              if reveal or not suffix.startswith("_True") for p in v]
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
    if path := os.environ.get("STUD_TILE"):
        source = bpy.data.images.load(str(Path(path).resolve()))
        source.colorspace_settings.name = 'Non-Color'
        n,h = source.size
        if not n or not h:
            raise ValueError(f"Invalid STUD_TILE {path}")
        offset = (h//2)*n*4
        row = source.pixels[offset:offset+n*4][::4]
    else:
        # Keep the stud edge and pitch when the reference image isn't bundled.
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
    shader.inputs["Roughness"].default_value = .34
    shader.inputs["Specular IOR Level"].default_value = .24 if role!="void" else .04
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
    if role in ("white","glow","teal","ice"):
        shader.inputs["Emission Color"].default_value = color
        shader.inputs["Emission Strength"].default_value = 1.25 if role in ("glow","teal") else .32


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
            mat.roughness = .34
            mat.use_nodes = True
            shader = mat.node_tree.nodes.get("Principled BSDF")
            shader.inputs["Base Color"].default_value = linear(palette[role])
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
    for reveal in (False,True):
        for suffix,obj in objects.items():
            obj.hide_render = suffix.startswith("_True") and not reveal
        cam = scene.camera
        cam.location,cam.rotation_euler,cam.data.ortho_scale = framing(key,reveal)
        scene.render.filepath = str(out/(key+("_true" if reveal else "")+".png"))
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
            name = f'{row["id"]}_{row["slug"]}'
            if not re.fullmatch("[a-z0-9_]+",name) or name in seen or (key is not None and key!=name):
                raise ValueError(f"Bad or duplicate name {name}")
            seen.add(name)
            if args.only and name not in args.only:
                continue
            if name not in BUILDERS:
                print("SKIP",name,flush=True)
                continue
            setup(name,row)
            export(name,out,args.preview)


if __name__ == "__main__":
    import bpy
    run()
