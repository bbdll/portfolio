"""Run Blender in background with factory settings. No external fonts or textures."""
try:
    import bpy
except ImportError:
    bpy = None
import json
import subprocess
import sys
from math import sin,cos,pi,sqrt
from struct import pack
from pathlib import Path

repo = Path(__file__).resolve().parents[2]
out = repo.parent
dest = repo / "art/models/world"
dest.mkdir(parents=True, exist_ok=True)
palette = dict(pearl="FFFEF3", ink="141024", grape="5B2A86", iris="B44CFF", teal="2FD6C3",
                       gold="FFCE45", ice="D5F6FF", glass="59E0F1", gleam="A7FFF9",
                       berry="FF79B6", sea="117887", velvet="231B42")
colors={k:tuple(bytes.fromhex(v)) for k,v in palette.items()}
pieces=[]
def rotate(p,pitch=0,tilt=0,yaw=0):
    x,y,z=p
    y,z=y*cos(pitch)-z*sin(pitch),y*sin(pitch)+z*cos(pitch)
    x,z=x*cos(tilt)+z*sin(tilt),z*cos(tilt)-x*sin(tilt)
    return x*cos(yaw)-y*sin(yaw),y*cos(yaw)+x*sin(yaw),z

def solid(x,y,z,rings,c,tilt,pitch=0):
    n=len(rings[0])
    vertices=[]
    for ring in rings:
        for point in ring:
            a,b,d=rotate(point,pitch,tilt)
            vertices.append((x+a,y+b,z+d))
    faces=[list(reversed(range(n))),list(range(len(vertices)-n,len(vertices)))]
    for i in range(len(rings)-1):
        for j in range(n):
            a=i*n+j
            b=i*n+(j+1)%n
            faces.append([a,b,b+n,a+n])
    pieces.append((c,vertices,faces))

def box(x,y,z,w,d,h,c,b=.065,tilt=0,pitch=0):
    b=min(b,min(w,d,h)*.24)
    def ring(z,inset):
        a,e=w/2-inset,d/2-inset
        t=b*.88
        return [(u,v,z) for u,v in [(-a+t,-e),(a-t,-e),(a,-e+t),(a,e-t),(a-t,e),(-a+t,e),(-a,e-t),(-a,-e+t)]]
    solid(x,y,z,[ring(-h/2,b),ring(-h/2+b,0),ring(h/2-b,0),ring(h/2,b)],c,tilt,pitch)

def disc(x,y,z,r,h,c,top=None,tilt=0):
    solid(x,y,z,[[(radius*cos(j*pi/5),radius*sin(j*pi/5),height) for j in range(10)]
          for radius,height in [(r,-h/2),(top or r,h/2)]],c,tilt)

def face(x,y,z,s):
    for a in [-1,1]:
        box(x+a*.37*s,y,z,.25*s,.11*s,.37*s,'ink',.08*s)
        box(x+(a*.37-.045)*s,y-.062*s,z+.08*s,.10*s,.03*s,.10*s,'gleam')
        box(x+a*.63*s,y,z-.2*s,.16*s,.05*s,.085*s,'berry')
        box(x+a*.07*s,y,z-.165*s,.18*s,.07*s,.065*s,'ink',.01,-a*.45)
    box(x+.11*s,y-.03*s,z-.25*s,.08*s,.06*s,.11*s,'ice',.01)

def lamp(x,y,z,s):
    for h,r,t,d,c in [(.08,.43,.43,.16,'ink'),(.5,.34,.38,.68,'gleam'),
                      (.91,.55,.32,.22,'grape'),(1.11,.3,.13,.18,'gold')]:
        disc(x,y,z+h*s,r*s,d*s,c,t*s)
    for a in [-1,1]:
        box(x+a*.29*s,y-.19*s,z+.51*s,.08*s,.09*s,.69*s,'sea')
    box(x,y,z+1.32*s,.23*s,.21*s,.23*s,'teal',.02,.785)

