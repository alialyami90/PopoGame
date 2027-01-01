# Sculpts the police officers from simple solids, thins them to a low-poly mesh and paints one texture each.
# usage: python officers.py <name|all> <outdir>   (pip install bpy numpy pillow scikit-image)
import math,subprocess,sys
NAMES=['mercer','vega','boone','okafor']
if sys.argv[1]=='all':
    for n in NAMES: subprocess.run([sys.executable,__file__,n,sys.argv[2]],check=True)
    sys.exit()
import bpy
import numpy as np
from PIL import Image,ImageFilter
from skimage.measure import marching_cubes
NAME,OUT=sys.argv[1],sys.argv[2]
# colours are linear light, like cars.py
BASE=dict(skin=(.50,.27,.17),hair=(.030,.017,.010),shirt=(.030,.042,.080),legs=(.022,.029,.054),tie=(.008,.009,.014),hat='cap',hatc=(.024,.032,.060),wide=1.0,tall=1.0,sleeve='long',stripe=None,tache=False,jacket=False,long_hair=False,chest=0.0,soft=False)
def V(**k): d=dict(BASE); d.update(k); return d
P=dict(
 mercer=V(tache=True),
 vega=V(skin=(.40,.20,.115),hair=(.014,.009,.007),shirt=(.30,.20,.095),legs=(.25,.165,.08),tie=(.020,.030,.070),hatc=(.25,.165,.08),wide=.90,tall=.955,long_hair=True,chest=.022,soft=True,stripe=(.020,.030,.070)),
 boone=V(skin=(.56,.31,.20),hair=(.25,.12,.045),shirt=(.34,.24,.125),legs=(.030,.060,.036),tie=(.030,.060,.036),hat='campaign',hatc=(.34,.235,.125),wide=1.13,tall=1.03,tache=True,stripe=(.40,.25,.05)),
 okafor=V(skin=(.115,.050,.028),hair=(.010,.008,.007),shirt=(.44,.225,.030),legs=(.055,.040,.030),hat='afro',wide=1.0,jacket=True,hatc=(.15,.055,.020)))[NAME]
# ---------------------------------------------------------------- solids: x = officer's left, y = facing, z = up
H=.0042; lo=np.array((-.46,-.24,-.01)); hi=np.array((.64,.34,1.96))
gx,gy,gz=[np.arange(lo[i],hi[i],H,dtype=np.float32) for i in range(3)]
class Box:  # evaluate each solid only near itself
    def __init__(s,a,b): s.a=np.array(a,float); s.b=np.array(b,float)
def field(solids,k,window):
    """smooth union of solids inside a window of the grid"""
    i=[slice(max(0,int((window[0][q]-lo[q])/H)),int((window[1][q]-lo[q])/H)+1) for q in range(3)]
    x,y,z=np.meshgrid(gx[i[0]],gy[i[1]],gz[i[2]],indexing='ij',sparse=True); d=None
    for s in solids:
        e=s(x,y,z)
        if d is None: d=e+0*x+0*y+0*z
        elif k<=0: d=np.minimum(d,e)
        else: h=np.clip(.5+.5*(d-e)/k,0,1); d=d*(1-h)+e*h-k*h*(1-h)
    return d,(x,y,z),np.array([gx[i[0]][0],gy[i[1]][0],gz[i[2]][0]])
def ell(c,r,rx=0.0):  # ellipsoid, tipped forward by rx radians
    cs,sn=math.cos(rx),math.sin(rx)
    def f(x,y,z):
        X=x-c[0]; Y=(y-c[1])*cs+(z-c[2])*-sn; Z=(y-c[1])*sn+(z-c[2])*cs
        q=np.sqrt((X/r[0])**2+(Y/r[1])**2+(Z/r[2])**2); g=np.sqrt((X/r[0]**2)**2+(Y/r[1]**2)**2+(Z/r[2]**2)**2)+1e-6; return q*(q-1)/g
    return f
