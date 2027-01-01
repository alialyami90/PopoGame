# The player's own car, Unit 27: the police car from cars.py after twenty hard years. cars.py calls in here when it
# is run as `python cars.py hero ../models`. Everybody else's police car stays the clean one from `cars.py police`.
#
# What happened to it, so that new marks fit the old ones:
#   left front    hit hard once. The wing came off another car and never got past grey primer, and the outer headlight is dead.
#   left rear     a door from a scrapyard, its half of the lettering painted on by hand.
#   right side    a long scrape along a barrier, with orange paint left behind by somebody's getaway car.
#   right rear    the corner it pushes people off the road with. Another borrowed panel in primer, already holed and plated over.
#   back          shot at: three holes in the boot, one in the rear window. Tail lamp and light bar held by tape.
#   roof          the number 27 painted over an older number.
# The marks on the front doors and the boot are the player's own arrests. car.gd draws those.
# Skins are only paint: the dents, holes, tape and odd panels show through every one of them.
import math
import numpy as np
from mathutils import Matrix,Vector
WHITE=(.70,.68,.62); GREY=(.155,.158,.160); OXIDE=(.17,.046,.026); BLACK=(.011,.012,.015)
# door, wing: colour of the two panels that came from other cars. text: what each half of the lettering says
LIVERY=dict(
 standard=dict(body=BLACK,doors=WHITE,roof=WHITE,stripes=[],door=OXIDE,wing=GREY,text=('POLICE','POL','ICE'),ink=(.03,.035,.06),hand=(.62,.60,.54),boot=WHITE,number=(.03,.03,.04)),
 sheriff=dict(body=(.018,.070,.040),doors=(.66,.59,.42),roof=(.66,.59,.42),stripes=[(.56,.016,(.62,.36,.05))],door=(.16,.105,.045),wing=GREY,text=('SHERIFF','SHER','IFF'),ink=(.03,.09,.05),hand=(.66,.59,.42),boot=(.66,.59,.42),number=(.03,.09,.05)),
 trooper=dict(body=(.016,.036,.085),doors=None,roof=WHITE,stripes=[(.665,.052,(.74,.42,.04)),(.590,.010,WHITE)],door=WHITE,wing=GREY,text=('STATE TROOPER','STATE','TROOPER'),ink=WHITE,hand=(.016,.036,.085),boot=(.74,.42,.04),number=(.016,.036,.085)),
 unmarked=dict(body=(.150,.060,.022),doors=None,roof=(.030,.022,.018),stripes=[],door=(.085,.040,.020),wing=OXIDE,text=None,ghost='POLICE',ink=None,hand=None,boot=None,number=None),
 bicentennial=dict(body=(.68,.66,.60),doors=None,roof=(.68,.66,.60),stripes=[(.700,.034,(.42,.030,.025)),(.615,.034,(.020,.060,.230))],door=(.020,.060,.190),wing=GREY,text=('POLICE','POL','ICE'),ink=(.020,.060,.230),hand=(.68,.66,.60),boot=(.42,.030,.025),number=(.020,.060,.230)))
TRANSFER=(.42,.13,.03)   # the suspect's orange
TALLY=[((.60,0,.475),(.46,.26),1),((.60,0,.475),(.46,.26),-1),((-2.19,-.33,0),(.62,.36),0)]   # centre, size, side (0 = lies on the boot)

def finer(points,steps=(1,1,1,2,4,1,2,1,1,4,6)):  # adds points to the cross-section, so the panels can bend when dented
    out=[points[0]]
    for a,b,n in zip(points,points[1:],steps): out+=[(a[0]+(b[0]-a[0])*i/n,a[1]+(b[1]-a[1])*i/n) for i in range(1,n+1)]
    return out
def turn(o,at,axis,deg):  # at = (along, across, up)
    p=Vector((-at[1],at[0],at[2])); o.data.transform(Matrix.Translation(p)@Matrix.Rotation(math.radians(deg),4,axis)@Matrix.Translation(-p)); return o

