# Builds original 1970s-style cars with Blender's Python module and paints their textures.
# usage: python cars.py <name> <outdir>     hero.py holds the player's own car: python cars.py hero <outdir> [skin]
import bpy,bmesh,math,sys,os
import numpy as np
from mathutils import Vector
from PIL import Image,ImageDraw,ImageFont,ImageFilter
NAME,OUT=sys.argv[1],sys.argv[2]; HERO=NAME=='hero'; HERE=os.path.dirname(os.path.abspath(__file__))
if HERO:
    import hero; from types import SimpleNamespace; SKIN=hero.LIVERY[sys.argv[3] if len(sys.argv)>3 else 'standard']
    now=lambda: SimpleNamespace(**globals())
IDS=dict(paint=0,chrome=1,black=2,glass=3,lamp=4,grille=5,white=6,plate=7,cargo=8,red=9,well=2,amber=10,tape=11)
def interp(pts):
    xs,ys=zip(*pts); xs=np.array(xs);ys=np.array(ys)
    def f(x):  # smoothed piecewise-linear
        d=.07; return float(np.mean(np.interp([x-d,x-d/2,x,x+d/2,x+d],xs,ys)))
    return f
BASE=dict(L=2.75,W=.99,fa=1.60,ra=-1.50,r=.345,sill=.25,
  top=[(-2.75,.90),(-2.55,.935),(-1.5,.95),(.9,.94),(2.3,.90),(2.75,.86)],
  wid=[(-2.75,.945),(-2.5,.975),(-1.2,.985),(1.2,.985),(2.4,.965),(2.75,.94)],
  roof=[(-1.95,.95),(-1.40,1.37),(-1.15,1.425),(-.1,1.435),(.18,1.40),(.92,.94)],
  wt=.66,zb=.94,pillars=[-.42],color=(.5,.5,.5),kind='sedan',res=1024)
def V(**k): d=dict(BASE); d.update(k); return d
CARS=dict(
 police=V(res=2048,color=(.011,.012,.015)),
 hero=V(res=2048,color=SKIN['body'] if HERO else None),
 sedan=V(),
 suspect=V(L=2.55,W=.985,fa=1.50,ra=-1.32,r=.36,sill=.23,kind='coupe',color=(.30,.085,.022),res=2048,
  top=[(-2.55,.90),(-2.35,.945),(-1.3,.985),(-.5,.93),(.8,.90),(2.2,.885),(2.55,.83)],
  wid=[(-2.55,.90),(-2.2,.955),(-1.3,1.0),(-.2,.955),(1.4,.985),(2.3,.95),(2.55,.90)],
  roof=[(-2.05,.94),(-1.05,1.28),(-.80,1.325),(-.2,1.335),(.05,1.30),(.78,.91)],zb=.93,wt=.62,pillars=[]),
 # the other suspects, one for each star level (see suspects.gd); 'suspect' above is the 4-star car
 hatch=V(L=2.02,W=.93,fa=1.25,ra=-1.16,r=.315,sill=.24,kind='hatch',color=(.42,.25,.055),
  top=[(-2.02,.90),(-1.8,.93),(.7,.93),(1.7,.885),(2.02,.83)],wid=[(-2.02,.87),(-1.7,.92),(1.3,.925),(2.02,.87)],
  roof=[(-1.96,.94),(-1.45,1.33),(-1.25,1.385),(-.15,1.40),(.08,1.37),(.74,.93)],zb=.93,wt=.62,pillars=[-.62]),
 family=V(color=(.10,.24,.27),res=2048),
 outlaw=V(kind='pickup',color=(.016,.015,.015),res=2048,L=2.65,fa=1.62,ra=-1.45,r=.40,sill=.42,zb=1.12,wt=.70,
  top=[(-2.65,1.10),(0,1.12),(2.3,1.08),(2.65,1.04)],wid=[(-2.65,.98),(-2.4,1.0),(2.3,.99),(2.65,.96)],
  roof=[(-.78,1.12),(-.66,1.64),(-.5,1.70),(.1,1.705),(.3,1.67),(.85,1.12)],pillars=[]),
 sport=V(L=2.28,W=1.0,fa=1.32,ra=-1.26,r=.335,sill=.17,kind='sport',color=(.62,.30,.012),res=2048,
  top=[(-2.28,.84),(-2.1,.87),(-1.2,.90),(-.4,.86),(.9,.825),(1.55,.80),(1.95,.71),(2.28,.58)],
  wid=[(-2.28,.95),(-1.9,1.0),(-1.1,1.02),(-.2,.965),(1.2,.99),(2.0,.95),(2.28,.86)],
  roof=[(-1.75,.88),(-.75,1.08),(-.45,1.13),(-.1,1.14),(.06,1.11),(1.02,.84)],zb=.87,wt=.56,pillars=[]),
 armored=V(L=2.42,W=1.03,fa=1.42,ra=-1.34,r=.37,sill=.22,kind='armored',color=(.050,.054,.058),res=2048,
  top=[(-2.42,.94),(-2.2,.97),(-1.2,.99),(-.3,.94),(.9,.92),(1.75,.885),(2.15,.81),(2.42,.71)],
  wid=[(-2.42,.97),(-2.0,1.04),(-1.1,1.05),(-.2,1.0),(1.3,1.04),(2.1,1.01),(2.42,.94)],
  roof=[(-1.95,.97),(-.95,1.22),(-.65,1.27),(-.1,1.28),(.10,1.25),(1.05,.93)],zb=.96,wt=.60,pillars=[]),
 wagon=V(kind='wagon',roof=[(-2.66,.95),(-2.42,1.40),(-2.2,1.435),(-.1,1.445),(.18,1.41),(.92,.94)],pillars=[-.42,-1.42]),
 pickup=V(kind='pickup',L=2.65,fa=1.62,ra=-1.45,r=.37,sill=.34,zb=1.06,wt=.70,
  top=[(-2.65,1.04),(0,1.06),(2.3,1.02),(2.65,.98)],wid=[(-2.65,.96),(-2.4,.98),(2.3,.97),(2.65,.94)],
  roof=[(-.78,1.06),(-.66,1.60),(-.5,1.665),(.1,1.67),(.3,1.63),(.85,1.06)],pillars=[]),
 truck=V(kind='truck',L=3.3,W=1.05,fa=2.25,ra=-1.9,r=.45,sill=.48,zb=1.32,wt=.86,
  top=[(-3.3,.80),(.55,.80),(.75,1.30),(2.9,1.28),(3.3,1.2)],wid=[(-3.3,.98),(2.9,1.03),(3.3,.98)],
  roof=[(.72,1.32),(.80,2.02),(.95,2.12),(1.7,2.13),(1.95,2.08),(2.55,1.32)],pillars=[]))
