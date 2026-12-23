import os
"""Skip and Summon | standalone creature generator for Blender 5.2.2."""
import argparse
import json
import math
import re
import sys
from math import cos, sin, pi
from pathlib import Path
from types import SimpleNamespace

sys.dont_write_bytecode = True

STUD = .28
SIDES = (-1, 1)


def add(a, b):
    return tuple(x+y for x,y in zip(a,b))


def sub(a, b):
    return tuple(x-y for x,y in zip(a,b))


def mul(a, s):
    return tuple(x*s for x in a)


def cross(a, b):
    x,y,z = a
    i,j,k = b
    return y*k-z*j, z*i-x*k, x*j-y*i


def unit(v):
    return mul(v, 1/math.hypot(*v))


def circle(n, phase=0):
    return [(cos(phase+2*pi*i/n),sin(phase+2*pi*i/n)) for i in range(n)]


class Mesh:
    def __init__(self):
        self.vertices, self.faces, self.roles = [], [], []

    def loft(self, sections, bands, ends):
        """Sweep matching closed loops. Bands can vary by layer or by edge."""
        count = len(sections[0])
        assert len(bands) == len(sections)-1
        lid = [(0, i, i+1) for i in range(1, count-1)]
        faces = [(c, b, a) for a, b, c in lid]
        roles = [ends] * len(lid)
        for k, band in enumerate(bands):
            for i in range(count):
                a, b = count*k+i, count*k+(i+1)%count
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
        assert abs(volume) > 1e-14
        base = len(self.vertices)
        self.vertices.extend(verts)
        self.faces.extend(tuple(base+i for i in (f if volume > 0 else f[::-1])) for f in faces)
        self.roles.extend(roles)

    def sweep(self, rows, role):
        bands = [role]*(len(rows)-1) if isinstance(role,str) else role
        self.loft(rows, bands, bands[0] if isinstance(bands[0],str) else bands[0][0])

    def tube(self, path, radii, role, n=7, up=None):
        """Parallel transport a circular or elliptical section along a spine."""
        rows = []
        if isinstance(radii,(float,int)):
            radii = [radii]*len(path)
        assert len(path)==len(radii)
        for i,(p,r) in enumerate(zip(path,radii)):
            tangent = unit(sub(path[min(i+1,len(path)-1)], path[max(0,i-1)]))
            if up is None:
                up = (0,0,1) if abs(tangent[2])<.85 else (0,1,0)
            side = unit(cross(tangent,up))
            up = cross(side,tangent)
            w,h = r if isinstance(r,tuple) else (r,r)
            rows.append([add(p,add(mul(side,w*a),mul(up,h*b))) for a,b in circle(n)])
        self.sweep(rows,role)

    def lathe(self, x, y, levels, role, n=8, phase=0):
        ring = circle(n,phase)
        self.sweep([[(x+w*a,y+d*b,z) for a,b in ring] for z,w,d in levels],role)

    def ball(self, pos, radii, role, n=8, rings=4):
        x,y,z = pos
        w,d,h = radii if isinstance(radii,tuple) else (radii,)*3
        levels = []
        for i in range(rings):
            angle = pi*(i/(rings-1)-.5)*.79
            levels.append((z+h*sin(angle)/sin(.395*pi), w*cos(angle), d*cos(angle)))
        self.lathe(x,y,levels,role,n)

    def place(self, pivot, scale):
        self.vertices = [mul(sub(v,pivot),scale) for v in self.vertices]

    def tip(self, a, b, r, role, n=5):
        # A single sharp apex saves two triangles per side on each fang.
        axis = unit(sub(b,a))
        u = unit(cross(axis,Z if abs(axis[2])<.9 else Y))
        v = cross(axis,u)
        base = len(self.vertices)
        self.vertices.extend(add(a,add(mul(u,r*x),mul(v,r*y))) for x,y in circle(n))
        self.vertices.append(b)
        self.faces.extend((base+i,base+(i+1)%n,base+n) for i in range(n))
        self.faces.extend((base,base+i+1,base+i) for i in range(1,n-1))
        self.roles.extend([role]*(2*n-2))

    def leaf(self, a, b, c, r, role, up=None, flat=.46, n=6):
        self.tube([a,b,c],[(r*.48,r*flat*.75),(r,r*flat),(r*.12,r*flat*.24)],role,n,up)

    def jewel(self, a, b, r, role, tip, n=5):
        self.tube([a,add(a,mul(sub(b,a),.48)),b],[.76*r,r,.06*r],[role,tip],n)

    def ring(self, pos, w, h, r, role, n=16, yaw=0, pitch=0, sides=5):
        # Welded oval tube. Local axes are right, up and outward.
        f = plane(pos,yaw,pitch)
        base = len(self.vertices)
        for a,b in circle(n):
            for u,v in circle(sides):
                self.vertices.append(f((w+r*u)*a,(h+r*u)*b,r*v))
        for i in range(n):
            for j in range(sides):
                a = base+i*sides
                b = base+((i+1)%n)*sides
                k = (j+1)%sides
                self.faces.extend([(a+j,b+j,b+k),(a+j,b+k,a+k)])
                self.roles.extend([role,role])


def bounds(verts):
    return [(min(axis),max(axis)) for axis in zip(*verts)]


def origin(verts):
    (l,r),(f,b),(z,_) = bounds(verts)
    return ((l+r)/2,(f+b)/2,z)


def linear(color):
    def channel(k):
        a = int(color[k:k+2],16)/255
        return a/12.92 if a <= .04045 else ((a+.055)/1.055)**2.4
    return tuple(channel(k) for k in (1,3,5))+(1.,)


def material(role, color):
    import bpy
    m = bpy.data.materials.new(role)
    m.diffuse_color = linear(color)
    m.use_nodes = True
    shader = m.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = m.diffuse_color
    shader.inputs["Roughness"].default_value = .208 if role in ("Eye","Pupil","Ichor","Teal") else .31
    shader.inputs["Coat Weight"].default_value = .32
    shader.inputs["Coat Roughness"].default_value = .16
    if role in ("Glow", "IchorGlow", "TealGlow"):
        shader.inputs["Emission Color"].default_value = m.diffuse_color
        shader.inputs["Emission Strength"].default_value = .8
    return m


def make_object(name, model, materials):
    import bpy
    roles = list(dict.fromkeys(model.roles))
    if len(roles)>6:
        raise ValueError(f"{name} uses too many slots")
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(model.vertices,[],model.faces)
    if mesh.validate():
        raise ValueError(name + ": mesh needed repair")
    mesh.update()
    smooth = os.environ.get("SMOOTH","1") != "0"
    for poly,role in zip(mesh.polygons,model.roles):
        poly.material_index = roles.index(role)
    if smooth:
        import bmesh
        bm = bmesh.new(); bm.from_mesh(mesh)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_area() <= 1e-12], context="FACES")
        bm.to_mesh(mesh); bm.free(); mesh.update()
    for r in roles:
        mesh.materials.append(materials[r])
    uv = mesh.uv_layers.new(name="StudUV")
    for poly in mesh.polygons:
        poly.use_smooth = smooth
        if poly.area <= 0:
            raise ValueError(name + ": degenerate triangle")
        n = poly.normal
        axis = max(range(3),key=lambda j:abs(n[j]))
        u,v = ((1,2),(2,0),(0,1))[axis]
        sign = 1 if n[axis]>0 else -1
        for loop in poly.loop_indices:
            co = mesh.vertices[mesh.loops[loop].vertex_index].co
            uv.data[loop].uv = (sign*co[u]/STUD,co[v]/STUD)
    if smooth:
        mesh.set_sharp_from_angle(angle=float(os.environ.get("SMOOTH_ANGLE","0.96")))
    obj = bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    obj.select_set(True)
    if bpy.context.view_layer.objects.active is None:
        bpy.context.view_layer.objects.active = obj


def preview(scene, vertices, view, path):
    import bpy
    from mathutils import Vector
    scene.render.engine = "BLENDER_EEVEE_NEXT" if (4,2,0)<=bpy.app.version<(5,0,0) else "BLENDER_EEVEE"
    scene.render.resolution_x = scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.film_transparent = True
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "Standard"
    scene.world = bpy.data.worlds.new("Studio")
    scene.world.color = (.32,.36,.43)
    scene.view_settings.exposure = -.58
    eye = Vector(view).normalized()
    rot = (-eye).to_track_quat("-Z","Y")
    coords = [rot.inverted() @ Vector(v) for v in vertices]
    bounds = [(min(t),max(t)) for t in zip(*coords)]
    center = rot @ Vector([(lo+hi)/2 for lo,hi in bounds])
    size = max(hi-lo for lo,hi in bounds[:2])*1.16
    cam = bpy.data.cameras.new("Turntable")
    cam.type = "ORTHO"
    cam.ortho_scale = size
    cam.clip_end = max(100.,size*6)
    scene.camera = bpy.data.objects.new(cam.name,cam)
    scene.collection.objects.link(scene.camera)
    scene.camera.location = center+eye*size*3
    scene.camera.rotation_euler = rot.to_euler()
    for name,offset,power in (("Key",(-2,-3,4),330),("Fill",(3,-2,1),128),("Rim",(1,3,3),260)):
        light = bpy.data.lights.new(name,"AREA")
        light.energy,light.size = power*size*size,2.4*size
        obj = bpy.data.objects.new(name,light)
        scene.collection.objects.link(obj)
        obj.location = center+Vector(offset)*size
        obj.rotation_euler = (center-obj.location).to_track_quat("-Z","Y").to_euler()
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


def export(name, parts, colors, limit, view, out, render):
    import bpy
    count = sum(len(m.faces) for m in parts.values())
    if count>limit:
        raise ValueError(f"{name} has {count} triangles, limit {limit}")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.
    materials = {r:material(r,colors[r]) for r in dict.fromkeys(
        r for model in parts.values() for r in model.roles)}
    for label,model in parts.items():
        make_object(label,model,materials)
    bpy.context.view_layer.update()
    base = out/name
    status = bpy.ops.export_scene.fbx(
        filepath=str(base.with_suffix(".fbx")),use_selection=True,object_types={"MESH"},
        global_scale=1.0,apply_unit_scale=True,apply_scale_options="FBX_SCALE_UNITS",
        axis_forward="-Z",axis_up="Y",use_space_transform=True,bake_space_transform=True,
        mesh_smooth_type=("FACE" if os.environ.get("SMOOTH","1") == "0" else "OFF"),use_triangles=True,bake_anim=False,add_leaf_bones=False)
    if "FINISHED" not in status:
        raise RuntimeError("FBX export failed for "+name)
    # Keep every mesh in the FBX. Open the working file in the cute pose.
    for obj in scene.objects:
        if obj.name.startswith(name+"_TrueForm"):
            obj.hide_render = True
            obj.hide_set(True)
    bpy.ops.wm.save_as_mainfile(filepath=str(base.with_suffix(".blend")),check_existing=False)
    if render:
        preview(scene,[v for k,m in parts.items() if not k.startswith(name+"_TrueForm") for v in m.vertices],view,base.with_suffix(".png"))
        if os.environ.get("TRUE_PREVIEW"):
            for obj in scene.objects:
                if obj.name.startswith(name+"_TrueForm"):
                    obj.hide_render = False
            # Fit the opened shell in the same view, including off-centre jaws.
            from mathutils import Vector
            camera = scene.camera
            inv = camera.matrix_world.inverted()
            (l,r),(b,t),_ = bounds(inv @ Vector(v) for m in parts.values() for v in m.vertices)
            camera.location = camera.matrix_world @ Vector(((l+r)/2,(b+t)/2,0))
            camera.data.ortho_scale = 1.12*max(r-l,t-b)
            scene.render.filepath = str(out/(name+"_true.png"))
            bpy.ops.render.render(write_still=True)
    print(f"{name}: {count}/{limit} triangles")


def run(generate):
    parser = argparse.ArgumentParser(description=__doc__)
    source = parser.add_mutually_exclusive_group(required=True)
    source.add_argument("--params",type=Path)
    source.add_argument("--all",type=Path)
    parser.add_argument("--out",required=True,type=Path)
    parser.add_argument("--preview",action="store_true")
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
        for key,params in data.items():
            result = generate(params,key)
            name = result[0]
            if not re.fullmatch("[a-z0-9_]+",name) or name in seen or (key and key!=name):
                raise ValueError(f"Bad or duplicate name {name}")
            seen.add(name)
            export(*result,out,args.preview)


ROLES = ("Body", "Belly", "Fin", "Accent", "Eye", "Glow", "Rarity")
TIERS = {
    "Common": (3, "#B9AFC9"), "Uncommon": (3.75, "#6EE07A"),
    "Rare": (4.5, "#3E7BD6"), "Epic": (5.75, "#A45DE0"),
    "Legendary": (7, "#F2B33D"), "Mythic": (9, "#E23B4E"),
    "Secret": (12, "#1A1423"),
}
B, L, F, A, E, G, R = ROLES
P, S, I, V, T = "Pupil", "Shine", "Ichor", "IchorGlow", "Teeth"
X, Y, Z = (1,0,0), (0,1,0), (0,0,1)
HALF = pi/2
PRISM = ["Rose","Gold","Mint","Sky","Lilac"]
H,D = "Blush","Teal"
EXTRA = {H:"#FF9EC7", D:"#2FD6C3", P:"#18152E", S:"#FFFEF4", I:"#5B2A86", V:"#B44CFF", T:"#FFF8EB",
         "Rose":"#FFB7DF","Gold":"#FFE890","Mint":"#89FFDF","Sky":"#80DDFF","Lilac":"#C4ABFF"}
C,K,Q = "Husk","Void","TealGlow"
EXTRA.update({C:"#344056", K:"#0C091C", Q:"#2FD6C3"})

def plane(pos,yaw=0,pitch=0):
    x,y,z = pos
    a,b,c,d = cos(yaw),sin(yaw),cos(pitch),sin(pitch)
    def point(u,v,t=0):
        k = t*c-v*d
        return (x+a*u+b*k, y+b*u-a*k, z+c*v+d*t)
    return point


def lens(mesh,pos,w,h,d,role,yaw=0,pitch=0,n=10,tilt=0):
    """Faceted enamel bevel with a broad, flat top for ink or catchlights."""
    f = plane(pos,yaw,pitch)
    loop = [(w*a*cos(tilt)-h*b*sin(tilt),h*b*cos(tilt)+w*a*sin(tilt)) for a,b in circle(n)]
    mesh.sweep([[f(k*a,k*b,d*t) for a,b in loop]
                for k,t in ((.85,-1),(1,.33),(.8,1))],role)


def star(mesh,pos,r,role,yaw=0,pitch=0,n=4):
    f = plane(pos,yaw,pitch)
    for a,b in circle(n,HALF):
        mesh.tip(f(0,0),f(a*r,b*r),r*.40,role,4)


def arc(mesh,pos,w,h,r,role,start,end,yaw=0,pitch=0,n=8):
    f = plane(pos,yaw,pitch)
    angles = [start+(end-start)*i/n for i in range(n+1)]
    mesh.tube([f(w*cos(t),h*sin(t)) for t in angles],
              [r*.22]+[r]*(n-1)+[r*.22],role,5)


def jewel_dot(mesh,pos,r,role,yaw=0,pitch=0,n=8):
    """Small solid lens with two poles instead of flat caps."""
    f = plane(pos,yaw,pitch)
    base = len(mesh.vertices)
    mesh.vertices.extend([f(0,0,-r*.62),f(0,0,r*.56)])
    mesh.vertices.extend(f(r*a,r*b) for a,b in circle(n))
    for i in range(n):
        a,b = base+2+i,base+2+(i+1)%n
        mesh.faces.extend([(base,b,a),(base+1,a,b)])
        mesh.roles.extend([role,role])


