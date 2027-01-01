# Builds the original police helicopter with Blender's Python module and paints its textures.
# Same method and texture layout as cars.py, so the game draws it with the same car shader.
# usage: python helicopter.py <outdir>     (needs: pip install bpy numpy pillow)
import bpy,bmesh,math,sys
import numpy as np
from PIL import Image,ImageDraw,ImageFont,ImageFilter
OUT=sys.argv[1]; RES=1024
IDS=dict(paint=0,metal=1,black=2,lamp=3,blade=4)
bpy.ops.wm.read_factory_settings(use_empty=True); S=bpy.context.scene
mats=[]
for i in range(len(IDS)):
    m=bpy.data.materials.new(f'id{i}'); m.use_nodes=True; mats.append(m)
def mk(name,verts,faces,idn,bevel=0):
    """verts are (along, across, up); Blender forward is +Y."""
    me=bpy.data.meshes.new(name); me.from_pydata([(-w,l,z) for l,w,z in verts],[],faces)
    for m in mats: me.materials.append(m)
    bm=bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=1e-5); bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
    if bm.calc_volume(signed=True)<0: bmesh.ops.reverse_faces(bm,faces=bm.faces)
    if bevel: bmesh.ops.bevel(bm,geom=[e for e in bm.edges if e.is_manifold and e.calc_face_angle()>.6],offset=bevel,segments=2,affect='EDGES',profile=.5)
    for f in bm.faces: f.material_index=IDS[idn]; f.smooth=True
    bm.to_mesh(me); bm.free(); o=bpy.data.objects.new(name,me); S.collection.objects.link(o); return o
def box(c,s,idn,bevel=0,taper=1,sweep=0):
    l,w,z=c;a,b,h=s[0]/2,s[1]/2,s[2]/2;v=[]
    for zz,t,k in((-h,1,0),(h,taper,sweep)):
        for p,q in((-a,-b),(a,-b),(a,b),(-a,b)): v.append((l+p*t+k,w+q,z+zz))
    return mk('b',v,[(0,1,2,3),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],idn,bevel)
def skin(rings,idn,name='s'):
    v=[p for r in rings for p in r]; n=len(rings[0]); f=[(k*n+i,k*n+(i+1)%n,(k+1)*n+(i+1)%n,(k+1)*n+i) for k in range(len(rings)-1) for i in range(n)]
    return mk(name,v,f+[tuple(range(n)),tuple(range((len(rings)-1)*n,len(rings)*n))],idn)
def pipe(pts,r,idn,seg=8):  # round bar through points
    P=[np.array(p,float) for p in pts]; rings=[]
    for i,p in enumerate(P):
        d=P[min(i+1,len(P)-1)]-P[max(i-1,0)]; d/=np.linalg.norm(d); u=np.cross(d,(0,0,1) if abs(d[2])<.9 else (1,0,0)); u/=np.linalg.norm(u); v=np.cross(d,u); rr=r[i] if isinstance(r,(list,tuple)) else r
        rings.append([tuple(p+rr*(math.cos(2*math.pi*k/seg)*u+math.sin(2*math.pi*k/seg)*v)) for k in range(seg)])
    return skin(rings,idn)
# ---- cabin: an egg, blunt at the nose and pinched into the boom  (along, half width, floor, roof)
ST=[(2.02,.03,1.18,1.24),(1.97,.22,.99,1.43),(1.85,.38,.83,1.60),(1.62,.54,.68,1.78),(1.25,.67,.57,1.95),(.8,.74,.52,2.04),(.3,.765,.51,2.08),(-.2,.75,.53,2.09),(-.65,.68,.60,2.07),(-1.05,.54,.76,2.01),(-1.4,.37,1.00,1.92),(-1.65,.25,1.20,1.83)]
sl=[s[0] for s in ST][::-1]
at=lambda l,i: float(np.interp(l,sl,[s[i] for s in ST][::-1]))
def ring(l,n=28):
    w,lo,hi=at(l,1),at(l,2),at(l,3); c,h=(lo+hi)/2,(hi-lo)/2; out=[]
    for k in range(n):
        a=2*math.pi*k/n; x,y=math.cos(a),math.sin(a); e=.82; out.append((l,w*math.copysign(abs(x)**e,x),c+h*math.copysign(abs(y)**e,y)))
    return out