SUSPECTS=('suspect','hatch','family','outlaw','sport','armored')
C=CARS[NAME]; L=C['L']; top=interp(C['top']); wid=interp(C['wid'])
rx=[p[0] for p in C['roof']]; roof=lambda l: float(np.interp(l,rx,[p[1] for p in C['roof']]))
zb=C['zb']; rmax=max(p[1] for p in C['roof'])
bpy.ops.wm.read_factory_settings(use_empty=True); S=bpy.context.scene
mats=[]
for i in range(12):
    m=bpy.data.materials.new(f'id{i}'); m.use_nodes=True; mats.append(m)
def mk(name,verts,faces,idn,bevel=0,seg=2,smooth=35):
    """verts are (along, across, up); Blender forward is +Y."""
    me=bpy.data.meshes.new(name); me.from_pydata([(-w,l,z) for l,w,z in verts],[],faces)
    for m in mats: me.materials.append(m)
    bm=bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=1e-5)
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
    if len(faces)>1 and bm.calc_volume(signed=True)<0: bmesh.ops.reverse_faces(bm,faces=bm.faces); print('flipped',name)
    if bevel: bmesh.ops.bevel(bm,geom=[e for e in bm.edges if e.is_manifold and e.calc_face_angle()>.6],offset=bevel,segments=seg,affect='EDGES',profile=.5)
    for f in bm.faces: f.material_index=IDS[idn]; f.smooth=True
    bm.to_mesh(me); bm.free()
    o=bpy.data.objects.new(name,me); S.collection.objects.link(o); return o
def box(c,s,idn,bevel=0,name='b',taper=1):
    l,w,z=c;a,b,h=s[0]/2,s[1]/2,s[2]/2;v=[]
    for zz,t in((-h,1),(h,taper)):
        for p,q in((-a,-b),(a,-b),(a,b),(-a,b)): v.append((l+p*t,w+q*t,z+zz))
    return mk(name,v,[(0,1,2,3),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],idn,bevel)
def lathe(c,prof,idn,axis='w',seg=18,name='c'):
    """prof: list of (radius, offset along axis)"""
    v=[];f=[];n=len(prof)
    for r,o in prof:
        for i in range(seg):
            a=2*math.pi*i/seg; p,q=r*math.cos(a),r*math.sin(a)
            v.append({'w':(c[0]+p,c[1]+o,c[2]+q),'l':(c[0]+o,c[1]+p,c[2]+q),'z':(c[0]+p,c[1]+q,c[2]+o)}[axis])
    for k in range(n-1):
        for i in range(seg): f.append((k*seg+i,k*seg+(i+1)%seg,(k+1)*seg+(i+1)%seg,(k+1)*seg+i))
    f+= [tuple(range(seg)),tuple(range((n-1)*seg,n*seg))]
    return mk(name,v,f,idn)
def loft(stations,sec,idn,name):
    v=[];f=[]
    for l in stations:
        h=sec(l); v+=[(l,w,z) for w,z in h]+[(l,-w,z) for w,z in h[::-1]]
    n=len(v)//len(stations)
    for k in range(len(stations)-1):
        for i in range(n): f.append((k*n+i,k*n+(i+1)%n,(k+1)*n+(i+1)%n,(k+1)*n+i))
    f+=[tuple(range(n)),tuple(range((len(stations)-1)*n,len(stations)*n))]
    return mk(name,v,f,idn)