class Creature(Mesh):
    def __init__(self,p):
        super().__init__()
        self.p = p
        self.glow, self.true, self.teeth = Mesh(), Mesh(), Mesh()
        self.jaws = {-1: Mesh(), 1: Mesh()}
        self.view = (.62,-1,.34)
        self.ink = P if p.id in (108,204,206,209,210,309,902,903) else E
        # Four v3 toys have no glow part. Prism already needs all six glow slots.
        self.trim = self if p.id in (104,301,307,308,901) else self.glow
        self.rich = TIERS[p.rarity][0]>=7
        builder = getattr(self,"form_"+p.true_form)
        builder()
        self.finish()
        if not self.true.faces:
            raise ValueError("Missing reveal")

    def torso(self):
        self.core = self.vertices[:]

    def body(self,w,h,tail=.17,lift=.04,front=.62,slim=False):
        # Depth, girth, height and offset. Paler facets wrap under the belly.
        n = 20 if self.rich else 16
        rows = [(-.525,.36,.36,0),(-.5,front+.02,front+.02,0),
                (-.441,.946,.944,0),(-.352,1.112,1.104,0),(-.245,1.16,1.16,0),
                (-.134,1.09,1.09,0),(.012,.948 if slim else .89,.929,0),
                (.209,.79 if slim else .698,.721,lift*.18),
                (.398,tail+.17,tail+.18,lift*.71),(.5,tail,tail,lift)]
        loop = circle(n)
        belt = [L if sin(2*pi*(i+.5)/n)<-.58 else B for i in range(n)]
        self.loft([[(u*w*a,y,z+v*h*b) for u,v in loop] for y,a,b,z in rows],
                  [belt]*(len(rows)-1),B)
        self.torso()

    def tail(self,lift=.04,flat=False,role=F,reach=.34,ratio=1):
        for s in SIDES:
            r = self.p.span*(ratio if s==1 else 1)
            path = [(s*x if flat else 0,y,lift+(0 if flat else s*x))
                    for x,y in [(0,.45),(.17*r,.55),(.36*r,.5+reach*.67),(.54*r,.5+reach)]]
            self.tube(path,[(.085,.052),(.20*r,.06),(.15*r,.044),(.018,.012)],
                      role,7,Z if flat else X)

    def paddles(self,w,z=-.06,reach=.27,drop=.09,role=F):
        for s in SIDES:
            self.leaf((s*w*.68,-.24,z),(s*(w+.10),-.09,z-.06),
                      (s*(w+reach),.18,z-drop),.13,role,Z)

    def dot(self,pos,r,role=G):
        self.glow.ball(pos,r,role,6,3)

    def eyes(self,x,y,z,r,yaw=.32,pitch=.08):
        for s in SIDES:
            self.eye((s*x,y,z),r,s,yaw*s,pitch)

    def eye(self,pos,r,s,yaw,pitch):
        kind = self.p.eye
        ink = self.ink
        f = plane(pos,yaw,pitch)
        def q(x,z,d):
            return f(x*r,z*r,d*r)

        def disc(w,h,d,t,color,tilt=0,n=12,mesh=None,lift=0):
            lens(mesh or self,q(0,lift,d),w*r,h*r,t*r,color,yaw,pitch,n,tilt)

        def sparkle(x,z,d,size):
            jewel_dot(self.glow if self.p.id==307 else self.trim,q(x,z,d),size*r,S,yaw,pitch)

        # Thread replaces one glass eye. Leave the other eye expressive.
        if s == 1 and self.p.id in (101,105,201,204,302,305,901):
            disc(1,1,0,.37,L if self.p.id==901 else ink)
            button = self.p.id in (101,201,302,305)
            if button:
                self.trim.ring(q(0,0,.36),.78*r,.78*r,.112*r,V,12,yaw,pitch,4)
                for a,b in circle(4,pi/4):
                    jewel_dot(self.trim,q(.43*a,.43*b,.4),.134*r,D,yaw,pitch,6)
            else:
                for a in SIDES:
                    self.trim.tube([q(-.46,.49*a,.4),q(.46,-.49*a,.42)],.14*r,
                                   E if self.p.id==901 else D,6)
            sparkle(-.5,.59,.46,.14)
            return

        if kind in ("peeking","leaf","half_lid","frost"):
            disc(1,1,0,.36,L)
            disc(.77,.81,.32,.22,ink)
            if kind=="leaf":
                self.leaf(q(-s,.62,.41),q(0,.91,.54),q(1.6*s,1.42,.39),r*.55,F,Y)
            else:
                tilt = s*dict(frost=.29,peeking=-.22,half_lid=.06)[kind]
                disc(1.08,.47,.54,.19,B if kind=="half_lid" else F,tilt,lift=.79)
                if kind=="frost":
                    disc(.97,.23,.72,.11,A,tilt,6,lift=.83)
            sparkle(-.23,.119,.57,.213)
            sparkle(.29,-.29,.56,.096)
            return

        if kind=="fog":
            disc(1,1,0,.35,F)
            disc(.89,.89,.31,.21,A)
            disc(.69,.74,.5,.142,E)
            sparkle(-.21,.27,.65,.245)
            sparkle(.23,-.27,.66,.098)
            return

        if kind in ("bubble","pup","round","lash","noble","patch","needle","slit"):
            disc(1.24 if kind=="patch" else 1,1,0,.27,E if kind=="round" else L,s*.21)
            disc(.78 if kind in ("patch","pup") else .87,.91,.24,.26,ink)
            if kind in ("lash","noble","needle"):
                self.tube([q(-s*.55,.72,.4),q(s*.33,.89,.44),q(s*1.3,1.03,.26)],
                          [.08*r,.17*r,.028*r],ink,5)
            if kind in ("slit","needle"):
                disc(.115,.55,.51,.052,L,s*.25,6)
            depth = .51
        else:
            disc(1,.83 if kind in ("pebble","painted","half_moon") else 1.055,0,.45,ink,n=14)
            depth = .46

        if kind in ("star","mask_star"):
            star(self.glow,q(.05,-.02,.47),.72*r,S if kind=="star" else G,yaw,pitch,
                 5 if kind=="star" else 4)
            sparkle(-.49,.46,.48,.173)
            return
        if kind in ("hollow","glitter","rainbow"):
            if kind=="rainbow":
                for j,color in enumerate(PRISM):
                    arc(self.glow,q(0,0,.46),r*.81,r*.81,.145*r,color,
                        j*.4*pi-.08,(j+1)*.4*pi+.08,yaw,pitch,4)
            else:
                self.glow.ring(q(0,0,.45),r*.76,r*.76,r*.12,G,12,yaw,pitch,4)
            if kind=="glitter":
                star(self.glow,q(-.38,.39,.55),.46*r,S,yaw,pitch)
        elif kind in ("painted","crescent","half_moon"):
            arc(self.trim,q(0,-.19,.48),.58*r,.48*r,.128*r,S if kind=="crescent" else G,
                0,pi,yaw,pitch,6)
            sparkle(-.44,-.31,.47,.12)
            return
        elif kind=="mirror":
            for i in (-.26,.16):
                self.glow.tube([q(i-.27,-.53,.47),q(i+.27,.53,.47)],.099*r,S,5)
            sparkle(-.5,.4,.47,.17)
            return
        elif kind=="double_u":
            self.glow.tube([q(i*.32,v,.48) for i,v in zip(range(-2,3),(.22,-.35,.08,-.35,.22))],
                           .112*r,G,5,Y)
            sparkle(-.34,.45,.47,.17)
            return
        elif kind in ("triple","lantern"):
            disc(.55,.77,.45,.11,G,s*.24,10,self.glow)
            disc(.22,.59,.56,.09,ink,s*.24,8)
            depth = .66
        sparkle(-.29,.32,depth,.28 if kind in ("bubble","coal","dots","pup") else .236)
        sparkle(.29,-.29,depth,.112)

    def surface(self,x,z):
        """Front of the molded toy at an XZ sample, before applying decals."""
        depth = None
        for a,b,c in self.skin:
            u,v = x-a[0],z-a[2]
            bx,bz,cx,cz = b[0]-a[0],b[2]-a[2],c[0]-a[0],c[2]-a[2]
            det = bx*cz-bz*cx
            if abs(det)<1e-10:
                continue
            i,j = (u*cz-v*cx)/det,(v*bx-u*bz)/det
            if min(i,j,1-i-j) >= -1e-6:
                y = a[1]+i*(b[1]-a[1])+j*(c[1]-a[1])
                depth = y if depth is None else min(depth,y)
        if depth is None:
            raise ValueError(f"{self.p.slug}: detail outside skin at {x}, {z}")
        return depth

    def finish(self):
        # Placement is in the unscaled sculpt. Keep even the smallest marks
        # in the same space as the face when changing width, height or Huge.
        self.skin = [tuple(self.vertices[i] for i in face) for face in self.faces]
        m = self.trim
        violet = E if m is self and self.p.id!=307 else I
        thread = {308:L,309:D,903:D}.get(self.p.id,violet)
        def cheek(x,z,w,center=0):
            for s in SIDES:
                u = center+s*x
                y = self.surface(u,z)
                slope = (self.surface(u+w*.51,z)-self.surface(u-w*.51,z))/w
                lens(m,(u,y-.007,z),w,w*.53,w*.23,H,math.atan(slope),n=10,tilt=s*.13)

        def mark(kind,x,z,r,angle=0):
            def q(u,v,d=0):
                a = x+r*(u*cos(angle)-v*sin(angle))
                b = z+r*(u*sin(angle)+v*cos(angle))
                return a,self.surface(a,b)-r*(.045+d),b
            if kind=="sew":
                m.tube([q(t,.15*t*t) for t in (-1,-.5,0,.5,1)],.077*r,thread,5)
                for t in (-.57,0,.57):
                    m.tube([q(t-.09,-.23,.052),q(t+.09,.31,.052)],.103*r,thread,5)
            elif kind=="split":
                path = [q(u,v) for u,v in ((-.92,.08),(-.29,-.18),(.04,.2),(.34,-.12),(1,.13))]
                m.tube(path,[r*k for k in (.025,.15,.16,.13,.018)],I,6)
                m.tube([add(p,(0,-r*.117,0)) for p in path],.057*r,V,4)
            elif kind=="patch":
                c = q(0,0)
                yaw = math.atan((q(.8,0)[1]-q(-.8,0)[1])/(1.6*r))
                f = plane(c,yaw)
                lens(m,c,r,.43*r,.17*r,violet,yaw,n=10,tilt=angle)
                for t in (-.56,0,.56):
                    jewel_dot(m,f(t*r*cos(angle),t*r*sin(angle),.19*r),.113*r,D,yaw,n=6)
            elif kind=="watch":
                c = q(0,0)
                lens(m,c,r,.9*r,.37*r,I,n=10)
                lens(m,add(c,(0,-.38*r,0)),.69*r,.66*r,.11*r,D,n=8)
                lens(m,add(c,(0,-.49*r,0)),.24*r,.56*r,.09*r,I,n=6)
                jewel_dot(m,add(c,(-.23*r,-.58*r,.21*r)),r*.19,S)
            else:
                raise ValueError(kind)

        def drip(x,y,z,r,color=D):
            m.tube([(x+r*u,y-r*d,z-r*v) for u,d,v in
                    ((0,0,0),(.05,.19,.19),(-.03,.21,.66),(.01,.245,.86),(0,.24,1.05))],
                   [r*k for k in (.186,.118,.081,.17,.062)],color,7)
            jewel_dot(self.glow if self.p.id==307 else m,(x-.045*r,y-.393*r,z-.83*r),.051*r,S,0,0,6)

        def nibble(x,y,z,r):
            enamel = self if self.p.id in (108,210,310) else m
            lens(m,(x,y,z),r,r*.409,r*.158,I,n=12)
            for j in range(-2,3):
                a = (x+j*r*.339,y-r*.148,z+r*(.31-.036*j*j))
                enamel.tip(a,add(a,(-j*.026*r,-.119*r,-(.53 if j%2 else .38)*r)),r*.154,T)

        k = self.p.id
        if k==101:
            cheek(.254,-.119,.052)
            mark("sew",.012,.119,.115,.28)
        elif k==102:
            cheek(.18,-.014,.042)
            mark("sew",0,.058,.067,-.25)
            drip(.065,-.524,-.033,.115)
        elif k==103:
            cheek(.21,.036,.068)
            mark("split",.046,-.195,.138,-.74)
            nibble(0,-.557,.121,.073)
        elif k==104:
            cheek(.152,-.057,.041)
            mark("sew",0,.132,.076,-.12)
            drip(.074,-.703,-.055,.095,E)
        elif k==105:
            cheek(.207,-.066,.046)
            drip(.045,-.531,-.063,.137,I)
        elif k==106:
            cheek(.169,-.131,.049)
            mark("watch",.044,.223,.058)
            mark("sew",.208,.154,.078,.18)
        elif k==107:
            cheek(.185,-.076,.047)
            mark("split",.027,.167,.078,.97)
            drip(.014,-.547,-.057,.145)
        elif k==108:
            cheek(.268,.119,.062)
            mark("patch",.125,-.144,.129,.54)
            nibble(0,-.499,.169,.111)
            mark("split",-.126,-.062,.115,-1)
        elif k==109:
            cheek(.115,.368,.048,-.236)
            mark("watch",.234,.46,.062)
            mark("sew",-.283,-.131,.115,1.21)
            drip(-.2,-.398,.357,.152,I)
        elif k==110:
            cheek(.228,-.048,.064)
            mark("watch",0,.182,.052)
            mark("patch",-.169,-.2,.104,-.53)
        elif k==201:
            cheek(.171,-.161,.055)
            drip(.018,-.546,-.092,.129)
        elif k==202:
            cheek(.142,-.289,.039,1.314)
            mark("split",.139,.081,.207,-.72)
            mark("patch",-.139,-.126,.129,.43)
        elif k==203:
            cheek(.279,.021,.066)
            mark("watch",0,.055,.05)
            mark("sew",.573,.076,.138,.068)
        elif k==204:
            cheek(.167,.322,.041)
            drip(.042,-.269,.353,.132)
        elif k==205:
            cheek(.173,.075,.061)
            mark("watch",.813,.189,.079)
            mark("patch",-.809,.184,.126,.48)
        elif k==206:
            cheek(.151,-.066,.041)
            mark("sew",0,.102,.069,.15)
            drip(.055,-1.016,-.015,.114,I)
        elif k==207:
            cheek(.27,.148,.058)
            mark("split",.008,.443,.115,-.91)
            nibble(0,-.491,.154,.075)
        elif k==208:
            cheek(.174,-.054,.043)
            mark("watch",0,.141,.042)
            mark("sew",.006,.006,.053,-.26)
            drip(.038,-.631,-.085,.142)
        elif k==209:
            cheek(.331,-.046,.074)
            mark("watch",0,.239,.064)
            mark("split",.233,.208,.115,-.48)
        elif k==210:
            cheek(.233,.407,.063)
            mark("patch",.064,.829,.125,.41)
            mark("split",-.11,.153,.129,-1.1)
            nibble(0,-.458,.413,.094)
        elif k==301:
            cheek(.111,-.064,.031)
            mark("sew",0,.103,.067,.23)
            drip(.011,-.536,-.055,.098,E)
        elif k==302:
            cheek(.269,-.1,.069)
            mark("patch",.033,.286,.131,-.4)
        elif k==303:
            cheek(.239,.005,.056)
            mark("sew",.02,.331,.117,.16)
            nibble(0,-.732,.014,.066)
        elif k==304:
            cheek(.141,-.096,.041)
            mark("split",0,.165,.094,-.65)
            mark("watch",.035,-.14,.038)
        elif k==305:
            cheek(.177,-.126,.051)
            mark("watch",0,.18,.056)
        elif k==306:
            cheek(.167,-.133,.044)
            mark("split",.01,.059,.079,.87)
            drip(.009,-.779,-.125,.121)
        elif k==307:
            cheek(.216,-.092,.06)
            mark("sew",-.077,-.162,.102,.27)
            drip(.046,-.534,-.069,.149,I)
        elif k==308:
            cheek(.232,-.086,.061)
            mark("sew",.069,.158,.126,-.51)
            drip(.059,-.53,-.078,.133,E)
        elif k==309:
            cheek(.165,.408,.045)
            mark("sew",.074,.362,.074,-.28)
            drip(-.039,-.742,.445,.142)
        elif k==310:
            cheek(.228,-.08,.067)
            mark("split",.019,.278,.128,-.88)
            mark("watch",.05,.445,.061)
            nibble(0,-.699,-.17,.1)
        elif k==901:
            cheek(.175,-.083,.045)
            mark("sew",.007,.16,.085,-.37)
        elif k==902:
            cheek(.25,-.1,.058)
            nibble(0,-.54,-.074,.111)
            mark("patch",.069,.215,.115,-.32)
            drip(-.068,-.558,-.09,.16)
        elif k==903:
            cheek(.179,.401,.052)
            mark("sew",.006,.316,.091,.11)
            x,_,z = self.tail_eye
            mark("watch",x,z,.071)
        if k in (308,901):
            self.roles = [F if role==A else role for role in self.roles]
        del self.skin

    def mouth(self,y,z,r,x=0,role=None):
        kind = self.p.mouth
        if kind=="hidden":
            kind="gentle"
        color = role or self.ink
        if kind not in ("beak","kiss"):
            y -= .018
        if kind in ("grin","closed","gentle","line","underside"):
            r *= .74
        c = (x,y,z)
        if kind in ("button","o","tiny_o","kiss","pout","pursed"):
            if kind=="kiss":
                for s in SIDES:
                    self.ball((x,y,z+s*r*.38),(r,r*.65,r*.48),F,7,3)
            elif kind in ("button","pout"):
                lens(self,c,r,r*.68,r*.45,color,n=8)
                if kind=="pout":
                    self.ball((x,y-r*.32,z-r*.52),(r*.77,r*.45,r*.34),A,6,3)
            else:
                self.ring(c,r,r*(1.08 if kind in ("tiny_o","o") else .59),.35*r,color,8)
        elif kind=="beak":
            self.jewel((x,y+.045,z+.015),(x,y-.093,z-.058),r,L,F)
        else:
            rise = {"line":.11,"grin":.26,"paint":.48,"small":.21,
                    "closed":.18,"gentle":.31,"underside":.29,"whisker":.37,"whiskered":.31}[kind]
            self.tube([(x+r*i,y+abs(i)*r*.045,z+rise*r*i*i)
                       for i in (-1,-.66,0,.66,1)], [r*v for v in (.061,.095,.11,.095,.061)],color,6)

    def split(self,pos,w,h,depth,top,bottom,count,*,yaw=0,pitch=0,roll=0,
              lining=V,bite=.39,rows=1,stitches=()):
        """Trace both torn edges in the same frame as the teeth and thread."""
        face = plane(pos,yaw,pitch)
        r = min(w,h)
        def f(x,z,d=0):
            return face(w*x*cos(roll)-h*z*sin(roll),h*z*cos(roll)+w*x*sin(roll),d*r)

        def edge(profile,x):
            t = (x+1)*.5*(len(profile)-1)
            j = min(int(t),len(profile)-2)
            return profile[j]+(profile[j+1]-profile[j])*(t-j)

        loop = [(2*i/(len(top)-1)-1,z) for i,z in enumerate(top)]
        loop += [(1-2*i/(len(bottom)-1),z) for i,z in enumerate(reversed(bottom))]
        # Convex end caps behind the shell and at the bottom of the hollow.
        oval = [(-a,b) for a,b in circle(len(loop),pi/len(loop))]
        back = [f(.69*x,.73*z,-depth/r) for x,z in oval]
        throat = [f(.33*x,.28*z,-.32) for x,z in oval]
        folds = [[f(x*scale,z*scale,d) for x,z in loop] for scale,d in
                 ((1.16,-.34),(1.11,.012),(1,.066),(.94,0),(.84,-.17))]
        self.true.loft([back,*folds,throat],[C,C,I,lining,I,K],K)

        for row in range(rows):
            scale = 1-.15*row
            for sign,profile in ((1,top),(-1,bottom)):
                n = count-row*3-(sign<0)
                for i in range(n):
                    x = 2*(i+.5)/n-1
                    z = edge(profile,x)
                    gap = edge(top,x)-edge(bottom,x)
                    reach = bite*gap*(1.23 if i in (1,n-2) else .72 if (i+row)%2 else 1)
                    root = f(x*scale,z*scale,(.012,-.186,-.273)[row])
                    end = f(x*scale*(1-.23*reach),z*scale-sign*reach*scale,.36-.198*row)
                    self.teeth.tip(root,end,min(.92*w/n,.235*h)*scale**2,T,5 if self.rich else 4)
        for x in stitches:
            a,b = f(x,edge(top,x),.12),f(x+.12,edge(bottom,x+.12),.14)
            self.true.tube([a,f(x+.066,0,.47),b],[r*.071,r*.028,r*.063],lining,4)
        return f

    def watch(self,pos,r,iris=Q,yaw=0,pitch=.12,tilt=0,n=10):
        """One closed socket. The luminous iris narrows to a slit."""
        f = plane(pos,yaw,pitch)
        loop = circle(n)
        def section(w,h,d):
            return [f(r*(a*w*cos(tilt)-b*h*sin(tilt)),r*(a*w*sin(tilt)+b*h*cos(tilt)),r*d)
                    for a,b in loop]
        self.true.loft([section(.79,.64,-.55),section(1,.86,.05),
                        section(.77,.67,.39),section(.19,.57,.56)],[C,K,iris],K)

    def talon(self,m,path,r):
        m.tube(path,[r*.86,r,r*.52,r*.035],[C,C,K],6,Y)

    # Pond
    def form_moss_zip(self):
        self.body(.405,.355,.40,.02,.70)
        self.eyes(.174,-.513,-.018,.106,.27)
        self.mouth(-.506,-.118,.042)
        self.view = (.8,-1,.32)
        for j in range(3):
            self.leaf((0,.39,.02),(0,.59,.13*j-.10),(.04,.78,.24*j-.21),
                      .116,F if j!=1 else B,X,.67)
        for j in range(3):
            y = -.23+.225*j
            for i in (-1,0,1):
                self.leaf((.15*i,y,.18),(.21*i,y+.035,.34-.065*abs(i)),
                          (.31*i,y+.155,.51-.15*abs(i)-.045*j),.135,F if (i+j)%2 else B,Y,.76)
        for s in SIDES:
            # The zipper starts behind the smile and bows out past the fins.
            path = [(s*x,y,z) for x,y,z in ((.312,-.47,-.046),(.475,-.35,-.032),
                    (.535,-.173,.021),(.439,.08,.064),(.29,.307,.11),(.155,.509,.18))]
            gaps = [.028,.114,.191,.173,.104,.012]
            self.true.tube(path,[(.116,g+.024) for g in gaps],K,8,Z)
            for k in SIDES:
                jaw = self.jaws[k]
                rim = [add(p,(s*.075,0,k*g)) for p,g in zip(path,gaps)]
                jaw.tube(rim,[.027,.065,.079,.067,.056,.01],C,7)
                jaw.tube([add(p,(s*.056,0,-k*.016)) for p in rim],.016,Q,5)
                for j in range(1,5):
                    x,y,z = rim[j]
                    jaw.leaf((x-s*.09,y,z),(x+s*.053,y+.047,z+k*.089),
                             (x+s*.093,y+.218,z+k*(.217-.023*j)),.105,C,X,n=5)
                for j in range(5):
                    for i in range(3):
                        t = (i+.5+.2*k)/3
                        x,y,z = add(rim[j],mul(sub(rim[j+1],rim[j]),t))
                        gap = gaps[j]*(1-t)+gaps[j+1]*t
                        self.teeth.tip((x+s*.052,y,z),(x+s*.115,y+.041,z-k*gap*(1.18-.31*(i%2))),.034,T,4)

    def form_drop_jaw(self):
        self.body(.246,.133,.31,0,.75,slim=True)
        self.tube([(0,.43,0),(.025,.71,0),(.22,1,.03),(.28,1.13,.17),(.24,1.17,.29)],
                  [(.13,.07),(.105,.075),(.065,.09),(.045,.059),(.009,.015)],B,8)
        for s in SIDES:
            self.ball((s*.17,-.372,.105),(.126,.144,.127),B,12,6)
            for y in (-.21,.30):
                self.tube([(s*.126,y,0),(s*.30,y+.048,-.047),(s*.344,y-.052,-.127)],
                          [.075,.072,.044],B,6)
                self.ball((s*.35,y-.074,-.13),(.093,.092,.04),F,8,4)
        for i in range(4):
            self.ball((0,.023+i*.153,.115-.015*i),(.075,.065,.049),F,6,3)
        self.eyes(.168,-.492,.127,.11,.31,.19)
        self.mouth(-.513,-.038,.148)
        f = self.split((0,-.693,-.263),.254,.347,.34,
                       (.44,.95,.88,1,.53),(-.29,-.94,-1.18,-.83,-.19),10,
                       pitch=.47,roll=-.13,bite=.33,stitches=(-.84,.68))
        for s in SIDES:
            self.jaws[s].tube([(s*.178,-.34,.028),f(s,.54,-.04),f(.77*s,-.89),f(0,-1.21)],
                              [.095,.068,.061,.037],[C,C,I],7)
        self.true.tube([f(0,-.52,-.13),f(.11,-.67,.63),f(.39,-.43,1.19),f(.63,.21,1.71)],
                       [(.081,.043),(.066,.029),(.038,.024),(.004,.006)],[I,I,V],7,Z)
        for s in SIDES:
            self.jaws[s].tip(f(s*.771,-.82,-.11),f(s*.623,-1.49,.51),.065,C)
        self.view = (.8,-1,.42)

    def form_double_split(self):
        self.ball((0,0,0),(.50,.438,.393),B,16,8)
        self.torso()
        self.ball((0,-.342,-.10),(.324,.243,.282),L,16,7)
        for s in SIDES:
            self.ball((s*.389,.055,-.211),(.208,.252,.183),F)
            self.ball((s*.375,-.19,-.36),(.129,.201,.065),B,7,3)
            self.ball((s*.249,-.241,.26),(.235,.228,.231),B,12,6)
        self.eyes(.257,-.448,.286,.186,.24,.15)
        self.mouth(-.505,.124,.052)
        f = self.split((0,-.656,.016),.528,.218,.388,
                       (.08,.5,.98,1.28,.7,.37,.11),(-.15,-.58,-1.21,-.93,-.52,-.49,-.07),
                       16,roll=1.43,yaw=.146,bite=.33,lining=Q,stitches=(-.76,.26,.59))
        for s in SIDES:
            jaw = self.jaws[s]
            jaw.tube([(s*.42,-.12,-.25),(s*.386,-.421,-.095),(s*.28,-.535,.075),
                      (s*.09,-.46,.387)],[.17,.178,.109,.031],C,8)
            jaw.leaf((s*.361,-.332,-.221),(s*.541,-.371,-.065),
                     (s*(.72+.068*s),-.254,.236+.115*s),.137,I,Y)
        self.watch(f(-.2,.04,.03),.117,V,.15)
        self.view = (.38,-1,.23)

    def form_scissors(self):
        self.body(.172,.165,.23,.015,.64,True)
        self.tail(.015,reach=.23)
        self.eyes(.128,-.482,.05,.092,.65)
        self.tube([(0,-.434,-.02),(0,-.63,-.036),(0,-.946,-.054)],
                  [(.144,.1),(.109,.067),(.03,.027)],B,12,Z)
        for s in SIDES:
            self.tube([(s*.129,-.48,-.043),(s*.102,-.63,-.052),(s*.01,-.944,-.055)],.008,E,5)
            self.leaf((s*.104,-.091,-.039),(s*.196,.084,-.089),(s*.239,.316,-.144),.062,F,Z)
            self.tube([(s*.146,-.39,.015),(s*.17,-.07,.01),(s*.135,.22,.019),
                       (s*.044,.49,.025)],[.014,.022,.018,.008],L,5)
        for j in range(3):
            self.tip((0,.24*j-.25,.10-.012*j),(0,.019+.24*j,.40-.063*j),.058,F)
        self.split((0,-.747,-.021),.231,.174,.36,
                   (.25,.99,.61,.18),(-.26,-.68,-1,-.35),8,yaw=.26,roll=.26)
        self.true.tube([(0,-.579,-.047),(0,-.944,-.057),(.016,-1.153,-.092)],
                       [.132,.063,.004],I,7)
        self.true.tube([(0,-.231,.016),(0,-.426,.043),(0,-.693,-.042)],
                       [(.219,.16),(.271,.177),(.209,.144)],C,9,Z)
        self.true.tube([(0,-.798,-.002),(0,-.982,.023),(.016,-1.177,-.082)],
                       [.061,.036,.004],V,5)
        for s in SIDES:
            for k in SIDES:
                path = [(s*.077,-.379,k*.079),(s*.238,-.663,k*.194),
                        (s*.378,-1.052,k*.347),(s*.223,-1.332-.118*k*s,k*.496)]
                jaw = self.jaws[s]
                self.talon(jaw,path,.103)
                jaw.tube([add(p,(-s*.041,-.01,-k*.046)) for p in path[:3]],
                         [.044,.055,.015],Q,5)
                for i in range(6):
                    a = add(path[1],mul(sub(path[2],path[1]),i*.19))
                    self.teeth.tip(a,add(a,(-s*.114,-.081,-k*(.202-.054*(i%2)))),.043,T)
        self.view = (1.06,-1,.47)

    def form_bloom(self):
        self.body(.298,.219,.27,.018,.76)
        self.tube([(0,.31,0),(.031,.56,.04),(.105,.75,.184),(.167,.84,.368)],
                  [(.135,.12),(.062,.173),(.041,.144),(.009,.016)],[B,F,F],8,Z)
        self.eyes(.152,-.511,.055,.107,.26)
        self.mouth(-.511,-.061,.124)
        for s in SIDES:
            for y in (-.176,.245):
                self.tube([(s*.131,y,-.047),(s*.257,y,-.172),(s*.268,y-.117,-.214)],
                          [.079,.062,.049],B,6)
                self.ball((s*.277,y-.131,-.212),(.082,.068,.039),L,6,3)
            for j in range(3):
                a = .99-.64*j
                x,z = .209+.286*cos(a),.061+.389*sin(a)
                self.leaf((s*.194,-.311,.041),(s*(.13+x*.54),-.264,z*.71),(s*x,-.234,z),.102,F,Y,.72)
                self.dot((s*x,-.234,z),.043,S)
                joint = (s*(x+.173),-.277,z+.236-.178*j)
                knee = (s*(x+.294),-.46,z+.18-.244*j)
                self.talon(self.jaws[s],[(s*x,-.234,z),joint,knee,
                           (s*(x+.176),-.732,z-.032-.224*j)],.068)
                if j!=1:
                    self.watch(add(knee,(0,-.037,0)),.071,V,n=7)
        # The two gill fans pull the lips in opposite directions.
        self.split((0,-.682,-.008),.498,.144,.39,
                   (.06,.52,.43,1.34,.68,.77,.13),(-.18,-1.23,-.83,-.68,-.34,-.56,-.08),
                   15,yaw=.32,roll=-.39,lining=Q,bite=.53,stitches=(-.59,.51))
        self.watch((-.124,-.65,.167),.126,V,.12,tilt=-.42)
        self.watch((.126,-.602,.114),.086,V,.46,tilt=-.42)
        for s in SIDES:
            self.jaws[s].leaf((s*.129,-.334,.07),(s*.311,-.553,.202),
                              (s*.234,-.781,.483),.128,C,Y)
            self.jaws[s].tube([(s*.079,-.373,-.047),(s*.196,-.595,-.227),
                               (s*.306,-.682,-.378),(s*.281,-.815,-.521)],
                              [(.146,.066),(.158,.076),(.097,.051),(.01,.004)],[C,I,C],6,Y)
            self.jaws[s].tip((s*.212,-.593,-.229),(s*.177,-.824,-.132),.057,T)

    def turtle(self,ice):
        self.lathe(0,0,[(-.175,.34,.38),(-.105,.443,.5),(.049,.455,.5),(.19,.33,.37),(.26,.13,.16)],
                   [L,F,F,B],12)
        self.torso()
        for s in SIDES:
            for k in SIDES:
                if ice:
                    self.tube([(s*.275,k*.245,-.033),(s*.376,k*.324,-.18),(s*.417,k*.35,-.304)],
                              [.122,.126,.086],[B,F],7)
                else:
                    self.leaf((s*.22,k*.2,-.056),(s*.446,k*.289,-.127),
                              (s*.602,k*.457,-.157),.152,B,Z,.55)
        self.ball((0,-.482,-.056),(.286,.248,.213),B,14,7)
        self.eyes(.126,-.694,-.014,.092,.43)
        self.mouth(-.722,-.079,.065)

    def form_shell_lid(self):
        self.turtle(False)
        self.lathe(0,0,[(.04,.525,.555),(.10,.547,.58),(.19,.469,.494),(.293,.343,.39),(.354,.141,.173)],
                   [F,B,B,B],12)
        for a,b in circle(6):
            self.leaf((.052*a,.052*b,.284),(.276*a,.276*b,.313),(.512*a,.512*b,.153),.098,F,Z,.26,5)
        for a,b in circle(5):
            self.leaf((0,0,.318),(.096*a,.096*b,.376),(.173*a,.173*b,.49),.093,L)
        self.dot((0,0,.443),.074)
        self.true.lathe(0,0,[(.084,.526,.589),(.254,.559,.572),(.54,.382,.422),(.65,.16,.23)],
                        [C,K,C],12)
        for s in SIDES:
            jaw = self.jaws[s]
            jaw.tube([(s*.483,.066,.113),(s*.439,.072,.441),(s*.256,.134,.74),
                      (s*.103,.27,1.092+.147*s)],[(.51,.081),(.526,.132),(.356,.127),(.016,.011)],C,7,X)
            for j in range(3):
                x = s*(.113+.166*j)
                y = -.578+.064*j*j
                self.teeth.tip((x,y,.188),(x*.94,y-.039,.421-.044*(j%2)),.064,T)
        self.watch((0,-.411,.514),.294,Q,n=12)
        for s in SIDES:
            self.watch((s*.348,-.372,.404),.114,V,n=7)
        self.split((0,-.834,-.128),.237,.123,.222,
                   (.15,.86,.59,.95,.12),(-.24,-.84,-1,-.8,-.18),9,bite=.55)

    def koi(self,red):
        self.body(.259 if red else .27,.263,.19,.073,.65)
        self.eyes(.146,-.501,.052,.106,.48)
        self.mouth(-.514,-.054,.066 if red else .033)
        for j in range(3):
            self.ball((.054*(-1)**j,-.239+.21*j,.192-.022*j),(.151,.119,.097),A if red else F,7,3)
        for s in SIDES:
            self.tube([(s*.185,-.185,-.055),(s*.337,-.103,-.15),(s*.407,.126,-.237),
                       (s*(.50 if red else .37),.424 if red else .211,-.14)],
                      [(.079,.045),(.116,.044),(.073,.036),(.012,.01)], [F,A if red else F,F if red else L],6,Z)
        if red:
            for j in (-1,0,1):
                self.tube([(0,.444,.075),(.119*j,.64,.189*j+.051),(.164*j,.853,.326*j+.109),
                           (.131*j,1.062,.429*j+.009),(.012*j,1.187,.463*j-.197)],
                          [(.09,.052),(.129,.046),(.126,.031),(.055,.022),(.018,.009)],[F,A,A,F],6,X)
        else:
            self.tail(.073,reach=.439)

    def form_lure(self):
        self.koi(False)
        self.leaf((0,-.208,.186),(0,.047,.33),(0,.326,.43),.174,F,X,.32)
        self.tube([(0,-.354,.177),(0,-.473,.374),(0,-.674,.522),(0,-.854,.493),(0,-.894,.42)],
                  [.029,.026,.021,.018,.031],F,6)
        self.dot((0,-.89,.359),.088)
        # Lower jaw hangs by its narrow tip. The lure runs up through the gap.
        f = self.split((0,-.822,-.191),.388,.545,.591,
                       (.61,.74,.83,.67,.52),(.49,-.31,-1.19,-.49,.42),0,
                       yaw=.29,pitch=.33,lining=V,stitches=(-.78,.63))
        self.true.tube([f(0,-1.02),f(.24,-.74,.45),f(.36,-.31,.68),f(.06,.167,.764),
                        (0,-1.063,.405)],[.092,.081,.063,.047,.072],[I,I,V,I],7)
        self.watch((0,-1.026,.402),.184,Q,.2)
        for i in range(9):
            x = (i-4)*.196
            self.teeth.tip(f(x,.797-.21*abs(x)),f(x*.87,.54-.39*(i%3==1),.31),.046,T)
        for s in SIDES:
            m = self.jaws[s]
            m.tube([(s*.24,-.19,.12),f(s,.56),f(s*.47,-.47),f(0,-1.22,.04)],
                   [.155,.123,.083,.038],[C,C,I],7)
            for i in range(5):
                x = .16+.14*i
                a = f(s*x,1.72*x-1.2)
                self.teeth.tip(a,add(a,(-s*.123,-.075,.129)),.051,T)
            m.tube([(s*.166,-.139,0),(s*.481,-.279,.134),(s*.79,-.087,.408),
                    (s*.849,.421,.627+.15*s),(s*.683,.753,.54+.21*s)],
                   [(.113,.052),(.227,.084),(.174,.061),(.084,.042),(.006,.005)],[C,C,I,C],7,Z)
            self.tube([(s*.051,-.498,-.07),(s*.171,-.599,-.139),(s*.347,-.542,-.111)],
                      [.016,.014,.006],F,5)

    def form_drum(self):
        self.ball((0,0,0),(.5,.42,.476),B,22,11)
        self.torso()
        self.ball((0,-.322,-.115),(.37,.23,.348),L,20,10)
        self.ring((0,-.424,-.112),.336,.31,.046,A,16)
        for s in SIDES:
            self.ball((s*.384,.048,-.244),(.257,.341,.23),F,14,6)
            self.tube([(s*.357,-.179,.086),(s*.469,-.268,-.198),(s*.436,-.406,-.419)],
                      [.154,.122,.079],B)
            self.ball((s*.432,-.444,-.415),(.147,.145,.068),A)
            self.ball((s*.313,-.281,.213),(.212,.169,.188),F,14,6)
            self.glow.tube([(s*.45,-.387,.33),(s*.369,-.457,.19),(s*.489,-.419,.206),
                            (s*.402,-.421,.054)],[.025,.032,.028,.006],G,5,Y)
            self.jewel((s*.261,-.088,.31),(s*.398,-.038,.59),.097,B,A)
        self.eyes(.181,-.406,.309,.144,.25)
        self.mouth(-.476,.175,.195,role=P)
        # A lightning-shaped rip in the drum skin, still laced at both ends.
        self.true.tube([(0,-.05,-.072),(0,-.417,-.094),(0,-.644,-.112)],
                       [(.548,.49),(.629,.538),(.521,.426)],C,18,Z)
        f = self.split((0,-.804,-.094),.743,.329,.422,
                       (.06,.53,.29,1.13,.89,.58,.15),(-.17,-.51,-.99,-1.14,-.13,-.44,-.08),
                       0,yaw=.29,roll=.43,lining=Q,stitches=(-.85,-.7,.51,.69))
        self.watch(f(-.061,.026,.045),.351,V,.32,tilt=.43,n=18)
        for s in SIDES:
            for i in range(5):
                x = .339+.139*i
                z = .91-.78*(x-.33)
                self.teeth.tip(f(s*x,s*z),f(s*(x-.074),s*(z-.79+.083*i),.38),.064,T)
            fan = [(s*x,y,z,b) for x,y,z,b in ((.342,-.243,.13,-.354),(.71,-.308,.399,-.363),
                   (.907,-.36,.143,-.229),(1.256,-.266,-.015,-.032))]
            self.true.sweep([[(x,y-.069,z),(x,y+.117,z),(x,y+.117,b),(x,y-.069,b)]
                             for x,y,z,b in fan],C)
            tip = (s*1.16,-.206,.705)
            self.true.leaf(fan[0][:3],fan[1][:3],tip,.203,C,Y)
            self.true.tube([fan[1][:3],tip,fan[2][:3],fan[3][:3]],[.088,.018,.051,.005],[C,I,C],6)
            self.true.tube([(s*.32,-.06,.114),(s*.221,-.379,.417),(s*.287,-.463,.695),
                            (s*.212,-.549,.806+.092*s)],[.172,.161,.082,.006],C,8)
            self.watch((s*.219,-.517,.432),.121,V,s*.29)
            self.talon(self.true,[(s*.363,-.171,-.119),(s*.676,-.334,-.296),
                       (s*.724,-.628,-.643),(s*.477,-.84,-.867)],.132)

    def form_spiral(self):
        # A loose vertical S, broad at the head and pinched into a pennant.
        path = [(-.236,-.18,.428),(-.109,-.149,.622),(.168,-.114,.62),
                (.288,-.098,.46),(.229,-.077,.232),(-.13,-.036,.119),(-.303,.018,-.071),
                (-.25,.06,-.313),(.023,.103,-.443),(.351,.13,-.384),(.497,.14,-.163),
                (.448,.153,.053),(.518,.166,.183)]
        self.tube(path,[(w,w*.68) for w in (.112,.168,.153,.149,.139,.126,.126,.136,.111,.082,.061,.038,.008)],B,14,Y)
        self.torso()
        self.ball((-.236,-.177,.429),(.227,.207,.19),B,18,9)
        for s in SIDES:
            self.eye((-.236+.106*s,-.351,.462),.081,s,.47*s,.15)
        self.mouth(-.372,.355,.055,x=-.236)
        self.glow.tube([add(p,(0,-.052,0)) for p in path[3:]],[.054,.043,.04,.043,.049,.042,.03,.017,.012,.003],G,5)
        for i in (2,5,8):
            x,y,z = path[i]
            self.leaf((x,y,z),(x+.132,y+.02,z+.135),(x+.17,y+.051,z+.322),.088,F,Y)
        self.dot((-.347,-.206,.913),.099)
        # Keep the S visible between the splayed pairs of legs.
        self.true.tube(path,[.17,.204,.195,.183,.168,.158,.15,.16,.139,.107,.079,.054,.011],C,12,Y)
        self.true.tube([add(p,(0,-r,0)) for p,r in zip(path[2:10],(.19,.18,.17,.16,.15,.16,.14,.1))],
                       [.016,.024,.014,.009,.02,.012,.009,.003],V,6)
        for i,s in ((2,1),(3,1),(4,1),(5,-1),(6,-1),(7,-1),(9,1)):
            x,y,z = path[i]
            up = .28 if i<4 else -.25 if i>6 else .09
            knee = (x+.335*s,y-.066,z+up)
            self.talon(self.true,[path[i],knee,add(knee,(s*.129,-.116,-.121)),
                       add(knee,(s*.166,-.26,-.453))],.059)
            self.watch(add(knee,(0,-.059,0)),.064,V,n=8)
        for i in (2,3,4,5,6,7,8,9):
            self.watch(add(path[i],(0,-.153 if i<9 else -.095,0)),.103-.005*i,Q,n=8)
        f = self.split((-.304,-.549,.425),.487,.198,.39,
                       (.1,.38,.82,1.19,.78,.21),(-.06,-.52,-.73,-1.16,-.98,-.23),
                       12,yaw=.21,roll=1.29,bite=.31,lining=V,stitches=(-.82,))
        self.watch(f(.33,.03,.09),.161,Q,.24)
        for s in SIDES:
            self.teeth.tube([f(.51,s*.99),f(.253,s*1.08,.69),f(-.19,s*.86,1.04),
                             f(-.56,s*.32,.83)],[.078,.063,.038,.003],T,7)
        for s in SIDES:
            self.true.tube([(-.267,-.2,.56),(-.275+.13*s,-.214,.768),
                            (-.347+.126*s,-.206,.941),(-.347+.211*s,-.222,1.142+.086*s)],
                           [.134,.081,.058,.003],[C,I,C],7)
        self.watch((-.347,-.266,.926),.118,V)
        tendril = [f(-.68,.12),(-.538,-.708,.061),(-.586,-.718,-.125),(-.486,-.735,-.199),
                   (-.392,-.751,-.147),(-.415,-.754,-.088)]
        self.true.tube(tendril,[.066,.054,.033,.026,.015,.003],[I,I,I,V,V],7)
        self.view = (.28,-1,.12)

    def form_crown(self):
        self.lathe(0,0,[(-.397,.392,.333),(-.265,.5,.415),(.019,.467,.416),
                        (.229,.366,.343),(.302,.28,.288)],[B,B,B,L],20)
        self.torso()
        for s in SIDES:
            for j in range(3):
                self.ball((s*(.426-.049*j),-.096,-.231+.171*j),(.162,.235,.164),B,12,6)
            self.ball((s*.322,-.272,-.318),(.196,.24,.131),L,12,6)
            self.leaf((s*.064,-.406,.141),(s*.185,-.413,.172),(s*.272,-.377,.16),.061,L,Y)
        self.eyes(.15,-.399,.058,.103,.26)
        self.mouth(-.423,-.047,.048)
        self.lathe(0,0,[(.19,.36,.352),(.272,.424,.398),(.306,.386,.372)],[F,L],12)
        for i,(a,b) in enumerate(circle(8)):
            z = .47+.086*(i%2)
            self.jewel((a*.304,b*.311,.261),(a*.42,b*.413,z),.107,B,L)
            self.dot((a*.42,b*.413,z),.038)
        # The crown and the bottom of the toy become one tall trap.
        f = self.split((0,-.693,.292),.493,.726,.767,
                       (.17,.77,.86,1,.81,.72,.22),(-.35,-.79,-.88,-1,-.94,-.68,-.19),
                       16,yaw=.15,rows=2,bite=.32,stitches=(-.8,-.66,.58))
        self.true.tube([f(0,-.78,-.18),f(.18,-.47,.23),f(.16,-.12,.36),f(-.054,.08,.43)],
                       [.165,.117,.084,.092],I,9)
        self.watch(f(-.054,.08,.51),.204,Q,.15,n=14)
        for s in SIDES:
            m = self.jaws[s]
            m.tube([(s*.445,.027,-.235),(s*.497,-.384,.136),(s*.392,-.421,.787),
                    (s*.238,-.34,1.031)], [.188,.202,.213,.201],C,9)
            for j in range(3):
                x = s*(.095+.192*j)
                a = (x,-.413,.895-.086*j)
                m.jewel(a,(x*1.789,-.403,1.697-.161*j+.057*s),.167,C,I,6)
                self.watch((x,-.624,.99-.088*j),.111-.012*j,Q if j==0 else V,n=9)
            # A heavy torn mantle hangs from the outermost crown point.
            panels = []
            for x,z,hem in ((.34,.78,-.31),(.652,.99,-.77),(.796,.79,-.24),
                            (.974,.593,-.953),(1.072,.422,-.343),(1.227,.224,-.688)):
                y = -.19+.176*x
                panels.append([(s*x,y-.103,z),(s*x,y+.133,z),
                               (s*(x+.169),y+.27,hem),(s*(x+.169),y+.123,hem)])
            m.sweep(panels,[C,I,C,C,I])
            self.watch((s*.696,-.293,.451),.212,V,s*.251,tilt=s*.46,n=12)
            m.tube([f(s*.58,-.69,-.39),f(s*1.12,-.71,.17),f(s*1.28,-.34,.74),
                    f(s*1.12,-.16,1.13)],[.127,.093,.071,.004],[C,I,T],7)
        self.view = (.48,-1,.28)


    # Mistwood
    def form_telescope(self):
        self.body(.326,.37,.19,.016,.58)
        self.tail(.016,role=L,reach=.206)
        self.eyes(.194,-.486,.021,.151,.54)
        self.mouth(-.534,-.089,.042)
        for s in SIDES:
            for j in range(2):
                self.leaf((s*.255,-.20,-.042),(s*.386,.018,-.07-.114*j),
                          (s*.43,.306-.09*j,.073-.28*j),.118,L if j else F,Z,.58)
        self.tube([(0,-.196,.25),(0,-.029,.393),(0,.194,.499),(0,.339,.435)],
                  [(.142,.061),(.149,.081),(.074,.047),(.012,.013)],[F,L,A],7,X)
        # One continuous fold from the tail root, over the eyes and into the throat.
        face = plane((.045,-1.119,.015),.332,.207)
        loop = circle(24)
        shell = [[(w*a,y,h*b+z) for a,b in loop] for y,w,h,z in
                 ((.51,.081,.092,.016),(.32,.198,.224,.008),(.02,.326,.378,0),
                  (-.245,.421,.467,0),(-.481,.406,.417,.008),(-.61,.332,.309,-.014))]
        lip = [[face(a*r,b*r,d) for a,b in loop] for r,d in
               ((.281,-.354),(.359,-.278),(.307,-.229),(.464,-.136),(.536,-.042),
                (.518,.026),(.478,.057),(.422,.041),(.394,-.038),(.31,-.156),(.133,-.332))]
        self.true.loft(shell+lip,[C]*6+[I,C,C,I,I,I,Q,I,K,K],K)
        for i,(a,b) in enumerate(circle(18,pi/18)):
            r = .211 if i%3==0 else .291
            self.teeth.tube([face(.429*a,.429*b,.039),face(.371*a,.371*b,.094),
                             face(r*a,r*b,.005)],[.069,.045,.002],T,5)
        for s in SIDES:
            self.true.leaf((s*.289,-.255,0),(s*.448,.014,-.052),
                           (s*.502,.436,.126),.196,C,Z,.42,7)
            self.true.tube([(0,.423,.016),(.057,.631,.016+s*.176),(.128,.831,.016+s*.32),
                            (.153,.953,.016+s*.421)],[(.094,.082),(.182,.069),(.11,.037),(.008,.006)],
                           [C,C,I],6,X)
        self.true.leaf((0,-.19,.298),(0,.12,.476),(0,.381,.664),.231,C,X,.39,8)

    def form_lantern(self):
        self.ball((0,0,0),(.5,.439,.464),B,18,9)
        self.torso()
        self.ball((0,.078,-.284),(.386,.403,.332),F,14,6)
        self.tube([(0,.174,-.406),(.35,.383,-.377),(.677,.43,-.155),(.866,.29,.218),
                   (1.071,.062,.397),(1.278,-.08,.296),(1.314,-.14,.139)],
                  [.239,.219,.158,.095,.061,.045,.039],[B,B,B,F,F,F],8)
        for s in SIDES:
            self.leaf((s*.25,-.014,-.32),(s*.417,-.179,-.483),(s*.511,-.194,-.768),.138,L,Y)
        x = 1.314
        self.lathe(x,-.14,[(-.493,.243,.243),(-.432,.288,.288),(-.355,.226,.226),
                           (-.041,.226,.226),(.038,.272,.272),(.148,.082,.082)],[F,L,A,L,F],10)
        self.glow.lathe(x,-.14,[(-.381,.223,.223),(-.211,.26,.26),(-.043,.225,.225)],G,10)
        for s in SIDES:
            self.eye((x+s*.102,-.386,-.186),.083,s,.32*s,0)
            self.tube([(x+s*.206,-.23,-.39),(x+s*.259,-.244,-.2),(x+s*.214,-.23,0)],.027,F,5)
        self.mouth(-.378,-.267,.051,x)
        f = self.split((x,-.601,-.247),.332,.467,.562,
                       (.53,1,1,.88,.41),(-.32,-.96,-1.11,-1,-.44),10,
                       pitch=.11,lining=Q,bite=.33,stitches=(-.81,.68))
        for s in SIDES:
            jaw = self.jaws[s]
            jaw.tube([(x,-.135,s*.253-.205),(x,-.312,s*.373-.226),
                      (x,-.536,s*.463-.258)],[(.254,.113),(.366,.123),(.37,.054)],C,8,Z)
            for k in SIDES:
                jaw.tip(f(.82*k,.86*s,-.159),f(1.49*k,1.31*s),.066,C)
        self.true.tube([f(0,-.73,-.09),f(-.28,-1,.44),f(-.35,-1.32,.47),f(-.044,-1.79,.61)],
                       [.074,.052,.026,.006],I,6)
        self.view = (.15,-1,.24)

    def form_wings(self):
        self.body(.378,.143,.16,0,.8)
        self.tube([(0,.336,0),(0,.77,.021),(-.204,1.052,.149),(-.16,1.244,.252)],
                  [.09,.042,.025,.006],F)
        self.mouth(-.512,-.07,.129)
        self.eyes(.282,-.421,.156,.117,.29,.39)
        for s in SIDES:
            self.ball((s*.292,-.289,.073),(.145,.17,.136),B,12,6)
            path = [(s*.171,-.011,0),(s*.481,-.062,.017),(s*.855,.044,.042),
                    (s*1.128,.112,.204),(s*1.14,.106,.395),(s*.991,.067,.452)]
            self.tube(path,[(.451,.098),(.407,.102),(.27,.083),(.158,.069),(.101,.048),(.024,.018)],
                      [B,B,B,F,L],8,Z)
            self.leaf((s*.275,.039,.052),(s*.593,.063,.106),(s*.923,.076,.132),.149,L,Z,.26)
        # One continuous split, bowed up at the two wing tips.
        curve = [(i*.14,-.598+.0062*i*i,-.152+.0057*i*i) for i in range(-8,9)]
        gaps = [.247-.0029*i*i for i in range(-8,9)]
        self.true.tube(curve,[(.158,g+.061) for g in gaps],K,7,Z)
        for s in SIDES:
            edge = [add(p,(0,-.102,s*g)) for p,g in zip(curve,gaps)]
            self.true.tube(edge,.066,C,5)
            self.true.tube([add(p,(0,-.051,-s*.022)) for p in edge],.019,Q,4)
            for i,(a,b) in enumerate(zip(edge,edge[1:])):
                for j in range(2):
                    p = add(a,mul(sub(b,a),.19+j*.48+.067*s))
                    length = gaps[i]*(1.35 if j else .77)
                    self.teeth.tip(add(p,(0,-.033,0)),add(p,(.047*s,-.143,-s*length)),.038,T,4)
            self.talon(self.true,[(s*.816,.008,.042),(s*1.139,-.174,.195),
                       (s*1.343,-.098,.47),(s*1.402,.016,.762)],.103)
        self.view = (.27,-1,.572)

    def form_vortex(self):
        self.ring((0,0,0),.411,.427,.137,B,self.p.segments+4,pitch=.21,sides=9)
        self.torso()
        self.ball((0,-.028,.418),(.31,.24,.224),B,16,7)
        self.eyes(.135,-.245,.46,.105,.33,.18)
        self.mouth(-.246,.355,.064)
        for a,b in circle(7,-HALF):
            self.jewel((.46*a,.093*b,.454*b),(.624*a,.16*b,.657*b),.085,F,L)
        f = plane((0,-.226,0),.109,.21)
        self.true.ring((0,-.111,0),.435,.45,.159,C,22,pitch=.21,sides=8)
        lens(self.true,(0,-.164,0),.38,.38,.066,K,pitch=.21,n=18)
        spiral = []
        for i in range(43):
            a,r = .257*i,.398-.0086*i
            p = f(r*cos(a),r*sin(a),.005*i)
            spiral.append(p)
            if i%2==0:
                self.teeth.tip(p,f((r-.114)*cos(a+.29),(r-.114)*sin(a+.29),.088+.005*i),
                               .049-.00091*i,T,5)
        self.true.tube(spiral,[.044-.00086*i for i in range(43)],V,6,Y)
        for i,(a,b) in enumerate(circle(7,-HALF)):
            x,z = .499*a,.512*b
            self.true.leaf(f(x*.79,z*.79,-.109),f(x*1.21,z*1.21,-.116),
                           f(1.59*x-.25*b,1.59*z+.25*a,-.04),.134,C,Y,.61)
        self.view = (.35,-1,.264)

    def form_pincers(self):
        self.lathe(0,0,[(-.19,.40,.29),(-.11,.55,.40),(.10,.57,.41),(.20,.51,.37),(.277,.34,.25)],
                   [L,B,B,B],16)
        self.torso()
        for j in range(3):
            self.ball(((j-1)*.224,.01,.16),(.161,.247,.093),L,6,3)
        self.eyes(.19,-.345,.40,.141,.17)
        for s in SIDES:
            self.tube([(s*.139,-.147,.104),(s*.171,-.219,.36)],[.063,.054],B)
            self.ball((s*.178,-.225,.371),.132,F,9,4)
            self.leaf((s*.101,-.334,-.008),(s*.067,-.41,.039),(s*.021,-.437,-.061),.053,L)
            for i in range(3):
                y = -.124+.211*i
                self.tube([(s*.28,y,0),(s*(.728+i*.028),y+.055,.121),(s*(1.06+.092*i),y+.112,-.367)],
                          [.076,.094,.032],[B,L],5)
            self.tube([(s*.34,-.143,-.01),(s*.585,-.331,-.06),(s*.759,-.446,.086)],
                      [.111,.108,.135],B,6)
            c = (s*.812,-.452,.177)
            self.ball(c,(.244,.195,.24),B,12,6)
            for k in SIDES:
                self.leaf((s*.814,-.44,.14),(s*(.822+.122*k),-.52,.331),
                          (s*(.80+.173*k),-.526,.483-.066*k),.122,F,Y,.91)
            scale = 1.146+.217*s
            f = self.split((s*.896,-.773,.226),.292*scale,.373*scale,.456,
                           (.23,.87,1.23,.59,.16),(-.11,-.89,-1,-.66,-.31),8,
                           yaw=.13*s,roll=-.39*s,bite=.45,lining=Q)
            for k in SIDES:
                self.talon(self.jaws[s],[c,f(k,.04),f(1.29*k,.76,.02),f(1.06*k,1.916,.37)],.107)
            self.watch(f(.07,.03,-.136),.103*scale,V,n=7)
        self.view = (.321,-1,.388)

    def form_mandible(self):
        self.body(.168,.148,.27,.031,.61,True)
        self.eyes(.152,-.456,.038,.098,.81,.12)
        self.tube([(0,-.423,-.026),(0,-.57,-.039),(0,-1.024,-.013),(0,-1.146,.03)],
                  [(.127,.086),(.092,.062),(.067,.046),(.024,.023)],[B,B,L],12,Z)
        for s in SIDES:
            self.tube([(s*.104,-.468,-.057),(s*.087,-.57,-.047),(s*.063,-1.024,-.019),
                       (s*.012,-1.136,.019)],.011,P,5)
            self.leaf((s*.122,.123,0),(s*.232,.283,-.022),(s*.345,.454,-.058),.087,F,Z)
            for j in range(4):
                star(self.glow,(s*(.157-.012*j),-.161+j*.136,.021*(-1)**j),.048-j*.005,G,s*HALF)
            path = [(s*.094,-.393,.034),(s*.249,-.676,.008),
                    (s*.387,-1.212,-.012),(s*.13,-1.715,.384+.169*s)]
            self.talon(self.jaws[s],path,.094)
            for j in range(8):
                p = add(path[1],mul(sub(path[2],path[1]),j/7))
                self.teeth.tip(p,add(p,(-s*.121,-.046,.181-.091*(j%2))),.036,T)
        self.leaf((0,.448,.026),(0,.64,.036),(0,.852,.123),self.p.span*.39,F,X,.32)
        f = self.split((0,-.957,.122),.507,.246,.317,
                       (.21,.86,1.13,.87,.19),(-.14,-.66,-1,-.74,-.13),14,
                       pitch=1.36,roll=HALF,bite=.37,stitches=(-.76,.59))
        self.true.tube([f(.83,0,-.094),f(.247,0,-.16),f(-.41,0,-.16),f(-.91,0,-.09)],
                       [.039,.067,.078,.032],I,6)
        for s in SIDES:
            self.jaws[s].tube([(s*.139,-.584,-.041),(s*.192,-1.018,-.061),
                               (s*.127,-1.312,.055),(s*.035,-1.492,.149)],
                              [.103,.085,.058,.008],[C,I,V],6)
        for j in range(3):
            self.watch(f(.48-.482*j,0,.028),.066+.014*j,Q,pitch=.93,n=8)
        self.view = (1.07,-1,.63)

    def form_invert(self):
        self.lathe(0,0,[(-.06,.475,.475),(.041,.522,.522),(.125,.469,.469),
                        (.36,.407,.407),(.53,.276,.276),(.584,.12,.12)],[F,L,B,B,B],16)
        self.torso()
        self.eyes(.197,-.409,.261,.118,.42)
        self.mouth(-.467,.162,.069)
        for j,(a,b) in enumerate(circle(10)):
            self.ball((a*.47,b*.47,.007),(.124,.124,.083),L,6,3)
            if j%2==0:
                self.dot((a*.522,b*.522,-.023),.041)
        for j,(a,b) in enumerate(circle(self.p.tentacles)):
            h = .571+.146*(j%2)
            path = [(.261*a,.261*b,0),(.371*a,.371*b,-.263),(.38*a-.145*b,.38*b+.145*a,-h),
                    (.465*a-.106*b,.465*b+.106*a,-h-.119)]
            self.tube(path,[(.094,.062),(.097,.058),(.072,.046),(.034,.029)],[F,F,A],6)
            # Tassels trail in loose spirals below the lifted hem.
            self.true.tube([path[1],path[2],path[3],(.617*a+.117*b,.617*b-.117*a,-h-.49),
                            (.719*a+.026*b,.719*b-.026*a,-h-.812+.172*a)],
                           [.117,.114,.092,.058,.004],[C,C,I,V],6)
        f = self.split((0,-.736,.014),.792,.588,.75,
                       (.04,.68,.95,1.13,.99,.69,.09),(-.36,-.19,-.57,-.34,-.62,-.18,-.32),
                       0,yaw=.21,lining=V)
        for s in SIDES:
            self.true.tube([(s*.13,-.092,.53),f(s*.61,.949,-.52),f(1.01*s,.22),f(1.23*s,-.51)],
                           [.209,.163,.096,.008],C,7)
            for j in range(2):
                x = s*(.204+.335*j)
                end = f(x,-.12+.36*j+.093*s,.19)
                self.true.tube([f(x,1.02-.26*j),f(x+.042*s,.56,.16),end],[.04,.019,.046],I,5)
                self.watch(end,.168-.041*j,Q,.22,n=9)
            for i in range(4):
                x = s*(.15+i*.238)
                z = (-.46,-.535,-.253,-.26)[i]
                self.teeth.tip(f(x,z),f(x*1.086,-.716-.29*(i%2),.197),.066,T)
        self.view = (.393,-1,.177)

    def form_antlers(self):
        self.body(.244,.235,.21,.035,.49,True)
        self.tail(.035,ratio=1.29)
        self.paddles(.226)
        self.eyes(.149,-.472,.065,.099,.61)
        self.ball((0,-.465,-.05),(.148,.156,.082),L,16,7)
        self.mouth(-.615,-.066,.062)
        for i in range(5):
            self.jewel((0,-.16+.152*i,.135-.012*i),(0,-.07+.146*i,.337-i*.038),.105,F,L)
        for s in SIDES:
            for j in range(2):
                self.tube([(s*(.049+.062*j),-.55,-.066),(s*(.129+.105*j),-.628,-.156),
                           (s*(.138+.169*j),-.654,-.296)],[.028,.017,.006],L,6)
            for i in range(4):
                self.ball((s*(.217-.022*i),-.194+.146*i,.031),(.063,.104-.012*i,.123-.011*i),F,6,3)
            root = (s*.116,-.193,.114)
            path = [root,(s*.307,-.159+.143,.246+.074),
                    (s*.413,-.15+.335,.345+.129),(s*.438,-.144+.56,.54+.144)]
            self.tube(path,[.121,.098,.065,.014],[F,L,A],7)
            for j in (1,2):
                x,y,z = path[j]
                self.jewel((x,y,z),(x-s*.11,y-.101,z+.285),.059,L,A)
                self.tip((x,y,z),(x+s*.213,y+.09,z+.085),.067,A)
                self.dot((x-s*.11,y-.101,z+.285),.031)
            m = self.jaws[s]
            beam = [root,(s*.367,-.48,.016),(s*.489,-.691,-.187),
                    (s*.498,-.834,-.481),(s*.301,-1.125,-.694)]
            m.tube(beam,[.14,.122,.101,.06,.004],[C,C,C,I],8)
            for j,(x,y,z) in enumerate(beam[1:4]):
                self.talon(m,[(x,y,z),(x+s*.164,y-.087,z+.025),
                           (x+s*.247,y-.16,z+.186),(x+s*.246,y-.217,z+.409-.051*j)],.078)
                self.teeth.tip((x,y,z),(x-s*.229,y-.14,z+.095),.068,T)
                self.watch((x+s*.11,y-.145,z+.055),.073,V,s*.19)
            self.talon(m,[path[1],(s*.382,-.183,.477),(s*.527,-.31,.739),(s*.41,-.43,1.013)],.091)
        # The snout peels apart lengthwise between the two racks.
        f = self.split((0,-.835,-.061),.648,.189,.58,
                       (.06,.31,.871,1.31,.96,.27,.08),(-.11,-.69,-.83,-1.26,-.72,-.62,-.13),
                       0,yaw=.441,roll=1.431,lining=Q,stitches=(-.74,-.52,.59,.72))
        for i in range(3):
            self.watch(f(.293*i-.29,.074,-.07),.129-.028*abs(i-1),V,.441,n=10)
        for s in SIDES:
            self.jaws[s].tube([(s*.17,-.226,.044),f(.353,-s*.89,-.38),f(-.14,-s*1.49),
                               f(-.82,-s*.52,.3),f(-1.35,-s*.12,1.53)],
                              [.156,.131,.132,.091,.006],[C,C,C,I],8)
            self.teeth.tube([f(-.47,-s*.91),f(-.331,-s*.73,.78),f(.142,-s*1.038,1.42)],
                            [.071,.04,.004],T,6)
        self.view = (.72,-1,.29)

    def form_constellation(self):
        self.body(.391,.213,.184,.016,.77)
        self.tube([(0,.346,0),(0,.931,-.069),(.212,1.32,.04),(.08,1.698,.214)],[.111,.067,.046,.007],F)
        for s in SIDES:
            self.tube([(s*.164,-.01,0),(s*.517,.021,.014),(s*.899,.159,-.048),
                       (s*1.171,.397,-.219),(s*1.216,.598,-.388)],
                      [(.466,.124),(.451,.14),(.374,.096),(.19,.058),(.019,.012)],[B,B,F,F],9,Z)
            self.leaf((s*.229,-.192,-.084),(s*.367,-.472,-.233),(s*.32,-.689,-.327),.094,F)
            self.leaf((s*.334,.245,.014),(s*.667,.634,-.092),(s*.786,1.057,-.303),.194,L,Z,.34)
            self.glow.tube([(s*.272,-.439,.046),(s*.629,-.354,.068),(s*.946,-.172,-.041),
                            (s*1.16,.212,-.238)],[.018,.024,.02,.006],G,6)
        def veil(m,dz):
            m.sweep([[(a*r*(1+.071*(i%2)),b*r-.072,z+dz+.075*(i%2))
                      for i,(a,b) in enumerate(circle(16))]
                     for z,r in [(-.19,.619),(.061,.522),(.319,.296),(.37,.107)]],[L,B,L])
        veil(self,0)
        self.eyes(.224,-.558,.048,.127,.39)
        self.mouth(-.644,-.074,.094)
        lens(self,(0,-.178,.565),.262,.262,.074,A,pitch=.275,n=16)
        arc(self.glow,(0,-.267,.582),.218,.219,.045,G,1.12,5.32,pitch=.275,n=14)
        # A single curtain of baleen follows the underside of the veil.
        f = self.split((0,-.879,-.078),1.314,.322,.812,
                       (.45,.47,.513,.819,.54,.466,.42),(.33,-.42,-1.016,-1.39,-1.114,-.39,.34),
                       0,yaw=.143,lining=V)
        for j in range(-15,16):
            x = j/16
            z = .45+.339*(1-abs(x))**2
            self.teeth.tube([f(x,z),f(x*.973,z-.368,.216),
                             f(x*.903,z-(1.88-.27*(j%2))*(1-x*x),.29)],
                            [(.038,.024),(.033,.018),(.005,.003)],T,4,Y)
        # A crescent of eyes climbs from the torn veil to the moon.
        self.true.sweep([[(a*r,b*r*.85-.147,z) for a,b in circle(14)] for r,z in
                         ((.68,.057),(.594,.371),(.377,.745),(.263,.925),(.091,1.018))],C)
        self.watch((0,-.495,.736),.317,Q,.12,n=16)
        for s in SIDES:
            for j in range(4):
                x = s*(.14+.132*j)
                self.watch((x,-.831+.43*x*x,.47-.017*j*j),.115-.011*j,V,.19*s)
            # Thin membranes stretch between raised wing rays.
            web = []
            for x,y,z in ((.474,-.068,.333),(.872,-.176,.722),(1.128,-.076,.286),
                          (1.39,.095,.416),(1.686,.189,.122),(1.939,.215,.478)):
                web.append([(s*x,y-.055,z),(s*x,y+.055,z),
                            (s*x,y+.348,-.159),(s*x,y-.102,-.133)])
            self.true.sweep(web,[C,I,C,C,C])
            for j in (1,3,5):
                p = web[j][0]
                self.true.leaf(web[j-1][3],p,add(p,(s*.201,.192,.469-.039*j)),.134,C,Y)
                self.watch(add(p,(0,-.071,-.038)),.126-.009*j,Q,.19,tilt=s*.63,n=8)
            self.true.tube([f(s*.42,-.77),f(s*.58,-1.31,.36),f(s*.764,-1.92,.53),
                            f(s*.721,-2.99,.781),f(s*.516,-3.29,.99)],
                           [(.146,.067),(.133,.049),(.11,.027),(.058,.018),(.003,.003)],
                           [C,C,I,V],7,Y)
            self.true.leaf((s*.717,.19,-.017),(s*1.179,.231,-.071),
                           (s*2.014,.376,.533),.313,C,Z,.32,8)
        self.view = (.34,-1,.344)

    def form_halo(self):
        self.lathe(0,0,[(-.796,.091,.165),(-.486,.256,.236),(.084,.439,.315),
                        (.318,.50,.338),(.53,.313,.244)],[F,B,B,F],10)
        self.torso()
        self.ball((0,-.067,.528),(.408,.371,.498),F,20,10)
        for s in SIDES:
            self.leaf((s*.28,-.056,.221),(s*.531,-.055,-.17),(s*.603,-.146,-.712),.19,B,Y,.74)
            self.leaf((s*.253,-.093,.401),(s*.42,-.039,.389),(s*.614,.123,.709),.142,L,Y)
            self.tube([(s*.23,.037,.613),(s*.319,.046,1.097),(s*.391,.038,1.168)],
                      [.064,.046,.038],L)
            self.leaf((0,-.343,.236),(s*.132,-.34,.594),(s*.274,-.22,.933),.198,B,Y,.34)
            for j in range(3):
                self.tube([(0,-.301+.043*j,.034-.211*j),(s*(.214-.041*j),-.227+.039*j,.127-.211*j),
                           (s*(.401-.066*j),-.067,.181-.21*j)], [.061,.053,.021],L)
        self.eyes(.167,-.42,.582,.132,.31)
        self.mouth(-.437,.418,.116)
        self.ring((0,0,1.188),.483,.417,.064,A,18,pitch=HALF)
        for s in SIDES:
            for i in range(3):
                self.leaf((s*.389,-.06,.248-.19*i),(s*(.511+i*.033),-.134,.139-.192*i),
                          (s*(.699-.012*i),-.182,-.023-.228*i),.109,F,Y,.75)
        for a,b in circle(9):
            self.dot((a*.486,b*.418,1.188),.048)
        # Tilt the halo forward until its lower edge cuts through the chest.
        self.true.ring((0,.001,1.432),.682,.48,.041,Q,20,pitch=1.362,sides=5)
        for s in SIDES:
            self.true.tip((s*.389,-.164,1.074),(s*.673,.014,1.536),.098,C)
        self.true.ring((0,-.432,.539),.675,.754,.136,C,26,pitch=.19,sides=8)
        self.true.ring((0,-.558,.521),.683,.746,.028,Q,26,pitch=.19)
        # The fallen halo encloses a single split pupil with four hooked corners.
        f = self.split((0,-.729,.515),.609,.676,.722,
                       (.055,.213,.393,1.059,.413,.194,.049),
                       (-.067,-.206,-.37,-1.19,-.41,-.215,-.054),0,
                       yaw=.171,pitch=.18,lining=V)
        for s in SIDES:
            for v in SIDES:
                self.teeth.tube([f(s*.239,v*.644),f(s*.202,v*.491,.176),
                                 f(s*.091,v*.352,.419)],[.077,.061,.003],T,7)
                self.true.tube([f(.091*s,.91*v),f(.214*s,.573*v,.241),
                                f(.583*s,.241*v,.166),f(.978*s,.051*v,.04)],
                               [.037,.066,.059,.009],C,6)
        for i,(a,b) in enumerate(circle(11,HALF)):
            p = (.684*a,-.567+.135*b,.544+.752*b)
            self.watch(p,.104 if i else .164,Q if i%2 else V,pitch=.21,n=8)
            self.true.tip(add(p,(0,.111,0)),(.999*a,-.298, .549+1.065*b),.104,C)
        self.watch(f(0,0,-.012),.356,Q,.171,.18,n=16)
        for s in SIDES:
            for j in range(3):
                self.talon(self.true,[(s*.34,-.146,.45-.19*j),
                           (s*(.902+.14*j),-.303,.962-.482*j),
                           (s*(1.131+.076*j),-.566,.574-.521*j),
                           (s*(1.018-.149*j),-.694,-.064-.432*j)],.104)
            self.true.tube([(s*.233,-.041,.104),(s*.279,-.188,-.478),
                            (s*.128,-.28,-.901),(s*.299,-.193,-1.304+.197*s)],
                           [.216,.134,.078,.006],[C,I,C],8)
        self.view = (.422,-1,.285)


    # Glacier
    def form_icicles(self):
        self.tube([(0,-.52,0),(0,-.492,.002),(0,-.424,.01),(0,-.347,.012),
                   (0,-.239,.01),(0,-.09,0),(0,.162,0),(0,.328,-.011),(0,.5,-.106)],
                  [(.08,.069),(.154,.144),(.213,.186),(.232,.21),(.216,.201),
                   (.17,.169),(.106,.111),(.057,.061),(.008,.009)],
                  [B,B,B,B,B,F,F,F],16,Z)
        self.torso()
        self.eyes(.115,-.485,.036,.084,.59)
        self.mouth(-.508,-.043,.024)
        for s in SIDES:
            self.jewel((s*.084,-.158,-.053),(s*.188,.202,-.19),.059,F,L,4)
            self.jewel((s*.029,-.28,.074),(s*.071,.03,.259),.057,B,F,4)
            # A cone of ice shards pries the front half from the tail.
            for j in range(3):
                z = (j-1)*.269
                p = (s*.056,.301,.011*(j-1))
                elbow = (s*(.313-.027*abs(j-1)),-.321,z*.76)
                end = (s*(.442-.129*abs(j-1)),-.904+.091*j,z*1.27)
                self.jaws[s].tube([p,elbow,end],[.084,.119,.005],[C,I],5)
                for i in range(6):
                    a = add(elbow,mul(sub(end,elbow),.152*i))
                    self.teeth.tip(a,add(a,(-s*(.139-.057*(i%2)),-.085,-z*.31)),.044,T,4)
        self.split((0,-.645,.016),.316,.281,.711,
                   (.04,.54,1.18,.52,.07),(-.09,-.51,-1.09,-.63,-.11),12,
                   yaw=.294,lining=Q,bite=.52)
        self.view = (.9,-1,.32)

    def form_puff(self):
        self.ball((0,0,0),(.5,.5,.5),B,22,11)
        self.torso()
        self.eyes(.197,-.46,.045,.136,.39)
        self.mouth(-.505,-.025,.042)
        for s in SIDES:
            self.ball((s*.461,-.079,-.057),(.132,.135,.094),F,11,5)
        self.leaf((0,.389,0),(0,.562,.007),(0,.655,.031),self.p.span*.34,F,X)
        # Stretched fabric gathers at the foot of every quill.
        self.true.ball((0,0,0),(.556,.537,.554),C,16,8)
        for j in range(2):
            for i,(a,b) in enumerate(circle(11,.286*j)):
                v = unit((a,.46-.756*j,b))
                length = .776+.322*((i+j)%2)
                self.true.tube([mul(v,.409),mul(v,.608),mul(v,length)],
                               [.186,.097,.004],[C,I],5)
        # Two widely spaced stitches pinch the seam shut over a pair of incisors.
        f = self.split((0,-.611,-.087),.582,.132,.378,
                       (.146,.086,.914,1.289,.272,.056,.148),(-.074,-.183,-.336,-1.271,-.66,-.206,-.092),
                       0,yaw=.364,roll=-.186,lining=V)
        for s in SIDES:
            self.watch((s*.212,-.489,.151),.109,Q,s*.422,n=8)
            self.teeth.tube([f(s*.131,.89),f(s*.138,-.136,.426),f(s*.104,-1.024+.32*s,.511)],
                            [(.075,.046),(.058,.038),(.017,.01)],T,5,Y)
            for v in SIDES:
                x = s*.594
                self.true.tube([f(x+.077*v,.86,-.349),f(x,.02,.43),f(x-.077*v,-.816,-.349)],
                               [.025,.017,.025],Q,5)

    def form_tusks(self):
        self.body(.323,.238,.37,.064,.63)
        self.ball((0,-.289,.123),(.413,.365,.351),B,16,8)
        self.tail(.064,True,reach=.234)
        self.paddles(.304,-.086,.357,.196)
        self.eyes(.186,-.613,.167,.131,.37)
        for s in SIDES:
            self.ball((s*.067,-.619,.051),(.113,.097,.079),L,12,6)
            for j in range(3):
                self.tube([(s*.079,-.683,.054),(s*.21,-.67,.039+.041*(j-1)),
                           (s*.446,-.671,.009+.092*(j-1))],[.015,.012,.006],F,5)
        self.ball((0,-.701,.104),(.052,.039,.031),E,8,3)
        self.mouth(-.718,.021,.085)
        f = self.split((0,-.862,-.099),.313,.258,.399,
                       (.29,1,.83,.94,.41),(-.09,-.86,-1.16,-.66,-.26),11,
                       yaw=.238,roll=-.117,bite=.34,lining=Q)
        for s in SIDES:
            jaw = self.jaws[s]
            path = [(s*.145,-.577,.187),f(s*.98,.67),f(s*1.27,-.53,.49),
                    f(s*1.156,-1.69,.91),f(s*.55,-2.04-.37*s,1.19)]
            jaw.tube(path,[.121,.126,.081,.041,.003],[C,C,T,T],8)
            for j in range(3):
                a = path[2]
                jaw.tip(add(a,(0,0,-.078*j)),add(a,(-s*.129,-.06,-.063-.078*j)),.034,T)
            self.watch(f(.95*s,.68,.42),.073,V,n=8)
        self.view = (.65,-1,.29)

    def form_scales(self):
        self.body(.222,.298,.263,.024,.7)
        self.tail(.024,reach=.226)
        self.eyes(.131,-.496,.039,.108,.52)
        self.mouth(-.514,-.049,.071)
        self.leaf((0,-.164,.196),(0,.078,.343),(0,.293,.461),.172,F,X,.27)
        for s in SIDES:
            self.leaf((s*.164,-.141,-.107),(s*.281,.016,-.227),(s*.36,.281,-.263),.115,F,Z)
            for j in range(2):
                for i in range(4):
                    y = -.224+.152*i+.064*j
                    x = .207-.012*i-.011*i*i*.36
                    z = .086-.142*j
                    lens(self,(s*x,y,z),.092,.116,.03,A if (i+j)%2 else L,s*HALF,n=4)
            # Both rows peel away from the same long cut.
            slit = [(s*.201,-.416,-.086),(s*.292,-.173,-.026),
                    (s*.253,.081,.038),(s*.122,.412,.155)]
            self.true.tube(slit,[(.092,.119),(.117,.202),(.112,.166),(.077,.037)],K,8,Z)
            for k in SIDES:
                path = [add(p,(s*.065,0,k*g)) for p,g in zip(slit,(.076,.171,.139,.021))]
                self.true.tube(path,[.02,.033,.03,.008],V,5)
                for j in range(4):
                    y = -.283+.166*j+.023*k
                    x = s*(.275-.014*j*j)
                    z = .068*j-.091
                    self.true.leaf((x,y,z),(x+s*.107,y+.03,z+k*.164),
                                   (x+s*(.308-.044*(j%2)),y+.185,z+k*(.39-.039*j)),.122,C,X,.62,5)
                    for i in SIDES:
                        p = (x+s*.103,y+.041*i,z+k*.149)
                        self.teeth.tip(p,add(p,(s*.092,-.058,-k*(.197+.066*i))),.044,T,4)
        self.view = (.88,-1,.32)

    def form_hooks(self):
        self.lathe(0,0,[(-.246,.194,.199),(-.098,.346,.34),(.098,.353,.355),
                        (.387,.269,.298),(.662,.099,.109),(.758,.024,.027)],[F,B,B,B,L],16)
        self.torso()
        self.eyes(.164,-.312,.017,.137,.475)
        self.mouth(-.33,-.101,.071)
        for s in SIDES:
            self.leaf((s*.145,0,.209),(s*.282,.07,.402),(s*.348,.139,.616),.177,F,X,.495)
        for j in range(2):
            r = .296-.04*j
            self.glow.ring((0,0,.307+.112*j),r,r,.024,G if j==0 else D,12,pitch=HALF,sides=4)
        for j,(a,b) in enumerate(circle(self.p.tentacles)):
            z = -.716-.121*(j%2)
            path = [(.177*a,.157*b,-.158),(.303*a,.248*b,-.349),(.485*a,.434*b,z+.173),
                    (.496*a+.122*b,.447*b-.122*a,z),(.637*a+.063*b,.546*b-.095*a,z-.053)]
            self.tube(path,[.091,.101,.088,.058,.013],[B,F,F,L],6)
            self.glow.tube([add(p,(0,-.047,0)) for p in path[1:]],[.042,.032,.021,.005],G,5)
        self.true.lathe(0,0,[(-.213,.32,.342),(.086,.389,.411),(.351,.315,.336),
                             (.617,.158,.181),(.905,.016,.019)],[C,C,C,I],10)
        # One lid slides up the mantle, leaving the beak below it.
        self.true.tube([(0,-.144,-.026),(0,-.366,.064),(0,-.431,.271)],
                       [.267,.311,.211],C,9)
        self.watch((.025,-.518,.182),.292,Q,.251,tilt=.18,n=13)
        for s in SIDES:
            m = self.jaws[s]
            m.tube([(s*.141,-.211,-.098),(s*.266,-.497,-.226),(s*.196,-.718,-.288),
                    (s*.076,-.781,-.169+.128*s)],
                   [(.173,.116),(.191,.117),(.134,.061),(.013,.012)],[C,I,K],7,Y)
            self.teeth.tube([(s*.184,-.666,-.316),(s*.144,-.839,-.312),(s*.019,-.956,-.129+.123*s)],
                            [.106,.079,.004],T,7)
            # Two arms unroll past the skirt and turn their tips back up.
            path = [(s*.196,-.042,-.097),(s*.42,-.26,-.481),(s*.642,-.496,-.94),
                    (s*.996,-.507,-.92+.16*s),(s*1.099,-.462,-.472+.237*s),
                    (s*.92,-.501,-.213+.267*s),(s*.764,-.553,-.422+.23*s)]
            m.tube(path,[.157,.145,.117,.101,.079,.061,.009],[C,C,C,C,I,V],7)
            self.watch(add(path[4],(0,-.06,.01)),.104,V,.22,n=8)
            for j in (1,2,3):
                self.teeth.tip(path[j],add(path[j],(-.062*s,-.109,.178)),.048,T)

    def form_lunge(self):
        self.turtle(True)
        for j,(a,b) in enumerate([(0,0)]+circle(8)):
            x,y = a*.303,b*.306
            h = .628 if not j else .349+.081*(j%2)
            self.jewel((x,y,.076),(x*1.49,y*1.49+.119,h),.193 if not j else .147,F,A,5)
            self.true.jewel((x,y,.127),(x*2.12,y*1.7+.292,h+.72-.143*(j%3)),.173,C,I,5)
        self.true.tube([(0,-.202,.007),(0,-.72,-.063),(.066,-.976,.069),(.113,-1.215,.313),
                        (.106,-1.478,.483),(.056,-1.711,.455)],
                       [.303,.342,.186,.139,.198,.272],C,11)
        self.true.lathe(0,0,[(-.099,.441,.514),(.073,.531,.57),(.23,.341,.412)],C,11)
        f = self.split((.046,-1.886,.361),.365,.293,.433,
                       (.21,.81,.83,1,.25),(-.25,-.73,-1.34,-.64,-.31),13,
                       yaw=.34,bite=.419,stitches=(-.74,.564))
        for s in SIDES:
            self.talon(self.jaws[s],[(s*.176,-1.421,.457),f(s*.874,.823),f(s*1.28,.274,.612),
                       f(s*1.19,-.918,.99)],.113)
            self.watch(f(.52*s,.962,.169),.112,Q,yaw=.31)
            for j in range(3):
                p = (s*.119,-.737-.096*j,.016+.053*j)
                self.true.tip(p,add(p,(s*.298,.171,.211)),.071,C)
        self.view = (.85,-1,.394)

    def form_trident(self):
        self.body(.351,.317,.244,.112,.645)
        self.tail(.112,True,reach=.219)
        self.paddles(.306,-.094,.269,.203)
        self.eyes(.186,-.503,.052,.124,.477)
        self.mouth(-.514,-.072,.094)
        def horn(m,c,end):
            path = [add(c,mul(sub(end,c),i/5)) for i in range(6)]
            m.tube(path,[.087,.079,.063,.047,.032,.006],PRISM,7)
        horn(self.glow,(0,-.36,.179),(0,-.882,.608))
        # The spiral horn unwinds into three hooked tines.
        f = self.split((0,-1.027,.672),.393,.354,.874,
                       (-.42,.39,1.29,.41,-.42),(-.57,-.71,-.69,-.72,-.54),
                       0,yaw=.49,pitch=.536,lining=V)
        for a,b in circle(3,HALF):
            m = self.jaws[-1 if a<-.1 else 1]
            path = [(a*.111,-.399,.205+b*.127),f(a,b,-.44),
                    f(a*1.57,b*1.73,.46),f(a*1.63,b*1.89,1.62),f(a*1.29,b*1.74,2.18)]
            m.tube(path,[.161,.129,.094,.052,.004],[C,C,I,Q],7)
            for j in range(3):
                p = add(path[1],mul(sub(path[2],path[1]),j*.41))
                self.teeth.tip(p,add(p,(-a*.144,-.111,-b*.112)),.046,T)
        self.watch(f(0,-.014,.098),.237,Q,.49,.51,n=12)
        self.true.tube([(0,-.115,0),(0,-.377,.015),(0,-.598,.058),(0,-.719,.302)],
                       [(.379,.32),(.414,.372),(.317,.273),(.172,.17)],C,10,Z)
        self.true.tube([(0,-.61,-.171),(.008,-.716,-.021),(-.038,-.752,.114),
                        (.021,-.813,.216),(0,-.85,.42)],[.029,.086,.059,.041,.044],K,6)
        for s in SIDES:
            self.true.tube([(0,-.64,-.172),(s*.056,-.767,-.027),(s*.027-.038,-.792,.106),
                            (s*.031+.02,-.84,.215),(.01,-.877,.418)],[.008,.019,.014,.009,.004],V,5)
            self.true.leaf((s*.163,-.327,.196),(s*.344,-.481,.273),
                           (s*.596,-.552,.531),.191,C,Y,.73)
        self.view = (.89,-1,.374)

    def form_berg(self):
        self.body(.368,.302,.246,.107,.696)
        self.tail(.107,True,reach=.251)
        self.paddles(.33,-.094,.404,.211)
        self.eyes(.233,-.476,.068,.125,.576)
        self.mouth(-.513,-.079,.133,role=L)
        for s in SIDES:
            self.ball((s*.289,.008,-.096),(.063,.194,.111),L)
        for i in (-1,0,1):
            self.jewel((i*.14,-.054,.204),(i*.306,.138,.634-.179*abs(i)),.173,A,L,5)
            self.jewel((i*.097,.184,.119),(i*.212,.399,.436-.096*abs(i)),.138,F,A,5)
        # A fault through the ice carries the mouth down over one eye.
        f = self.split((.093,-.588,.458),.636,.39,.672,
                       (.11,.64,1.08,.76,.831,.26),(-.18,-.83,-1.14,-.89,-.69,-.22),
                       18,roll=.962,yaw=.418,bite=.368,rows=2,lining=Q,stitches=(-.73,.53))
        for s in SIDES:
            m = self.jaws[s]
            for j in range(4):
                x = .306-.137*j
                a = f(x*2,s*.723,-.43)
                m.tube([(s*.133,.129,.231),a,f(2*x+.403,s*(1.39+.122*j),-.12),
                        f(2*x+.624,s*(1.88+.167*(j%2)),.191)],
                       [.173,.18,.121,.008],[C,C,I],5)
                self.watch(f(2*x+.103,s*(1.14+.05*j),.122),.089,V,.31,tilt=.93,n=8)
            self.talon(m,[(s*.233,-.178,0),(s*.539,-.162,-.091),
                       (s*.797,-.279,-.37),(s*.981,-.412,-.651)],.154)
            for j in range(3):
                m.tip((s*.413,-.197+.046*j,-.134),(s*(.62+.126*j),.352+.046*j,-.278),.092,C)
        self.true.tube([(0,-.142,.107),(0,.19,.225),(0,.479,.369),(0,.662,.788)],
                       [(.191,.216),(.131,.357),(.088,.251),(.003,.014)],C,7,Z)
        self.watch(f(.073,.021,-.036),.149,V,.39,tilt=.984,n=14)
        self.view = (.822,-1,.377)

    def serpent(self,eclipse):
        # Lift the neck out of a lateral wave. Keep the face clear of the tail.
        path = []
        for j in range(self.p.segments+1):
            t = j/self.p.segments
            if eclipse:
                x = -self.p.bend*(2.76-2.76*cos(1.28*pi*t))
                y = -.43+.89*t+.071*sin(2*pi*t)
                z = .447-.858*sin(t*pi*1.09)-.127*sin(2*pi*t)
            else:
                x = self.p.bend*(1-cos(2*pi*t))*1.65
                y = t*1.33-.43
                z = .447-.719*sin(t*pi*.953)+.143*sin(3*pi*t)
            path.append((x,y,z))
        widths = [.178*(1-(i/self.p.segments)**1.78)+.012 for i in range(len(path))]
        self.tube(path,[(r*.88,r) for r in widths],B,10,X)
        self.torso()
        for i in range(2,len(path)-1,2):
            r = widths[i]
            self.tube([add(path[i],mul(sub(path[j],path[i]),.194)) for j in (i-1,i+1)],
                      [r*1.075,r*1.035],A if eclipse else L,8)
        end = path[-1]
        self.leaf(path[-2],end,add(end,(self.p.bend,.117,.159)),self.p.span*.154,A,X)
        self.ball((0,-.464,.511),(.317,.272,.275),B,20,10)
        self.view = ((.57 if eclipse else -.77),-1,.317)
        return path

    def form_frill(self):
        path = self.serpent(False)
        self.eyes(.135,-.705,.536,.101,.495)
        self.eye((0,-.668,.687),.064,0,0,.42)
        self.mouth(-.721,.445,.103)
        for s in SIDES:
            for j in range(5):
                a = -.365+.408*j
                x,z = s*cos(a),sin(a)
                self.tube([(x*.147,-.417,.55+.151*z),(x*.344,-.394,.55+.372*z),
                           (x*.473,-.331,.55+.523*z)],
                          [(.091,.059),(.117,.062),(.009,.012)],[F,A],6,Y)
                self.dot((x*.455,-.35,.55+.498*z),.024)
            for j in range(4):
                a = -.241+.544*j
                x,z = s*cos(a),sin(a)
                end = (x*1.086,-.42,.551+z*(1.017+.127*s))
                p = (x*.611,-.628,.55+.649*z)
                self.true.tube([(x*.105,-.373,.55),(x*.397,-.495,.55+.439*z),p,
                                end,add(end,(-s*.202,-.087,.138+.074*j))],
                               [.137,.163,.125,.069,.004],[C,C,C,I],7,Y)
                self.watch(add(p,(0,-.099,0)),.131-.013*(j%2),Q if j%2 else V,-.34,tilt=s*a)
                self.true.tip(add(p,(0,.036,0)),add(p,(-.139*x,-.113,-.173*z)),.049,I)
        for p in path[5:-1]:
            self.jewel(p,add(p,(0,.11,.205)),.066,F,A)
        # The jaw drops well below the frill. A second seam follows the spine.
        f = self.split((-.037,-.993,.223),.368,.604,.54,
                       (.49,.816,.849,.843,.67),(.27,-.937,-1.431,-1.23,.417),
                       0,yaw=-.507,pitch=.334,lining=V)
        self.watch(f(0,.349,.024),.176,Q,-.494)
        for s in SIDES:
            self.true.tube([(s*.171,-.458,.606),f(s,.52),f(s*.676,-.78),
                            f(s*.49,-1.329,.252),f(s*.56,-1.729,.87)],
                           [.161,.109,.082,.064,.005],[C,C,C,I],7)
            self.teeth.tube([f(.65*s,.743),f(.586*s,.361,.41),f(.53*s,-.31,.64),
                             f(.371*s,-.741,.427)],[.082,.069,.046,.002],T,7)
            for j in range(6):
                x = .549+.059*j
                z = -1.056+.218*j
                self.teeth.tip(f(x*s,z),f(s*(x-.39),z+.18,.186),.052,T)
        self.true.tube([f(.04,-1.34),f(-.02,-1.01,.697),f(-.631,-1.019,1.112),
                        f(-1.284,-.834,1.09),f(-1.422,-.395,1.19),f(-1.121,-.176,1.163)],
                       [.096,.079,.067,.046,.029,.003],[I,I,I,I,V],7)
        ridge = path[min(3,len(path)-3):-1]
        radii = [.213-.151*j/len(ridge) for j in range(len(ridge))]
        self.true.tube(ridge,radii,C,8)
        self.true.tube([add(p,(-.44*r,0,.87*r)) for p,r in zip(ridge,radii)],.034,V,5)
        for j,p in enumerate(ridge[::2]):
            self.true.leaf(p,add(p,(.04,.084,.322)),add(p,(.152,.32,.577-.066*j)),.131,C,X)

    def form_visor(self):
        self.body(.457,.388,.321,.099,.808,True)
        self.tail(.099,True,reach=.306)
        for s in SIDES:
            self.leaf((s*.282,-.207,-.052),(s*.516,-.104,-.27),(s*.713,.221,-.363),.205,F,Z,.664)
            for j in range(4):
                self.jewel((s*(.316-.026*j),-.333+.191*j,.086),(s*(.643-.057*j),-.228+.213*j,.481-.036*j),.147,F,B,4)
            self.leaf((0,-.532,-.192),(s*.185,-.537,.104),(s*.388,-.416,.363),.226,L,Y)
            self.jewel((s*.326,-.406,.022),(s*.484,-.661,.248),.112,F,B,4)
        for i in range(5):
            self.jewel((0,-.332+.163*i,.279),(0,-.227+.195*i,.727-.078*i),.177,L,B,5)
        self.eyes(.185,-.633,.077,.144,.242)
        self.mouth(-.683,-.165,.132)
        self.jewel((0,-.503,.315),(0,-.688,-.169),.105,B,L,4)
        f = self.split((0,-.974,.032),.689,.676,.799,
                       (.614,.668,.663,1.037,1.034,.71,.717,.714,.628),
                       (-.854,-.841,-1.316,-1.333,-.813,-.832,-.826,-.476,-.462),
                       0,yaw=.338,lining=V)
        # Broad, broken ice teeth hang at three different depths.
        for s,edge in ((1,(.64,.66,.91,1.03,.86,.71,.71,.68,.63)),
                       (-1,(-.85,-1.04,-1.32,-1.069,-.818,-.83,-.651,-.47,-.47))):
            for row in range(3):
                for j,z in enumerate(edge):
                    x = (j-4)*.216+.052*(row-1)
                    reach = (.296+.185*((2*j+row)%3))*(.48 if abs(x)<.327 else 1)
                    self.teeth.tube([f(x,z*.9,-.194+row*.108),f(x,z*.816,.124+row*.097),
                                     f(x*.96,z*.88-s*reach,.28+row*.144)],
                                    [.083,.069,.004],T,4)
        # Broken visor halves rear up like two towers.
        for s in SIDES:
            m = self.jaws[s]
            p = [(s*.286,-.315,.17),f(s*.836,.564,-.296),f(s*.721,1.224,-.14),
                 f(s*.408,1.716+.221*s,-.049)]
            m.tube(p,[(.308,.244),(.266,.249),(.213,.168),(.019,.038)],C,7,Y)
            for j in range(3):
                a = f(s*(.991-.161*j),.659+.214*j,.089)
                self.watch(a,.142-.022*j,Q,.25,n=9)
                m.jewel(add(a,(0,.15,0)),add(a,(s*(.488-.09*j),.16,.417+.112*j)),.139,C,I,5)
            for j in range(3):
                elbow = (s*(.89+.196*j),-.312+.244*j,.397-.247*j)
                self.talon(m,[(s*.386,-.159,.048),elbow,
                           (s*(1.061+.181*j),-.442+.154*j,-.224-.084*j),
                           (s*(.887+.227*j),-.956+.211*j,-1.05+.185*j)],.161-.021*j)
                self.watch(add(elbow,(0,-.109,0)),.099,V,n=8)
                m.tip(elbow,add(elbow,(s*.209,.076,.329)),.108,C)
            m.tube([f(.593*s,-.92),f(1.02*s,-.714,.426),f(1.156*s,-.174,.731),
                    f(.939*s,.287,1)],[.171,.144,.091,.004],[C,I,T],8)
        self.watch(f(.021,-.051,-.067),.278,Q,.338,n=14)
        self.view = (.678,-1,.294)

    # Blood Moon
    def form_lotus(self):
        self.koi(True)
        for j in range(2):
            self.leaf((0,-.171+.218*j,.139),(0,.039+.188*j,.357),
                      (0,.422+.201*j,.514-.057*j),.128,F if j==0 else A,X)
        for s in SIDES:
            self.tube([(s*.099,-.477,-.092),(s*.209,-.518,-.237),(s*.268,-.371,-.424),
                       (s*.309,-.21,-.394)],[.029,.035,.019,.004],[F,F,A],6)
        c = (0,-.756,-.015)
        # Four recurved fangs turn inward with the petals.
        f = self.split(c,.374,.363,.503,(.04,.36,1.16,.344,.072),(-.11,-.317,-1.12,-.29,-.059),
                       0,yaw=.426,roll=.327,lining=Q)
        self.true.tube([f(0,0,-.43),f(0,0,.166)],[.152,.119],K,9)
        self.watch(f(0,0,.221),.208,Q,.426,tilt=.33,n=12)
        for a,b in circle(4):
            self.teeth.tube([f(a,b),f(.834*a-.322*b,.834*b+.322*a,.29),
                             f(.443*a-.527*b,.443*b+.527*a,.47),f(.091*a-.481*b,.091*b+.481*a,.503)],
                            [.086,.064,.038,.002],T,6)
        for i,(a,b) in enumerate(circle(8,pi/8)):
            m = self.jaws[-1 if a<0 else 1]
            m.tube([f(a*.594,b*.644,-.619),f(a*1.183,b*1.23,-.18),
                    f(a*1.633-.241*b,b*1.699+.29*a,.169),
                    f(a*1.86-.68*b,b*2.01+.756*a,.947 if i%2 else -.558)],
                   [(.093,.06),(.152,.096),(.119,.055),(.004,.008)],[C,I,C],6,Y)
            if i%2:
                self.watch(f(a*1.362-.098*b,b*1.46+.129*a,.193),.083,V,.347,tilt=i*pi/4,n=8)
        self.view = (.72,-1,.31)

    def form_candy(self):
        self.body(.384,.326,.236,.057,.616)
        self.tail(.057,reach=.302,ratio=1.464)
        self.paddles(.331,-.081,.362,.19)
        self.eyes(.219,-.489,.056,.138,.53)
        self.mouth(-.516,-.079,.161)
        self.tube([(0,-.011,.205),(0,.075,.412),(0,.197,.643),(0,.259,.706)],
                  [(.205,.119),(.144,.076),(.064,.043),(.014,.013)],[F,F,A],7,X)
        for s in SIDES:
            for j in range(3):
                self.tube([(s*(.38-.012*j),-.23+.071*j,.066),(s*(.391-.012*j),-.19+.071*j,-.043),
                           (s*(.362-.013*j),-.212+.071*j,-.103)],[.014,.018,.006],F,5)
        self.true.tube([(0,-.089,.228),(0,.091,.486),(0,.337,.739),(.013,.563,1.038)],
                       [(.254,.153),(.241,.109),(.144,.065),(.014,.009)],C,8,X)
        # A real hinge at the gills. Both tooth beds run out along the snout.
        self.true.tube([(0,.271,.086),(0,-.111,.051),(0,-.571,.09),(0,-.775,.157)],
                       [(.234,.206),(.513,.419),(.48,.376),(.387,.216)],C,14,Z)
        for s in SIDES:
            m = self.jaws[s]
            for j in range(3):
                self.watch((s*(.191+.127*j),-.914+.167*j,.578-.068*j),.153-.019*j,V,.46*s)
                m.tube([(s*.284,-.22+.126*j,.019),(s*(.577+.033*j),-.11+.166*j,-.184+.156*j),
                        (s*(.807+.089*j),.334+.163*j,-.412+.331*j),
                        (s*(.87+.107*j),.909+.119*j,-.564+.489*j)],
                       [(.14,.091),(.191,.098),(.124,.059),(.006,.005)],[C,I,C],7,Z)
            # Sides of the mouth stretch as the lower jaw swings clear of the face.
            m.sweep([[(s*x,y,z),(s*(x-.071),y,z),(s*(x-.071),y,b),(s*x,y,b)]
                     for x,y,z,b in ((.407,-.27,.121,.077),(.441,-.539,.211,-.309),
                                     (.392,-.815,.217,-.596))],[C,I])
            m.tube([(s*.392,-.817,.221),(s*.383,-.817,-.08),(s*.382,-.825,-.548)],
                   [.031,.012,.023],Q,5)
            m.tube([(s*.37,-.393,.186),(s*.381,-.589,.403),(s*.237,-.807,.526),
                    (s*.078,-.994,.532)],[.231,.199,.176,.124],C,8)
        for sign in SIDES:
            profile = [(.344,-.279,.081),(.473,-.681,.022+.172*sign),
                       (.364,-1.137,.086+.274*sign),(.217,-1.452,.103+.361*sign),
                       (0,-1.581,.112+.396*sign)]
            if sign<0:
                profile = [(x,y+.066*j,z-.201*j) for j,(x,y,z) in enumerate(profile)]
            self.true.loft([[(-w,y,z),(0,y,z-.047*sign),(w,y,z),(w,y,z+sign*.117),
                             (0,y,z+sign*.171),(-w,y,z+sign*.117)] for w,y,z in profile[:-1]],
                           [[K,K,C,C,C,C]]*3,C)
            for s in SIDES:
                bed = [(s*x,y,z) for x,y,z in profile]
                self.jaws[s].tube(bed,[.172,.157,.147,.132,.112],C,9,Z)
                self.true.tube([add(p,(-s*.038,0,-sign*.08)) for p in bed],
                               [.061,.062,.071,.066,.049],I,6)
                for row in range(3):
                    for j in range(10):
                        t = .61+.329*j+.072*row
                        i = int(t)
                        p = add(bed[i],mul(sub(bed[i+1],bed[i]),t-i))
                        root = add(p,(-s*(row-.59)*.078,.035*row,-sign*.098))
                        h = (.129+.053*t+.096*(j%3==1))*(1-.178*row)
                        self.teeth.tip(root,add(root,(-s*.067,.104,-sign*h)),.073-.012*row,T,4)
        self.true.tube([(0,-.318,-.115),(0,-.764,-.457),(.144,-1.186,-.712),
                        (.299,-1.461,-.608),(.391,-1.542,-.38),(.299,-1.573,-.263)],
                       [.171,.132,.114,.082,.044,.006],[I,I,I,I,V],8)
        self.view = (.709,-1,.287)

    def form_corona(self):
        path = self.serpent(True)
        self.tail_eye = path[round(.42*self.p.segments)]
        end = path[-1]
        self.jewel(end,add(end,(-.302,-.041,.143)),.104,F,A)
        self.glow.ring(add(end,(0,-.043,.02)),.146,.146,.019,G,12)
        for s in SIDES:
            self.jewel((s*.133,-.401,.512),(s*.429,-.402,.904),.128,F,A)
            self.tube([(s*.161,-.508,.424),(s*.358,-.414,.278),(s*.471,-.151,.215),
                       (s*.382,-.069,.124)],[.069,.052,.033,.008],[F,F,L],6)
        c = (0,-.694,.595)
        lens(self,c,.226,.226,.066,F,n=16)
        self.glow.ring((0,-.754,.595),.194,.194,.021,G,16)
        self.dot((.144,-.789,.726),.034,S)
        lens(self,(0,-.756,.596),.139,.152,.026,P,n=16)
        jewel_dot(self.glow,(-.047,-.785,.643),.044,S)
        jewel_dot(self.glow,(.053,-.785,.557),.018,S)
        self.mouth(-.752,.397,.088)
        # The tail eclipse repeats in the throat, with an off-centre pupil.
        c = (0,-.996,.568)
        face = plane(c,.372,.146)
        self.true.tube([(0,-.281,.546),face(0,0,-.32),c],
                       [.341,.53,.442],C,16)
        lens(self.true,c,.468,.462,.079,K,.372,.146,n=22)
        self.true.ring(face(0,0,.044),.467,.457,.053,V,24,.372,.146)
        self.watch(face(-.035,.019,.117),.268,Q,.372,.146,n=16)
        for j,(a,b) in enumerate(circle(9,HALF)):
            m = self.jaws[-1 if a<0 else 1]
            p = face(.57*a,.57*b,.02)
            m.tube([face(.301*a,.303*b,-.369),p,face(.731*a-.134*b,.731*b+.134*a,.011),
                    face(.879*a-.486*b,.879*b+.486*a,.288)],
                   [.209,.139,.078,.004],[C,C,I],7,Y)
            self.watch(add(p,(0,-.104,0)),.103,V if j%3 else Q,.37,n=8)
            for i in range(4):
                t = (j+i*.25)*2*pi/9+HALF
                r = .287 if i else .221
                self.teeth.tip(face(.456*cos(t),.456*sin(t),.079),
                               face(r*cos(t+.233),r*sin(t+.233),.184),.042,T)
        for j in range(3,len(path)-2,2):
            x,y,z = path[j]
            t = j/self.p.segments
            self.true.tube([path[j-1],path[j],path[j+1]],[.082,.164-.06*t,.044],C,7)
            self.watch((x,y-.126,z),.091-.036*t,Q,.292,n=8)
            self.talon(self.true,[path[j],(x+.204,y-.019,z-.176),
                       (x+.373,y-.134,z-.289),(x+.471,y-.362,z-.157)],.062)
        self.watch(add(end,(0,-.088,.02)),.151,V,.182,n=12)