parts=[skin([ring(l) for l in sorted(set(sl+list(np.linspace(-1.6,1.8,20).round(3))))],'paint','body')]; P=parts.append
# engine housing, mast, exhaust
P(skin([[(l,w*math.cos(2*math.pi*k/14),z+h*math.sin(2*math.pi*k/14)) for k in range(14)] for l,w,z,h in((.62,.10,2.06,.05),(.40,.30,2.08,.20),(-.1,.36,2.08,.25),(-.8,.31,2.04,.22),(-1.35,.16,1.92,.14))],'paint'))
P(pipe([(-.05,0,2.2),(-.05,0,2.62)],[.10,.05],'metal',10)); P(pipe([(-1.0,0,1.98),(-1.50,0,2.16)],[.10,.085],'black',10)); P(box((.36,0,2.22),(.16,.34,.10),'black',.01))
# tail boom, fin, stabiliser, tail rotor gearbox
P(pipe([(-1.35,0,1.55),(-1.8,0,1.58),(-4.35,0,1.72)],[.27,.20,.105],'paint',14))
P(box((-4.28,0,2.13),(.62,.055,.86),'paint',.015,taper=.55,sweep=-.34)); P(box((-4.15,0,1.33),(.46,.05,.66),'paint',.012,taper=1.3,sweep=.16)); P(box((-4.62,0,2.57),(.36,1.42,.05),'paint',.015))
for s in(-1,1): P(box((-4.66,s*.71,2.57),(.40,.035,.30),'paint',.01))
P(pipe([(-4.33,.06,1.73),(-4.33,.24,1.73)],.06,'metal',8)); P(pipe([(-4.1,0,1.02),(-4.62,0,.96)],.016,'black',6))
# skids
for s in(-1,1):
    P(pipe([(1.62,s*.93,.20),(1.45,s*.93,.085),(1.2,s*.93,.045),(-1.15,s*.93,.045),(-1.3,s*.93,.06)],.045,'black',8))
    for l in(.78,-.62): P(pipe([(l,s*.42,.66),(l,s*.72,.44),(l,s*.93,.05)],.036,'black',8))
    P(pipe([(-.62,s*.80,.33),(.78,s*.80,.33)],.022,'metal',6))
# searchlight pod, loudspeaker, door handles, aerial
P(pipe([(1.05,.30,.55),(1.05,.30,.40)],.04,'black',8)); P(pipe([(.92,.30,.31),(1.16,.30,.28)],[.10,.145],'black',12)); lamp=pipe([(1.155,.30,.28),(1.18,.30,.277)],[.125,.11],'lamp',12)
P(pipe([(.15,-.34,.50),(.15,-.34,.34)],.03,'black',6)); P(pipe([(.06,-.34,.30),(.34,-.34,.28)],[.05,.13],'metal',10)); P(pipe([(-2.4,0,1.45),(-2.55,0,1.10)],.008,'black',5))
beacon=pipe([(-.75,0,2.24),(-.75,0,2.36)],[.06,.045],'lamp',10)
# ---- the sniper: legs hang out of the open right-hand door, and the upper body is built around its hip facing forward, so the game can aim it
def ball(c,r,idn,sz=1.0):
    return skin([[(c[0]+r*math.sin(a)*math.cos(2*math.pi*k/10),c[1]+r*math.sin(a)*math.sin(2*math.pi*k/10),c[2]-r*sz*math.cos(a)) for k in range(10)] for a in np.linspace(.12,math.pi-.12,7)],idn)
