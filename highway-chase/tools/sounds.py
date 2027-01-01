# Builds every sound in ../sounds from the real recordings in recordings/ (all CC0, see recordings/CREDITS.md).
# Only the siren is synthetic, as on a real police car. Run from this folder: python sounds.py
# Needs ffmpeg and `pip install numpy scipy`.
import subprocess,wave
import numpy as np
from scipy.signal import butter,sosfiltfilt,sosfilt
sr=32000; O='../sounds/'; rng=np.random.default_rng(3)
def load(n): return np.frombuffer(subprocess.run(['ffmpeg','-v','error','-i',f'recordings/{n}.mp3','-ac','1','-ar',str(sr),'-f','f32le','-'],capture_output=True,check=True).stdout,'<f4').astype(float)
def cut(x,a,b): return x[int(a*sr):int(b*sr)].copy()
def hp(x,f,o=2): return sosfiltfilt(butter(o,f,'high',fs=sr,output='sos'),x)
def lp(x,f,o=2): return sosfiltfilt(butter(o,f,'low',fs=sr,output='sos'),x)
def db(v): return 10**(v/20)
def fade(x,a,b):
    x=x.copy(); n=int(a*sr); m=int(b*sr)
    if n: x[:n]*=np.linspace(0,1,n)**.5
    if m: x[-m:]*=np.cos(np.linspace(0,np.pi/2,m))**2
    return x
def level(x,rms=-17,peak=.93):
    """Set loudness, rounding off the few peaks that would clip."""
    x=x*db(rms)/x.std(); return np.where(abs(x)>.6,np.sign(x)*(.6+(peak-.6)*np.tanh((abs(x)-.6)/(peak-.6))),x)
def save(n,x):
    w=wave.open(O+n+'.wav','wb'); w.setparams((1,2,sr,len(x),'NONE','')); w.writeframes((np.clip(x,-1,1)*32767).astype('<i2').tobytes()); w.close()