DENTS=[  # along, across, up, reach along, across and up, push (along, across, up)
 (2.34,.97,.70,.20,.5,.13,(0,-.050,0)),(2.72,.80,.72,.16,.20,.16,(-.05,0,0)),(1.95,.80,.93,.28,.16,.3,(0,0,-.022)),
 (-.25,-.98,.47,.75,.4,.055,(0,.030,0)),(-.78,-.98,.60,.20,.4,.12,(0,.035,0)),
 (-2.25,-.97,.66,.26,.4,.15,(0,.055,0)),(-2.70,-.74,.88,.16,.22,.10,(.05,.02,-.02)),
 (-2.72,.30,.90,.12,.26,.10,(.045,0,-.022)),(-2.45,.10,.97,.24,.30,.2,(0,0,-.018)),
 (1.75,-.30,.97,.30,.26,.2,(0,0,-.016)),(-.70,.98,.50,.17,.4,.10,(0,-.028,0))]
def dent(o,share=1):
    for v in o.data.vertices:
        l,w,z=v.co.y,-v.co.x,v.co.z
        for a,b,c,ra,rb,rc,p in DENTS:
            k=math.exp(-((l-a)/ra)**2-((w-b)/rb)**2-((z-c)/rc)**2)*share
            if k>.01: v.co+=Vector((-p[1]*k,p[0]*k,p[2]*k))

def parts(c):
    """Everything bolted on. Returns the two lamps of the light bar."""
    P,box,lathe,L,W0,zb=c.P,c.box,c.lathe,c.L,c.W0,c.zb; z=c.rmax+.02; bars=[]; tilt=lambda o: turn(o,(-.42,0,z),'X',0) and turn(turn(o,(-.42,0,z),'Z',2.2),(-.42,0,z),'Y',-1.1)
    P(tilt(box((-.42,0,z+.055),(.26,1.16,.04),'chrome',.01)))
    for s in(-1,1):
        P(box((-.42,s*.42,z+.01),(.06,.05,.07),'black')); b=tilt(box((-.42,s*.385,z+.145),(.235,.36,.14),'white',.035,taper=.88)); b.name='bar_r' if s<0 else 'bar_b'; bars.append(b)
    P(tilt(box((-.42,0,z+.125),(.2,.34,.11),'chrome',.02))); P(tilt(box((-.53,0,z+.125),(.02,.24,.075),'grille')))
    P(tilt(box((-.42,-.45,z+.145),(.246,.055,.150),'tape',.03,taper=.89)))                          # tape round the red dome
    for s in(-1,1): P(lathe((.80,s*.80,1.06),[(.02,-.07),(.075,-.03),(.085,.05),(.075,.06)],'chrome','l',12))   # two spotlights
    # ram bar: thicker than the one on a new car, one post bent back
    for s in(-1,1): o=box((L+.155,s*.36,.60),(.07,.07,.50),'black',.014); P(turn(o,(L+.155,s*.36,.42),'X',0 if s<0 else 4)); 
    for q,w in((.45,1.24),(.62,.80),(.80,1.24)): P(turn(box((L+.155,0,q),(.055,w,.060),'black',.016),(L+.155,0,q),'Y',0 if q<.7 else 1.6))
    for s in(-1,1): P(box((L+.155,s*.62,.625),(.055,.055,.41),'black',.014))
    # bonnet scoop, off a faster car
    P(box((1.55,0,c.top(1.55)+.065),(.86,.56,.11),'black',.03,taper=.84)); P(box((1.965,0,c.top(1.9)+.070),(.03,.40,.055),'grille'))
    for s in(-1,1): P(lathe((2.45,s*.50,c.top(2.45)+.045),[(.030,-.02),(.030,.004),(.012,.006),(.012,.03)],'chrome','z',8))          # bonnet pins
    # two exhausts, one hanging
    for s in(-1,1): o=lathe((-L-.05,s*.56,.275),[(.046,-.10),(.046,.16),(.036,.16),(.036,-.06)],'chrome','l',12); turn(o,(-L+.1,s*.56,.275),'X',0 if s>0 else 4); P(o)
    # aerials: one straight, one bent over
    P(lathe((-1.9,-.55,.95),[(.007,0),(.004,.95)],'black','z',5)); P(lathe((-2.05,.60,.94),[(.008,0),(.006,.42)],'black','z',5)); P(turn(lathe((-2.05,.60,1.36),[(.006,0),(.004,.40)],'black','z',5),(-2.05,.60,1.36),'X',48))
    zt=c.top(-L)-.15
    for a in(33,-31): P(turn(box((-L-.036,.70,zt),(.010,.44,.040),'tape'),(-L-.036,.70,zt),'Y',a))      # taped tail lamp
    P(turn(box((-L-.036,-.80,zt+.02),(.010,.05,.16),'tape'),(-L-.036,-.80,zt),'Y',8))
    return bars