def bar3(a,b,r,idn='black',seg=8): return pipe([a,b],r,idn,seg)
legs=[]
for q in(-.13,.13):
    legs+=[pipe([(-.16+q*.7,-.55,.80),(-.16+q,-1.00,.80)],[.095,.075],'paint',8),pipe([(-.16+q,-1.00,.83),(-.16+q*1.1,-1.03,.42)],[.072,.055],'paint',8),box((-.16+q*1.1,-1.08,.37),(.11,.27,.10),'black',.02)]
cloth=[pipe([(-.03,0,-.05),(.02,0,.16),(.08,0,.40),(.10,0,.47)],[.15,.155,.19,.10],'paint',12),
  pipe([(.08,-.20,.40),(.24,-.25,.24),(.42,-.07,.36)],[.065,.055,.045],'paint',8),pipe([(.08,.20,.40),(.34,.20,.27),(.66,.02,.40)],[.065,.055,.045],'paint',8)]
skinp=[ball((.15,-.01,.61),.095,'paint',1.15),ball((.44,-.06,.38),.045,'paint'),ball((.68,.01,.41),.045,'paint'),bar3((.11,0,.44),(.13,0,.56),.05,'paint')]
black=[ball((.135,-.01,.655),.118,'black',.85),box((.235,-.01,.655),(.06,.17,.05),'black',.01),box((.02,0,.25),(.20,.40,.30),'black',.03),
  box((.20,-.05,.44),(.34,.045,.11),'black',.01),box((.48,-.05,.465),(.32,.05,.075),'black',.008),bar3((.60,-.05,.475),(1.36,-.05,.475),.016),bar3((1.32,-.05,.475),(1.44,-.05,.475),.026),
  bar3((.34,-.05,.545),(.66,-.05,.545),.026),box((.46,-.05,.38),(.05,.035,.12),'black',.005)]
# ---- rotors, each built around its own hub
def rotor(n,r,chord,name):
    ps=[pipe([(0,0,-.06),(0,0,.07)],chord*.55,'metal',10)]
    for k in range(n):
        a=2*math.pi*k/n; c,s=math.cos(a),math.sin(a); v=[]
        for d in(.05,r):
            for q,h in((-.5,.0),(.5,.012),(.5,.028),(-.5,.018)):
                e=q*chord; z=h-.05*(d/r)**2; v.append((c*d-s*e,s*d+c*e,z))
        ps.append(mk('bl',v,[(0,1,2,3),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],'blade'))
    sel(ps); bpy.ops.object.join(); ps[0].name=name; return ps[0]