def generate(raw,key=None):
    p = SimpleNamespace(**raw)
    if type(p.id)!=int or not re.fullmatch("[a-z][a-z0-9_]*",p.slug):
        raise ValueError("Invalid creature name")
    name = f"{p.id}_{p.slug}"
    length,badge = TIERS[p.rarity]
    colors = dict(p.palette,**EXTRA,Rarity=badge)
    colors[C] = {1:"#283F49",2:"#373451",3:"#304562",9:"#3E2D4F"}.get(p.id//100,colors[C])
    if raw.get("shiny",False):
        colors.update(p.shiny_palette)
    model = Creature(p)
    reveal = name+"_TrueForm"
    parts = {k:m for k,m in ((name,model),(name+"_Glow",model.glow),(reveal,model.true),
                              (reveal+"_JawL",model.jaws[-1]),(reveal+"_JawR",model.jaws[1]),
                              (reveal+"_Teeth",model.teeth)) if m.faces}
    if min(p.width,p.height)<=0:
        raise ValueError("Nonpositive body scale")
    def shape(v):
        x,y,z = v
        return x*p.width,y,z*p.height
    core = [shape(v) for v in model.core]
    pivot = origin(core)
    width = max(b-a for a,b in bounds(core)[:2])
    scale = STUD*length*(2 if raw.get("huge",False) else 1)/width
    for m in parts.values():
        m.vertices = list(map(shape,m.vertices))
        m.place(pivot,scale)
    return name,parts,colors,2850 if length<7 else 5700,model.view


if __name__=="__main__":
    run(generate)