def cap(x,y,z,s,c):
    disc(x,y,z+.49*s,.42*s,.98*s,'ice',.28*s)
    disc(x,y,z+1*s,.75*s,.18*s,'gold',.84*s)
    disc(x,y,z+1.32*s,.84*s,.54*s,c,.47*s)
    disc(x,y,z+1.67*s,.47*s,.18*s,c,.17*s)
    for a in [-1,0,1]:
        box(x+.42*a*s,y-(.68-.12*abs(a))*s,z+(1.37-.1*a)*s,.21*s,.11*s,.22*s,'ice',.045,.785)
    face(x,y-.365*s,z+.52*s,.48*s)

def flora():
    cap(0,.15,0,1.5,'iris')
    cap(-1.08,-.38,0,.82,'berry')
    cap(1.15,-.29,0,.64,'teal')
    for a in [-1,1]:
        for j in range(3):
            disc(a*(1.32+.25*j),.36,.45,.25,1.6-j*.32,'sea' if j%2 else 'teal',.02,a*(.3+j*.25))

def tile():
    box(0,0,.13,4,4,.26,'grape')
    for a in [-1,1]:
        for b in [-1,1]:
            box(a,b,.33,1.98,1.98,.14,'iris' if a*b>0 else 'grape')
            disc(1.55*a,1.55*b,.44,.2,.08,'gold')
    box(0,0,.46,1.5,1.5,.12,'teal')
    box(0,0,.56,.84,.84,.08,'ice')

def trim():
    box(0,0,.15,6,1,.30,'ink')
    box(0,0,.38,6,.86,.16,'gold')
    for i in range(-2,3):
        box(i*1.2,0,.56,1.16,.92,.22,'teal')
        disc(i*1.2,0,.72,.23,.1,'gleam')

def post(x,y):
    for z,r,h,c in [(1.1,.36,2.2,'grape'),(.25,.5,.5,'sea'),(1.65,.41,.2,'teal'),(2.18,.52,.22,'gold')]:
        disc(x,y,z,r,h,c)
    lamp(x,y,2.29,.85)

def gate():
    for a in [-1,1]:
        post(a*2.6,0)
        box(a*2.6,0,4,.36,.45,4,'grape')
        box(a*2.6,0,5.7,.68,.7,.62,'gold')
        box(a*1.91,0,5.02,1.87,.36,.34,'teal',.04,a*.79)
    box(0,0,6,6.6,.72,.45,'grape')
    box(0,0,6.31,6.85,.83,.17,'gold')
    for a in [-1,1]:
        box(a*.63,0,6.86,1.8,.77,.38,'iris',.05,a*.44)
    box(0,-.39,6.42,.95,.41,.95,'teal',.1,.785)
    box(0,-.63,6.42,.55,.14,.55,'gleam',.03,.785)

def window(x,y,z,w,h):
    box(x,y,z,w,.11,h,'glass')
    for a in [-1,1]:
        box(x+a*w/2,y,z,.14,.28,h+.22,'grape')
        box(x,y,z+a*h/2,w+.25,.28,.15,'gold')
    box(x,y-.11,z,.09,.14,h,'teal')
    box(x,y-.11,z+.23,w,.14,.08,'teal')

def stall(c):
    box(0,0,.2,6,4,.4,'grape')
    box(0,0,.49,6.18,4.15,.18,'gold')
    window(0,1.68,2.48,4.85,3.65)
    for a in [-1,1]:
        for y in [-1.59,1.59]:
            box(a*2.6,y,2.54,.39,.43,4,c)
            box(a*2.6,y,.86,.61,.62,.55,'grape')
            box(a*2.6,y,4.11,.55,.57,.31,'gold')
        box(a*1.55,0,5.34,3.68,4.94,.58,'grape',.09,a*.49)
        box(a*1.6,-2.51,5.38,3.73,.24,.27,'gold',.05,a*.49)
        for j in range(3):
            box(a*(.62+j),0,6.22-.54*j,1.22,4.8,.23,c,.07,a*.49)
        lamp(a*2.51,-2.15,2.51,.91)
    box(0,-1.56,1.13,4.8,.81,1.25,c)
    box(0,-1.56,1.82,5.1,1.13,.25,'gold')
    for j in range(-3,4):
        color='ice' if j%2 else c
        box(j*.81,-2.3,3.97,.8,1.32,.19,color,pitch=.28)
        box(j*.81,-2.92,3.57,.8,.18,.52,color,.11)
    box(0,-1.44,5.4,2.62,2.23,1.84,'teal',.28)
    for a in [-1,1]:
        disc(a*.91,-1.92,6.48,.4,1.12,'iris',.04,a*.39)
    face(0,-2.57,5.45,1.51)

