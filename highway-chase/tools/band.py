# A small studio for music.py: plays real recorded instruments (all CC0, see recordings/CREDITS.md) from written notes.
# The instrument recordings are too big for this repository. fetch() downloads them from GitHub once, about 3 GB.
import glob,os,re,subprocess,sys
import numpy as np, soundfile as sf
from scipy.signal import butter,sosfilt,lfilter,fftconvolve
from scipy.ndimage import map_coordinates
SR=44100; LIB=os.environ.get('BAND',os.path.expanduser('~/band-recordings')); rng=np.random.default_rng(7)
PACKS={'virtuosity_drums':['kickmic/kick','snaremic/snare','oh','room','perc/close'],'karoryfer.black-and-blue-basses':['darkblack/reg','darkblack/ghost','darkblack/stac'],
    'karoryfer.black-and-green-guitars':['black/ord','black/stac'],'karoryfer.bear-sax':[''],'VSCO-2-CE':None}
def fetch():
    os.makedirs(LIB,exist_ok=True)
    for p,dirs in PACKS.items():
        d=f'{LIB}/{p}'; git=lambda *a,**k: subprocess.run(['git','-C',d,*a],check=True,**k)
        if os.path.exists(d): continue
        subprocess.run(['git','clone','--depth','1','--filter=blob:none','--no-checkout',f'https://github.com/{"sgossner" if dirs is None else "sfzinstruments"}/{p}',d],check=True)
        git('sparse-checkout','set','--no-cone',*([f'/Samples/{q}/'.replace('//','/') for q in dirs] if dirs else ['/Brass/','/Keys/Organ/','/Strings/','/Percussion/'])); git('checkout','-q')
        if 'guitars' in p:   # this one marks its .wav files as text, and git then damages them: write them again exactly as stored
            for f in glob.glob(d+'/Samples/**/*.wav',recursive=True): open(f,'wb').write(git('cat-file','blob','HEAD:'+os.path.relpath(f,d),capture_output=True).stdout)

def db(v): return 10**(v/20)
def filt(x,f,kind,o=2): return sosfilt(butter(o,f,kind,fs=SR,output='sos'),x,axis=0)
def hp(x,f,o=2): return filt(x,f,'high',o)
def lp(x,f,o=2): return filt(x,f,'low',o)
def bell(x,f,g,q=1.0):  # boost or cut g dB around f
    a=10**(g/40); w=2*np.pi*f/SR; s=np.sin(w)/2/q; c=np.cos(w); return lfilter(np.array([1+s*a,-2*c,1-s*a])/(1+s/a),np.array([1+s/a,-2*c,1-s/a])/(1+s/a),x,axis=0)
def squeeze(x,thr=-18,ratio=3,ms=25,up=0):  # compressor
    k=np.exp(-1/(SR*ms/1000)); e=10*np.log10(lfilter([1-k],[1,-k],(x**2).mean(1))+1e-9); return x*db(np.minimum(0,(thr-e)*(1-1/ratio))+up)[:,None]
def drive(x,g): return np.tanh(x*db(g))/db(g)**.8
def room(x,secs=.9,pre=.012,dark=5000,seed=1):  # stereo room made of decaying noise
    r=np.random.default_rng(seed); n=int(secs*1.3*SR); t=np.arange(n)/SR; h=r.standard_normal((n,2))*np.exp(-6.9*t/secs)[:,None]; h=hp(lp(h,dark,1),220,1); h/=np.sqrt((h**2).sum(0)); d=int(pre*SR); y=np.zeros_like(x)
    w=np.stack([fftconvolve(x[:,c],h[:,c])[:len(x)] for c in(0,1)],1); y[d:]=w[:-d]; return y
def echo(x,secs,back=.35,n=4,dark=2600):
    y=np.zeros_like(x); d=int(secs*SR); z=x
    for k in range(1,n+1):
        z=lp(z,dark,1)*back
        if k*d<len(x): y[k*d:]+=z[:-k*d] if k%2 else z[:-k*d,::-1]
    return y