# ---- lower body
def sec(l):
    e=max(0,(abs(l)-(L-.10))/.10); W=wid(l)*(1-.035*e*e); t=top(l)-.035*e*e
    s=C['sill']+.10*max(0,(-l-1.9))/.8+.05*max(0,(l-2)/.7)+.05*e; H=t-s; cr=.03
    pts=[(.02,s),(W*.84,s),(W*.945,s+.05),(W*.985,s+H*.30),(W,s+H*.60),(W*.985,s+H*.68),(W*.975,t-.045),(W*.95,t-.008),(W*.90,t+.006),(W*.55,t+cr*.8),(.02,t+cr)]
    return hero.finer(pts) if HERO else pts
st=sorted(set([-L,-L+.03,-L+.10,L-.10,L-.03,L]+list(np.linspace(-L+.2,L-.2,62 if HERO else 38).round(3))))
body=loft(st,sec,'paint','body')
def cut(o,c):
    m=o.modifiers.new('x','BOOLEAN'); m.operation='DIFFERENCE'; m.object=c; m.solver='EXACT'; m.material_mode='TRANSFER'
    bpy.context.view_layer.objects.active=o; bpy.ops.object.modifier_apply(modifier='x'); bpy.data.objects.remove(c)
R=C['r']
for a in(C['fa'],C['ra']):
    for s in(-1,1):
        rr=R+.065; cut(body,lathe((a,s*.93,R+.02),[(rr,-.31),(rr,.31)],'well',seg=28))
if C['kind']=='pickup': cut(body,box((-1.72,0,1.02),(1.70,1.62,.75),'black'))
if HERO: hero.dent(body)
parts=[body]
# ---- cabin
def rsec(l):
    z=max(roof(l),zb-.02); h=(z-zb)/(rmax-zb); wb=wid(l)*.90; w=wb-(wb-C['wt'])*max(h,0)**.9
    lo=zb-.06
    return [(.02,lo),(wb,lo),(wb,min(zb,z)),(wb-(wb-w)*.5,zb+(z-zb)*.5),(w+.012,z-.055*max(h,0)),(w-.025,z-.016*max(h,0)),(w*.6,z+.014*max(h,0)),(.02,z+.02*max(h,0))]
rs=sorted(set(rx+list(np.linspace(rx[0],rx[-1],26))))
cab=loft(rs,rsec,'paint','cab'); parts.append(cab)
# ---- trim
P=parts.append; W0=C['W']
def bumper(sg):
    z={'truck':.56,'pickup':.56 if NAME!='outlaw' else .64,'sport':.34 if sg>0 else .44,'armored':.44}.get(C['kind'],.46); l=sg*(L+.065); c='black' if C['kind'] in('sport','armored') else 'chrome'
    P(box((l,0,z),(.11,W0*1.93,.145),c,.03)); first=len(parts)-1
    for s in(-1,1): P(box((l-sg*.19,s*W0*.965,z),(.42,.05,.14),c,.018)); P(box((l+sg*.055,s*.42,z),(.05,.07,.18),'black',.012))
    P(box((l+sg*.056,0,z+.005),(.015,W0*1.5,.03),'black'))
    if HERO:
        for o in parts[first:]: hero.turn(o,(l,0,z),'Y',1.3 if sg>0 else -2.8)   # both bumpers hang a little
bumper(1)
if C['kind']!='truck': bumper(-1)
tails=[];heads=[]; zt=top(-L); zf=top(L)
k=C['kind']
if k=='truck':
    P(box((-1.30,0,2.0),(4.0,2.30,2.35),'cargo',.02)); P(box((-1.3,0,.78),(3.9,1.0,.12),'black'))
    for s in(-1,1): tails.append(box((-3.33,s*.98,.72),(.05,.18,.12),'red',.008)); P(box((-2.9,s*.85,.45),(.03,.5,.5),'black'))
elif k=='coupe':
    P(box((-L-.005,0,zt-.155),(.03,1.56,.17),'black',.01))
    for s in(-1,1):
        for i in(0,1,2): tails.append(box((-L-.015,s*(.34+.17*i),zt-.155),(.035,.135,.11),'red',.012))
    P(box((-L+.20,0,zt+.085),(.20,1.62,.022),'paint',.008))
    for s in(-1,1): P(box((-L+.21,s*.70,zt+.05),(.12,.03,.08),'paint',.006)); P(lathe((-L-.10,s*.52,.30),[(.035,-.12),(.035,.06),(.028,.06),(.028,-.02)],'chrome','l',10))
    P(box((1.35,0,top(1.35)+.05),(.85,.5,.05),'black',.02,taper=.8))
elif k=='sport':  # a wedge: one dark band of tail lamps, a tall wing, and slats over the engine
    P(box((-L-.005,0,zt-.15),(.03,1.70,.19),'black',.01))
    for s in(-1,1): tails.append(box((-L-.018,s*.58,zt-.15),(.035,.44,.085),'red',.012)); P(box((-L+.16,s*.66,zt+.11),(.16,.03,.24),'black',.008)); P(lathe((-L-.10,s*.20,.27),[(.045,-.10),(.045,.06),(.036,.06),(.036,-.02)],'chrome','l',12)); P(box((-1.30,s*(wid(-1.3)+.002),.60),(.34,.03,.20),'black',.01))
    P(box((-L+.14,0,zt+.245),(.30,1.74,.035),'paint',.012))
    for i in range(6): P(box((-.98-i*.13,0,roof(-.98-i*.13)+.035),(.075,.94,.022),'black',.006))
