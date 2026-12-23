"""Modular pond, forest and glacier scenery. All dimensions are studs."""
import math
import re
import sys
from math import cos, sin, pi, sqrt, hypot
from pathlib import Path
from types import SimpleNamespace

sys.dont_write_bytecode = True
sys.path.insert(0,str(Path(__file__).resolve().parent))
from common_mesh import Mesh, STUD, SIDES, add, mul, sub, circle, origin, bounds, run

POND = dict(Leaf="6CCB4A", Light="7FD657", Dirt="C9A06A", Plank="B07A45",
            Wood="8A5A32", Trunk="8A5A32", Fence="A86E3C", Rope="F1E3C4",
            Roof="D8654A", Glass="BFE9F2", Reed="4E9A3A", Lily="5FB34A",
            Flower="F4A7C8", Stone="7D8494", Dark="5C6B7A", Rim="6F7F95",
            Glow="FFC46B", Water="3FB6D9", Ink="1A1423", Amber="FFC46B")
ZONES = {
    "pond":{},
    "mistwood":dict(Leaf="3F6B4A",Light="35593E",Dirt="6E6258",Pine="2F5A45",
                    PineDark="274C3B",Trunk="5A4030",Wood="5A4030",Plank="6B5544",
                    Water="1F4A55",Mist="A9BCC4",Glow="FFD27A",Amber="FFD27A"),
    "glacier":dict(Snow="E8F1F8",Shade="C9D9EA",Ice="9FD3EE",Deep="7FBDE0",
                   Edge="BFE6F5",Plank="8C7A6B",Water="6FC3E6",Mint="5EF2B0",
                   Violet="8A7CFF",Teal="4FD1C5",Crystal="9FF3FF",Glow="9FF3FF",
                   Pine="7FBDE0",PineDark="9FD3EE",Trunk="8C7A6B")
}