def cap(a,b,ra,rb):
    a,b=np.array(a,float),np.array(b,float); ab=b-a; L=ab@ab
    def f(x,y,z):
        t=np.clip(((x-a[0])*ab[0]+(y-a[1])*ab[1]+(z-a[2])*ab[2])/L,0,1); return np.sqrt((x-a[0]-t*ab[0])**2+(y-a[1]-t*ab[1])**2+(z-a[2]-t*ab[2])**2)-(ra+(rb-ra)*t)
    return f
def rbox(c,h,r,rx=0.0):
    cs,sn=math.cos(rx),math.sin(rx)
    def f(x,y,z):
        Y0=(y-c[1]); Z0=(z-c[2]); q=[abs(x-c[0])-h[0]+r,abs(Y0*cs-Z0*sn)-h[1]+r,abs(Y0*sn+Z0*cs)-h[2]+r]
        return np.sqrt(sum(np.maximum(p,0)**2 for p in q))+np.minimum(np.maximum(np.maximum(q[0],q[1]),q[2]),0)-r
    return f
w=P['wide']; J=P['jacket']
SH=(.190*w,0,1.43)                          # shoulder
ARM={1:[SH,(.345*w,.020,1.205),(.455*w,.135,1.035)],  # officer's left hand rests on the car
    -1:[(-SH[0],0,1.43),(-.375*w,-.075,1.185),(-.205*w,.085,1.035)]}  # right hand on the belt
g=.012 if J else 0; t=-.014 if J else 0   # the jacket needs room over the jumper
torso=[ell((0,-.005,.955),(.168*w,.118*w,.105)),ell((0,0,1.08),(.163*w+t,.116*w+t,.16)),ell((0,.004,1.30),(.188*w+t,.122*w+t,.195)),cap((-.155*w,-.008,1.438),(.155*w,-.008,1.438),.062+t,.062+t),cap((0,-.004,1.44),(0,0,1.50),.082,.060)]
if P['chest']: torso+=[ell((q*.075*w,.085,1.315),(.066,.056,.060)) for q in(-1,1)]
if w>1.05: torso.append(ell((0,.035,1.10),(.150*w,.110*w,.13)))
slv=[]
for q in(-1,1): a,b,c=ARM[q]; slv+=[cap(a,b,.061*w+g,.050*w+g),cap(b,c,.050*w+g,.039*w+g*1.4)]
legs=[]
for q in(-1,1): legs+=[cap((q*.092*w,0,.93),(q*.118*w,.018,.50),.096*w,.069*w),cap((q*.118*w,.018,.50),(q*.140*w,-.008,.105),.069*w,.080 if NAME!='boone' else .07)]
legs.append(ell((0,-.008,.935),(.160*w,.116*w,.10)))
head=[ell((0,-.008,1.685),(.077,.098,.108)),ell((0,.030,1.612),(.056,.064,.056)),cap((0,-.012,1.44),(0,-.004,1.60),.056*w,.054*w),
    cap((0,.090,1.690),(0,.113,1.648),.010,.0165),ell((0,.083,1.706),(.050,.018,.012)),ell((0,.088,1.617),(.026,.013,.013))]+[ell((q*.079,-.010,1.655),(.011,.022,.032)) for q in(-1,1)]+[ell((q*.046,.062,1.645),(.022,.022,.020)) for q in(-1,1)]
if P['soft']: head[1]=ell((0,.028,1.613),(.050,.060,.052)); head[3]=cap((0,.090,1.690),(0,.108,1.652),.008,.0125); head[5]=ell((0,.088,1.617),(.022,.014,.012))
hands=[]
for q in(-1,1):
    b,c=np.array(ARM[q][1]),np.array(ARM[q][2]); u=(c-b)/np.linalg.norm(c-b); e=c+u*.045
    if q==1: hands+=[cap(c-u*.05,c+u*.02,.030,.029),ell(c+np.array((.022,.050,-.030)),(.040,.056,.019),.35)]+[cap(c+np.array((-.006+.019*i,.085,-.045)),c+np.array((-.010+.024*i,.138-.007*abs(i-1.3),-.066)),.0105,.009) for i in range(4)]+[cap(c+np.array((-.010,.040,-.030)),c+np.array((-.036,.080,-.046)),.011,.009)]
    else: hands+=[cap(c-u*.05,c+u*.02,.030,.029),ell(e,(.036,.040,.030)),cap(e,e+np.array((.050,.020,-.050)),.022,.013),cap(e+np.array((0,.010,.012)),e+np.array((.052,.030,.004)),.012,.010)]