elif k=='armored':  # bolted plates, a ram on the nose, slits for windows
    P(box((-L-.005,0,zt-.16),(.04,1.72,.22),'black',.01))
    for s in(-1,1):
        tails.append(box((-L-.025,s*.62,zt-.16),(.035,.46,.06),'red',.01)); P(lathe((-L-.10,s*.34,.30),[(.055,-.10),(.055,.06),(.044,.06),(.044,-.02)],'black','l',12))
        P(box((-.02,s*(wid(0)+.012),.56),(1.55,.05,.34),'paint',.018)); P(box((-.35,s*.80,1.055),(1.10,.06,.085),'paint',.012,taper=.97))
        for i in range(5): P(box((-.62+i*.30,s*(wid(0)+.04),.69),(.035,.02,.035),'chrome',.006)); P(box((-.62+i*.30,s*(wid(0)+.04),.43),(.035,.02,.035),'chrome',.006))
        P(box((L+.17,s*.45,.50),(.16,.08,.42),'black',.015)); P(box((1.45,s*.45,top(1.45)+.03),(.9,.26,.05),'paint',.015))
    for q in(.40,.60): P(box((L+.27,0,q),(.09,1.60,.10),'black',.02))
    for i in range(4): P(box((-1.10-i*.19,0,roof(-1.10-i*.19)+.03),(.12,1.0,.03),'paint',.008))
    P(box((1.45,0,top(1.45)+.055),(.75,.38,.09),'black',.02,taper=.85))
elif k=='hatch':
    for s in(-1,1): tails.append(box((-L-.012,s*.64,zt-.17),(.04,.24,.15),'red',.012)); P(box((-L-.006,s*.64,zt-.17),(.03,.28,.19),'chrome',.01))
elif k=='pickup':
    if NAME=='outlaw':  # a roll bar with four lamps, a bull bar and a toolbox
        for s in(-1,1): P(box((-.98,s*.72,1.42),(.07,.07,.66),'chrome',.02)); P(box((-1.30,s*.72,1.36),(.72,.05,.05),'chrome',.015)); P(box((L+.17,s*.36,.72),(.06,.06,.56),'black',.012)); P(box((-1.45,s*.74,.76),(1.02,.34,.34),'black',.02)); P(lathe((-L+.03,s*.66,.40),[(.045,-.14),(.045,.08),(.036,.08),(.036,-.02)],'chrome','l',12))
        P(box((-.98,0,1.74),(.07,1.50,.07),'chrome',.02))
        for q in(-.48,-.16,.16,.48): P(lathe((-.95,q,1.85),[(.02,-.07),(.085,-.03),(.095,.05),(.08,.065)],'chrome','l',14)); P(lathe((-.95,q,1.85),[(.08,.05),(.08,.07),(.04,.08)],'lamp','l',14))
        for q in(.56,.78,.99): P(box((L+.19,0,q),(.055,.98 if q<.9 else .78,.055),'black',.012))
        P(box((-1.16,0,1.10),(.36,1.50,.34),'chrome',.02))
    for s in(-1,1): tails.append(box((-L-.005,s*.84,zt-.20),(.04,.13,.28),'red',.012))
else:
    P(box((-L-.003,0,zt-.15),(.025,.92,.15),'chrome' if NAME not in('police','hero') else 'black',.008))
    for s in(-1,1): tails.append(box((-L-.012,s*.68,zt-.15),(.04,.40,.135),'red',.012)); P(box((-L-.008,s*.68,zt-.15),(.03,.44,.17),'chrome',.01)); P(box((-L-.034,s*.55,zt-.15),(.012,.09,.085),'white',.004))
P(box((-L-.02,0,(zt-.15) if k!='truck' else .6),(.02,.31,.155),'plate') if k in('sedan','wagon') else box((-L-.02 if k!='coupe' else -L-.012,0,zt-.32),(.02,.31,.155),'plate'))
# front
if k in('sport','armored'):  # narrow lamps let into the nose
    zl=zf-(.085 if k=='sport' else .17)
    for s in(-1,1): heads.append(box((L+.004,s*(.60 if k=='sport' else .66),zl),(.05,.40 if k=='sport' else .34,.065 if k=='sport' else .075),'lamp',.012)); P(box((L-.008,s*(.60 if k=='sport' else .66),zl),(.05,.46 if k=='sport' else .40,.11),'black',.01))
    P(box((L+.0,0,zl-.01),(.04,.62 if k=='sport' else .84,.08 if k=='sport' else .15),'black',.01))