def tank():
    for z,c in [(.22,'grape'),(.55,'gold'),(4.32,'teal'),(4.61,'gold')]:
        box(0,0,z,6.3,4.37,.36,c)
    for a in [-1,1]:
        box(0,a*2,2.43,5.78,.12,3.43,'glass')
        box(a*2.88,0,2.43,.12,3.89,3.43,'glass')
        for y in [-2,2]:
            box(a*2.89,y,2.43,.3,.33,3.47,'grape')
        for j in range(3):
            disc(a*(1+j*.61),.97,1.2,.36,1.9-.32*j,'iris' if j%2 else 'teal',.03,a*(j-1)*.49)
    for j in range(4):
        box(.8+.42*cos(j*1.6),-.36,1.6+j*.59,.26,.26,.26,'gleam',.05,.785)

def pavilion():
    for a in [-1,1]:
        x=a*3.75
        for y in [-2.1,2.1]:
            box(x,y,2.92,.62,.62,5.84,'grape')
            box(x,y,.46,1,1,.92,'teal')
            for z in [1,4.8,5.4]:
                box(x,y,z,.88,.88,.24,'gold')
            box(a*2.98,y,4.95,2.17,.47,.42,'teal',.09,a*.8)
        for j in range(3):
            box(a*(1.24+1.62*j),0,7.25-.7*j,2.14,5.55,.47,['iris','grape','iris'][j],.1,a*.41)
        box(a*2.64,-2.84,6.49,5.95,.36,.34,'gold',.07,a*.41)
        lamp(a*4.67,-2.09,3.19,1.51)
        disc(a*1.1,-1.95,8.11,.52,1.72,'teal',.06,a*.46)
    box(0,-2.56,7.19,3.25,1.44,2.35,'grape',.31)
    face(0,-3.30,7.16,1.93)
    for j in [-1,0,1]:
        box(j*.55,-2.29,8.57-.21*abs(j),.71,.64,.72,'gold',.08,.785)

# Rebuild Map.rbxm first. Read the finished parts, including clearance adjustments
# and the local mesh extrusion, so neither exporter needs a second typeface.
def map_signs():
    script = """local fs=require("@lune/fs")
local roblox=require("@lune/roblox")
local map=roblox.deserializeModel(fs.readFile("places/main/world/Map.rbxm"))[1].Map
local signs={}
for _,model in map:GetDescendants() do
    local key=model:GetAttribute("WorldModel")
    local side=model:GetAttribute("Front")
    if model:GetAttribute("Inscription") and not signs[key] then
        local parts={}
        for _,p in model:GetChildren() do
            local f,s=p.CFrame,p.Size
            local mesh=p:FindFirstChildWhichIsA("DataModelMesh")
            if mesh then
                f=f*roblox.CFrame.new(mesh.Offset)
                s*=mesh.Scale
            end
            local oval=mesh~=nil and mesh.ClassName=="CylinderMesh"
            table.insert(parts,{p.Name,side*f.X,f.Y,side*f.Z,s.X,if oval then s.Z else s.Y,
                if oval then s.Y else s.Z,math.atan2(f.RightVector.Y,side*f.RightVector.X),oval,p.Color:ToHex()})
        end
        signs[key]=parts
    end
end
print(require("@lune/serde").encode("json",signs))"""
    data = subprocess.check_output(['lune','run','-'], input=script, text=True, cwd=repo)
    return json.loads(data)