shoes=[]
for q in(-1,1): shoes+=[ell((q*.150*w,.060,.045),(.048,.125,.044)),rbox((q*.147*w,.040,.014),(.046,.128,.014),.010),cap((q*.140*w,-.015,.05),(q*.140*w,-.010,.14),.046,.046)]
body=lambda x,y,z: field_raw(torso,x,y,z,.05)
def field_raw(s,x,y,z,k):
    d=s[0](x,y,z)
    for f in s[1:]: e=f(x,y,z); h=np.clip(.5+.5*(d-e)/k,0,1); d=d*(1-h)+e*h-k*h*(1-h)
    return d
hips=lambda x,y,z: field_raw(torso+legs[-1:],x,y,z,.05)
def shell(base,t,clip): return lambda x,y,z: np.maximum(base(x,y,z)-t,clip(x,y,z))
trim=[shell(hips,.014,lambda x,y,z: abs(z-1.005)-.024)]                                   # duty belt
trim+=[rbox((-.02+q*.0,.0,-9),(.01,.01,.01),.004) for q in()]
gear=[rbox((.178*w,.030,.955),(.026,.045,.075),.012),rbox((.172*w,-.025,.900),(.024,.036,.085),.012)] if not J else []   # holster
gear+=[rbox((-.172*w,-.045,.985),(.024,.032,.050),.008),rbox((.075*w,.112*w,1.003),(.026,.016,.026),.006),rbox((-.105*w,.100*w,1.003),(.024,.016,.026),.006)] if not J else []
buckle=[rbox((0,(.124 if w<1.05 else .150)*w if w<1.05 else .158,1.005),(.030,.012,.021),.006)]
collar=[shell(lambda x,y,z: field_raw(torso,x,y,z,.05),.010,lambda x,y,z: np.maximum(np.maximum(1.492-z-.9*np.maximum(y-.03,0)*(abs(x)<.075),z-1.528),np.maximum(.004+.25*(1.50-z)-abs(x)-.03*(y<0),abs(x)-.088)))]
tie=[rbox((0,.066,1.476),(.018,.018,.018),.008,-.3)]
tie.append(lambda x,y,z: np.maximum(np.maximum(field_raw(torso,x,y,z,.05)-.009,abs(x)-(.014+.030*np.clip((1.48-z)/.36,0,1))),np.maximum(np.maximum(z-1.475,1.10-z+abs(x)*.8),-y)))
glass=[ell((q*.0355,.0865,1.684),(.0325,.014,.0265),.12) for q in(-1,1)]
rims=[ell((q*.0355,.0835,1.684),(.0365,.0135,.0305),.12) for q in(-1,1)]+[cap((-.012,.098,1.697),(.012,.098,1.697),.0045,.0045)]+[cap((q*.066,.070,1.697),(q*.082,-.010,1.690),.0045,.0045) for q in(-1,1)]
skull=lambda o,zmin: (lambda x,y,z: np.maximum(ell((0,-.014,1.690),(.080+o,.101+o,.112+o))(x,y,z),np.maximum(zmin+.9*np.maximum(y+.012,0)*(y>-.012)-z,(y-.062)*(z<1.735)+(-1)*(z>=1.735))))
hair=[skull(.007,1.632)]+[rbox((q*.080,.022,1.660),(.007,.010,.030),.005) for q in(-1,1)]
if P['long_hair']: hair=[skull(.011,1.60),ell((0,-.085,1.585),(.085,.055,.120))]+[cap((q*.078,-.010,1.690),(q*.086,-.006,1.500),.019,.022) for q in(-1,1)]+[ell((-.045,.066,1.738),(.046,.030,.022)),ell((.050,.062,1.738),(.040,.030,.022))]
if P['hat']=='afro':
    hair=[lambda x,y,z: np.maximum(ell((0,-.030,1.745),(.142,.132,.132))(x,y,z),-ell((0,.085,1.640),(.074,.100,.096))(x,y,z))]+[rbox((q*.078,.030,1.640),(.008,.014,.040),.006) for q in(-1,1)]
