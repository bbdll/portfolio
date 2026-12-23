"""Closed profile sweeps and Blender output shared by both generators."""
import argparse
import json
import math
import re
import sys
from math import cos, sin, pi, sqrt
from pathlib import Path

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


class Mesh:
    def __init__(self):
        self.vertices, self.faces, self.roles = [], [], []

    def loft(self, sections, bands, ends, holes=(), profile=None):
        """Sweep matching closed loops. Bands can vary by layer or by edge."""
        count = len(sections[0])
        assert len(bands) == len(sections)-1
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

    def block(self, pos, size, role, bevel=.1, corner=None, angle=0):
        """Chamfer the footprint and optionally the top and bottom edges."""
        x,y,z = pos
        w,d,h = mul(size,.5)
        b = min(bevel,min(w,d,h)*.43)
        c = min(corner or max(.02,1.5*b),.85*min(w,d))
        layers = [(-h,b),(-h+b,0),(h-b,0),(h,b)] if b else [(-h,0),(h,0)]
        rows = []
        for dz,inset in layers:
            u,v,r = w-inset,d-inset,c*(1-inset/min(w,d))
            rows.append([(x+i*cos(angle)-dz*sin(angle),y+j,z+dz*cos(angle)+i*sin(angle))
                         for i,j in [(-u+r,-v),(u-r,-v),(u,-v+r),(u,v-r),
                                     (u-r,v),(-u+r,v),(-u,v-r),(-u,-v+r)]])
        self.sweep(rows,role)

    def place(self, pivot, scale):
        self.vertices = [mul(sub(v,pivot),scale) for v in self.vertices]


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
    shader.inputs["Roughness"].default_value = .46
    if role=="Glow":
        shader.inputs["Emission Color"].default_value = m.diffuse_color
        shader.inputs["Emission Strength"].default_value = .8
    if role=="Glass":
        m.diffuse_color = (*m.diffuse_color[:3],.23)
        shader.inputs["Alpha"].default_value = .23
        m.surface_render_method = "BLENDED"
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
    # Save before adding the temporary preview studio.
    bpy.ops.wm.save_as_mainfile(filepath=str(base.with_suffix(".blend")),check_existing=False)
    if render:
        preview(scene,[v for m in parts.values() for v in m.vertices],view,base.with_suffix(".png"))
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
        if "id" in data or "kind" in data:
            if "kind" in data:
                data.setdefault("name",path.stem)
            data = {None:data}
        for key,params in data.items():
            result = generate(params,key)
            name = result[0]
            if not re.fullmatch("[a-z0-9_]+",name) or name in seen or (key and key!=name):
                raise ValueError(f"Bad or duplicate name {name}")
            seen.add(name)
            export(*result,out,args.preview)