signs = map_signs()
paints = {code.lower():name for name,code in palette.items()}

def sign(key, digit=False):
    parts = signs[key]
    if digit:
        parts = [p for p in parts if p[0]=='Glyph']
    assert parts and any(p[0]=='Glyph' for p in parts), key
    def bounds(axis, span):
        lo=min(p[axis]-p[span]/2 for p in parts)
        hi=max(p[axis]+p[span]/2 for p in parts)
        return (lo+hi)/2, hi-lo
    cx,width=bounds(1,4)
    cy,height=bounds(2,5)
    cz,depth=bounds(3,6)
    scale=1.53/height if digit else min(10/width,2.22/height)
    for name,x,y,z,w,h,t,angle,oval,color in parts:
        # Rings run from the back towards the viewer (-Y after the quarter turn).
        a,b,d=w*scale/2,h*scale/2,t*scale/2
        rim=min(a,b,d)*.17
        contour=([(cos(j*pi/16),sin(j*pi/16)) for j in range(32)] if oval
                 else [(-1,-1),(1,-1),(1,1),(-1,1)])
        # Flat stroke ends meet cleanly. Bevel only the outside trim.
        profile=[(-d,0),(d-rim,0),(d,rim)] if name=='Trim' else [(-d,0),(d,0)]
        rings=[[(u*(a-inset),v*(b-inset),level) for u,v in contour]
               for level,inset in profile]
        front=(z-cz)*scale
        if digit:
            front+=.43+depth*scale/2
        solid((x-cx)*scale,-front,(2.72 if digit else 1)+(y-cy)*scale,
              rings,paints[color.lower()],-angle,pi/2)

def marker(i):
    disc(0,0,.18,.94,.36,'grape')
    disc(0,0,1.16,.29,1.75,'gold')
    box(0,0,2.72,2.41,.56,2.43,'teal',.12,.785)
    box(0,-.32,2.72,2.1,.14,2.1,'ink',.06,.785)
    sign('sign_'+str(i), digit=True)

inventory=[]
def normal(p,q,r):
    a,b,c=[v-u for u,v in zip(p,q)]
    d,e,f=[v-u for u,v in zip(p,r)]
    n=(b*f-c*e,c*d-a*f,a*e-b*d)
    length=sqrt(sum(i*i for i in n))
    assert length>1e-10
    return tuple(i/length for i in n)

def triangles(faces):
    return [(f[0],f[i],f[i+1]) for f in faces for i in range(1,len(f)-1)]