def even(x,win=.25):
    """Flatten slow loudness changes, so that a loop does not pulse."""
    n=int(win*sr)|1; p=np.pad(x**2,n//2,mode='reflect'); c=np.cumsum(np.r_[0,p]); e=np.sqrt((c[n:]-c[:-n])/n); return x*e.mean()/np.maximum(e,e.mean()*.15)
def calm(x): return sum(even(b,.1) for b in(lp(x,900,1),x-lp(x,900,1))) # even out the low and high parts separately, so that no beat is heard in an engine loop
def weave(x,secs,grain=.4,xf=.06,noisy=False):
    """Make a longer seamless loop from a short steady recording: overlapping pieces in shuffled order,
    each joined where its waveform lines up with the one before. The end joins the start the same way.
    Noisy sounds never line up, so they need an equal-power join to avoid a dip in loudness."""
    f=int(xf*sr); n=round(secs/grain); G=(grain*sr*rng.uniform(.6,1.4,n)).astype(int); g=G.max(); ramp=np.linspace(0,1,f); up,down=(ramp**.5,(1-ramp)**.5) if noisy else (ramp,1-ramp); last=len(x)-g-f; used=[]; starts=[]
    def match(tail,hi,avoid):
        c=np.correlate(x[:hi+f],tail,'valid'); e=np.cumsum(np.r_[0,x[:hi+f]**2]); c=c/np.sqrt(e[f:]-e[:-f]+1e-9)
        for a in avoid: c[max(0,a-g//3):a+g//3]-=abs(c).max()*.5
        return int(c.argmax())
    p=0; out=[x[:G[0]].copy()]; starts=[0]
    for k in range(1,n):
        pre=x[p+G[k-1]:p+G[k-1]+f]; q=match(pre,last,starts[-3:]+([0] if k==n-1 else [])); y=x[q:q+G[k]].copy(); y[:f]=pre*down+y[:f]*up; out.append(y); starts.append(q); p=q
    y=np.concatenate(out); end=p+G[-1]; best=(-9,0) # close the loop: slide the join back to the best match with the start
    for d in range(0,min(G[-1]//2,sr//12)):
        a=x[end-d:end-d+f]; c=a@x[:f]/np.sqrt((a@a)*(x[:f]@x[:f])+1e-9)
        if c>best[0]: best=(c,d)
    d=best[1]; y=y[:len(y)-d]; y[:f]=x[end-d:end-d+f]*down+x[:f]*up
    return even(np.r_[y,y,y],.25)[len(y):2*len(y)] if noisy and grain<1 else y
def track(x,lo,hi,win,hop=.02):
    """Firing frequency over time: harmonic sum, then the smoothest path through it."""
    n=int(win*sr); w=np.hanning(n); g=np.arange(lo,hi,.5); T=[]; C=[]
    for i in range(0,len(x)-n,int(hop*sr)):
        S=np.log(abs(np.fft.rfft(x[i:i+n]*w,sr))[:1000]+1e-6); S-=np.convolve(S,np.ones(41)/41,'same')
        C.append(sum(np.interp(g*o,np.arange(1000),S)*a for o,a in((1,1),(2,1),(3,.6),(.5,.6),(1.5,.6)))); T.append((i+n/2)/sr)
    D=C[0].copy(); P=[]; k=np.arange(len(g))
    for c in C[1:]: M=D[None,:]-.05*(g[:,None]-g[None,:])**2; j=M.argmax(1); P.append(j); D=M[k,j]+c
    q=[D.argmax()]
    for j in P[::-1]: q.append(j[q[-1]])
    f=g[q[::-1]]; return np.array(T),np.convolve(np.pad(f,4,mode='edge'),np.ones(9)/9,'valid')
def steady(x,T,f,a,b,f0):
    """Resample a to b so that the changing engine speed becomes a constant f0."""
    t=np.arange(int(a*sr),int(b*sr))/sr; ph=np.cumsum(np.interp(t,T,f))/sr; u=np.interp(np.arange(0,ph[-1],f0/sr),ph,t); return np.interp(u*sr,np.arange(len(x)),x)

def engines():
    # Police car: Ford Mustang GT500 V8. Firing frequency is rpm / 15. File names carry the rpm of each loop.
    r=load('mustang_rev'); T,f=track(r,50,160,.16)
    src={980:cut(load('v8_980'),.06,1.62),1470:steady(r,T,f,3.3,3.82,98),2070:steady(r,T,f,4.0,4.6,138)}
    for rpm in(3500,4700,6050,6600): src[rpm]=(lambda y: cut(y,.06,len(y)/sr-.08))(load(f'v8_{rpm}'))
    for rpm,x in src.items(): save(f'v8_{rpm}',level(weave(calm(hp(x,35)),5 if rpm>2500 else 2.8,.4 if rpm>2500 or rpm==980 else .2,.05),-17))
    # Suspect: a flat-four sports car on a dynamometer, pulling under full load from 3 to 23 s. Firing frequency is rpm / 30.
    r=load('frs_dyno'); T,f=track(r,55,280,.3,.05)
    for rpm in(3000,4200,5600,7000):
        f0=rpm/30; i=np.argmin(abs(f-f0)+(T<5)*99+(T>23)*99); x=steady(r,T,f,T[i]-1.1,min(T[i]+1.1,23.1),f0); save(f'flat4_{rpm}',level(weave(calm(hp(x,45)),4),-17))

def tyres():
    s=hp(load('squeal_04'),520,4); save('squeal',level(weave(even(cut(s,3.2,14.0),.35),8,1.3,.25,True),-17)) # long hard cornering
    k=np.concatenate([even(cut(hp(load('skid_1'),300),.12,1.65)),even(cut(hp(load('skid_2'),300),.12,1.7)),even(cut(hp(load('skid_4'),300),4.6,6.05))]); save('skid',level(weave(k,4.8,.8,.2,True),-16)) # locked wheels, tail out
    a,b,c=(hp(load(n),450,3) for n in('squeal_01','squeal_02','skid_4'))
    for i,x in enumerate((fade(cut(a,4.08,4.62),.015,.2),fade(cut(a,6.0,6.5),.015,.2),fade(cut(b,4.02,4.75),.015,.25),fade(cut(c,2.0,2.62),.02,.25),fade(cut(c,2.9,3.5),.015,.25),fade(cut(hp(load('tyre_chirp'),450),.04,.64),.01,.2))): save(f'chirp{i+1}',level(x,-17))

def world():
    rd=load('road_cabin_loop'); save('road',level(weave(even(cut(rd,.1,6.1)),8,1.2,.3,True),-19))
    wi=hp(load('wind_loop'),110); save('wind',level(weave(even(cut(wi,.1,3.35),.6),6,.9,.3,True),-19))
    h=weave(even(cut(hp(wi,260),.1,3.35),.3),5,.8,.3,True); w=weave(even(cut(hp(rd,180),.1,6.1)),5,.8,.3,True); n=min(len(h),len(w)); save('pass',level(lp(h[:n]/h.std()+.8*w[:n]/w.std(),3800),-18)) # other cars going by
    x=hp(load('metal_on_concrete'),140); p=np.concatenate([even(cut(x,a,b),.12) for a,b in((3.6,4.45),(4.85,5.5),(6.7,7.4),(8.05,8.65),(9.45,10.0),(11.0,11.5),(12.1,12.7))]); save('scrape',level(weave(p,4,.45,.1,True),-17))
    # crashes: a real collision, with a close metal knock in front and scattered metal behind
    L=int(2.6*sr)
    def mix(*parts):
        y=np.zeros(L)
        for x,at,g,rate in parts:
            x=np.interp(np.arange(0,len(x)-1,rate),np.arange(len(x)),x); x=x/abs(x).max()*db(g); i=int(at*sr); n=min(len(x),L-i); y[i:i+n]+=x[:n]
        y=np.tanh(y*1.5); e=np.nonzero(abs(y)>.004)[0][-1]; return fade(y[:e]/abs(y).max()*.93,0,min(.3,e/sr*.4))
    def onset(x): i=np.nonzero(abs(x)>abs(x).max()*.15)[0][0]; return x[max(0,i-int(.003*sr)):]
    ext,inn,lt,ck,gl,rt=(onset(hp(load(n),38)) for n in('crash_heavy_ext','crash_heavy_int','hit_light_metal','clank','crash_glass','metal_rattle_debris'))
    save('hit1',mix((lt,0,-2,1),(ck,0,-8,.9))); save('hit1b',mix((lt,0,-3,.84),(inn,0,-5,1.2))); save('hit1c',mix((ck,0,-4,1.12),(lt,.02,-4,1.15)))
    save('hit2',mix((ext,0,0,1),(ck,0,-7,.8),(rt,.16,-15,1))); save('hit2b',mix((inn,0,-1,.95),(lt,0,-5,.9),(gl,.03,-14,1),(rt,.2,-14,.9))); save('hit2c',mix((ext,0,-1,.88),(lt,.01,-6,1.1),(rt,.25,-13,1.15)))

def powerups():
    save('helicopter',level(weave(even(cut(hp(load('oh58'),40),.1,5.8),.8),8,1.4,.12),-17))
    x=load('radio_squelch'); k=np.nonzero(abs(x)>abs(x).max()*.03)[0]; x=x[k[0]:k[-1]]; x/=x.std(); st=hp(load('wind_loop'),900)[sr//2:][:int(.42*sr)]; st/=st.std() # keyed on, a breath of static, keyed off
    x=sosfilt(butter(2,[320,3600],'band',fs=sr,output='sos'),np.r_[x,.22*st,x]); save('radio',level(fade(x,.003,.03),-16))
    # four tyres go within a third of a second: a bang each, air rushing out, then flapping rubber
    b=hp(load('crash_heavy_int'),60); i=np.nonzero(abs(b)>abs(b).max()*.2)[0][0]; b=b[i:i+int(.16*sr)]*np.exp(-np.arange(int(.16*sr))/sr*26); air=hp(load('wind_loop'),1400); y=np.zeros(int(1.5*sr))
    for at,g,r in((0,1,1.5),(.09,.8,1.75),(.21,.9,1.35),(.33,.7,1.6)):
        z=np.interp(np.arange(0,len(b)-1,r),np.arange(len(b)),b); z/=abs(z).max(); k=int(at*sr); y[k:k+len(z)]+=g*z
        n=int(.6*sr); a=air[k:k+n]*np.exp(-np.arange(n)/sr*7); y[k:k+n]+=.16*g*a/air.std()*.5
    t=np.arange(len(y))/sr; f=lp(hp(load('squeal_02'),90),1500)[int(5.9*sr):][:len(y)]; y+=.25*f/f.std()*.3*(np.maximum(0,np.sin(2*np.pi*13*t))**4)*np.exp(-t*2.2); save('tyre_burst',level(fade(y,0,.4),-15))
    # one sniper shot: the close crack of one recording, rolling away into the echo of the other
    a,e=(hp(load(n),45) for n in('sniper_field','sniper_echo')); a,e=(x[max(0,np.nonzero(abs(x)>abs(x).max()*.2)[0][0]-40):] for x in(a,e)); a=fade(a[:int(.45*sr)],0,.25); e=fade(e[:int(1.35*sr)],0,.5); e[:int(.09*sr)]*=np.linspace(0,1,int(.09*sr)); e*=.55; e[:len(a)]+=a*1.25; save('rifle',level(e,-15))

def siren():
    # Real sirens are electronic too: a square-ish tone sweeping 675 to 1630 Hz, shaped by a horn speaker and heard off the road and barriers
    def horn(ph):
        x=np.tanh(3*np.sin(2*np.pi*ph)+.4); y=sosfilt(butter(2,[520,3400],'band',fs=sr,output='sos'),x); return y+.8*sosfilt(butter(1,[1150,1750],'band',fs=sr,output='sos'),x)
    def sweep(up,down,reps):
        a,b=(1-np.exp(-np.arange(int(d*sr))/sr/(d*.45)) for d in(up,down)); a/=a[-1]; b/=b[-1]; fr=np.tile(np.r_[675+955*a,1630-955*b],reps); ph=np.cumsum(fr)/sr; ph*=round(ph[-1])/ph[-1]; return horn(np.r_[ph,ph])[len(ph):] # second pass, so the filters have settled
    for n,x in(('siren',sweep(1.5,2.9,1)),('yelp',sweep(.14,.19,12))):
        y=x.copy()
        for d,g,f in((.021,.35,2600),(.047,.28,2200),(.083,.2,1800),(.131,.15,1500),(.19,.1,1200)): y+=g*lp(np.roll(x,int(d*sr)),f)
        save(n,level(y,-16))

if __name__=='__main__': engines(); tyres(); world(); powerups(); siren()