if P['tache']: hair+=[cap((0,.108,1.632),(q*.028,.098,1.624),.0105,.0085) for q in(-1,1)]+[cap((q*.028,.098,1.624),(q*.036,.088,1.606),.0085,.006) for q in(-1,1)]
hat=[];band=[];peak=[]
if P['hat']=='cap':
    hat=[ell((0,-.008,1.812),(.137,.145,.032),-.16),ell((0,.050,1.818),(.090,.080,.036),-.20)]; band=[lambda x,y,z: np.maximum(np.sqrt((x/.0885)**2+((y+.008)/.109)**2)*.095-.095,abs(z-1.768-.10*y)-.030)]
    peak=[lambda x,y,z: np.maximum(ell((0,.055,1.752),(.090,.108,.060),0)(x,y,z),np.maximum(abs(z-(1.752-.42*(y-.085)-1.6*x*x))-.0048,.072-y-.9*x*x*6))]
if P['hat']=='campaign':
    hat=[lambda x,y,z: np.maximum(np.sqrt((x/.178)**2+((y-.004)/.198)**2)*.188-.188,abs(z-1.752-1.1*x*x+.55*(y-.004)**2)-.0055),
      lambda x,y,z: np.maximum(ell((0,-.006,1.770),(.098,.118,.118))(x,y,z),1.752-z)+.018*np.exp(-((z-1.865)/.03)**2)*np.exp(-(x/.045)**2)*1.0]
    band=[lambda x,y,z: np.maximum(ell((0,-.006,1.770),(.102,.122,.122))(x,y,z),abs(z-1.772)-.014)]
lapel=[]; coat=[]
if J:  # open leather jacket over a roll-neck
    cb=lambda x,y,z: field_raw([ell((0,-.005,.975),(.178*w,.130*w,.10)),ell((0,0,1.07),(.164,.124,.13)),ell((0,.000,1.30),(.202,.136,.195)),cap((-.155,-.008,1.438),(.155,-.008,1.438),.076,.076),cap((0,-.012,1.44),(0,-.008,1.49),.090,.072)],x,y,z,.05)
    cut=lambda x,y,z: np.where(y>0,(.030+.055*np.clip((z-1.12)/.3,0,1)+.03*np.clip((1.05-z)/.1,0,1))-abs(x),-1.0)
    coat=[lambda x,y,z: np.maximum(np.maximum(np.maximum(cb(x,y,z),-(cb(x,y,z)+.016)),cut(x,y,z)),np.maximum(.905-z,z-1.51))]
    lapel=[lambda x,y,z: np.maximum(np.maximum(np.maximum(cb(x,y,z)-.009,-(cb(x,y,z)+.012)),np.where(y>-.02,cut(x,y,z),1.44-z)),np.maximum(np.where(y>-.02,abs(x)-(.062+.075*np.clip((z-1.20)/.25,0,1)),-1.0),np.maximum(1.19-z,z-1.522)))]
    collar=[cap((0,-.006,1.46),(0,.000,1.545),.071,.064)]; tie=[]
# group: solids, smoothing, triangles, material id, window
W=lambda a,b: (np.array(a),np.array(b)); HW=W((-.21,-.24,1.42),(.21,.24,1.95)); FULL=W((-.46,-.24,-.01),(.64,.34,1.58))
groups=[('head',head,.016,900,0,HW),('hands',hands,.008,620,0,W((-.34,-.05,.90),(.64,.34,1.14))),
 ('shirt',[lambda x,y,z: np.maximum(field_raw(torso,x,y,z,.05),1.0-z)],0,620,1,FULL),('sleeves',slv,.02,460,10 if J else 1,FULL),('legs',legs,.03,560,2,W((-.30,-.20,.05),(.30,.20,1.08))),('shoes',shoes,.008,260,3,W((-.26,-.12,-.01),(.26,.24,.20))),
 ('belt',trim,0,260,4,W((-.30,-.22,.96),(.30,.24,1.05))),('buckle',buckle,0,60,5,W((-.06,.05,.96),(.06,.24,1.05))),('collar',collar,0,260,1,W((-.16,-.16,1.43),(.16,.16,1.56))),
 ('rims',rims,0,300,5,HW),('glass',glass,0,160,6,HW),('hair',hair,0 if P['hat']=='afro' else .006,520,7,HW)]