# Blender can fail during Metal startup, before Python starts. Write FBX 7.4
# directly on those hosts, using the same Z-up meshes and per-material groups.
def binary(path,groups):
    def prop(value):
        if isinstance(value,str):
            data=value.encode()
            return b'S'+pack('<I',len(data))+data
        if isinstance(value,list):
            kind='i' if isinstance(value[0],int) else 'd'
            data=pack('<'+str(len(value))+kind,*value)
            return kind.encode()+pack('<III',len(value),0,len(data))+data
        if isinstance(value,float): return b'D'+pack('<d',value)
        return b'L'+pack('<q',value) if isinstance(value,Id) else b'I'+pack('<i',value)
    class Id(int): pass
    buf=bytearray(b'Kaydara FBX Binary  \0\x1a\0'+pack('<I',7400))
    def node(name,*values,children=()):
        start=len(buf)
        data=b''.join(map(prop,values))
        buf.extend(pack('<IIIB',0,len(values),len(data),len(name))+name.encode()+data)
        if children:
            for fun in children: fun()
            buf.extend(bytes(13))
        buf[start:start+4]=pack('<I',len(buf))
    def n(*args,**kwargs):
        return lambda:node(*args,**kwargs)
    def properties(*args): return n('Properties70',children=args)
    node('FBXHeaderExtension',children=[n('FBXHeaderVersion',1003),n('FBXVersion',7400),n('Creator','Toybox')])
    axes=dict(UpAxis=2,UpAxisSign=1,FrontAxis=1,FrontAxisSign=-1,CoordAxis=0,CoordAxisSign=1)
    node('GlobalSettings',children=[n('Version',1000),properties(*[n('P',k,'int','Integer','',v) for k,v in axes.items()],n('P','UnitScaleFactor','double','Number','',100.))])
    node('Documents',children=[n('Count',1),n('Document',Id(1),'Scene','Scene',children=[n('RootNode',Id(0))])])
    node('Definitions',children=[n('Version',100),n('Count',len(groups)*3)]+[n('ObjectType',k,children=[n('Count',len(groups))]) for k in ('Model','Geometry','Material')])
    objects,links=[],[]
    for i,(c,(pts,faces)) in enumerate(groups.items()):
        name=path.stem+'_'+c+'\0\1'
        mesh,obj,mat=[Id(100+i*3+j) for j in range(3)]
        normals=[]
        indices=[]
        for a,b,d in faces:
            normals.extend(normal(pts[a],pts[b],pts[d])*3)
            indices.extend([a,b,-d-1])
        objects.append(n('Geometry',mesh,name+'Geometry','Mesh',children=[
            n('GeometryVersion',124),n('Vertices',[float(x) for p in pts for x in p]),n('PolygonVertexIndex',indices),
            n('LayerElementNormal',0,children=[n('Version',101),n('Name',''),n('MappingInformationType','ByPolygonVertex'),n('ReferenceInformationType','Direct'),n('Normals',normals)]),
            n('LayerElementMaterial',0,children=[n('Version',101),n('Name',''),n('MappingInformationType','AllSame'),n('ReferenceInformationType','IndexToDirect'),n('Materials',[0])]),
            n('Layer',0,children=[n('Version',100)]+[n('LayerElement',children=[n('Type','LayerElement'+t),n('TypedIndex',0)]) for t in ['Normal','Material']])]))
        objects.append(n('Model',obj,name+'Model','Mesh',children=[n('Version',232),properties(n('P','Lcl Translation','Lcl Translation','','A',0.,0.,0.),n('P','Lcl Rotation','Lcl Rotation','','A',0.,0.,0.),n('P','Lcl Scaling','Lcl Scaling','','A',1.,1.,1.)),n('Culling','CullingOff')]))
        rgb=[v/255 for v in colors[c]]
        objects.append(n('Material',mat,c+'\0\1Material','',children=[n('Version',102),n('ShadingModel','phong'),
            properties(n('P','DiffuseColor','Color','','A',*rgb),n('P','Shininess','double','Number','',64.),
                       n('P','TransparencyFactor','Number','','A',.6 if c=='glass' else 0.),
                       n('P','EmissiveColor','Color','','A',*[v*.4 if c=='gleam' else 0. for v in rgb]))]))
        links.extend([n('C','OO',obj,Id(0)),n('C','OO',mesh,obj),n('C','OO',mat,obj)])
    node('Objects',children=objects)
    node('Connections',children=links)
    buf.extend(bytes(13)+bytes.fromhex('fabcab09d0c8d466b176fb831cf7267e')+bytes(4))
    buf.extend(bytes(16-len(buf)%16)+pack('<I',7400)+bytes(120)+bytes.fromhex('f85a8c6adef5d97eece90ce3758f290b'))
    path.write_bytes(buf)