def wah(x,pos,lo=420,hi=2300,q=3.2):  # pos 0 (heel) to 1 (toe) for every sample; a bank of resonant filters that the pedal sweeps through
    n=14; fs=lo*(hi/lo)**(np.arange(n)/(n-1)); p=np.clip(pos,0,1)*(n-1); y=np.zeros_like(x)
    for k in range(n):
        w=np.clip(1-abs(p-k),0,1)
        if w.max()>0: b=fs[k]/q; y+=filt(x,[fs[k]-b/2,fs[k]+b/2],'band',1)*w[:,None]
    return y*2.2+x*.18

NOTE={'c':0,'c#':1,'db':1,'d':2,'d#':3,'eb':3,'e':4,'f':5,'f#':6,'gb':6,'g':7,'g#':8,'ab':8,'a':9,'a#':10,'bb':10,'b':11}
_files={}
def load(f):
    if f not in _files:
        x,sr=sf.read(f,always_2d=True); x=x-x.mean(0)
        if sr!=SR: i=np.arange(0,len(x)-1,sr/SR); x=np.stack([np.interp(i,np.arange(len(x)),c) for c in x.T],1)
        _files[f]=x
    return _files[f]
def start(x,share=.08): m=abs(x).max(1); return max(0,int(np.argmax(m>share*m.max()))-90)

class Tune:
    """A pitched instrument. pat finds its files and names the note (n), octave (o), loudness (v) and take (r)."""
    def __init__(s,path,pat,octave,loud=None,share=.08,norm=True):
        s.take=0; s.share=share; s.norm=norm; s.notes={}
        for f in sorted(glob.glob(f'{LIB}/{path}')):
            m=re.search(pat,'/'+os.path.basename(f),re.I)
            if not m: continue
            g=m.groupdict(); s.notes.setdefault(12*(int(g['o'])+1+octave)+NOTE[g['n'].lower()],{}).setdefault(min(loud.index(g['v']) if g.get('v') in (loud or []) else 99,len(loud or [0])-1),[]).append(f)
        assert s.notes,path; s.loud=loud
    def play(s,midi,vel,secs,rel=.05,att=0.0,bend=None):
        """One note as stereo sound. bend: semitones at each moment, as a function of seconds."""
        key=min(s.notes,key=lambda k:(abs(k-midi),k)); lay=s.notes[key]; want=vel*(len(s.loud or [0])-.01); L=min(lay,key=lambda k:abs(k+.5-want)); s.take+=1; x=load(lay[L][s.take%len(lay[L])]); x=x[start(x,s.share):]
        n=int((secs+rel)*SR); t=np.arange(n)/SR; st=(midi-key)+(bend(t) if bend else 0)*np.ones(n); i=np.cumsum(2**(st/12)); keep=i<len(x)-3; i=i[keep]; n=len(i)
        y=np.stack([map_coordinates(x[:int(i[-1])+4,c],[i],order=3,mode='nearest') for c in range(x.shape[1])],1)
        if y.shape[1]==1: y=np.repeat(y,2,1)
        if s.norm: y/=np.sqrt((y[:int(.25*SR)]**2).mean())*6+1e-9   # the packs are recorded at very different levels
        e=np.ones(n); a=int(att*SR); h=int(secs*SR)
        if a: e[:a]=np.linspace(0,1,a)[:n]**1.5
        if n>h: e[h:]*=np.exp(-np.arange(n-h)/SR/(rel/4.5))
        f=min(300,n); e[-f:]*=np.linspace(1,0,f); return y*e[:,None]*vel**1.3