class Prop(Mesh):
    def __init__(self,p):
        super().__init__()
        self.p=p
        self.glow,self.glass=Mesh(),Mesh()
        self.cold=p.zone=="glacier"
        self.wood=p.zone=="mistwood"

    def rock(self,pos,size,seed,ice=False,snow=False):
        x,y,z=pos
        w,d,h=size
        n=7 if w<=1.5 else 9
        ring=[(a*(1+.121*sin(i*5+seed)),b*(1+.117*cos(i*3+seed)))
              for i,(a,b) in enumerate(circle(n,.63*seed))]
        def layer(t,r):
            return [(x+w*(a*r+t*.12),y+d*(b*r+t*.051),z+h*t) for a,b in ring]
        levels=[(0,.412),(.25,.51),(.76,.438),(1,.242)]
        roles=["Rim","Stone","Stone"] if seed%2==0 else ["Dark","Rim","Stone"]
        if ice:
            levels=[(0,.493),(.255,.522),(.76,.374),(1,.259)]
            roles=["Deep","Ice","Edge"]
        if snow:
            levels=[(0,.48),(.32,.5),(.67,.414),(.92,.257),(1,.119)]
            roles=["Shade","Snow","Snow","Snow"]
        if (self.cold or self.wood) and not snow:
            levels[-1:]=[(.801,.451 if not ice else .387),(.946,.366),(1.042,.247)]
            roles[2:]=["Shade","Snow","Snow"] if self.cold else ["Light","Leaf","Leaf"]
        self.loft([layer(t,r) for t,r in levels],roles,roles[-1])

    def rocks(self):
        w,d,h=self.p.size
        poses=[(0,0,1),(-.57,-.297,.62),(.479,-.416,.43),(.526,.212,.61),
               (-.674,.696,.38),(1.13,-.55,.39)]
        for i,(x,y,s) in enumerate(poses[:self.p.count]):
            scale=2 if w<=1.5 else 1
            self.rock((x*w*scale,y*d*scale,0),(s*w,s*d,h*s),i,self.p.ice)

    def snow(self):
        w,d,h=self.p.size
        self.rock((0,0,0),(w,d,h),1,snow=True)
        if self.p.drift:
            self.rock((w*.36,-.77,0),(w*.728,d*.814,h*.65),3,snow=True)
            self.rock((-w*.31,.35,0),(w*.56,d*.791,h*1.256),4,snow=True)

    def tree(self):
        h,r=self.p.height,self.p.radius
        self.tube([(0,0,0),(0,0,h*.082),(.25,0,h*.34),(-.235,0,h*.72)],
                  [r*.257,r*.171,r*.141,r*.113],"Trunk",9)
        for a,b in circle(5):
            self.tube([(a*r*.11,b*r*.11,h*.147),(a*r*.181,b*r*.181,.396),
                       (a*r*.37,b*r*.37,.176)],[.526,.484,.18],"Trunk",6)
        if not self.wood and not self.cold:
            for i,(a,b) in enumerate(circle(5,.31)):
                x,y,z=r*a*.56,r*b*.56,h*(.542+.046*(i%3))
                self.tube([(0,0,h*.28),(x*.657,y*.657,h*.391),(x,y,z)],
                          [.564,.431,.321],"Trunk",7)
                self.ball((x,y,z),(r*.556,r*.571,r*(.522+.118*(i%2))),
                          ["Reed","Lily","Leaf","Leaf"],9,5)
            self.ball((0,0,h-r*.688),(r*.823,r*.823,r*.688),["Lily","Leaf","Leaf","Light"],10,5)
        else:
            for j in range(3):
                z=h*(.186+j*.206)
                size=r*(1-.19*j)
                rise=h*(.38+.011*j)
                rows=[]
                for t,m in [(0,.79),(.074,1),(.216,.897),(.305,.917),(1,.059)]:
                    rows.append([(a*m*size,b*m*size,z+rise*t-.326*(i%2)*(1-t))
                                 for i,(a,b) in enumerate(circle(14,j*.31))])
                roles=["PineDark","Pine","Shade","Snow"] if self.cold else [
                    "PineDark","PineDark","Pine","Pine"]
                self.loft(rows,roles,roles[-1])

    def reeds(self):
        h=self.p.height
        for i,(x,y) in enumerate(circle(self.p.count,.35)):
            top=h*(.765+.113*(i%3))
            pos=(x*.856,y*.856,top)
            self.tube([(.356*x,.356*y,0),pos],[.084,.062],"Reed",5)
            r=.21 if self.p.thick else .126
            self.lathe(pos[0],pos[1],[(top-r*4,r*.63,r*.63),(top-r*3.35,r,r),
                                     (top,r,r),(top+r*.55,r*.65,r*.65)],
                       ["Wood","Wood","Dirt"] if self.p.thick else ["Leaf","Dirt","Rope"],5)
        for i,(a,b) in enumerate(circle(5,.287)):
            self.tube([(0,0,.114),(.836*a,.836*b,h*.32),(1.61*a,1.61*b,h*(.45+.117*(i%3)))],
                      [(.102,.059),(.253,.091),(.021,.017)],"Light" if i%2 else "Reed",4)

    def flower(self,pos,r,n):
        x,y,z=pos
        for a,b in circle(n):
            self.tube([pos,(x+a*r*.518,y+b*r*.518,z+r*.19),(x+a*r,y+b*r,z+r*.538)],
                      [(.16*r,.09*r),(.378*r,.218*r),(.157*r,.137*r)],"Flower",4,(0,0,1))
        self.ball((x,y,z+.286*r),(.337*r,.337*r,.26*r),"Amber",5,3)

    def pads(self):
        r=self.p.radius
        poses=[(0,0,1),(-1.19,-.75,.56),(.983,.686,.659)]
        for i,(x,y,s) in enumerate(poses if self.p.flower else poses[:1]):
            profile=[(.089,0)]+[(cos(t),sin(t)) for t in [.24+j*.57 for j in range(11)]]
            rows=[[(r*(x+s*m*(a*cos(i)-b*sin(i))),r*(y+s*m*(a*sin(i)+b*cos(i))),z+i*.118)
                   for a,b in profile] for m,z in [(.945,0),(1,.113),(.96,.209)]]
            self.loft(rows,["Reed","Leaf"],"Lily",profile=profile)
        if self.p.flower:
            self.flower((-.291,.068,.279),.434*r,7)

    def flowers(self):
        r=self.p.radius
        for i,(a,b) in enumerate(circle(3,.41)):
            x,y=r*.53*a,r*.53*b
            self.ball((x,y,.114),(.794,.708,.195),"Leaf",5,3)
            self.flower((x,y,.361),r*(.317+.074*(i%2)),4)

    def post_at(self,x,y,h,r,rope=False):
        self.lathe(x,y,[(0,r,r),(h-.135,r,r),(h,r*.77,r*.77)],["Wood","Plank"],8,pi/8)
        if rope:
            self.lathe(x,y,[(h-.958,r*1.127,r*1.127),(h-.378,r*1.127,r*1.127)],"Rope",8)
        else:
            self.block((x,y,h-.222),(2.21*r,2.21*r,.413),"Fence",.089)
            self.ball((x,y,h-.009),(.93*r,.93*r,.21),"Plank",6,3)

    def post(self):
        h=self.p.height
        self.post_at(0,0,h,.687,self.p.rope)
        if self.p.rope:
            self.tube([(.715*cos(t),.715*sin(t),h-1.11+t*.044) for t in
                       (pi*j/5 for j in range(32))],.116,"Rope",4)
            self.lathe(0,0,[(h-.066,.53,.53),(h+.025,.526,.526)],"Dirt",8)

    def fence(self):
        w,h=self.p.length,self.p.height
        for s in SIDES:
            self.post_at(s*(w*.5-.515),0,h,.445)
        for z in (.328*h,.749*h):
            self.block((0,.033,z),(w,.451,.617),"Fence",.082)

    def deck(self):
        w,d,h,n=self.p.width,self.p.length,self.p.height,self.p.count
        def top(y):
            return .486+(h-.486)*(1-(2*y/d)**2) if self.p.arch else h
        # Shared edge elevations keep the walking surface continuous.
        for j in range(n):
            y=-d/2+j*d/n
            rows=[]
            for a,t in [(y,0),(y+.073,.061),(y+d/n-.073,.061),(y+d/n,0)]:
                z=top(a)+t
                rows.append([(x,a,z+dz) for x,dz in [(-w/2+.106,0),(w/2-.106,0),
                             (w/2,-.109),(w/2,-.456),(-w/2,-.456),(-w/2,-.109)]])
            self.sweep(rows,"Plank" if j%4!=1 else "Fence")
        for sign in SIDES:
            x=sign*(w*.5-.614)
            pts=[-d/2+.736,0,d/2-.736] if self.p.arch else [-d/2+1.41,d/2-1.41]
            for y in pts:
                self.post_at(x,y,(top(y)+2.61 if self.p.arch else h+1.471),.486,True)
            if self.p.arch:
                self.tube([(x,y,top(y)+1.847) for y in (pts[0],-3.6,0,3.6,pts[-1])],
                          .207,"Wood",6)
            else:
                self.block((x,0,h-.541),(.729,d,.67),"Wood",.081)

    def tank(self):
        w,d,h=self.p.size
        self.block((0,0,.542),(w,d,1.084),"Dark",.214,.689)
        self.block((0,0,1.108),(w-.29,d-.29,.543),"Rim",.119,.538)
        self.block((0,0,1.381),(w-.866,d-.866,.142),"Water",.045,.336)
        for sx in SIDES:
            for sy in SIDES:
                x,y=sx*(w/2-.696),sy*(d/2-.696)
                self.block((x,y,h/2),(1.037,1.037,h-.622),"Wood",.107,.299)
                for z in (1.731,h-1.311):
                    self.block((x,y,z),(1.316,1.316,.839),"Plank",.105,.307)
                self.block((x,y,h-.456),(1.369,1.369,.911),"Plank",.148,.29)
                self.ball((x,sy*(d/2-.029),1.76),.151,"Rim",7,3)
        for s in SIDES:
            for axis in (0,1):
                def rail(a,b,z):
                    return (a,b,z) if axis==0 else (b,a,z)
                length,depth=(w,d) if axis==0 else (d,w)
                for z,rise,role in ((h-1.163,.312,"Rope"),(h-.639,.779,"Plank")):
                    self.block(rail(0,s*(depth*.5-.684),z),rail(length-1.64,1.124,rise),role,.071)
                self.glass.block(rail(0,s*(depth*.5-.69),h/2+.156),
                                 rail(length-1.552,.126,h-2.162),"Glass",.021)

    def sign(self):
        w,d,h=self.p.size
        z=self.p.height-h/2
        self.block((0,.232,z*.5),(1.063,1.024,z),"Wood",.129)
        self.block((0,.231,.276),(1.537,1.535,.552),"Rim",.107)
        self.block((0,0,z),(w,d,h),"Wood",.132,.408)
        self.block((0,-d*.5,z),(w-.747,.217,h-.695),"Rope",.072)
        for s in SIDES:
            self.block((0,0,z+s*(h/2-.127)),(w+.216,d+.218,.373),"Plank",.08)
            for t in SIDES:
                self.ball((s*(w/2-.302),-d*.537,z+t*(h/2-.486)),.126,"Dark",7,3)

    def gate(self):
        w,h=self.p.width,self.p.height
        for s in SIDES:
            x=s*(w/2+1.412)
            self.block((x,0,h*.533),(1.973,2.017,h*1.066),"Wood",.166,.465)
            for z,r,d,role in ((.537,2.824,1.074,"Dark"),(1.164,2.614,.497,"Rim"),
                               (h-.361,2.538,.68,"Plank"),(h+.327,2.774,.746,"Rope")):
                self.block((x,0,z),(r,r,d),role,.133,.342)
            self.block((x,-1.022,h*.531),(1.22,.312,2.351),"Plank",.132)
            self.block((x,-1.231,h*.531),(.772,.305,.774),"Rope",.099,angle=.786)
        self.block((0,0,h+.844),(w+5.228,2.436,1.453),"Plank",.171)
        self.block((0,-1.279,h+.954),(w-.401,.343,1.985),"Rope",.098)
        for j in range(3):
            rows=[]
            for i in range(-5,6):
                x=i*(w+7.5-j*1.351)/10
                z=h+1.456+j*.56+.776*(i/5)**4
                d=2.263-j*.45
                rows.append([(x,a,z+b) for a,b in [(-d,0),(-d+.21,.477),(d-.21,.477),
                                                     (d,0),(d-.146,-.371),(-d+.146,-.371)]])
            self.sweep(rows,"Roof" if j!=1 else "Wood")

    def lamp(self):
        h=self.p.height
        if self.wood:
            self.lathe(0,0,[(0,.141,.141),(.76,.052,.052),(.835,.141,.141)],"Amber",6)
            self.glow.lathe(0,0,[(h*t,r,r) for t,r in
                             [(.221,.51),(.306,.915),(.524,1.09),(.739,.89),(.819,.527)]],"Glow",10)
            for t,r in ((.213,.648),(.521,1.117),(.829,.641)):
                self.lathe(0,0,[(h*t-.079,r,r),(h*t+.081,r,r)],"Wood",10)
            self.tube([(.284*cos(a),0,h*.852+.578*sin(a)) for a in (pi*j/6 for j in range(7))],
                      .069,"Trunk",5)
        elif self.cold:
            self.lathe(0,0,[(0,1.143,1.143),(h*.16,.964,.964),(h*.231,1.039,1.039),
                            (h*.292,.738,.738)],["Deep","Ice","Edge"])
            self.glow.lathe(0,0,[(h*.254,.495,.495),(h*.59,.748,.748),(h*.864,.213,.213)],"Glow")
            for a,b in circle(5):
                self.tube([(.65*a,.65*b,h*.235),(.781*a,.781*b,h*.503),(.645*a,.645*b,h*.767)],
                          [.242,.189,.119],["Deep","Ice"],5)
            self.lathe(0,0,[(h*.72,.872,.872),(h*.781,.976,.976),(h*.85,.586,.586),
                            (h,.136,.136)],["Teal","Shade","Snow"])
        else:
            z=h-2.746
            self.lathe(0,0,[(0,.713,.713),(.775,.608,.608),(.852,.362,.362),
                            (z-.236,.323,.323),(z,.877,.877),(z+.166,.877,.877)],
                       ["Dark","Rim","Wood","Plank","Wood"])
            self.glow.lathe(0,0,[(z+.114,.562,.562),(z+1.526,.692,.692)],"Glow",8)
            for a,b in circle(4,pi/4):
                self.tube([(.71*a,.71*b,z),(.871*a,.871*b,z+1.536)],.113,"Wood",5)
            self.lathe(0,0,[(z+1.463,1.04,1.04),(z+1.697,1.113,1.113),
                            (h-.367,.377,.377),(h-.313,.206,.206),(h,.137,.137)],
                       ["Wood","Roof","Roof","Plank"])

    def timber(self):
        r,d=self.p.radius,self.p.length
        if self.p.fallen:
            self.tube([(-d/2,0,r),(-d*.427,0,r),(d*.42,0,r),(d*.5,0,r)],
                      [r*.879,r,r,r*.93],"Trunk",10)
            for s in SIDES:
                for i in range(3):
                    x=s*(d/2+i*.039)
                    self.tube([(x-s*.019,0,r),(x+s*.049,0,r)],r*(.762-.204*i),
                              "Dirt" if i%2 else "Plank",10)
            self.tube([(0,0,r),(.78,.128,2.341*r),(1.117,.334,2.611*r)],
                      [r*.483,r*.279,r*.206],"Trunk")
            for j in range(5):
                self.ball(((j-2)*d*.18,.453*sin(j*2),r*1.918),(.975,.892,.441),
                          "Light" if j%2 else "Leaf")
        else:
            self.lathe(0,0,[(0,r*1.187,r*1.187),(.653,r,r),(d-.057,r*.89,r*.89),
                            (d,r*.814,r*.814)],"Trunk",10)
            for i in range(4):
                s=r*(.773-.187*i)
                self.lathe(0,0,[(d-.051,s,s),(d+.054+i*.022,s,s)],"Dirt" if i%2 else "Plank",10)
            for i,(x,y) in enumerate(circle(6)):
                self.tube([(.793*r*x,.793*r*y,d*.597),(r*x,r*y,.685),(1.656*r*x,1.656*r*y,.17)],
                          [.533,.59,.196],"Trunk",6)
                if i!=4:
                    self.ball((r*x*.822,r*y*.822,d-.058),(.649,.704,.381),
                              "Light" if i%2 else "Leaf",7)

    def mushrooms(self):
        h=self.p.height
        for i,(x,y,m) in enumerate([(0,.722,1),(-1.311,-.669,.659),(1.221,-.818,.522)]):
            r,z=h*m*.381,h*m
            self.lathe(x,y,[(0,.388*r,.388*r),(.227*z,.31*r,.31*r),(.641*z,.171*r,.171*r)],"Mist")
            self.glow.lathe(x,y,[(.514*z,.411*r,.411*r),(.618*z,.981*r,.981*r),
                                  (.693*z,.902*r,.902*r)],"Glow")
            self.lathe(x,y,[(.648*z,r,r),(.73*z,r*1.036,r*1.036),(.914*z,r*.626,r*.626),
                            (z,.247*r,.247*r)],["Plank","Trunk","Plank"],10)
            for a,b in circle(5,.5*i):
                self.ball((x+.613*r*a,y+.613*r*b,.889*z),(.141*r,.141*r,.084*z),"Amber",6,3)

    def stone_shrine(self):
        h=self.p.height
        for z,w,t,role in [(.356,4.5,.712,"Dark"),(.856,4,.338,"Rim"),
                            (h-.796,4.3,.561,"Rim"),(h-.351,3.629,.514,"Leaf")]:
            self.block((0,0,z),(w,w*.73,t),role,.13,.427)
        self.block((0,0,h*.507),(2.742,2.385,h*.71),"Stone",.216,.529)
        self.block((0,-1.194,h*.5),(1.66,.391,1.66),"Dark",.112,angle=pi/4)
        self.block((0,-1.402,h*.5),(.978,.166,.978),"Mist",.066,angle=pi/4)
        for s in SIDES:
            self.ball((s*1.386,-.833,h-.166),(.721,.674,.372),"Leaf")
            self.ball((s*1.73,-1.157,1.057),(.448,.46,.267),"Light")

    def shrine(self):
        if not self.p.name.startswith("shrine"):
            return self.stone_shrine()
        # v3: small Mistwood shrine: stepped stone base, carved posts, lantern niche with glow, tiered mossy roof.
        self.block((0,0,.45),(14.0,10.0,.9),"Rim",.12,.4)
        self.block((0,0,1.25),(12.4,8.6,.8),"Rim",.1,.38)
        self.block((0,0,1.95),(10.8,7.2,.6),"Stone",.1,.36)
        self.block((0,1.9,6.0),(8.6,1.0,7.6),"Stone",.12,.4)
        for s_ in SIDES:
            self.block((s_*3.9,.4,6.0),(1.0,3.6,7.6),"Stone",.12,.4)
        for s_ in SIDES:
            x=s_*3.9
            self.block((x,-2.3,6.0),(1.25,1.25,7.6),"Wood",.1,.3)
            for z in (3.3,5.6,7.9):
                self.block((x,-2.3,z),(1.55,1.55,.42),"Wood",.07)
            self.block((x,-2.98,6.6),(.5,.12,2.2),"Leaf",.03)
        self.block((0,-1.0,10.2),(10.2,4.6,.9),"Wood",.1,.3)
        self.block((0,-3.35,10.2),(10.4,.25,.5),"Leaf",.05)
        self.block((0,1.35,6.2),(5.6,.2,5.4),"Rim",.05)
        self.block((0,.4,3.0),(5.2,2.2,.5),"Rim",.06)
        self.lathe(0,.2,[(3.25,1.25,1.05),(3.55,1.45,1.2)],"Wood",8)
        self.glow.lathe(0,.2,[(3.55,1.2,1.0),(5.9,1.3,1.08),(6.2,1.05,.9)],"Glow",8)
        self.lathe(0,.2,[(6.2,1.3,1.08),(6.6,1.45,1.2),(6.75,.7,.6)],"Wood",8)
        self.tube([(0,.2,6.75),(0,.2,7.6)],.07,"Wood",5)
        for (z,w,d,t,role) in ((10.7,13.6,9.6,.7,"PineDark"),(11.4,12.2,8.6,.8,"Leaf"),
                              (12.3,10.0,7.0,1.0,"PineDark"),(13.4,7.6,5.4,1.2,"Leaf"),
                              (14.6,5.0,3.6,1.0,"Leaf")):
            self.block((0,0,z+t/2),(w,d,t),role,.12,.45)
        for s_ in SIDES:
            self.tube([(s_*6.3,-4.6,11.2),(s_*7.0,-4.6,12.1)],[.45,.12],"PineDark",6)
            self.tube([(s_*6.3,4.6,11.2),(s_*7.0,4.6,12.1)],[.45,.12],"PineDark",6)
        self.lathe(0,0,[(15.55,.75,.6),(16.3,.55,.45),(17.0,.06,.05)],["Rim","Leaf"],6)
        for s_ in SIDES:
            self.ball((s_*5.9,-3.8,1.0),(1.1,1.0,.6),"Leaf",7,3)

    def spires(self):
        h=self.p.height
        self.rock((0,0,0),(4.675,4,1.066),2,True)
        if self.p.core:
            self.roles=[{"Shade":"Ice","Snow":"Crystal"}.get(r,r) for r in self.roles]
        for j,(a,b) in enumerate([(0,0)]+circle(self.p.count-1,.31)):
            z=h*(1 if not j else .43+.262*(j%3)/2)
            r=h*(.16 if j==0 else .096)
            path=[(.96*a,.96*b,.315),(1.877*a,1.877*b,z*.665),
                  (2.11*a,2.11*b,z*.814),(2.465*a,2.465*b,z)]
            if j==0 and self.p.core:
                self.glow.tube(path,[r*.826,r,r*.842,.069],"Glow",6)
            else:
                self.tube(path,[r*.826,r,r*.842,.069],
                          ["Deep","Ice","Edge"] if not self.p.core else
                          ["Violet" if j%2 else "Teal","Mint","Crystal"],6)

    def path(self):
        w,d,h=self.p.size
        sides,top=("Shade","Snow") if self.cold else ("Dirt","Rim" if self.wood else "Stone")
        self.block((0,0,h*.367),(w,d,h*.734),sides,.054,.353)
        for i,(x,y,u,v) in enumerate([(-.195,.222,.535,.491),(.269,.194,.364,.532),
                                       (-.293,-.254,.335,.393),(.176,-.257,.546,.349)]):
            self.block((w*x,d*y,h*.738),(w*u,d*v,h*.524),
                       top if i!=1 else "Edge" if self.cold else "Stone" if self.wood else "Rim",.063,.288)

    def crate(self):
        w=self.p.width
        self.block((0,0,w*.5),(.892*w,.892*w,.904*w),"Wood",.111)
        for s in SIDES:
            for t in SIDES:
                self.block((s*.435*w,t*.435*w,.5*w),(.13*w,.13*w,w),"Plank",.071)
                for j in (0,1):
                    pos=(s*.437*w,0,w*(.5+.426*t))
                    self.block((pos[1],pos[0],pos[2]) if j else pos,
                               (.779*w,.131*w,.151*w) if j else (.131*w,.779*w,.151*w),"Plank",.069)
            self.block((0,s*.455*w,.5*w),(.154*w,.083*w,w*1.014),"Dirt",.081,angle=pi/4)
            self.block((0,s*.473*w,.5*w),(.154*w,.074*w,w*1.014),"Fence",.071,angle=-pi/4)
        for j in (-1,0,1):
            self.block((j*w*.249,0,w*.948),(.228*w,.791*w,.066*w),"Fence",.061)

    def bench(self):
        w=self.p.length
        for s in SIDES:
            x=s*(w/2-.913)
            self.block((x,0,1.624),(.594,3.054,.432),"Wood")
            for t in SIDES:
                self.block((x,t*.93,.848),(.625,.57,1.696),"Wood")
            self.tube([(x,1.091,1.574),(x,1.554,4.206)],.279,"Wood",6)
        for i in (-1,0,1):
            self.block((0,i*.928,2.03),(w,.881,.384),"Plank",.087)
        for j in (0,1):
            self.block((0,.989+.191*j,3.016+j*.878),(w,.368,.807),"Plank",.086)
            for s in SIDES:
                self.ball((s*(w/2-.913),.795+j*.191,3.016+j*.878),.112,"Dark",6,3)

    def buoy(self):
        h=self.p.height
        self.lathe(0,0,[(h*t,r,r) for t,r in [(0,.842),(.147,1.27),(.323,1.274),
                         (.363,1.401),(.437,1.401),(.51,1.231),(.702,.628),(.752,.376),
                         (.836,.344)]],["Roof","Rope","Dark","Dark","Roof","Roof","Rope","Rim"],10)
        self.tube([(.354*cos(a),0,h*.827+.626*sin(a)) for a in (pi*j/8 for j in range(9))],
                  .129,"Dark",6)

    def cliff(self):
        # v3: ice cliff wall segment, 12 wide (X) x ~24 deep x 36 tall. End faces at x = +-6 are flat
        # and identical, so segments tile side by side. Stepped front face (-Y) with strata ledges.
        W=12.0
        # back mass
        self.block((0,4.5,16.5),(W,15.0,33.0),"Deep",.05)
        self.block((0,4.0,34.2),(W,14.0,2.2),"Ice",.3)
        self.block((0,3.5,35.5),(W,13.0,1.0),"Snow",.35)
        # stepped front terraces, each lower and further forward
        steps=[(-4.6,27.0,6.4,6.0,"Ice"),(-6.9,18.5,5.0,5.4,"Edge"),
               (-9.1,9.5,4.4,4.6,"Ice"),(-10.8,2.2,3.2,4.4,"Deep")]
        for i,(yc,zc,d,h,role) in enumerate(steps):
            self.block((0,yc,zc),(W,d,h),role,.08)
            # snow / pale ledge on each terrace top
            self.block((0,yc-d*.08,zc+h/2+.12),(W,d*.86,.3),"Snow" if i!=3 else "Edge",.08)
        # vertical ice ribs on the front faces, inset from the ends so tiling stays clean
        for x,yb,z0,z1 in ((-3.8,-7.9,21.5,26.8),(1.2,-7.9,21.5,26.8),(3.6,-10.3,12.0,18.3),
                           (-1.6,-10.3,12.0,18.3),(-4.2,-12.4,4.6,9.3),(2.2,-12.4,4.6,9.3)):
            self.block((x,yb,(z0+z1)/2),(1.1,.5,z1-z0),"Edge",.1)
        # icicles under the upper ledge lips
        for x,y,z in ((-2.4,-7.6,24.0),(2.8,-9.9,16.2),(0.2,-11.9,7.3)):
            self.tube([(x,y,z),(x,y-.1,z-2.2),(x,y-.15,z-3.6)],[.5,.34,.05],"Edge",6)
        # snow drifts at the foot
        for s_ in SIDES:
            self.ball((s_*3.4,-12.2,.8),(2.2,1.3,1.0),"Shade",8,3)
            self.ball((s_*3.4,-12.2,1.35),(1.9,1.1,.75),"Snow",8,3)

    def ring(self):
        # Zone marker ring: flat floating ring, 18 studs diameter, with 4 marker beads.
        R=8.4; n=28
        rows=[]
        for k in range(n+1):
            a=2*pi*k/n
            cx,cy=R*cos(a),R*sin(a)
            sec=[]
            for b in [pi/4+j*pi/2 for j in range(4)]:
                rr=.62*cos(b); zz=.62*sin(b)
                sec.append((cx+rr*cos(a), cy+rr*sin(a), 0.7+zz))
            rows.append(sec)
        self.sweep(rows,"Rope")
        for j in range(4):
            a=pi/2*j+pi/4
            self.ball((R*cos(a),R*sin(a),1.35),(.95,.95,.7),"Roof",8,3)

    def board(self):
        # Leaderboard: 10 wide x 8 tall, two posts, framed blank panel, header plank.
        w,h=10.0,8.0
        for s in SIDES:
            x=s*(w/2-.55)
            self.block((x,0,h*.47),(.8,.8,h*.94),"Wood",.1)
            self.block((x,0,.3),(1.3,1.3,.6),"Dark",.1)
        self.block((0,0,h*.55),(w-.6,.6,h*.78),"Wood",.12)
        self.block((0,-.34,h*.53),(w-1.6,.14,h*.64),"Dark",.05)
        self.block((0,0,h-.45),(w+.3,1.0,.9),"Plank",.1)
        for s in SIDES:
            self.ball((s*(w/2-.3),-.5,h-.45),.16,"Rope",6,3)