def wheel(c):
    """Bare steel wheels: the rim stays on, the small cap is the part that can fly off."""
    R=c.R; w=.105; t=[c.lathe((0,0,0),[(R*.66,-w),(R*.90,-w*1.02),(R,-w*.75),(R,w*.75),(R*.90,w*1.02),(R*.67,w),(R*.66,w*.72)],'black',seg=22,name='tyre')]
    t.append(c.lathe((0,0,0),[(R*.68,w*.60),(R*.68,w*1.0),(R*.62,w*.96),(R*.58,w*.42),(R*.44,w*.62),(R*.34,w*.92),(R*.13,w*.92)],'chrome',seg=22,name='rim'))
    for i in range(8): a=i*math.pi/4; o=c.box((R*.50,w*.60,0),(R*.10,w*.20,R*.17),'well',name='slot'); o.data.transform(Matrix.Rotation(a,4,'X')); t.append(o)
    h=c.lathe((0,0,0),[(R*.36,w*.90),(R*.36,w*1.02),(R*.29,w*1.20),(R*.12,w*1.30),(R*.05,w*1.31)],'chrome',seg=18,name='hub'); return t,h
def colour_wheel(o):  # tyre, rim and slots share one material in the game, so their colours are on the corners
    a=o.data.color_attributes.new('Col','BYTE_COLOR','CORNER'); cols={0:(.27,.255,.235,1),1:(.014,.013,.012,1)}
    for p in o.data.polygons:
        n=p.material_index; r=max((o.data.vertices[i].co.yz.length for i in p.vertices)); k=(.045,.042,.037,1) if n==2 and len(p.vertices)!=4 else None
        for i in p.loop_indices: a.data[i].color={1:cols[0]}.get(n,(.045,.042,.037,1) if r>.20 else cols[1])
    o.data.color_attributes.active_color=a

def tally(c,body,name,places):
    """A thin skin over the doors and the boot, where car.gd paints one stroke for every arrest."""
    v=[];f=[];uv=[]; nu,nv=8,4
    for (l,w,z),(a,b),s in places:
        k=len(v)
        for j in range(nv+1):
            for i in range(nu+1):
                x,y=i/nu-.5,.5-j/nv
                if s: o=Vector((-s*1.5,l-s*x*a,z+y*b)); d=Vector((s,0,0))
                else: o=Vector((-w+x*a,l+y*b,1.3)); d=Vector((0,0,-1))
                ok,p,n,_=body.ray_cast(o,d); assert ok; p=p-d*.005; v.append((p.y,-p.x,p.z)); uv.append((x+.5,y+.5))
        f+=[(k+j*(nu+1)+i,k+(j+1)*(nu+1)+i,k+(j+1)*(nu+1)+i+1,k+j*(nu+1)+i+1) for j in range(nv) for i in range(nu)]
    import bpy; me=bpy.data.meshes.new(name); me.from_pydata([(-w,l,z) for l,w,z in v],[],f); me.polygons.foreach_set('use_smooth',[True]*len(f)); lay=me.uv_layers.new()
    for q in me.loops: lay.data[q.index].uv=uv[q.vertex_index]
    o=bpy.data.objects.new(name,me); c.S.collection.objects.link(o); return o
def rake(objs):  # old springs: nose down, tail up
    for o in objs:
        for v in o.data.vertices: v.co.z+=-.013*v.co.y*min(1,max(0,v.co.z-.1)/.25)

# ---------------------------------------------------------------- paint. Arrays hold one value per texel: l along, w across, z up
def panels(c):  # the three marks of where each panel came from
    onleft=c.pm&(c.w>0)
    wing=onleft&(c.l>.865)&(c.l<2.70)&(c.z<c.zb+.04)&(c.side|(c.w>.72))
    door=onleft&c.side&(c.l<-.30)&(c.l>-1.24)&(c.z<c.zb+.005)
    quarter=c.pm&(c.w<0)&(c.l<(-1.42 if c.SKIN['doors'] else -1.245))&(c.z<c.zb+.04)&((c.nw<-.62)|(c.w<-.685))
    return wing,door,quarter
def livery(c,k):
    l,z,pm,side,put,zb=c.l,c.z,c.pm,c.side,c.put,c.zb
    put(pm&(z>zb+.055),k['roof'],.34)
    if k['doors']: put(pm&side&(l>-1.42)&(l<.86)&(z<zb+.005),k['doors'],.34)
    for h,t,col in k['stripes']: put(pm&side&(abs(z-h)<t)&(abs(l)<2.62),col,.34)
    wing,door,quarter=panels(c); put(wing|quarter,k['wing'],.62); put(door,k['door'],.60 if k['door'] in(OXIDE,) else .40)