if tie: groups.append(('tie',tie,0,160,8,W((-.08,.02,1.05),(.08,.24,1.52))))
if gear: groups.append(('gear',gear,.004,420,4,W((-.28,-.14,.78),(.28,.24,1.06))))
if hat: groups+=[('hat',hat,.006 if P['hat']=='cap' else .01,420,9,HW),('band',band,0,200,8 if P['hat']=='cap' else 4,HW)]
if peak: groups.append(('peak',peak,0,160,4,HW))
if J: groups+=[('coat',coat,0,760,10,FULL),('lapel',lapel,0,360,10,FULL)]
bpy.ops.wm.read_factory_settings(use_empty=True); S=bpy.context.scene; mats=[]
for i in range(11): m=bpy.data.materials.new(f'id{i}'); m.use_nodes=True; mats.append(m)
def sel(o):
    bpy.ops.object.select_all(action='DESELECT')
    for q in o: q.select_set(True)
    bpy.context.view_layer.objects.active=o[0]
parts=[]
for n,s,k,tris,idn,win in groups:
    d,_,org=field(s,k,win); d=np.pad(d,1,constant_values=.05); v,f,_,_=marching_cubes(d.astype(np.float32),0.0,spacing=(H,)*3); v=v+org-H
    me=bpy.data.meshes.new(n); me.from_pydata([(-a,b,c) for a,b,c in v.tolist()],[],f.tolist())
    for m in mats: me.materials.append(m)
    me.polygons.foreach_set('material_index',[idn]*len(me.polygons)); me.polygons.foreach_set('use_smooth',[True]*len(me.polygons)); o=bpy.data.objects.new(n,me); S.collection.objects.link(o); sel([o])
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.remove_doubles(threshold=.0004); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode='OBJECT')
    m=o.modifiers.new('d','DECIMATE'); m.ratio=min(1,tris/max(1,len(me.polygons))); bpy.ops.object.modifier_apply(modifier='d'); parts.append(o)
sel(parts); bpy.ops.object.join(); O=parts[0]; O.name='officer'; O.scale=(P['tall'],)*3; bpy.ops.object.transform_apply(scale=True)
bpy.ops.object.shade_smooth_by_angle(angle=math.radians(50))
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(60),island_margin=.003); bpy.ops.object.mode_set(mode='OBJECT')
# ---------------------------------------------------------------- bake where each texel sits, then paint by position
RES=1024; S.render.engine='CYCLES'; S.cycles.use_denoising=False; S.render.bake.margin=0
def bake(kind,samples):
    im=bpy.data.images.new(kind,RES,RES,alpha=True,float_buffer=True); im.colorspace_settings.name='Non-Color'; im.generated_color=(0,0,0,0)
    for i,m in enumerate(mats):
        nt=m.node_tree; nt.nodes.clear(); o=nt.nodes.new('ShaderNodeOutputMaterial'); e=nt.nodes.new('ShaderNodeEmission'); nt.links.new(e.outputs[0],o.inputs[0])
        if kind=='ao': n=nt.nodes.new('ShaderNodeAmbientOcclusion'); n.inputs['Distance'].default_value=.22; n.samples=8; nt.links.new(n.outputs['AO'],e.inputs[0])
        elif kind=='id': e.inputs[0].default_value=(i/10,0,0,1)
        else: q=nt.nodes.new('ShaderNodeNewGeometry'); nt.links.new(q.outputs['Position' if kind=='pos' else 'Normal'],e.inputs[0])
        t=nt.nodes.new('ShaderNodeTexImage'); t.image=im; nt.nodes.active=t
    S.cycles.samples=samples; sel([O]); bpy.ops.object.bake(type='EMIT'); a=np.empty(RES*RES*4,np.float32); im.pixels.foreach_get(a); return a.reshape(RES,RES,4)[::-1]