else: P(box((L-.0,0,zf-.20),(.035,W0*1.74,.21),'chrome' if NAME!='outlaw' else 'black',.012)); P(box((L+.012,0,zf-.20),(.03,1.02,.17),'grille'))
for s in(-1,1):
    for q in () if k in('sport','armored') else ((.62,.77) if k!='pickup' else (.68,)):
        rr=.068 if k!='pickup' else .09
        if HERO and s>0 and q>.7: P(lathe((L-.005,s*q,zf-.20),[(rr,-.02),(rr,.008),(rr*.6,.01)],'black','l',14))   # the dead one
        else: heads.append(lathe((L+.02,s*q,zf-.20),[(rr,-.02),(rr,.008),(rr*.6,.02)],'lamp','l',14))
        P(lathe((L+.005,s*q,zf-.20),[(rr+.014,-.02),(rr+.014,.018),(rr,.02)],'chrome','l',14))
    P(box((L-.25,s*(wid(L-.25)+.0),.62 if k!='sport' else .42),(.16,.012,.05),'amber'))
    if k!='truck': P(box((.55,s*(W0+.045),zb+.05),(.07,.15,.10),'chrome' if k not in('sport','armored') else 'paint',.02)); P(box((-.32,s*(wid(-.3)+.006),zb-.14),(.17,.025,.025),'chrome',.006))
    else: P(box((2.1,s*1.16,1.75),(.05,.14,.34),'chrome',.02)); P(box((2.1,s*1.08,1.6),(.03,.16,.02),'black'))
if k in('sedan','wagon','pickup'): P(box((-2.45,-.48,.31),(.5,.05,.05),'black',.01))
bars=[]
if NAME=='police':
    z=rmax+.02; P(box((-.42,0,z+.055),(.26,1.16,.04),'chrome',.01))
    for s in(-1,1):
        P(box((-.42,s*.42,z+.015),(.06,.05,.06),'black'))
        b=box((-.42,s*.385,z+.145),(.235,.36,.14),'white',.035,taper=.88); b.name='bar_r' if s<0 else 'bar_b'; bars.append(b)
    P(box((-.42,0,z+.125),(.2,.34,.11),'chrome',.02)); P(box((-.53,0,z+.125),(.02,.24,.075),'grille'))
    P(lathe((.80,.80,1.06),[(.02,-.07),(.075,-.03),(.085,.05),(.075,.06)],'chrome','l',12))
    for s in(-1,1): P(box((L+.16,s*.33,.60),(.06,.05,.46),'black',.01))
    for q in(.47,.73): P(box((L+.17,0,q),(.05,.92,.05),'black',.01))
    P(lathe((-1.9,-.55,.95),[(.006,0),(.004,.95)],'black','z',5))
