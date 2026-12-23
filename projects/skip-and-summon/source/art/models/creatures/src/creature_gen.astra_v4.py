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
    if role in ("Glow", "IchorGlow"):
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
    for r in roles:
        mesh.materials.append(materials[r])
    uv = mesh.uv_layers.new(name="StudUV")
    # Dominant plane per triangle. World-aligned coordinates in studs after
    # final scaling keep the tile pitch constant across parts and Huge.
    for poly,role in zip(mesh.polygons,model.roles):
        poly.material_index = roles.index(role)
        poly.use_smooth = False
        if poly.area <= 0:
            raise ValueError(name + ": degenerate triangle")
        n = poly.normal
        axis = max(range(3),key=lambda j:abs(n[j]))
        u,v = ((1,2),(2,0),(0,1))[axis]
        sign = 1 if n[axis]>0 else -1
        for loop in poly.loop_indices:
            co = mesh.vertices[mesh.loops[loop].vertex_index].co
            uv.data[loop].uv = (sign*co[u]/STUD,co[v]/STUD)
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
        mesh_smooth_type="FACE",use_triangles=True,bake_anim=False,add_leaf_bones=False)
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
            disc(.85,.85,.83,.125,S,mesh=self.true)
            disc(.21,.30,.97,.07,P,n=8,mesh=self.true)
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

    def maw(self,pos,w,h,count=12,yaw=0,pitch=0,depth=None,rim=V,rows=1,
            bite=.38,curve=0,power=1,taper=0):
        """Deep socket, rolled rim and staggered inward teeth in a local face plane."""
        f = plane(pos,yaw,pitch)
        r = min(w,h)
        d = depth or .64*r
        def outline(a,b):
            x = math.copysign(abs(a)**power,a)
            z = math.copysign(abs(b)**power,b)
            return w*x*(1+taper*z),h*z+curve*x*x
        loop = [outline(a,b) for a,b in circle(12 if self.p.id in (103,106,205) else 16)]
        self.true.sweep([[f(u*k,v*k,t) for u,v in loop]
                         for k,t in ((.76,-d),(1.11,-.21*r),(1.045,.015*r),
                                     (.96,.036*r),(.86,-.027*r),(.76,-.075*r))],
                        [I,rim,V,I,I])
        count += 8 if self.rich else 4
        for j in range(rows):
            k = 1-j*.235
            for i,(a,b) in enumerate(circle(count-2*j,j*.16)):
                reach = 1.21*bite*(1 if i%2==0 else .72)/rows**.55
                u,v = mul(outline(a,b),k)
                thick = min(.224*r,2.92*math.hypot(w*b,h*a)/count)*k
                self.teeth.tip(f(u,v,-.025*r),f(u*(1-reach),v*(1-reach),r*(.29+.09*j)),
                               thick,T if j==0 else ("Rose" if j==1 else "Mint"),5)
        # A lit inner throat and two asymmetric strings of moonjuice.
        sides = 3 if len(loop)==12 else 4
        self.true.ring(f(0,0,.035*r),w*.39,h*.37,r*.056,V,len(loop)-2,yaw,pitch,sides)
        self.strand(f(-.48*w,.81*h,.12*r),f(-.39*w,-.85*h,.16*r),r*.06)
        self.strand(f(.62*w,.71*h,.13*r),f(.52*w,-.79*h,.13*r),r*.044)
        return f

    def watcher(self,c,r):
        lens(self.true,c,r,r*.89,r*.41,I,n=12)
        lens(self.true,add(c,(0,-.4*r,0)),r*.69,r*.66,.13*r,V)
        lens(self.true,add(c,(0,-.54*r,0)),r*.17,r*.56,.086*r,P,n=6)

    def strand(self,a,b,r):
        mid = add(a,mul(sub(b,a),.58))
        self.true.tube([a,add(mid,(0,-r*.64,0)),add(mid,mul(sub(b,a),.16)),b],
                       [r*1.62,r*.44,r*.81,r*1.33],V,5)

    def seam(self,path,r,n=6):
        self.true.tube(path,r,I,n)
        self.true.tube([add(p,(0,-r*.83,0)) for p in path],r*.28,V,5)

    def petal(self,m,c,a,b,w,h,r,role):
        x,y,z = c
        m.leaf((x+a*w*.7,y+.08,z+b*h*.7),(x+a*w*1.23,y-.07,z+b*h*1.23),
               (x+a*w*1.84,y+.02,z+b*h*1.84),r,role,Y)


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
            # Follow the bean from just behind the cheek to the root of the tail.
            path = [(s*x,y,z) for x,y,z in ((.434,-.409,.012),(.485,-.274,0),
                    (.399,-.032,-.007),(.299,.218,.012),(.178,.431,.031))]
            self.true.tube(path,[(.071,.058),(.082,.114),(.084,.132),(.082,.11),(.061,.037)],I,8,Z)
            for y in (-.235,.097):
                x = s*(.575-.34*abs(y+.24))
                self.strand((x,y,.089),(x,y+.044,-.081),.011)
            for k in SIDES:
                self.true.tube([add(p,(s*.046,0,k*r)) for p,r in zip(path,(.041,.087,.102,.086,.03))],.018,V,5)
                for i in range(6):
                    y = -.338+.133*i
                    x = .485-.32*abs(y+.24)-.23*max(y,0)
                    z = .118-.006*(i-2.5)**2
                    self.jaws[k].leaf((s*(x-.109),y,.012),(s*(x+.041),y,k*z),
                                      (s*(x+.076),y+.044,k*(z+.129)),.085,F if i%2 else B,X,.61)
                for i in range(13):
                    y = -.331+.055*i+.015*k
                    x = .485-.32*abs(y+.24)-.23*max(y,0)
                    z = .101-.00145*(i-6)**2
                    self.teeth.tip((s*(x+.064),y,k*z),(s*(x+.114),y+.015,-k*.017),.029,T,4)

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
        self.maw((0,-.57,-.161),.227,.244,14,pitch=.37,depth=.162,power=.8,taper=.16)
        for s in SIDES:
            self.jaws[s].tube([(s*.17,-.38,-.04),(s*.209,-.49,-.22),(s*.149,-.68,-.37),(0,-.72,-.40)],
                              [.076,.06,.058,.065],[B,B,L])
            self.true.tube([(0,-.585,-.23),(0,-.79,-.245),(s*.036,-.91,-.28),(s*.108,-1.02,-.23)],
                           [(.057,.016),(.044,.016),(.029,.014),(.007,.006)],V,6,Z)
        self.view = (.8,-1,.42)

    def form_double_split(self):
        self.ball((0,0,0),(.50,.438,.393),B,16,8)
        self.torso()
        self.ball((0,-.342,-.10),(.324,.243,.282),L,16,7)
        for s in SIDES:
            self.ball((s*.389,.055,-.211),(.208,.252,.183),F)
            self.ball((s*.375,-.19,-.36),(.129,.201,.065),B,7,3)
            self.ball((s*.249,-.241,.26),(.235,.228,.231),B,12,6)
            self.jaws[s].ball((s*.37,-.332,-.012),(.237,.223,.259),B,10,5)
            self.jaws[s].leaf((s*.085,-.455,.479),(s*.207,-.482,.39),
                              (s*.4,-.435,.315),.069,F,Y)
        self.eyes(.257,-.448,.286,.186,.24,.15)
        self.mouth(-.505,.124,.052)
        self.maw((0,-.62,-.137),.151,.282,14,depth=.188,bite=.55,power=1.26)
        self.maw((0,-.493,.273),.104,.192,10,depth=.141,bite=.5,power=1.33)
        self.seam([(0,-.578,.016),(0,-.541,.126),(0,-.442,.238)],.043)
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
        self.true.tube([(0,-.59,-.042),(0,-.806,-.043),(0,-.981,-.048)],
                       [(.151,.144),(.09,.078),(.024,.025)],I,6,Z)
        self.maw((0,-.639,-.045),.185,.19,10,depth=.231,power=1.5)
        for s in SIDES:
            for k in SIDES:
                end = (s*.342,-1.146,.366*k-.04)
                self.jaws[s].tube([(s*.073,-.475,.055*k),(s*.176,-.698,.152*k-.04),end],
                                  [.094,.074,.011],[B,F],6)
                for j in range(4):
                    a = .163+.039*j
                    self.teeth.tip((s*a,-.731-.104*j,k*a-.041),(s*(a-.058),-.768-.104*j,k*(a-.084)-.04),.038,T)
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
                self.true.tube([(s*x,-.234,z),(s*(x+.10),-.26,z+.09-j*.073),
                                (s*(x+.199),-.348,z+.193-j*.11),(s*(x+.173),-.41,z+.302-j*.155),
                                (s*(x+.094),-.453,z+.329-j*.177),(s*(x+.061),-.475,z+.261-j*.174)],
                               [.054,.051,.048,.035,.023,.008],[F,F,V,V,V],6)
        c = (0,-.628,-.018)
        self.maw(c,.236,.221,14,depth=.18,power=.74)
        for a,b in circle(4,pi/4):
            self.petal(self.jaws[1 if a>0 else -1],(0,-.54,-.018),a,b,.242,.237,.142,B)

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
        self.true.tube([(0,0,.14),(0,0,.34),(0,.08,.512)],
                       [(.48,.528),(.459,.502),(.36,.37)],I,12,Y)
        for j,(a,b) in enumerate(circle(8)):
            c = (.463*a,.526*b,.26)
            yaw = math.atan2(a,-b)
            lens(self.true,c,.09,.083,.046,L,yaw,n=7)
            jewel_dot(self.true,plane(c,yaw)(0,0,.052),.047,P,yaw,n=6)
        for s in SIDES:
            self.jaws[s].ball((s*.119,.04,.56),(.434,.613,.194),B,8,4)
        self.true.ball((0,.044,.701),(.319,.334,.118),B,8,4)
        self.maw((0,-.808,-.106),.161,.096,10,depth=.165,taper=.21)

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
        self.maw((0,-.633,-.025),.296,.26,16,depth=.192,bite=.47,taper=-.23)
        for s in SIDES:
            self.jaws[s].tube([(s*.128,-.344,.169),(s*.313,-.54,.188),
                               (s*.361,-.63,-.034),(s*.246,-.608,-.214)],
                              [.119,.094,.076,.032],[B,L,F],7)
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
            for j in range(3):
                self.true.tube([(s*.245,-.552,-.085+.093*j),(s*.376,-.484,-.052+.104*j),
                                (s*.344,-.477,.016+.102*j),(s*.51,-.408,.059+.097*j)],.018,V,5)
        self.eyes(.181,-.406,.309,.144,.25)
        self.mouth(-.476,.175,.195,role=P)
        self.maw((0,-.585,-.116),.354,.32,18,depth=.221,bite=.43,power=.86)
        for a,b in circle(9):
            self.true.tip((a*.342,-.59,b*.312-.116),(a*.232,-.65,b*.207-.116),.041,V)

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
        self.true.tube([(-.391,-.187,.968),(-.324,-.21,.861),(-.176,-.253,.692),(-.22,-.315,.49)],
                       [.076,.142,.142,.165],B,10)
        lens(self.true,(-.236,-.431,.469),.168,.151,.049,G)
        lens(self.true,(-.236,-.49,.47),.042,.106,.02,P,n=8)
        self.true.ball((-.276,-.509,.521),.025,S,6,3)
        spiral = [add(p,(0,-.109,0)) for p in path[1:10]]
        spiral.extend([(.351,-.009,-.241),(.192,-.022,-.116),(.052,-.045,-.222),(.146,-.07,-.305)])
        self.seam(spiral,.081)
        for a,b in zip(spiral,spiral[1:]):
            u = unit(sub(b,a))
            self.strand(add(a,(0,-.076,.034)),add(b,(0,-.088,-.034)),.011)
            for i in range(4):
                p = add(a,mul(sub(b,a),(i+.5)/4))
                v = mul((-u[2],0,u[0]),.071*(-1)**i)
                self.teeth.tip(add(p,add(v,(0,-.037,0))),add(p,sub((0,-.111,0),mul(v,.36))),.031,T)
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
        c = (0,-.501,.51)
        self.maw(c,.402,.316,16,pitch=.12,depth=.446,rim=L,power=.82,curve=.055)
        for s in SIDES:
            self.jaws[s].tube([(s*.251,.151,.267),(s*.245,.059,.69),(s*.175,-.212,.854)],
                              [.161,.179,.203],B,8)
            for j in range(3):
                x = s*(.069+.119*j)
                self.jaws[s].jewel((x,-.168,.76),(x*1.16,-.259,.99-.029*j),.094,B,L)
                self.teeth.tip((x,-.46,.847-.038*j),(x,-.554,.686-.022*j),.072,T)
        for x in (-.174,0,.174):
            self.watcher((x,-.497,.858-.39*abs(x)),.088)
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
        for j in range(3):
            self.true.tube([(0,-.475-.104*j,-.071),(0,-.607-.104*j,-.071)],
                           [.137-.016*j,.116-.016*j],B,10)
            self.true.ring((0,-.582-.104*j,-.071),.111-.014*j,.111-.014*j,.019,L,10)
        self.maw((0,-.884,-.074),.158,.146,12,depth=.135)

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
            stalk = (x+s*.16,-.416,.307)
            self.true.tube([(x+s*.114,-.26,-.088),(x+s*.201,-.374,.144),stalk],[.047,.04,.031],B,6)
            self.true.ball(stalk,.103,L,8)
            lens(self.true,add(stalk,(0,-.082,.011)),.067,.071,.029,P)
            self.jaws[s].ball((x,-.311,-.21+s*.267),(.254,.209,.077),F)
        self.mouth(-.378,-.267,.051,x)
        self.maw((x,-.463,-.211),.242,.251,14,depth=.18)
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
        # Upturned corners follow the wing undersides.
        path = [(i*.162,-.55+.009*i*i,-.088+.0052*i*i) for i in range(-6,7)]
        for x in (-.564,-.196,.371,.731):
            self.strand((x,-.635+.34*x*x,.039),(x+.046,-.648+.34*x*x,-.191+.2*x*x),.013)
        self.true.tube(path,[(.071,.157-.009*abs(i)) for i in range(-6,7)],I,8,Z)
        for s in SIDES:
            edge = [(x,y-.018,z+s*(.133-.009*abs(i-6))) for i,(x,y,z) in enumerate(path)]
            self.true.tube(edge,.025,V,5)
            for i,(x,y,z) in enumerate(edge[1:-1]):
                self.teeth.tip((x,y-.025,z),(x+s*.031,y-.09,z-s*(.139-.009*abs(i-5))),.055,T)
                if i<10:
                    self.teeth.tip((x+.078,y-.025,z),(x+.078,y-.081,z-s*.08),.035,T)
        self.view = (.27,-1,.572)

    def form_vortex(self):
        self.ring((0,0,0),.411,.427,.137,B,self.p.segments+4,pitch=.21,sides=9)
        self.torso()
        self.ball((0,-.028,.418),(.31,.24,.224),B,16,7)
        self.eyes(.135,-.245,.46,.105,.33,.18)
        self.mouth(-.246,.355,.064)
        for a,b in circle(7,-HALF):
            self.jewel((.46*a,.093*b,.454*b),(.624*a,.16*b,.657*b),.085,F,L)
        self.true.ring((0,-.013,0),.301,.301,.064,I,16,pitch=.21)
        lens(self.true,(0,.013,0),.322,.322,.041,I,pitch=.21,n=16)
        f = plane((0,-.063,0),0,.21)
        path = []
        for i in range(33):
            a,r = .355*i,.287-.008*i
            x,z = r*cos(a),r*sin(a)
            path.append(f(x,z,.001*i))
            if i<31:
                self.teeth.tip(f(x,z,.001*i),f(x-.076*sin(a+.73),z+.076*cos(a+.73),.05+.001*i),.029-i*.00061,T)
        self.true.tube(path,.023,V,5,Y)
        for x in (-.165,.123):
            self.strand(f(x,.225,.048),f(x+.048,-.218,.054),.012)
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
                self.jaws[s].leaf(c,(s*(.825+.221*k),-.608,.241),(s*(.795+.348*k),-.633,.425),.136,F,Y,.79)
            self.maw((s*.819,-.672,.223),.285,.29,10,s*.13,depth=.22,taper=.26)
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
            self.jaws[s].tube([(s*.077,-.427,-.034),(s*.182,-.687,-.024),
                               (s*.284,-1.082,.019),(s*.193,-1.312,.127)],
                              [.082,.082,.051,.008],[F,B,L],6)
            for j in range(6):
                x = .164+.026*j
                self.teeth.tip((s*x,-.689-.081*j,.044),(s*(x-.097),-.748-.081*j,.112),.032,T)
        self.leaf((0,.448,.026),(0,.64,.036),(0,.852,.123),self.p.span*.39,F,X,.32)
        self.maw((0,-.814,.036),.191,.323,12,pitch=1.41,depth=.115,power=1.27)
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
            self.true.tube([path[-2],path[-1],(.62*a,.62*b,-h-.102),(.676*a,.676*b,-h+.034),
                            (.615*a,.615*b,-h+.092)],[.048,.057,.042,.031,.009],[A,I,V,T],5)
        self.maw((0,-.665,.141),.453,.425,20,depth=.465,rim=F)
        self.true.ring((0,-.641,.139),.487,.465,.071,B,16)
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
            for m,sign in ((self,1),(self.jaws[s],-1)):
                root = (s*.116,-.193,.114)
                path = [root,(s*.307,-.159+.143*sign,.246*sign+.074),
                        (s*.413,-.15+.335*sign,.345*sign+.129),(s*.438,-.144+.56*sign,.54*sign+.144)]
                if sign<0:
                    path = [root,(s*.323,-.427,.041),(s*.373,-.646,-.106),(s*.204,-.87,-.251)]
                m.tube(path,[.121,.098,.065,.014],[F,L,A],7)
                for j in (1,2):
                    x,y,z = path[j]
                    m.jewel((x,y,z),(x-s*.11,y-.101,z+.285),.059,L,A)
                    m.tip((x,y,z),(x+s*.213,y+.09,z+.085),.067,A)
                    if sign>0:
                        self.dot((x-s*.11,y-.101,z+.285),.031)
                    else:
                        self.teeth.tip((x,y,z),(x-s*.193,y-.039,z+.032),.073,T)
        self.maw((0,-.669,-.015),.294,.236,14,depth=.212,power=.83,taper=.22)
        for s in SIDES:
            self.watcher((s*.353,-.709,-.086),.061)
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
        veil(self.true,.80)
        lens(self.true,(0,-.188,1.044),.262,.262,.074,A,pitch=.275,n=16)
        lens(self,(0,-.178,.565),.262,.262,.074,A,pitch=.275,n=16)
        arc(self.glow,(0,-.267,.582),.218,.219,.045,G,1.12,5.32,pitch=.275,n=14)
        self.maw((0,-.791,-.087),.47,.21,18,depth=.425,curve=.019,power=.84)
        for i in range(2):
            for j in range(5-i):
                x = (j-2+.5*i)*.161
                c = (x,-.664+.171*i+.63*x*x,.201+.137*i-.71*x*x)
                lens(self.true,c,.104,.098,.15,I)
                lens(self.true,add(c,(0,-.161,0)),.08,.077,.022,V)
                lens(self.true,add(c,(0,-.19,0)),.034,.05,.012,P,n=6)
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
        self.true.ring((0,-.339,.578),.531,.533,.091,I,20)
        self.true.ring((0,-.401,.578),.552,.554,.052,V,20)
        for s in SIDES:
            self.strand((s*.34,-.461,.935),(s*.299,-.47,.184),.017)
        for a,b in circle(30):
            self.teeth.tip((.49*a,-.387,.578+.493*b),(.301*a,-.514,.578+.301*b),.059,T)
        for a,b in circle(5,HALF):
            self.watcher((.546*a,-.459,.578+.549*b),.079)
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
            for j in range(3):
                z = (j-1)*.222
                m = self.jaws[s]
                a,b = (s*.052,.255,0),(s*(.419-.054*abs(j-1)),-.586,z)
                m.jewel(a,b,.094,F,B,4)
                for i in range(5):
                    x,y,h = add(a,mul(sub(b,a),.365+.134*i))
                    self.teeth.tip((x,y-.015,h),(x-s*.106,y-.064,h*.71),.047,T,4)
        self.true.tube([(0,.22,0),(0,-.263,0),(0,-.47,0)],
                       [(.09,.112),(.311,.193),(.29,.249)],I,8,Z)
        self.maw((0,-.607,0),.283,.256,10,depth=.165,rim=F,power=1.43)
        self.view = (.9,-1,.32)

    def form_puff(self):
        self.ball((0,0,0),(.5,.5,.5),B,22,11)
        self.torso()
        self.eyes(.197,-.46,.045,.136,.39)
        self.mouth(-.505,-.025,.042)
        for s in SIDES:
            self.ball((s*.461,-.079,-.057),(.132,.135,.094),F,11,5)
        self.leaf((0,.389,0),(0,.562,.007),(0,.655,.031),self.p.span*.34,F,X)
        for j in range(3):
            for a,b in circle(12 if j==1 else 8,j*.26):
                v = unit((a,(j-1)*.79,b))
                self.true.jewel(mul(v,.409),mul(v,.848-.081*abs(j-1)),.101,F,L)
        self.maw((0,-.598,0),.487,.467,20,depth=.349,rim=F,bite=.46)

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
            self.jaws[s].tube([(s*.132,-.646,.088),(s*.252,-.742,.035),
                               (s*.302,-.77,-.199),(s*.248,-.79,-.287)],
                              [.078,.066,.038,.009],[F,L,L],7)
        self.ball((0,-.701,.104),(.052,.039,.031),E,8,3)
        self.mouth(-.718,.021,.085)
        self.maw((0,-.769,-.041),.215,.183,12,depth=.182,taper=.21,curve=.054)
        for s in SIDES:
            self.seam([(s*.156,-.763,.066),(s*.177,-.674,.113),(s*.185,-.637,.159)],.039)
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
                    self.true.tube([(s*x,y,z),(s*(x+.101),y,z+.068),(s*(x+.162),y+.032,z+.125)],
                                   [.081,.078,.011],[I,V],4)
                    self.teeth.tip((s*(x+.12),y,z+.088),(s*(x+.239),y-.061,z+.252),.075,T,4)
                    self.teeth.tip((s*(x+.105),y+.054,z+.071),(s*(x+.21),y+.047,z+.175),.038,T)
            for y in (-.127,.163):
                self.strand((s*.351,y,.17),(s*.342,y-.042,-.013),.016)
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
            s = -1 if a<0 else 1
            self.jaws[s].tube([path[1],(.579*a,.319*b,-.339),(.83*a,.488*b,-.19),(.917*a,.511*b,-.313)],
                              [.08,.064,.041,.009],[F,A,L],6)
        c = (0,-.511,-.419)
        f = self.maw(c,.272,.259,8,pitch=-.228,depth=.342,power=1.2)
        for a,b in circle(8,pi/8):
            self.teeth.tube([f(.236*a,.225*b),f(.217*a,.212*b,.126),f(.146*a,.142*b,.141)],
                            [.039,.031,.006],T,5)
        for s in SIDES:
            self.true.jewel(f(0,.118*s),f(0,-s*.021,.209),.103,I,V)

    def form_lunge(self):
        self.turtle(True)
        for j,(a,b) in enumerate([(0,0)]+circle(8)):
            x,y = a*.303,b*.306
            h = .628 if not j else .349+.081*(j%2)
            self.jewel((x,y,.076),(x*1.49,y*1.49+.119,h),.193 if not j else .147,F,A,5)
            self.true.jewel((x,y,.101),(x*1.9,y*1.5+.18,h+.66),.15,F,L,5)
        self.true.tube([(0,-.39,.006),(0,-.78,-.05),(0,-1.12,.10),(0,-1.40,.25)],
                       [.19,.24,.17,.15],[F,B,F],9)
        self.true.ball((0,-1.47,.28),(.30,.26,.24),B,10,5)
        for s in SIDES:
            lens(self.true,(s*.16,-1.64,.35),.07,.058,.062,P,s*.491)
            self.jaws[s].leaf((s*.10,-1.56,.39),(s*.16,-1.67,.41),
                              (s*.29,-1.70,.48),.066,F,Y)
        self.maw((0,-1.76,.19),.31,.19,12,depth=.2,power=.83)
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
        c = (0,-.948,.643)
        self.maw(c,.264,.243,12,pitch=.636,depth=.573,power=1.23,taper=-.16)
        for a,b in circle(3,HALF):
            horn(self.jaws[-1 if a<-.1 else 1],(a*.114,-.563,.302+b*.118),
                 (a*.477,-1.216,.817+b*.448))
        self.view = (.89,-1,.374)

    def form_berg(self):
        self.body(.368,.302,.246,.107,.696)
        self.tail(.107,True,reach=.251)
        self.paddles(.33,-.094,.404,.211)
        self.eyes(.233,-.476,.068,.125,.576)
        self.mouth(-.513,-.079,.133,role=L)
        for s in SIDES:
            self.ball((s*.289,.008,-.096),(.063,.194,.111),L)
            lens(self.true,(s*.198,-.493,.026),.076,.074,.052,F,s*.572)
            lens(self.true,(s*.221,-.532,.037),.053,.053,.021,V,s*.572)
            lens(self.true,(s*.233,-.55,.043),.024,.041,.012,P,s*.572)
        for i in (-1,0,1):
            self.jewel((i*.14,-.054,.204),(i*.306,.138,.634-.179*abs(i)),.173,A,L,5)
            self.jewel((i*.097,.184,.119),(i*.212,.399,.436-.096*abs(i)),.138,F,A,5)
        self.maw((0,-.257,.569),.356,.257,16,pitch=.32,depth=.278,rim=A,power=.85,curve=.056)
        for s in SIDES:
            for j in range(3):
                self.jaws[s].jewel((s*.145,.06,.381),(s*(.266+.082*j),-.124,.862-.135*j),.14,A,L,5)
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
            for j in range(3):
                a = -.246+.584*j
                x,z = s*cos(a),sin(a)
                c = (x*.497,-.587,.55+z*.517)
                self.true.leaf((x*.121,-.389,.555+.084*z),(x*.436,-.494,.55+.438*z),
                               (x*.712,-.381,.55+.726*z),.171,F,Y,.72)
                lens(self.true,c,.112,.077,.039,I,tilt=a*s)
                lens(self.true,add(c,(0,-.036,0)),.088,.052,.017,V,tilt=a*s)
                lens(self.true,add(c,(0,-.056,0)),.021,.047,.012,P,n=6)
        for p in path[5:-1]:
            self.jewel(p,add(p,(0,.11,.205)),.066,F,A)
        self.maw((0,-.747,.379),.185,.106,12,depth=.123,power=1.36)

    def form_visor(self):
        self.body(.457,.388,.321,.099,.808,True)
        self.tail(.099,True,reach=.306)
        for s in SIDES:
            self.leaf((s*.282,-.207,-.052),(s*.516,-.104,-.27),(s*.713,.221,-.363),.205,F,Z,.664)
            for j in range(4):
                self.jewel((s*(.316-.026*j),-.333+.191*j,.086),(s*(.643-.057*j),-.228+.213*j,.481-.036*j),.147,F,B,4)
            self.leaf((0,-.532,-.192),(s*.185,-.537,.104),(s*.388,-.416,.363),.226,L,Y)
            self.jewel((s*.326,-.406,.022),(s*.484,-.661,.248),.112,F,B,4)
            self.jaws[s].tube([(s*.33,-.191,.132),(s*.397,-.342,.471),(s*.219,-.478,.682)],
                              [.122,.116,.185],[F,L],6)
            self.jaws[s].leaf((0,-.534,.442),(s*.189,-.48,.637),(s*.361,-.289,.896),.199,B,Y)
        for i in range(5):
            self.jewel((0,-.332+.163*i,.279),(0,-.227+.195*i,.727-.078*i),.177,L,B,5)
        self.eyes(.185,-.633,.077,.144,.242)
        self.mouth(-.683,-.165,.132)
        self.jewel((0,-.503,.315),(0,-.688,-.169),.105,B,L,4)
        self.maw((0,-.761,-.139),.413,.239,20,depth=.289,curve=.079,bite=.458,rim=F,power=.82)
        for s in SIDES:
            self.watcher((s*.193,-.583,.623),.119)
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
        c = (0,-.658,-.034)
        for i,(a,b) in enumerate(circle(8)):
            self.petal(self.jaws[-1 if a<0 else 1],c,a,b,.279,.274,.137,F if i%2 else L)
        self.maw(c,.256,.24,16,depth=.242,bite=.441)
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
            self.jaws[s].tube([(s*.235,-.266,.064),(s*.324,-.428,.268),(s*.151,-.696,.433)],
                              [.147,.165,.201],[B,B],8)
            self.jaws[s].ball((s*.125,-.695,.438),(.192,.169,.146),B,9)
            self.jaws[s].ball((s*.117,-.849,.468),(.034,.021,.021),F,6,3)
        self.maw((0,-.665,.032),.414,.368,22,depth=.268,rows=3,bite=.415,rim=L,taper=-.188)
        for s in SIDES:
            self.watcher((s*.14,-.849,.451),.083)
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
        for j in range(5):
            a = j*2*pi/5+HALF
            u,v = cos(a),sin(a)
            self.petal(self.jaws[-1 if u<0 else 1],(0,-.762,.565),u,v,.332,.33,.186,F)
            self.teeth.jewel((.465*u,-.855,.565+.465*v),(.315*u,-.938,.565+.315*v),.066,L,T)
        self.maw((0,-.88,.572),.349,.345,20,depth=.26,bite=.294,power=1.12)
        lens(self.true,(0,-.939,.58),.204,.149,.036,E,n=12)
        lens(self.true,(0,-.981,.58),.061,.139,.021,P,n=8)
        self.true.ball((-.05,-1,.642),.035,S,6,3)


def generate(raw,key=None):
    p = SimpleNamespace(**raw)
    if type(p.id)!=int or not re.fullmatch("[a-z][a-z0-9_]*",p.slug):
        raise ValueError("Invalid creature name")
    name = f"{p.id}_{p.slug}"
    length,badge = TIERS[p.rarity]
    colors = dict(p.palette,**EXTRA,Rarity=badge)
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