pos=bake('pos',1); nor=bake('nor',1); I=np.rint(bake('id',1)[...,0]*10).astype(int); ao=bake('ao',12)[...,0]; cover=pos[...,3]>.5
blur=lambda a: np.asarray(Image.fromarray((a.clip(0,1)*255).astype('uint8')).filter(ImageFilter.GaussianBlur(1.6)),np.float32)/255
ao=blur(np.where(cover,ao,0))/np.maximum(blur(cover.astype(np.float32)),.05)   # smooth it without pulling black in from outside the islands
x,y,z=-pos[...,0]/P['tall'],pos[...,1]/P['tall'],pos[...,2]/P['tall']; nx,ny,nz=-nor[...,0],nor[...,1],nor[...,2]
def noise(sc,seed):
    r=np.random.default_rng(seed).random((32,32,32)); out=0; p=[c*sc for c in(x,y,z)]; i=[np.floor(c).astype(int) for c in p]; f=[c-np.floor(c) for c in p]; f=[q*q*(3-2*q) for q in f]
    for a in(0,1):
        for b in(0,1):
            for c in(0,1): out=out+r[(i[0]+a)%32,(i[1]+b)%32,(i[2]+c)%32]*(f[0] if a else 1-f[0])*(f[1] if b else 1-f[1])*(f[2] if c else 1-f[2])
    return out
def ss(a,b,v): t=((v-a)/(b-a)).clip(0,1); return t*t*(3-2*t)
n1,n2,n3=noise(9,1),noise(38,2),noise(130,3); alb=np.zeros((RES,RES,3),np.float32); rough=np.full((RES,RES),.85,np.float32); metal=np.zeros((RES,RES),np.float32)
def put(m,c,r=.85,me=0): alb[m]=c; rough[m]=r; metal[m]=me
def blend(a,c): alb[:]=alb*(1-a[...,None])+np.array(c,np.float32)*a[...,None]
GOLD=(.62,.38,.08); sk=np.array(P['skin'])
put(I==0,sk,.6); put(I==1,P['shirt']); put(I==2,P['legs']); put(I==3,(.012,.011,.011),.28); put(I==4,(.016,.014,.013),.42); put(I==5,GOLD,.3,.75); put(I==6,(.010,.012,.014),.08); put(I==7,P['hair'],.75); put(I==8,P['tie'] if P['hat']!='campaign' else P['tie'],.7); put(I==9,P['hatc'],.85); put(I==10,P['hatc'],.45)
hd=(I==0)&(z>1.45); face=hd&(y>.02)
blend(hd*(.18 if P['soft'] else .35)*np.exp(-((abs(x)-.045)/.022)**2-((z-1.642)/.022)**2)*(y>0),sk*np.array((1.15,.72,.66)))      # cheeks
blend(face*.75*np.exp(-(x/.024)**4-((z-1.6145)/.0062)**2),sk*np.array((.95,.22,.22) if P['soft'] else (.72,.40,.40))); blend(face*.8*np.exp(-(x/.023)**4-((z-1.6160)/.0016)**2),sk*.22)   # mouth
blend(face*.5*np.exp(-((z-1.718)/.006)**2-((abs(x)-.034)/.024)**4)*(y>.05),P['hair'])                     # brows
if P['tache']: blend((I==0)*.22*ss(1.63,1.60,z)*(z>1.55)*(y>-.02),P['hair'])                             # stubble
alb[I==0]*=(.93+.14*n2[I==0])[:,None]
front=(I==1)&(ny>.25)&(z<1.50)
if not J:
    def rect(cx,cz,hw,hh): return (abs(x-cx)<hw)&(abs(z-cz)<hh)
    dk=lambda m,f: alb.__setitem__(m,alb[m]*f)
    for q in(-1,1): px=q*.090*w; dk(front&rect(px,1.315,.040,.050)&~rect(px,1.315,.037,.047),.55); dk(front&rect(px,1.352,.040,.016)&~rect(px,1.354,.037,.0135),.45); put(front&(np.hypot(x-px,z-1.343)<.0055),GOLD,.35,.7)
    # shield badge and name bar
    u,v=(x-.088*w)/.027,(z-1.398)/.034; bd=front&(abs(u)<np.where(v>0,1-.25*np.maximum(v-.55,0),np.sqrt(np.clip(1-(v*.95)**2,0,1))))&(abs(v)<1); put(bd,GOLD,.28,.8); dk(bd&(np.hypot(u,v*1.1)<.45)&(np.hypot(u,v*1.1)>.30),.35)
    put(front&rect(-.090*w,1.385,.034,.0085),GOLD,.3,.8); dk(front&rect(-.090*w,1.385,.026,.0022),.3)
    for s in(-1,1):   # shoulder patches
        a=np.array(ARM[s][0]); m=(I==1)&(s*nx>.35)&(s*x>.19*w)&(np.hypot(y-.0,(z-1.365)*.9)<.040); put(m,GOLD if P['shirt'][0]>.1 else (.40,.39,.36),.8); m2=m&(np.hypot(y,(z-1.365)*.9)<.033); put(m2,P['tie'] if P['shirt'][0]>.1 else (.030,.050,.130)); put(m2&(np.hypot(y,(z-1.365)*.9)<.013),GOLD)