# Preserve the landmark profiles and original lettering.
COLORS = dict(Stone="6F7F95", StoneRim="A9B6C8", Water="E9F8FF",
              WaterRim="7FE3FF", Wood="B07A45", Trim="F2B33D",
              Letter="FFE066", Outline="1A1423", Basin="5C6B7A")
NAMES = ("Basin", "RingArch1", "RingArch2", "RingArch3", "Stone", "Eye",
         "EyeGlow", "TitleBoard", "TitleLetters", "TitleOutline", "Posts", "Trims")


def turn(a, b, c):
    return (b[0]-a[0])*(c[1]-a[1]) - (b[1]-a[1])*(c[0]-a[0])


def ccw(loop):
    area = sum(turn((0, 0), p, q) for p, q in zip(loop, loop[1:]+loop[:1]))
    return loop if area > 0 else loop[::-1]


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
            q = Mesh()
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
    roles = ["WaterRim" if 2 <= i <= 4 else "Water" for i in range(len(section))]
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
    parts["Stone"].loft(stone, ["Stone","Stone","StoneRim","Stone","Stone"], "Stone")

    # A subtly pointed, lenticular eye. A vertical pupil and twin glints
    # preserve the creature read even without emissive materials.
    h = 29.1
    parts["EyeGlow"].loft([oval(x,v,h,w,z,32,1.24) for v,w,z in
                            [(8.85,6.1,5.05),(8.5,6.5,5.45),(7.68,6.5,5.45),
                             (7.39,6.26,5.22)]], ["WaterRim"]*3, "WaterRim")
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