class Hit:
    """A drum or other unpitched thing, as one or more microphones that heard the same strokes."""
    def __init__(s,mics,pat,layers=None,share=.08):  # mics: {path: level}; layers: how many loudness steps
        s.mics=mics; s.pat=pat; s.take=0; s.share=share; s.files=[sorted(f for f in glob.glob(f'{LIB}/{m}/*') if re.search(pat,f)) for m in mics]; assert all(s.files),(mics,pat)
        num=lambda f:int((re.search(r'vl(\d+)',f) or re.search(r'_v(\d)',f) or [0,1])[1]); s.num=[[num(f) for f in q] for q in s.files]; s.top=max(s.num[0])
    def play(s,vel,cut=None,pitch=0.0):
        s.take+=1; want=max(1,min(s.top,round(vel*s.top+.2))); out=None
        names=[f for f,n in zip(s.files[0],s.num[0]) if abs(n-want)<=(1 if s.top>6 else 0)] or s.files[0]; k=s.files[0].index(names[s.take%len(names)])
        for q,g in zip(s.files,s.mics.values()):
            x=load(q[min(k,len(q)-1)]); x=np.repeat(x,2,1) if x.shape[1]==1 else x
            if out is None: at=start(x,s.share); pk=abs(x).max()
            x=x[at:]*g; 
            if out is None: out=x.copy()
            else: m=min(len(out),len(x)); out=out[:m]+x[:m]
        out=out/pk
        if pitch: i=np.arange(0,len(out)-2,2**(pitch/12)); out=np.stack([np.interp(i,np.arange(len(out)),c) for c in out.T],1)
        if cut: n=min(len(out),int((cut+.06)*SR)); h=min(n,int(cut*SR)); out=out[:n].copy(); out[h:]*=np.linspace(1,0,n-h)[:,None]**2
        f=min(400,len(out)); out=out.copy(); out[-f:]*=np.linspace(1,0,f)[:,None]; return out*vel**1.1

class Song:
    """Collects sounds on named tracks. A looping song is laid down twice and the second pass is kept, so its end runs into its start."""
    def __init__(s,bpm,bars,swing=.5,loop=True,tail=0.0): s.step=60/bpm/4; s.bars=bars; s.swing=swing; s.loop=loop; s.len=int(round(bars*16*s.step*SR)); s.total=s.len*2 if loop else s.len+int(tail*SR); s.tracks={}
    def at(s,bar,step): k=int(step//2)*2; f=step-k; return (bar*16+k+(f*2*s.swing if f<=1 else 2*s.swing+(f-1)*2*(1-s.swing)))*s.step  # swing moves every second sixteenth
    def put(s,track,secs,x,gain=0.0,pan=0.0,loose=.003):
        t=s.tracks.setdefault(track,np.zeros((s.total,2))); a=(pan+1)*np.pi/4; x=x*db(gain)*np.array([np.cos(a),np.sin(a)])*1.414; i=int((secs+rng.normal(0,loose))*SR)
        for o in((-s.len,0,s.len) if s.loop else (0,)):
            q=i+o; u=x[max(0,-q):]; q=max(0,q); u=u[:max(0,s.total-q)]; t[q:q+len(u)]+=u
    def done(s,x): return x[s.len:] if s.loop else x
    def secs(s,steps): return steps*s.step
def hits(line): return [(k,{'X':1.0,'x':.78,'o':.55,'.':0,'-':.34,'g':.24}[c]) for k,c in enumerate(line.replace(' ','').replace('|','')) if c!='.']  # drum line: X loud, x normal, o soft, - and g ghost
def loudness(x):  # rough LUFS: K-weighted, quiet moments left out
    y=hp(bell(x,2500,3.5,.5),60); n=int(.4*SR); p=np.array([(y[i:i+n]**2).mean(0).sum() for i in range(0,len(y)-n,n//2)]); p=p[p>1e-7]; p=p[p>p.mean()*.1]; return -.7+10*np.log10(p.mean())
def write(f,x,q=4):
    subprocess.run(['ffmpeg','-y','-v','error','-f','f32le','-ar',str(SR),'-ac','2','-i','-','-map_metadata','-1','-fflags','+bitexact','-flags:a','+bitexact','-c:a','libvorbis','-q:a',str(q),f],input=x.astype('<f4').tobytes(),check=True)
