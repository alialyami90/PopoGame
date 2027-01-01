# Paints every world texture from scratch (numpy + Pillow).
import numpy as np, math
from PIL import Image,ImageDraw,ImageFont,ImageFilter
O='../textures/'; F='fonts/'; rng=np.random.default_rng(11)
def fnt(n,s): return ImageFont.truetype({'big':'../fonts/BarlowCondensed-Bold.ttf','it':'../fonts/BarlowCondensed-SemiBoldItalic.ttf'}.get(n,F+n+'.ttf'),s)
def nz(h,w,cy,cx,seed=0,oct=4):  # tileable fractal noise 0..1
    r=np.random.default_rng(seed); out=np.zeros((h,w),np.float32); amp=1;tot=0
    for o in range(oct):
        gy,gx=max(1,min(h,cy<<o)),max(1,min(w,cx<<o)); g=r.random((gy,gx)).astype(np.float32)
        y=np.arange(h)*gy/h; x=np.arange(w)*gx/w; y0=y.astype(int);x0=x.astype(int); fy=(y-y0)[:,None];fx=(x-x0)[None]; fy=fy*fy*(3-2*fy);fx=fx*fx*(3-2*fx)
        a=g[y0][:,x0]*(1-fx)+g[y0][:,(x0+1)%gx]*fx; b=g[(y0+1)%gy][:,x0]*(1-fx)+g[(y0+1)%gy][:,(x0+1)%gx]*fx
        out+=(a*(1-fy)+b*fy)*amp; tot+=amp; amp*=.55
    return out/tot
def save(a,n): 
    a=np.asarray(a); Image.fromarray((a.clip(0,1)*255+.5).astype('uint8') if a.dtype!=np.uint8 else a).save(O+n)