def lettering(c,k):
    l,w,z,nw,nz,pm,F2=c.l,c.w,c.z,c.nw,c.nz,c.pm,c.HERE+'/../fonts/BarlowCondensed-BlackItalic.ttf'; _,door,_=panels(c); before=c.alb.copy()
    if k.get('ghost'):   # the old letters still show under a cheap respray
        for s in(-1,1): c.decal(k['ghost'],pm&(nw*s>.6)&~door,-l*s,z,.28*s,.62,1.25,np.array(k['body'])*.45,stretch=1.15)
        c.decal(k['ghost'],pm&(nz>.6)&(l<c.rx[0]),-w,l,0,-2.50,.78,np.array(k['body'])*1.7)
        c.alb[:]=before+(c.alb-before)*.55
    if k['text']:
        whole,front,rear=k['text']; low=.62 if k['doors'] else .44; wide=1.25 if k['doors'] else 1.40
        if k['number']: c.decal('14',pm&(nz>.8)&(z>1.3),-w,l,.07,-.96,.60,np.array(k['roof'])*.80); c.decal('27',pm&(nz>.8)&(z>1.3),-w,l,0,-1.00,.66,k['number'])
        c.decal(whole,pm&(nw<-.6),l,z,-.28,low,wide,k['ink'],stretch=1.15)
        c.decal(front,pm&(nw>.6),-l,z,-.035,low,.60 if len(front)<5 else .56,k['ink'],stretch=1.12)
        # the other half, by hand: bigger, leaning, in whatever paint was open
        a=math.radians(-3.5); u=-l-.64; v=z-low; c.decal(rear,door,u*math.cos(a)-v*math.sin(a),u*math.sin(a)+v*math.cos(a),.02,.01,.58 if len(rear)<5 else .66,k['hand'],font=F2,stretch=1.05)
        c.decal(whole,pm&(nz>.6)&(l<c.rx[0]),-w,l,0,-2.52,.90,k['boot'],stretch=1.15)
    rub=c.ss(.60,.72,c.noise(9,11)*.6+c.noise(31,12)*.4)[...,None]; c.alb[:]=c.alb+(before-c.alb)*rub*.85
    return rub