def sel(objs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active=objs[0]
def one(ps,n): sel(ps); bpy.ops.object.join(); ps[0].name=n; return ps[0]
crew=[one(legs,'legs'),one(cloth,'gunner_cloth'),one(skinp,'gunner_skin'),one(black,'gunner_black')]
main=rotor(4,3.9,.20,'rotor'); tail=rotor(2,.62,.10,'tail_rotor')
sel(parts); bpy.ops.object.join(); body=parts[0]; body.name='body'
def sharp(o): sel([o]); bpy.ops.object.shade_smooth_by_angle(angle=math.radians(38))
sharp(body); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.quads_convert_to_tris(); bpy.ops.uv.smart_project(angle_limit=math.radians(55),island_margin=.003,scale_to_bounds=False); bpy.ops.object.mode_set(mode='OBJECT')
# ---- bake geometry passes
S.render.engine='CYCLES'; S.cycles.use_denoising=False; S.render.bake.margin=0
for o in[main,tail]+crew: o.hide_render=True
def bake(kind,samples):
    im=bpy.data.images.new(kind,RES,RES,alpha=True,float_buffer=True); im.colorspace_settings.name='Non-Color'; im.generated_color=(0,0,0,0)
    for i,m in enumerate(mats):
        nt=m.node_tree; nt.nodes.clear(); o=nt.nodes.new('ShaderNodeOutputMaterial'); e=nt.nodes.new('ShaderNodeEmission'); nt.links.new(e.outputs[0],o.inputs[0])
        if kind=='ao': n=nt.nodes.new('ShaderNodeAmbientOcclusion'); n.inputs['Distance'].default_value=.7; n.samples=8; nt.links.new(n.outputs['AO'],e.inputs[0])
        elif kind=='id': e.inputs[0].default_value=(i/10,0,0,1)
        else: g=nt.nodes.new('ShaderNodeNewGeometry'); nt.links.new(g.outputs['Position' if kind=='pos' else 'Normal'],e.inputs[0])
        t=nt.nodes.new('ShaderNodeTexImage'); t.image=im; nt.nodes.active=t
    S.cycles.samples=samples; sel([body]); bpy.ops.object.bake(type='EMIT'); a=np.empty(RES*RES*4,np.float32); im.pixels.foreach_get(a); return a.reshape(RES,RES,4)[::-1]
pos=bake('pos',1); nor=bake('nor',1); ids=bake('id',1); ao=bake('ao',10)[...,0]; cover=pos[...,3]>.5
ao=np.asarray(Image.fromarray((ao.clip(0,1)*255).astype('uint8')).filter(ImageFilter.MedianFilter(3)).filter(ImageFilter.GaussianBlur(1)),np.float32)/255
l,w,z=pos[...,1],-pos[...,0],pos[...,2]; nl,nw,nz=nor[...,1],-nor[...,0],nor[...,2]; I=np.rint(ids[...,0]*10).astype(int)
# ---- paint: the patrol car's black and white, a big bubble windscreen and doors
alb=np.zeros((RES,RES,3),np.float32); rough=np.full((RES,RES),.34,np.float32); metal=np.zeros((RES,RES),np.float32); mask=np.zeros((RES,RES),np.float32)
def put(m,c,r,me=0): alb[m]=c; rough[m]=r; metal[m]=me
ss=lambda a,b,x:(lambda t:t*t*(3-2*t))(((x-a)/(b-a)).clip(0,1))
BLACK,WHITE=(.011,.012,.015),(.74,.73,.69)
pm=I==0; mask[pm]=1; put(pm,WHITE,.34); cabin=pm&(l>-1.66)&(z<2.2)
put(cabin&(z<1.02+.16*ss(-.2,-1.6,l)),BLACK,.30); put(pm&(l<-1.45)&(z<1.56-.04*l*0),BLACK,.30); put(pm&(l<-3.95)&(z>1.9),BLACK,.30)
stripe=abs(z-(1.05+.16*ss(-.2,-1.6,l)))<.022; put(cabin&stripe,(.55,.36,.06),.34)
put(pm&(l<-3.2)&(l>-3.38),(.55,.36,.06),.34)
# glass: distance inside each pane's outline, positive = glass
front=np.minimum(np.minimum(l-1.02,z-.80-.28*ss(1.5,1.05,l)),1.96-z); front=np.minimum(front,np.maximum(abs(w)-.028,.0)-.0)
door=np.minimum(np.minimum(.94-l,l-.14),np.minimum(z-1.12,1.86-z-.10*ss(.4,.94,l))); rear=np.minimum(np.minimum(.06-l,l+.62),np.minimum(z-1.14,1.84-z-.22*ss(-.2,-.62,l)))
d=np.where(cabin,np.maximum(front,np.where(abs(nw)>.35,np.maximum(door,rear),-1)),-1)
roofpane=cabin&(nz>.5)&(l>.45)&(l<.98)&(abs(w)>.06)&(abs(w)<.46)&(z>1.8); g=(d>0)|roofpane
put((d<=0)&(d>-.022)&cabin,(.03,.03,.032),.5)
alb[g]=(np.array((.018,.026,.032))*(1+1.8*ss(1.0,1.95,z))[...,None])[g]; rough[g]=.06; metal[g]=0; mask[g]=0
hole=cabin&(nw<-.25)&(l>-.58)&(l<.13)&(z>.70)&(z<1.86); rim=cabin&(nw<-.25)&(l>-.62)&(l<.17)&(z>.66)&(z<1.90)&~hole   # the open door
put(rim,(.30,.30,.29),.5); put(hole,(.006,.006,.007),.95); mask[rim|hole]=0; g=g&~(rim|hole)
def line(x,t=.006): return 1-.8*(1-ss(t*.55,t*1.6,abs(x)))
seam=np.ones((RES,RES),np.float32); sd=cabin&(abs(nw)>.3)&(z>.62)
for q in(.98,.10,-.66): seam=np.where(sd,seam*line(l-q),seam)
seam=np.where(pm&(l<-1.7)&(l>-4),seam*line(l+1.9)*line(l+2.9),seam); alb*=np.where(pm&~g&~hole&~rim,seam,1)[...,None]
put(I==1,(.40,.40,.395),.28,.9); put(I==2,(.02,.02,.021),.65)
F='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
def decal(txt,cond,u,v,cu,cv,wd,col,stretch=1):
    f=ImageFont.truetype(F,200); bb=f.getbbox(txt); im=Image.new('L',(bb[2]-bb[0]+8,bb[3]-bb[1]+8),0); ImageDraw.Draw(im).text((4-bb[0],4-bb[1]),txt,255,font=f); a=np.asarray(im,np.float32)/255; h,ww=a.shape; ht=wd*h/ww*stretch
    U=((u-cu)/wd+.5); V=(.5-(v-cv)/ht); ok=cond&(U>0)&(U<1)&(V>0)&(V<1); al=np.zeros_like(l); al[ok]=a[(V[ok]*(h-1)).astype(int),(U[ok]*(ww-1)).astype(int)]*.94
    alb[:]=alb*(1-al[...,None])+np.array(col)*al[...,None]; mask[al>.3]=0
for s in(-1,1):
    at,wd=(.12,1.15) if s>0 else (.55,.66)   # on the right the whole word fits ahead of the open door
    decal('POLICE',cabin&(nw*s>.3),-l*s,z,-at*s,.845,wd,WHITE,1.1); decal('AIR 4',pm&(nw*s>.5)&(l<-4),-l*s,z,4.47*s,2.25,.34,WHITE,1.2)
decal('POLICE',cabin&(nz<-.3),w,l,0,.2,.9,WHITE)
rng=np.random.default_rng(3); soot=(ss(-1.2,-1.6,l)*ss(-3.0,-1.7,l)*(z>1.6)*pm*.5)*(~g); alb=alb*(1-soot[...,None])+np.array((.05,.045,.04))*soot[...,None]
dirt=ss(.95,.45,z)*.3*(~g); alb=alb*(1-dirt[...,None])+np.array((.20,.165,.12))*dirt[...,None]; rough=(rough+dirt*.4+soot*.4).clip(.04,1)
occ=.25+.75*ao**.85; alb*=np.where(g,.6+.4*occ,occ)[...,None]
def dil(a):
    a=a.copy(); c=cover.copy()
    for _ in range(6):
        for ax,s in((0,1),(0,-1),(1,1),(1,-1)): r=np.roll(c,s,ax)&~c; a[r]=np.roll(a,s,ax)[r]; c=c|r
    return a
def srgb(x): x=x.clip(0,1); return np.where(x<.0031308,12.92*x,1.055*x**(1/2.4)-.055)
def save(a,n): Image.fromarray((a.clip(0,1)*255+.5).astype('uint8')).save(f'{OUT}/{n}')
save(dil(srgb(alb)),'helicopter_albedo.png'); save(dil(np.stack([mask,rough,metal],-1)),'helicopter_mrm.png')
# ---- export
lamp.name='lamp'; beacon.name='beacon'; out=[body,lamp,beacon,main,tail]+crew; pl=bpy.data.materials.new('helicopter')
for o in out: o.hide_render=False; sharp(o) if o!=body else None; o.data.name=o.name; o.data.materials.clear(); o.data.materials.append(pl)
sel(out); bpy.ops.export_scene.gltf(filepath=f'{OUT}/helicopter.glb',export_format='GLB',use_selection=True,export_materials='PLACEHOLDER',export_yup=True)
print('helicopter tris',sum(sum(len(p.vertices)-2 for p in o.data.polygons) for o in out))