def ss(a,b,x): t=((x-a)/(b-a)).clip(0,1); return t*t*(3-2*t)
def C(h): return np.array([int(h[i:i+2],16) for i in(0,2,4)],np.float32)/255
# ---------- road: 15.5 m wide x 24 m long, old sun-bleached concrete
H,W=1024,1024; X=(np.arange(W)+.5)/W*15.5-6.9; Y=(np.arange(H)+.5)/H*24; x,y=np.meshgrid(X,Y)
g=nz(H,W,6,4,1,6); fine=rng.normal(0,1,(H,W)); col=C('8f8a80')*np.ones((H,W,3),np.float32)
col*=(.90+.22*(g-.5)+.030*fine)[...,None]
slab=np.random.default_rng(4).normal(0,.035,(4,5)); li=np.digitize(x,[-5.55,-1.85,1.85,5.55]); col*=(1+slab[(y//6).astype(int),li])[...,None]
for c in(-3.7,0,3.7):
    d=x-c; track=np.exp(-((abs(d)-.85)/.34)**2); oil=np.exp(-(d/.42)**2)*(.55+.9*nz(H,W,5,3,int(c*10)+90,4)); col*=(1-.13*track-.25*oil)[...,None]
col*=(1-.10*ss(5.6,6.2,x)-.08*ss(-5.6,-6.1,x))[...,None]
j=np.minimum(y%6,6-y%6); col*=(1-.45*np.exp(-(j/.028)**2)-.07*np.exp(-(j/.25)**2))[...,None]
for e in(-1.85,1.85): col*=(1-.30*np.exp(-((x-e-.14)/.02)**2))[...,None]
im=Image.new('L',(W,H),0); d=ImageDraw.Draw(im); r=np.random.default_rng(21)
for _ in range(15):
    px,py=r.random()*W,r.random()*H; a=r.choice([0,math.pi/2])+r.normal(0,.4)
    for _ in range(int(r.integers(10,46))):
        a+=r.normal(0,.28); nx,ny=px+9*math.cos(a),py+9*math.sin(a)
        for oy in(-H,0,H): d.line((px,py+oy,nx,ny+oy),fill=255,width=int(r.integers(1,4)))
        px,py=nx,ny
tar=np.asarray(im.filter(ImageFilter.GaussianBlur(.8)),np.float32)/255; col=col*(1-.40*tar[...,None])
worn=.60+.55*ss(.35,.62,nz(H,W,40,40,7,3)); 
def paint(m,c,o=.85): 
    global col; a=(m*o*worn).clip(0,1)[...,None]; col=col*(1-a)+C(c)*a
for e in(-1.85,1.85): paint((abs(x-e)<.075)&((y%12)<3.2),'e9e4d4',.95)
paint(abs(x+5.6)<.08,'d9a441',.95); paint(abs(x-5.6)<.08,'e9e4d4',.9)
save(col,'road.png')
# road surface detail: RG = slope of the surface, B = roughness, A = how readily water stands there
def slope(h,px): return (np.roll(h,1,1)-np.roll(h,-1,1))*px,(np.roll(h,1,0)-np.roll(h,-1,0))*px
rut=sum(np.exp(-((abs(x-c)-.85)/.36)**2) for c in(-3.7,0,3.7)); big=nz(H,W,5,3,201,5)
hgt=.55*nz(H,W,130,90,202,3)+.35*nz(H,W,40,26,203,3)-.45*np.exp(-(j/.05)**2)-.22*tar-.25*rut
nx,ny=slope(hgt,1.0); wet=ss(.40,.66,big*.72+.20*rut+.22*ss(4.6,8.4,abs(x-.85)))
rgh=.80-.16*rut+.10*(nz(H,W,60,40,204,3)-.5)-.10*tar; save(np.dstack([.5+.5*nx.clip(-1,1),.5+.5*ny.clip(-1,1),rgh,wet]),'road_detail.png')
# ---------- concrete walls 512x256 (u along 12 m)
H,W=256,1024; g=nz(H,W,4,12,31,6); col=C('a49c8d')*(.86+.3*(g-.5)+.03*rng.normal(0,1,(H,W)))[...,None]; yy=np.linspace(0,1,H)[:,None]
streak=nz(H,W,1,90,33,2)*ss(.1,.9,nz(H,W,2,9,34,3)); col*=(1-.45*ss(.45,.85,streak)*(1-.5*yy))[...,None]; col*=(1-.35*ss(.72,1,yy))[...,None]
xx=np.arange(W)%(W//4); col*=(1-.5*(np.minimum(xx,W//4-xx)<2))[None,:,None]
sc=ss(.66,.8,nz(H,W,10,7,35,3))*np.exp(-((yy-.55)/.12)**2); col*=(1-.5*sc)[...,None]; save(col,'wall.png')
# ---------- dry ground
H=W=512; a,b,c=nz(H,W,4,4,41,6),nz(H,W,24,24,42,4),nz(H,W,3,3,43,3); t=ss(.35,.65,a)[...,None]; col=C('8d8050')*(1-t)+C('6f7343')*t; t2=ss(.56,.72,c)[...,None]; col=col*(1-t2)+C('a5926d')*t2; col*=(.72+.55*b+.06*rng.normal(0,1,(H,W)))[...,None]; save(col,'ground.png')
# ---------- facades: 4x2 atlas, 512 px each, 8 bays x 8 floors. lit = night emission
A=np.zeros((1024,2048,3),np.float32); E=np.zeros_like(A); M=np.zeros((1024,2048),np.float32)
spec=[('c9b08c','3b4548','grid'),('a9714f','31383a','brick'),('8fa39a','2f3f45','band'),('d8c9a6','41494a','grid'),('b98a78','343b3d','band'),('7f7a70','2a3338','curtain'),('cdb5a0','47504f','brick'),('9a8c6c','33393a','band')]
for q,(wall,win,kind) in enumerate(spec):
    n=512; a=np.ones((n,n,3),np.float32)*C(wall); r=np.random.default_rng(60+q); px,py=np.meshgrid((np.arange(n)+.5)/64,(np.arange(n)+.5)/64); bx,by=px%1,py%1; ix,iy=px.astype(int),py.astype(int)
    a*=(.93+.22*(nz(n,n,5,5,70+q,5)-.5))[...,None]
    if kind=='brick': a*=(1-.10*((py*12%1)<.16))[...,None]
    m={'grid':(bx>.2)&(bx<.8)&(by>.2)&(by<.78),'brick':(bx>.27)&(bx<.73)&(by>.18)&(by<.8),'band':(by>.28)&(by<.76),'curtain':(bx>.06)&(bx<.94)&(by>.1)&(by<.9)}[kind]
    rnd=r.random((8,8))[iy,ix]; rn2=r.random((8,8))[iy,ix]
    glass=C(win)*(0.7+.5*rnd)[...,None]+C('b9c0b8')*(.34*ss(.75,.15,by)*(.4+rn2))[...,None]
    blind=(rn2>.55)&(by<.28+.4*rnd); glass=np.where(blind[...,None],C('cbbf9f')*.72,glass)
    mull=(abs(bx-.5)<.02)|((kind=='band')&((bx*2%1)<.05)); glass=np.where(mull[...,None],C('4b4a45'),glass)
    edge=np.roll(m,-4,0)&~m; a=np.where(edge[...,None],a*.55,a); sill=np.roll(m,5,0)&~m; a=np.where(sill[...,None],a*1.16,a)
    sh=m&~np.roll(m,5,0); glass=np.where(sh[...,None],glass*.45,glass); a=np.where(m[...,None],glass,a)
    drip=nz(n,n,2,60,80+q,2); a*=(1-.22*ss(.5,.85,drip)*~m)[...,None]
    lit=(r.random((8,8))[iy,ix]<.30)&m; warm=np.where((rnd>.3)[...,None],C('ffc476'),C('cfe0d2')); e=np.where(lit[...,None],warm*(.35+.65*rn2)[...,None]*(.6+.4*ss(.9,.2,by))[...,None],0); e=np.where(mull[...,None],e*.3,e)
    oy,ox=(q//4)*512,(q%4)*512; A[oy:oy+n,ox:ox+n]=a; E[oy:oy+n,ox:ox+n]=e; M[oy:oy+n,ox:ox+n]=m&~mull&~blind
save(A,'facades.png'); save(E,'facades_lit.png'); save(M,'facades_glass.png')
# ---------- billboards: 2x3 atlas of invented 1970s ads, 1024x512 each -> 1024x768 total
def ad(w,h,bg,fn): im=Image.new('RGB',(w,h),bg); d=ImageDraw.Draw(im); fn(im,d); return im
def ctext(d,xy,t,f,c): d.text(xy,t,font=f,fill=c,anchor='mm')
def cola(im,d):
    for i,c in enumerate(['#e7c27d','#dd9a4e','#c8643a','#8f3326']): d.ellipse((560+i*42,-60+i*42,1100-i*42,480-i*42),fill=c)
    d.text((48,90),'Sol Cola',font=fnt('Pacifico',150),fill='#8f3326'); d.text((60,350),'TASTE THE LONG AFTERNOON',font=fnt('big',58),fill='#5b2a1e')
def air(im,d):
    for i,c in enumerate(['#d98a4a','#c55f3a','#8f3c33']): d.polygon([(0,360+i*40),(1024,120+i*40),(1024,160+i*40),(0,400+i*40)],fill=c)
    d.polygon([(560,210),(900,110),(960,112),(930,140),(600,250)],fill='#f2ead6'); d.polygon([(700,190),(640,330),(690,322),(790,165)],fill='#e3d8bf'); d.polygon([(575,212),(540,130),(572,128),(640,195)],fill='#c55f3a')
    d.text((50,50),'COASTAL AIR',font=fnt('Righteous',104),fill='#f2ead6'); d.text((54,180),'nonstop sunshine',font=fnt('it',66),fill='#f0cf95')
def motel(im,d):
    d.rectangle((24,24,1000,488),outline='#e8b071',width=8); ctext(d,(512,150),'FLAMINGO',fnt('Monoton',150),'#f0a08c'); ctext(d,(512,300),'MOTOR INN',fnt('Righteous',100),'#f2ead6'); ctext(d,(512,415),'POOL  ·  COLOUR TV  ·  NEXT EXIT',fnt('big',58),'#e8b071')
def radio(im,d):
    for i in range(14): d.line((-60+i*90,520,380+i*90,-10),fill='#c9722f',width=26)
    d.rectangle((0,130,1024,390),fill='#2c211c'); ctext(d,(512,215),'K-SOL 98.7',fnt('Righteous',140),'#f3d9a0'); ctext(d,(512,335),'ALL SOUL · ALL NIGHT',fnt('big',70),'#dd8a45')
def carad(im,d):
    d.rectangle((0,330,1024,512),fill='#6d5a42'); d.polygon([(130,370),(150,300),(330,285),(440,215),(640,215),(760,290),(930,305),(950,370)],fill='#9c3b22'); d.polygon([(365,285),(450,232),(540,232),(540,285)],fill='#22282a'); d.polygon([(555,285),(555,232),(630,232),(715,285)],fill='#22282a')
    for c in(290,800): d.ellipse((c-58,312,c+58,428),fill='#1a1715'); d.ellipse((c-28,342,c+28,398),fill='#cfc8b6')
    d.text((50,36),'CORSAIR ’74',font=fnt('Righteous',120),fill='#4a2b1d'); d.text((54,442),'DRIVE ONE HOME TONIGHT',font=fnt('big',54),fill='#f0e2c2')
def law(im,d):
    d.rectangle((0,0,1024,120),fill='#8f2f24'); ctext(d,(512,62),'INJURED? ARRESTED?',fnt('big',92),'#f5e8c8'); ctext(d,(512,255),'DIAL 555-0174',fnt('big',180),'#2b2a2a'); ctext(d,(512,420),'HOLLIS & VANCE  ·  ATTORNEYS',fnt('big',64),'#8f2f24')
B=Image.new('RGB',(1024,768))
for i,(bg,fn) in enumerate([('#efe0b8',cola),('#3f6a70',air),('#3b2733',motel),('#e0a65a',radio),('#d9c08c',carad),('#e9ddc0',law)]): B.paste(ad(1024,512,bg,fn).resize((512,256),Image.LANCZOS),((i%2)*512,(i//2)*256))
b=np.asarray(B,np.float32)/255; h,w=b.shape[:2]; b=b*(.84+.26*nz(h,w,6,8,91,5))[...,None]; b=b*.90+C('d9cba8')*.08; save(b,'ads.png')
# ---------- road signs 1024x512: two signs stacked
S=Image.new('RGB',(1024,512),'#1f4a3a'); d=ImageDraw.Draw(S); f=ImageFont.truetype(F+'Overpass.ttf',92); f.set_variation_by_axes([800]); f2=ImageFont.truetype(F+'Overpass.ttf',54); f2.set_variation_by_axes([800])
for oy,(a,b2,ex) in((0,('Harbor Fwy','Downtown','27')),(256,('Palmetto Ave','Airport','31 B'))):
    d.rounded_rectangle((8,oy+8,1016,oy+248),22,outline='#dfe0cf',width=7); d.text((60,oy+72),a,font=f,fill='#e6e6d6',anchor='lm'); d.text((60,oy+182),b2,font=f,fill='#e6e6d6',anchor='lm')
    d.rounded_rectangle((700,oy+30,980,oy+104),10,outline='#dfe0cf',width=5); d.text((840,oy+68),'EXIT '+ex,font=f2,fill='#e6e6d6',anchor='mm')
    d.polygon([(840,oy+236),(790,oy+176),(820,oy+176),(820,oy+126),(860,oy+126),(860,oy+176),(890,oy+176)],fill='#e6e6d6')
s=np.asarray(S,np.float32)/255*(.86+.24*nz(512,1024,5,9,95,5))[...,None]; save(s,'signs.png')
# ---------- palm frond (RGBA), leafy shrub, soft dots
im=Image.new('RGBA',(1024,512),(112,116,60,0)); d=ImageDraw.Draw(im); r=np.random.default_rng(8)
for i in range(150):
    t=i/150; px=30+t*960; sp=230*math.sin(math.pi*min(1,t*.86+.13))**.7
    for sgn in(-1,1):
        L=sp*r.uniform(.75,1.05); a=math.radians(r.uniform(38,62)); ex,ey=px+L*math.cos(a)*.9,256+sgn*L*math.sin(a); c=int(r.integers(-20,22)); base=(112+c,118+c,62+c//2) if r.random()>.13 else (158+c,134+c,78)
        d.polygon([(px-4,256),(px+5,256),(ex,ey)],fill=base+(255,))
d.line((0,256,1000,256),fill=(146,128,84,255),width=9); im=im.resize((512,256),Image.LANCZOS); im.save(O+'frond.png')
im=Image.new('RGBA',(512,512),(84,92,50,0)); d=ImageDraw.Draw(im)
for i in range(2300):
    a=r.random()*6.28; q=r.random()**.5; px,py=256+q*225*math.cos(a),285+q*205*math.sin(a); 
    if py>505: continue
    lum=.55+.6*(1-(py/512))+r.normal(0,.12); s=r.uniform(7,17); b=r.random()*6.28; c=tuple(int(max(0,min(255,v*lum))) for v in((112,116,62) if r.random()>.2 else (140,126,70)))
    d.polygon([(px+s*math.cos(b),py+s*math.sin(b)),(px+s*.5*math.cos(b+2),py+s*.5*math.sin(b+2)),(px-s*math.cos(b),py-s*math.sin(b)),(px+s*.5*math.cos(b-2),py+s*.5*math.sin(b-2))],fill=c+(255,))
im.resize((256,256),Image.LANCZOS).save(O+'shrub.png')
yy,xx=np.mgrid[-1:1:128j,-1:1:128j]; rr=np.hypot(xx,yy); g=(1-rr).clip(0,1); sm=(ss(0,.9,g)*(.45+.9*nz(128,128,4,4,12,4))).clip(0,1); save(np.dstack([np.ones((128,128,3)),sm]),'smoke.png')
save(np.dstack([np.ones((128,128,3)),(.25*g**1.5+.85*g**7).clip(0,1)]),'glow.png')
bx=ss(1,.62,abs(xx))*ss(1,.72,abs(yy)); save(np.dstack([np.zeros((128,128,3)),bx*.72]),'blob.png')
# ---------- sky strips: R=near skyline G=far skyline B=lit windows ; clouds
W,H=2048,256; near=np.zeros((H,W),np.float32); far=near.copy(); lit=near.copy(); r=np.random.default_rng(77)
def sky(t,n,hmin,hmax,amp,l=False):
    for _ in range(n):
        c=r.normal(1024,330)%W if r.random()<.72 else r.random()*W; cen=math.exp(-((c-1024)/360)**2); h=int(r.uniform(hmin,hmax)*(1+amp*cen)); w=int(r.uniform(14,44)); x0=int(c); xs=np.arange(x0,x0+w)%W; t[H-h:,xs]=1
        if r.random()<.35: h2=h+int(r.uniform(6,20)); t[H-h2:,xs[w//4:3*w//4]]=1
        if r.random()<.15: t[H-min(H-1,h+34):,xs[w//2:w//2+2]]=1
sky(far,120,16,46,2.4); sky(near,95,10,30,1.9)
wy,wx=np.mgrid[0:H,0:W]; lit=((wx%4<2)&(wy%5<2)&(r.random((H//5+1,W//4+1))[wy//5,wx//4]<.34)).astype(np.float32)*np.maximum(near,far*.7)
save(np.dstack([near,far,lit]),'skyline.png')
c=nz(512,1024,3,4,101,7); c2=nz(512,1024,2,9,102,6); save(ss(.47,.78,c*.6+c2*.4),'clouds.png')
# ---------- effects: smoke atlas (RG = facing, B = shade, A = density), grass card
def puffs(seed,n=256):
    r=np.random.default_rng(seed); yy,xx=np.mgrid[-1:1:n*1j,-1:1:n*1j]; h=np.zeros((n,n),np.float32)
    for k in range(34):  # a heap of round lobes, biggest in the middle
        a=r.random()*6.283; q=.56*r.random()**.6; rad=r.uniform(.16,.40)*(1.15-q); d=((xx-q*math.cos(a))**2+(yy-q*math.sin(a))**2)/rad**2; h=np.maximum(h,np.sqrt((1-d).clip(0,1))*rad*1.6+.25*(d<1)*(.6-q))
    im=Image.fromarray((h/h.max()*255).astype('uint8')).filter(ImageFilter.GaussianBlur(5)); h=np.asarray(im,np.float32)/255; h=h*(.72+.56*nz(n,n,6,6,seed+1,4))
    gx,gy=(np.roll(h,1,1)-np.roll(h,-1,1))*9,(np.roll(h,1,0)-np.roll(h,-1,0))*9; edge=ss(1.0,.55,np.hypot(xx,yy)); return np.dstack([.5+.5*(gx*.7+xx*.45).clip(-1,1),.5+.5*(-gy*.7-yy*.45).clip(-1,1),(.55+.5*h).clip(0,1),ss(.04,.62,h)*edge])
save(np.vstack([np.hstack([puffs(300),puffs(310)]),np.hstack([puffs(320),puffs(330)])]),'puffs.png')
im=Image.new('RGBA',(1024,512),(132,126,74,0)); d=ImageDraw.Draw(im); r=np.random.default_rng(17)
for i in range(260):
    bx0=r.uniform(60,964); h0=r.uniform(.35,1)*(430 if 200<bx0<820 else 300); lean=r.normal(0,70); c=int(r.integers(-22,24)); base=(150+c,140+c,82+c//2) if r.random()<.6 else (112+c,118+c,64)
    d.polygon([(bx0-5,512),(bx0+5,512),(bx0+lean*.45+3,512-h0*.6),(bx0+lean,512-h0),(bx0+lean*.45-3,512-h0*.6)],fill=base+(255,))
im.resize((512,256),Image.LANCZOS).save(O+'grass.png')