placed=[]
def export(key,category,x,z,scale,yaw=0,pitch=.20,y=0):
    if '--signs-only' in sys.argv and not key.startswith(('sign_', 'marker_')):
        pieces.clear()
        return
    groups={}
    for c,verts,polys in pieces:
        pts,faces=groups.setdefault(c,([],[]))
        start=len(pts)
        faces.extend(tuple(start+i for i in tri) for tri in triangles(polys))
        pts.extend(verts)
    counts=[len(f) for _,f in groups.values()]
    assert 0<max(counts)<=10000 and key not in [r[0] for r in inventory], (key,counts)
    inventory.append((key,category,sum(counts)))
    path=dest/(key+'.fbx')
    if bpy:
        bpy.ops.object.select_all(action='DESELECT')
        for c,(pts,faces) in groups.items():
            mesh=bpy.data.meshes.new(key+'_'+c)
            mesh.from_pydata(pts,[],faces)
            mesh.update()
            o=bpy.data.objects.new(mesh.name,mesh)
            scene.collection.objects.link(o)
            o.data.materials.append(materials[c])
            o.select_set(True)
        bpy.ops.export_scene.fbx(filepath=str(path),use_selection=True,object_types={'MESH'},use_triangles=True,bake_anim=False,axis_forward='-Z',axis_up='Y')
        for o in bpy.context.selected_objects:
            o.location=(x,y,z)
            o.rotation_euler=(pitch,0,yaw)
            o.scale=(scale,)*3
    else:
        binary(path,groups)
        for c,verts,polys in pieces:
            transformed=[]
            for pt in verts:
                a,b,d=rotate(pt,pitch,0,yaw)
                transformed.append((x+a*scale,y+b*scale,z+d*scale))
            placed.append((c,transformed,polys))

    pieces.clear()

if bpy:
    from mathutils import Vector
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.samples = 10
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 4
    scene.render.resolution_x, scene.render.resolution_y = 1920, 2460
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = 'JPEG'
    scene.render.image_settings.quality = 96
    scene.view_settings.view_transform = 'AgX'
    scene.view_settings.look = 'AgX - Medium High Contrast'
    scene.world = bpy.data.worlds.new("Twilight")
    scene.world.color = (.21, .19, .34)
    materials = {}
    for name, code in palette.items():
        rgba = tuple((int(code[i:i+2],16)/255)**2.2 for i in (0,2,4))+(1,)
        m = bpy.data.materials.new(name)
        m.diffuse_color = rgba
        m.use_nodes = True
        bs = m.node_tree.nodes.get('Principled BSDF').inputs
        bs['Base Color'].default_value = rgba
        bs['Roughness'].default_value = .29
        if name in ('gleam','gold','ice'):
            bs['Emission Color'].default_value = rgba
            bs['Emission Strength'].default_value = .6 if name=='gleam' else .14
        if name == 'glass':
            bs['Alpha'].default_value = .4
            m.diffuse_color = rgba[:3]+(.4,)
        materials[name]=m


pavilion()
export('pavilion','Aquarium',0,13.2,1.18,0,.12)
tank()
export('tank','Aquarium',0,13.2,1.12,0,.12)
for i,c in enumerate(['iris','teal','berry']):
    stall(c)
    export('stall_'+['stones','launchers','tank'][i],'Market',[-14,14,-14][i],[14,14,4][i],1.19 if i<2 else 1.06,[.32,-.32,.31][i])
gate()
export('pier_gate','Dock',-5.7,4,1.17,.18)
post(0,0)
export('pier_post','Dock',-.17,4.4,1.81,-.31)
lamp(0,0,0,1)
export('lantern','Shore',3.7,5,3.58,-.23)
flora()
export('mushrooms','Shore',12.72,4.8,2.13,-.24)
tile()
export('plaza_tile','Plaza',-14,-1.38,1.36,.48,.73)
trim()
export('border_trim','Plaza',-5.7,-1.34,1.18,-.23,.62)
for i in range(1,4):
    marker(i)
    export('marker_'+str(i),'Lake marker',i*4.9,-2.85,1.21,.12)
