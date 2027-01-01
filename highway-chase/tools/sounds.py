# Synthesises every sound. Loops are built from whole cycles so they repeat cleanly.
import numpy as np,wave
sr=32000; O='../sounds/'; rng=np.random.default_rng(3)
def filt(x,lo=0,hi=1e9):
    X=np.fft.rfft(x); f=np.fft.rfftfreq(len(x),1/sr); return np.fft.irfft(X/(1+(f/hi)**4)*((f/(lo+1e-9))**4/(1+(f/(lo+1e-9))**4) if lo else 1),len(x))
def save(n,x,g=.85):
    x=x/abs(x).max()*g; w=wave.open(O+n,'wb'); w.setparams((1,2,sr,len(x),'NONE','')); w.writeframes((x*32767).astype('<i2').tobytes()); w.close()
def T(s): return np.arange(int(sr*s))/sr
t=T(2); f=45 # V8 burble at 45 Hz firing base; pitched in game
e=sum(a*np.sin(2*np.pi*f*h*t+p) for h,a,p in((.5,.75,.3),(1,1,0),(1.5,.55,1.1),(2,.75,.4),(2.5,.3,2),(3,.45,.9),(4,.38,.2),(5,.2,1),(6,.2,2.2),(8,.12,.7)))
b=filt(rng.normal(size=len(t)),60,700); b/=b.std(); e=np.tanh(1.5*e*(1+.18*np.sin(2*np.pi*f/4*t)))+.28*b*(.6+.4*np.sin(2*np.pi*f*t)); save('engine.wav',filt(e,25,1900))
t=T(4); fr=820+430*np.sin(2*np.pi*.5*t-np.pi/2); ph=np.cumsum(fr)/sr; ph*=round(ph[-1])/ph[-1]; s=np.tanh(2*np.sin(2*np.pi*ph)+.5*np.sin(4*np.pi*ph)); s=filt(s,450,3000); d=int(.11*sr); save('siren.wav',s+.3*np.roll(s,d)+.15*np.roll(s,2*d),.7)
t=T(1); n=rng.normal(size=len(t)); sq=sum(np.sin(2*np.pi*q*t+1.8*np.sin(2*np.pi*m*t)) for q,m in((940,7),(1183,11),(1410,5))); save('skid.wav',.55*sq+.5*filt(n,700,2600)/filt(n,700,2600).std(),.7)
t=T(3); n=rng.normal(size=len(t)); save('wind.wav',filt(n,90,650)*(1+.25*np.sin(2*np.pi*t/1.5)),.7)
for k in(1,2):
    t=T(.9); n=rng.normal(size=len(t)); c=filt(n,0,1400)*np.exp(-t*(9+k))*5+np.sin(2*np.pi*(70-k*8)*t*np.exp(-t))*np.exp(-t*10)*1.6+sum(np.sin(2*np.pi*q*k**.3*t)*np.exp(-t*w)*.16 for q,w in((431,7),(767,9),(1291,11),(2113,16),(3307,20))); save(f'hit{k}.wav',np.tanh(c))
t=T(1); n=rng.normal(size=len(t)); save('scrape.wav',filt(n,900,5200)*(1+.5*np.sin(2*np.pi*23*t)),.6)