else:
    alb[(I==1)]*=(.90+.16*(np.sin(x*900)>0))[I==1][:,None]; m=I==10; alb[m]*=(.72+.55*n1+.25*(n2-.5))[m][:,None]; rough[m]=(.36+.25*n2)[m]
    b=(I==4)&0
if P['stripe']: m=(I==2)&(abs(nx)>.80)&(abs(y-.0)<.016)&(z<.97); put(m,P['stripe'])
lg=I==2; alb[lg]*=(1-.25*np.exp(-((abs(abs(x)-.120*w))/.004)**2)*(ny>.6))[lg][:,None]                    # pressed crease
cl=(I==1)|(I==2); alb[cl]*=(.82+.34*n1+.10*(n3-.5))[cl][:,None]
if P['hat']=='cap': put(((I==9)|(I==8))&(z>1.7)&(ny>.1)&(np.hypot(x,z-1.796)<.019),GOLD,.3,.8)
if P['hat']=='campaign': put((I==9)&(ny>.1)&(np.hypot(x,z-1.815)<.020),GOLD,.3,.8)
if P['hat']=='afro' or P['long_hair']: m=I==7; alb[m]*=(.45+1.5*n3*n2+.3*n3)[m][:,None]
else: m=I==7; alb[m]*=(.7+.6*n3)[m][:,None]
m=I==6; alb[m]=(np.array((.012,.016,.020))+np.array((.16,.085,.030))*ss(1.690,1.668,z)[...,None])[m]     # amber lower half of the lenses
m=I==3; alb[m]*=(1+.9*ss(.06,.0,z))[m][:,None]
occ=.20+.80*ao.clip(0,1)**.9; alb*=np.where(I==6,1,occ)[...,None]; alb*=(.80+.20*ss(0,.5,z))[...,None]
def dil(a):
    a=a.copy(); c=cover.copy()
    for _ in range(6):
        for ax,s in((0,1),(0,-1),(1,1),(1,-1)): r=np.roll(c,s,ax)&~c; a[r]=np.roll(a,s,ax)[r]; c=c|r
    return a
def srgb(v): v=v.clip(0,1); return np.where(v<.0031308,12.92*v,1.055*v**(1/2.4)-.055)
def save(a,n): Image.fromarray((a.clip(0,1)*255+.5).astype('uint8')).save(f'{OUT}/{n}')
save(dil(srgb(alb)),f'{NAME}_albedo.png'); save(dil(np.stack([np.zeros_like(rough),rough,metal],-1)),f'{NAME}_mrm.png')
O.data.materials.clear(); O.data.materials.append(bpy.data.materials.new(NAME)); O.data.name='officer'
sel([O]); bpy.ops.export_scene.gltf(filepath=f'{OUT}/{NAME}.glb',export_format='GLB',use_selection=True,export_materials='PLACEHOLDER',export_yup=True)
print(NAME,'tris',sum(len(p.vertices)-2 for p in O.data.polygons))