if HERO: bars=hero.parts(now())
# ---- join & unwrap
def sel(objs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active=objs[0]
sel(parts); bpy.ops.object.join(); body=parts[0]; body.name='body'
def sharp(o): sel([o]); bpy.ops.object.shade_smooth_by_angle(angle=math.radians(32))
sharp(body)
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.quads_convert_to_tris(); bpy.ops.uv.smart_project(angle_limit=math.radians(50),island_margin=.003,scale_to_bounds=False); bpy.ops.object.mode_set(mode='OBJECT')
# ---- wheels (temporarily placed for occlusion)
def wheel():
    w=.105; 
    t=lathe((0,0,0),[(R*.60,-w),(R*.90,-w*1.02),(R,-w*.75),(R,w*.75),(R*.90,w*1.02),(R*.62,w),(R*.60,w*.72)],'black',seg=22,name='tyre')
    h=lathe((0,0,0),[(R*.61,w*.55),(R*.62,w*.98),(R*.54,w*.80),(R*.40,w*.95),(R*.20,w*1.16),(R*.10,w*1.2)],'chrome',seg=22,name='hub'); return t,h
tyre,hub=hero.wheel(now()) if HERO else wheel(); ghosts=[]
if HERO: rim=tyre; tyre=rim[0]
for a in(C['fa'],C['ra']):
    for s in(-1,1):
        g=tyre.copy(); S.collection.objects.link(g); g.location=(-s*.86,a,R); ghosts.append(g)
gr=mk('ground',[(-9,-9,0),(9,-9,0),(9,9,0),(-9,9,0)],[(0,1,2,3)],'black'); ghosts.append(gr)
for o in(rim if HERO else [tyre])+[hub]: o.hide_render=True
for o in tails+heads+bars: o.hide_render=False
# ---- bake geometry passes
RES=C['res']; S.render.engine='CYCLES'; S.cycles.use_denoising=False; S.render.bake.margin=0
def bake(kind,samples):
    im=bpy.data.images.new(kind,RES,RES,alpha=True,float_buffer=True); im.colorspace_settings.name='Non-Color'; im.generated_color=(0,0,0,0)
    for i,m in enumerate(mats):
        nt=m.node_tree; nt.nodes.clear(); o=nt.nodes.new('ShaderNodeOutputMaterial'); e=nt.nodes.new('ShaderNodeEmission'); nt.links.new(e.outputs[0],o.inputs[0])
        if kind=='ao': n=nt.nodes.new('ShaderNodeAmbientOcclusion'); n.inputs['Distance'].default_value=.9; n.samples=8; nt.links.new(n.outputs['AO'],e.inputs[0])
        elif kind=='id': e.inputs[0].default_value=(i/11,0,0,1)
        else: g=nt.nodes.new('ShaderNodeNewGeometry'); nt.links.new(g.outputs['Position' if kind=='pos' else 'Normal'],e.inputs[0])
        t=nt.nodes.new('ShaderNodeTexImage'); t.image=im; nt.nodes.active=t
    S.cycles.samples=samples; sel([body]); bpy.ops.object.bake(type='EMIT')
    a=np.empty(RES*RES*4,np.float32); im.pixels.foreach_get(a); return a.reshape(RES,RES,4)[::-1]
pos=bake('pos',1); nor=bake('nor',1); ids=bake('id',1); ao=bake('ao',6 if RES>1024 else 10)[...,0]
cover=pos[...,3]>.5
aoi=Image.fromarray((ao.clip(0,1)*255).astype('uint8')).filter(ImageFilter.MedianFilter(3)); ao=np.asarray(aoi.filter(ImageFilter.GaussianBlur(1)),np.float32)/255
l,w,z=pos[...,1],-pos[...,0],pos[...,2]; nl,nw,nz=nor[...,1],-nor[...,0],nor[...,2]; I=np.rint(ids[...,0]*11).astype(int)
# ---- paint
rng=np.random.default_rng(5)
def noise(scale,seed=0):  # smooth 3D value noise at surface positions
    r=np.random.default_rng(seed).random((32,32,32)); out=0
    p=[c*scale for c in(l,w,z)]; i=[np.floor(c).astype(int) for c in p]; f=[(c-np.floor(c)) for c in p]; f=[q*q*(3-2*q) for q in f]
    for a in(0,1):
        for b in(0,1):
            for c in(0,1): out=out+r[(i[0]+a)%32,(i[1]+b)%32,(i[2]+c)%32]*(f[0] if a else 1-f[0])*(f[1] if b else 1-f[1])*(f[2] if c else 1-f[2])
    return out
def ss(a,b,x): t=((x-a)/(b-a)).clip(0,1); return t*t*(3-2*t)
n1,n2=noise(2.2,1),noise(14,2); alb=np.zeros((RES,RES,3),np.float32); rough=np.full((RES,RES),.34,np.float32); metal=np.zeros((RES,RES),np.float32); mask=np.zeros((RES,RES),np.float32)
def put(m,c,r,me=0):
    alb[m]=c; rough[m]=r; metal[m]=me
pm=I==0; tintable=NAME not in('police','hero') and NAME not in SUSPECTS
base=np.array((.80,.80,.80) if tintable else C['color'],np.float32)
alb[:]=base; mask[pm]=1
side=(abs(nw)>.62)
white=(.74,.73,.69)
if NAME=='police':  # classic two-tone: white doors and roof
    m=pm&side&(l>-1.42)&(l<.86)&(z<zb+.005); put(m,white,.34); m=pm&(z>zb+.055); put(m,white,.34)
if HERO: hero.livery(now(),SKIN)
if NAME=='suspect':
    m=pm&(abs(w)>.20)&(abs(w)<.42)&(nz>.55)&~((z>zb+.03)&(l>.05)); put(m,(.045,.04,.035),.4)
    m=pm&side&(abs(z-(.60+.03*(l<-.5)))<.028)&(abs(l)<2.35); put(m,(.045,.04,.035),.4)
sd=pm&side&(z<zb+.005)
if NAME=='hatch':  # three colours of old paint, and rust coming through along the bottom
    m=sd&(nw>.6)&(l>-.62)&(l<.64); put(m,(.17,.16,.15),.62); m=pm&(nz>.6)&(l>.78)&(z<zb+.06); put(m,(.10,.16,.15),.45)
    bite=noise(5.5,7)*.6+noise(17,8)*.4; r1=pm&(bite>.47+.20*ss(.30,.95,z)-.10*(abs(abs(l)-1.2)<.5)); put(r1,(.155,.052,.016),.85); alb[r1]*=(.55+.9*noise(38,9))[r1][:,None]; mask[r1]=0
if NAME=='family': put(pm&(z>zb+.055),(.66,.60,.46),.5); put(sd&(abs(z-.50)<.055)&(abs(l)<2.6),(.66,.60,.46),.4)
if NAME=='outlaw':
    for a,c in((.0,(.60,.055,.012)),(.075,(.66,.20,.012)),(.15,(.70,.42,.05))): m=sd&(abs(z-(.66+a+.10*ss(-.6,-2.4,l)))<.032); put(m,c,.36)
if NAME=='sport':
    put(pm&(z<.34),(.016,.016,.017),.5); m=pm&(nz>.4)&(abs(w)<.34)&(abs(w)>.05)&(l>.9); put(m,(.016,.016,.017),.38)
if NAME=='armored':
    rough[pm]=.58; metal[pm]=.35; put(sd&(abs(z-.80)<.016)&(abs(l)<2.2),(.52,.020,.014),.4); m=pm&(nz>.5)&(abs(abs(w)-.66)<.022)&(l>1.0); put(m,(.52,.020,.014),.4)
if k=='wagon': m=pm&side&(z>.42)&(z<.80)&(abs(l)<2.45); alb[m]=(np.array((.33,.19,.09))*(.75+.5*noise(26,4)*np.sin(z*190+n1*9)[...]**2)[...,None])[m]; mask[m]=0; rough[m]=.6
# glass
rl=np.interp(l,rx,[p[1] for p in C['roof']]); hh=((rl-zb)/(rmax-zb)).clip(0,1)
wl=np.interp(l,np.linspace(-L,L,60),[wid(a) for a in np.linspace(-L,L,60)])*.90
hz=((z-zb)/(rmax-zb)).clip(0,1); wz=wl-(wl-C['wt'])*hz**.9
cabz=pm&(z>zb-.005)&(l>rx[0]-.01)&(l<rx[-1]+.01)
d=np.minimum(z-zb-.03,rl-.085-z); 
fr=np.interp(z,[zb,rmax-.06],[rx[-1]-.10,rx[-2]-.10]); bk=np.interp(z,[zb,rmax-.06],[rx[0]+{'coupe':.34,'sedan':.36,'sport':.95,'armored':.95,'hatch':.30}.get(k,.14),{'coupe':-.62,'sport':-.52,'armored':-.66}.get(k,rx[2]-.02)])
d=np.minimum(d,np.minimum(fr-l,l-bk))
for p in C['pillars']: d=np.minimum(d,abs(l-p)-.035)
if k in('sedan','wagon'): d=np.minimum(d,abs(l-.55-.0*z)-.008)
sg=cabz&(abs(nw)>.5)
slope=cabz&(abs(nw)<.5)&(nz<(.96 if k!='sport' else .982))
df=np.minimum(np.minimum(z-zb-.03,rmax-.055-z),wz-.075-abs(w))
if k in('sport','armored'): df=np.where(nl<0,-1,df)  # slats instead of a rear window
if k in('pickup','truck'): df=np.where((nl<0)&(k=='truck'),-1,df)
dd=np.where(sg,d,np.where(slope&(abs(l-(rx[0]+rx[-1])/2)>.3),df,-1))
g=dd>0; trim=(dd<=0)&(dd>-.02)&(sg|slope); put(trim,(.46,.46,.45),.25,.8); mask[trim]=0
gl=np.array((.018,.024,.028))*(1+1.6*ss(.2,1,hz))[...,None]; 
seat=(abs(abs(w)-.36)<.15)&slope&(z<zb+.27)&(nl<0); gl[seat]*=.35
alb[g]=gl[g]; rough[g]=.06; metal[g]=.0; mask[g]=0
# panel gaps, painted
def line(dist,t=.006): return 1-.82*(1-ss(t*.55,t*1.6,abs(dist)))
gap=np.ones((RES,RES),np.float32); below=side&(z<zb)&(z>C['sill']+.07)
doors={'sedan':[.86,-.30,-1.24],'wagon':[.86,-.30,-1.24],'coupe':[.72,-.62],'pickup':[.80,-.62],'truck':[2.0,.95],'hatch':[.66,-.62],'sport':[.80,-.56],'armored':[.84,-.66]}[k]
for q in doors: gap=np.where(below,gap*line(l-q),gap)
gap=np.where(below&(l<max(doors))&(l>min(doors)),gap*line(z-C['sill']-.10),gap)
up=(nz>.6)&(z<zb+.06)
if k!='truck': gap=np.where(up&(l>rx[-1]),gap*line(abs(w)-.72),gap); gap=np.where(up,gap*line(l-rx[-1]-.03),gap)
if k in('sedan','coupe'): gap=np.where(up&(l<rx[0]),gap*line(abs(w)-.68)*line(l-rx[0]+.05),gap); gap=np.where((nl<-.6)&(abs(w)<.68),gap*line(z-zt+.27),gap)
if k=='pickup': gap=np.where((nl<-.6)&(abs(w)<.76),gap*line(z-.60),gap); gap=np.where((nl<-.6)&(z>.6),gap*line(abs(w)-.76),gap)
alb*=np.where(pm&~g,gap,1)[...,None]
ch=pm&side&(abs(z-(zb-.20))<.011)&(abs(l)<L-.15)&(NAME=='family' or NAME not in SUSPECTS+('truck',)); put(ch,(.6,.6,.58),.22,.85); mask[ch]=0
# other materials
put(I==1,(.40,.40,.395),.24,.92); put(I==2,(.02,.02,.021),.72); put(I==4,(.8,.78,.7),.2); put(I==6,(.75,.75,.7),.3); put(I==9,(.3,.02,.015),.25); put(I==10,(.75,.28,.04),.3)
m=I==5; alb[m]=np.where((np.sin(z*260)>.25)[...,None],(.34,.34,.33),(.012,.012,.012))[m]; rough[m]=.35
m=I==8; alb[m]=(.66,.63,.55); rough[m]=.6
rib=(1-.13*(abs(((l*2.2)%1)-.5)<.05)); alb[m]*=rib[m][:,None]
mask[I!=0]=0
# text decals
F='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
def decal(txt,cond,u,v,cu,cv,wd,col,font=F,stretch=1):
    f=ImageFont.truetype(font,200); bb=f.getbbox(txt); im=Image.new('L',(bb[2]-bb[0]+8,bb[3]-bb[1]+8),0); ImageDraw.Draw(im).text((4-bb[0],4-bb[1]),txt,255,font=f); a=np.asarray(im,np.float32)/255; h,ww=a.shape; ht=wd*h/ww*stretch
    U=((u-cu)/wd+.5); Vv=(.5-(v-cv)/ht); ok=cond&(U>0)&(U<1)&(Vv>0)&(Vv<1); al=np.zeros_like(l); al[ok]=a[(Vv[ok]*(h-1)).astype(int),(U[ok]*(ww-1)).astype(int)]
    al*=.92; alb[:]=alb*(1-al[...,None])+np.array(col)*al[...,None]; mask[al>.3]=0
if NAME=='police':
    for s in(-1,1): decal('POLICE',pm&(nw*s>.6),-l*s,z,.28*s+ (0),.62,1.25,(.03,.035,.06),stretch=1.15)
    decal('POLICE',pm&(nz>.6)&(l<rx[0]),w*-1,l,0,-2.38,.78,white); decal('27',pm&(nz>.8)&(z>1.3),-w,l,0,-1.02,.42,(.03,.03,.04))
if HERO: hero.lettering(now(),SKIN); hero.history(now(),SKIN)
if k=='truck':
    for s in(-1,1): decal('PALMETTO',(I==8)&(nw*s>.6),-l*s,z,1.3*s,2.25,2.9,(.50,.13,.05),stretch=1.25); decal('COLD STORAGE',(I==8)&(nw*s>.6),-l*s,z,1.3*s,1.72,2.5,(.10,.22,.24))
    decal('PALMETTO',(I==8)&(nl<-.6),-w,z,0,2.3,1.7,(.50,.13,.05),stretch=1.3); m=(I==8)&(nl<-.6); alb[m]*=line(w,.012)[m][:,None]
m=I==7; alb[m]=(.62,.60,.50); decal({'police':'PD 1027','hero':'PD 0027','suspect':'RUN 074','hatch':'OLD 1DR','family':'MOM 068','outlaw':'BAD 4X4','sport':'2 FAST','armored':'NO 1'}.get(NAME,'417 KDR'),m,-w,z,0,pos[...,2][m].mean() if m.any() else 0,.27,(.06,.10,.22))
# wear: road dirt low down, sun-fade, occlusion
dirt=ss(.75,.18,z)*(.35+.9*n1)*.62; dirt=np.where(g,dirt*.3,dirt).clip(0,.72)*(.6 if NAME in('police','sport') else 1)
if HERO: dirt=hero.dirt(now())
alb=alb*(1-dirt[...,None])+np.array((.20,.165,.12))*dirt[...,None]; rough=(rough+dirt*.5+(n2-.5)*.05*pm).clip(.04,1)
alb*=(1+.10*(n1-.5))[...,None]; occ=(.22+.78*ao**.85); occ=np.where(g,.6+.4*occ,occ); alb*=occ[...,None]; metal*=(1-dirt)
def dil(a):  # bleed colours past island edges
    a=a.copy(); c=cover.copy()
    for _ in range(6):
        for ax,s in((0,1),(0,-1),(1,1),(1,-1)):
            r=np.roll(c,s,ax)&~c; a[r]=np.roll(a,s,ax)[r]; c=c|r
    return a
def srgb(x): x=x.clip(0,1); return np.where(x<.0031308,12.92*x,1.055*x**(1/2.4)-.055)
al=dil(srgb(alb)); orm=dil(np.stack([mask,rough,metal],-1))
def save(a,n): Image.fromarray((a.clip(0,1)*255+.5).astype('uint8')).save(f'{OUT}/{n}')
save(al,f'{NAME}_albedo.png'); save(orm,f'{NAME}_mrm.png')
# ---- export
for o in ghosts: bpy.data.objects.remove(o)
def join(objs,n):
    if not objs: return []
    sel(objs)
    if len(objs)>1: bpy.ops.object.join()
    objs[0].name=n; sharp(objs[0]); return [objs[0]]
skin=[hero.tally(now(),body,'tally_door',hero.TALLY[:2]),hero.tally(now(),body,'tally_boot',hero.TALLY[2:])] if HERO else []
if HERO: tyre=join(rim,'tyre')[0]; hero.colour_wheel(tyre)
out=[body]+join(tails,'tail')+join(heads,'head')+bars+skin
if HERO: hero.rake(out)
tyre.name='tyre'; hub.name='hub'
for o in(tyre,hub): o.hide_render=False; sharp(o); out.append(o)
pl=bpy.data.materials.new(NAME)
for o in out: o.data.name=o.name; o.data.materials.clear(); o.data.materials.append(pl)
sel(out); bpy.ops.export_scene.gltf(filepath=f'{OUT}/{NAME}.glb',export_format='GLB',use_selection=True,export_materials='PLACEHOLDER',export_yup=True,**(dict(export_vertex_color='ACTIVE') if HERO else {}))
print(NAME,'tris',sum(len(o.data.loop_triangles) or sum(len(p.vertices)-2 for p in o.data.polygons) for o in out))