def landmark(title):
    parts = {name:Mesh() for name in NAMES}
    basin(parts["Basin"])
    sculpture(parts)
    sign(parts, wrap(title))
    dims = [b-a for a,b in bounds([v for p in parts.values() for v in p.vertices])]
    total = sum(len(p.faces) for p in parts.values())
    assert dims[0] <= 40 and dims[1] <= 30 and 45 <= dims[2] <= 60, dims
    assert total <= 20000 and all(0 < len(p.faces) <= 10000 for p in parts.values())
    return parts


SMALL = {"reeds","pads","flowers","post","fence","lamp","path","buoy"}


def generate(raw,key=None):
    defaults=dict(zone="pond",count=1,arch=False,ice=False,drift=False,rope=False,
                  flower=False,fallen=False,core=False,thick=False,scale=1)
    p=SimpleNamespace(**(defaults | raw))
    name=raw.get("name",key or p.kind)
    p.name=name
    colors=POND | ZONES[p.zone]
    view=(.76,-1,.612)
    if p.kind=="hub":
        colors=COLORS
        parts={name+"_"+re.sub(r"(?<!^)([A-Z])",r"_\1",k).lower():v
               for k,v in landmark(p.title).items()}
        view=(.26,-1,.127)
        limit=20000
    else:
        model=Prop(p)
        if p.kind.startswith("_") or p.kind not in Prop.__dict__:
            raise ValueError(f"Unknown piece type {p.kind}")
        getattr(model,p.kind)()
        parts={name+("_frame" if model.glass.faces else ""):model}
        if model.glass.faces:
            parts[name+"_glass"]=model.glass
        if model.glow.faces:
            parts[name+"_Glow"]=model.glow
        limit=400 if p.kind in SMALL or name=="pebble_scatter" else 1200
        if p.kind in ("tank","gate","cliff","board") or name.startswith("shrine"):
            limit=2500
        if p.kind in ("sign","gate","tank"):
            view=(.456,-1,.32)
        elif p.kind in ("path","pads","deck","ring"):
            view=(1,-.61,.775)
    if p.scale<=0:
        raise ValueError("scale must be positive")
    pivot=origin([pt for part in parts.values() for pt in part.vertices])
    for part in parts.values():
        part.place(pivot,p.scale*STUD)
    return name,parts,{k:"#"+v for k,v in colors.items()},limit,view


if __name__=="__main__":
    run(generate)