def history(c,k):
    l,w,z,nl,nw,nz,I,pm,side,g,ss,alb,rough,metal,mask=(getattr(c,n) for n in 'l w z nl nw nz I pm side g ss alb rough metal mask'.split())
    noise=c.noise; n3,n9,n40,n70=noise(3,21),noise(9,22),noise(40,23),noise(70,24); wing,door,quarter=panels(c); paint=pm&~g; up=(nz>.6)&paint; R,fa,ra=c.R,c.C['fa'],c.C['ra']
    def mix(k_,col,r=None,me=None):
        a=np.clip(k_,0,1); alb[:]=alb+(np.array(col,np.float32)-alb)*a[...,None]; mask[a>.5]=0
        if r is not None: rough[:]=rough+(r-rough)*a
        if me is not None: metal[:]=metal+(me-metal)*a
    BARE=(.30,.295,.28); RUST=(.145,.050,.018); DARK=(.035,.018,.010)
    # twenty summers: the lacquer has gone dull on everything that faces the sky
    sun=ss(.36,.66,n3*.65+n9*.35)*up*(.35+.65*ss(.6,.95,nz)); lum=alb.mean(-1,keepdims=True); alb[:]=alb+((alb*.7+lum*.3)*1.15+np.array((.050,.047,.042))-alb)*(sun*.75)[...,None]; rough[:]=np.maximum(rough,.34+.30*sun); rough[paint]=np.maximum(rough,.36+.10*n9)[paint]
    # primer shows sanding marks and filler
    filler=ss(.55,.70,noise(5,31))*(wing|quarter); mix(filler*.5,(.24,.20,.15),.7); alb[door]*=(.85+.3*n9)[door][:,None]
    # stone chips on the nose, worn edges round every door and lid
    nose=ss(1.2,2.7,l)*paint; mix((n70>.80-.10*nose)*(n9>.45)*nose*.85,BARE,.5,.4)
    edge=np.zeros_like(l)
    for q in(.86,-.30,-1.24): edge=np.maximum(edge,(abs(l-q)<.022)*side*(z<c.zb))
    edge=np.maximum(edge,(nz>.2)*(nz<.8)*(z<c.zb+.03)*(abs(w)>.8)); edge=np.maximum(edge,(abs(l)>c.L-.05)*(z>.80)); mix(edge*paint*(n40*.45+n9*.55>.62)*.85,BARE,.45,.5)
    mix(paint*(l<-2.5)*(z>.60)*ss(.60,.66,n40*.4+n9*.6)*ss(-2.5,-2.72,l)*.85,BARE,.45,.5)   # the tail has pushed a lot of cars
    # rust eats the arches and sills from below
    for a in(fa,ra):
        d=np.hypot(l-a,z-(R+.02))-(R+.065); q=ss(.085,.0,d)*side*paint; q=q*ss(.52,.68,n9*.55+n40*.2+q*.27); mix(q*.92,RUST,.85,0); mix(q*(n70>.55)*.6,DARK,.9,0)
    q=ss(.40,.27,z)*side*paint; q=q*ss(.56,.70,n9*.6+n40*.2+q*.25); mix(q,RUST,.85,0); mix(q*(n40>.6)*.6,DARK,.9,0)
    run=noise(26,41); drip=side*paint*(z<c.zb-.21)*(z>.40)*ss(.66,.80,np.interp(l,np.linspace(-3,3,400),np.random.default_rng(3).random(400)**1.0))*ss(.40,.74,z)*(n3>.5); mix(drip*.45,RUST,.7,0)
    # scrapes: points in (along, up), width, colour
    def scrape(cond,pts,wd,col,strength=1,me=0):
        for (a,b),(a2,b2) in zip(pts,pts[1:]):
            t=(((l-a)*(a2-a)+(z-b)*(b2-b))/((a2-a)**2+(b2-b)**2)).clip(0,1); d=abs(z-(b+(b2-b)*t)); far=np.maximum(0,abs(l-(a+a2)/2)-abs(a2-a)/2)
            streak=np.sin(z*900+n9*5)*.5+.5; m=ss(wd,wd*.3,d)*(far<=0)*ss(.25,.5,n9*.5+streak*.5); mix(m*cond*strength,col,.5,me)
    right=(nw<-.55)&paint; left=(nw>.55)&paint
    scrape(right,[(.95,.50),(.1,.475),(-.9,.455),(-1.05,.44)],.052,TRANSFER,.85); scrape(right,[(1.15,.515),(.2,.48),(-.8,.46)],.020,BARE,.95,.6); scrape(right,[(.5,.43),(-.6,.415)],.012,BARE,.8,.6)
    scrape(right,[(-1.95,.70),(-2.68,.66)],.060,TRANSFER,.9); scrape(right,[(-1.98,.63),(-2.70,.60)],.022,BARE,.9,.6)
    scrape(left,[(2.66,.60),(2.05,.64)],.040,BARE,.8,.5); scrape(left,[(-1.98,.60),(-2.6,.63)],.030,(.50,.34,.04),.8); scrape(left,[(-.45,.49),(-.95,.52)],.016,BARE,.8,.5)
    # a riveted plate, crooked; a smaller one on the boot
    def plate(cond,u,v,cu,cv,a,b,deg):
        t=math.radians(deg); p=(u-cu)*math.cos(t)+(v-cv)*math.sin(t); q=(v-cv)*math.cos(t)-(u-cu)*math.sin(t); e=np.minimum(a-abs(p),b-abs(q)); ok=cond&paint
        mix(ok*ss(-.03,0,e)*(e<=0)*.7,DARK,.8,0); m=ok&(e>0); alb[m]=(np.array((.33,.325,.31))*(.72+.4*n9+.16*np.sin(p*300+n40*3))[...,None])[m]; rough[m]=.42; metal[m]=.55; mask[m]=0
        rp=(np.mod(p+a*10,.075)-.0375); rq=(np.mod(q+b*10,.075)-.0375); rim=(e<.040)&(e>.004); near=np.where(abs(p)>a-.04,np.hypot(abs(p)-(a-.022),rq),np.hypot(rp,abs(q)-(b-.022))); mix(ok*rim*(near<.011),(.08,.075,.07),.5,.3); mix(ok*rim*(abs(near-.014)<.003),(.5,.49,.46),.3,.6)
    plate(right,l,z,-2.33,.50,.20,.10,-4); plate(up&(l<c.rx[0]),w,l,.44,-2.26,.17,.13,7)
    # shot at
    def hole(cond,u,v,cu,cv,r=.017):
        d=np.hypot(u-cu,v-cv)*(1+.35*(n70-.5)); mix(cond*ss(r*3.4,r*2.2,d)*.95,BARE,.4,.7); mix(cond*(abs(d-r*2.9)<r*.45)*.7,RUST,.8,0); mix(cond*ss(r*1.25,r*.9,d),(.004,.004,.004),.9,0)
    boot=up&(l<c.rx[0])
    for a,b in((.10,-2.33),(.20,-2.08),(.60,-2.52)): hole(boot,w,l,a,b)
    for a,b in((-.95,.77),(1.02,.56)): hole(left,l,z,a,b)
    hole((nl<-.6)&paint,w,z,-.30,.47)
    # glass: a shot through the rear window, a windscreen wiped in two arcs
    back=g&(nl<-.2)&(abs(nw)<.5); u=w-.30; v=(z-1.20)*1.62; d=np.hypot(u,v); a=np.arctan2(v,u); ray=.8*abs(np.sin(a*3.5+np.sin(a*2+1)*1.3))*d; ring=abs(d-.060-.020*np.sin(a*3+.6))
    mix(back*((ray<.0040)*(d<.25+.13*np.sin(a*3+1))|(ring<.0035)*(np.sin(a*2)>-.3)|(d<.026))*.9,(.42,.45,.45),.4); mix(back*(d<.014),(0,0,0),.9)
    front=g&(nl>.2)&(abs(nw)<.5); v=(z-c.zb)*1.85; swept=np.zeros_like(front)
    for a_ in(-.62,.06): d=np.hypot(w-a_,v+.02); swept|=(d<.66)&(d>.16)&(w>a_-.10)
    film=ss(.2,.8,n3)*.25+.22; mix(front*~swept*film,(.25,.21,.16),.30); mix(front*swept*(abs(np.mod(n40,.25)-.1)<.01)*.1,(.3,.27,.2)); sides=g&(abs(nw)>.5); mix(sides*ss(c.zb+.20,c.zb,z)*.30,(.22,.18,.13)); mix(back*ss(.55,.9,n3+.2)*.16,(.22,.18,.13))
    # bolted-on metal has lived too
    mm=I==1; mix(mm*ss(.56,.72,n9*.6+n40*.4)*.75,(.13,.075,.04),.7,.2); alb[mm]*=(.62+.5*n3)[mm][:,None]; rough[mm]=np.maximum(rough,.34)[mm]
    bar=(I==2)&(l>c.L+.07); mix(bar*ss(.56,.64,n9*.5+n40*.5)*.9,BARE,.45,.6); mix(bar*(z<.5)*ss(.5,.7,n9)*.8,RUST,.8,0); mix((I==2)*(l>1)*(l<2.1)*(z>1)*ss(.6,.7,n40)*.6,(.10,.098,.09),.6)
    mix((I==1)*(l<-c.L+.06)*(z<.36)*.85,(.02,.018,.016),.9,0); mix((I==1)*(l<-c.L)*ss(.17,.05,abs(abs(w)-.56))*ss(.56,.38,z)*.8,(.02,.018,.016),.8,0)   # soot
    t=I==9+2; alb[t]=(np.array((.36,.36,.35))*(.8+.35*n9)[...,None])[t]; rough[t]=.5; metal[t]=.25
    # one eye went out: the lamp is a dark hole with a little glass left round the edge
    dead=(I==2)&(l>c.L-.06)&(l<c.L+.06)&(abs(w-.77)<.08)&(nl>.4); d=np.hypot(w-.77,z-(c.zf-.20)); mix(dead*(d>.045)*(np.sin(np.arctan2(z-(c.zf-.20),w-.77)*7)>.1),(.42,.42,.38),.2)
def dirt(c):  # thrown up behind each wheel, and heavier low down
    q=c.ss(.80,.20,c.z)*(.30+.95*c.n1)*.70
    for a in(c.C['fa'],c.C['ra']): d=a-c.l; q=q+c.side*c.ss(-.35,-.45,-d)*c.ss(1.05,.45,d)*c.ss(.75,.35,c.z)*(.25+.6*c.noise(7,51))*.55
    q=np.where(c.I==1,q*.45,q); q=np.where((c.I==1)&(c.l<-2.3)&(c.z<.35),0,q)   # the exhausts are black with soot, not dust
    return np.where(c.g,q*.3,q).clip(0,.74)