post(-1.4,0)
post(1.4,0)
box(0,0,2.9,4.2,.49,.28,'gold')
export('signpost','Shore',.12,-2,.98)
for i,key in enumerate(sorted(signs)):
    sign(key)
    export(key,'Lettering',-14.25+9.5*(i%4),-6.53-2.43*(i//4),.868,0,.065)

if '--signs-only' in sys.argv:
    print(f'Exported {len(signs)} inscriptions and 3 markers')
    sys.exit(0)

config=['--!strict','','-- Templates live in ReplicatedStorage.WorldModels under their numeric asset ID.','return {']
table=['# World models awaiting upload','','All IDs are zero. After upload, publish each trusted model in `ReplicatedStorage.WorldModels` under its numeric ID and set `modelAssetId` in `WorldModels.luau`. Keep each imported model together. Set glass meshes to Glass at 0.60 transparency and gleam meshes to Neon.','','| FBX | Category | Triangles |','| --- | --- | ---: |']
for k,category,count in sorted(inventory):
    config.append(f'\t{k} = {{ file = "{k}.fbx", modelAssetId = 0 }},')
    table.append(f'| {k}.fbx | {category} | {count:,} |')
(repo/'common/shared/Config/WorldModels.luau').write_text('\n'.join(config+['}','']))
(out/'ASSETS-PENDING-UPLOAD.md').write_text('\n'.join(table)+'\n')
if bpy:
    for x,z,power,color in [(-14,23,12000,(1,.87,.76)),(13,8,8800,(.55,.85,1)),(-10,-17,6200,(.8,.72,1)),(14,-20,5200,(.75,1,1))]:
        bpy.ops.object.light_add(type='AREA',location=(x,-16,z+6))
        light=bpy.context.object
        light.data.energy=power
        light.data.color=color
        light.data.shape='DISK'
        light.data.size=12
        light.rotation_euler=Vector((-x*.36,16,-7)).to_track_quat('-Z','Y').to_euler()
    bpy.ops.object.camera_add(location=(0,-90,-1.30),rotation=(pi/2,0,0))
    scene.camera=bpy.context.object
    scene.camera.data.type='ORTHO'
    scene.camera.data.ortho_scale=51.25
    scene.render.filepath=str(out/'hub_blender_sheet.jpg')
    bpy.ops.render.render(write_still=True)
else:
    from PIL import Image, ImageDraw, ImageFilter
    image=Image.new('RGB',(3200,4100),'#19142F')
    def screen(x,y,z):
        return round(1600+80*x),round(1946-80*z)
    draw=ImageDraw.Draw(image)
    for z in [12.69,3,-3.59]:
        draw.line([screen(x,0,z) for x in [-18.5,18.5]],'#555076',3)
    # Orthographic rendering with a per-pixel depth buffer for overlapping props.
    from array import array
    depths=array('f',[1.e6])*(3200*4100)
    pixels=image.load()
    halo=Image.new('L',image.size)
    glints=ImageDraw.Draw(halo)
    for c,verts,polys in sorted(placed,key=lambda p:p[0]=='glass'):
        for poly in polys:
            pts=[verts[i] for i in poly]
            a,b,d=normal(*pts[:3])
            if b>=-.0001: continue
            light=max(0,-.48*a-.58*b+.65*d)
            factor=.57+.48*light
            shine=50*max(0,-.25*a-.85*b+.46*d)**12
            if c=='gleam': factor=1.12
            rgb=tuple(min(255,round(t*factor+shine)) for t in colors[c])
            corners=[screen(*p) for p in pts]
            if c=='gleam': glints.polygon(corners,fill=180)
            x0,y0=corners[0]
            for row in range(min(p[1] for p in corners),max(p[1] for p in corners)):
                crossings=[]
                for (i,j),(u,v) in zip(corners,corners[1:]+corners[:1]):
                    if min(j,v)<=row<max(j,v):
                        crossings.append(i+(u-i)*(row+.5-j)/(v-j))
                if not crossings:continue
                left,right=round(min(crossings)),round(max(crossings))
                depth=pts[0][1]+(d*(row-y0)-a*(left-x0))/(80*b)
                for col in range(left,right):
                    index=row*3200+col
                    if depth<depths[index]:
                        depths[index]=depth
                        pixels[col,row]=rgb if c!='glass' else tuple(round(.42*t+.58*u) for t,u in zip(rgb,pixels[col,row]))
                    depth-=a/(80*b)
    image.paste('#BAFFFC',mask=halo.filter(ImageFilter.GaussianBlur(18)))
    image.resize((1920,2460),Image.Resampling.LANCZOS).save(out/'hub_blender_sheet.jpg',quality=96)
