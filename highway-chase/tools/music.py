# Writes all music and menu sounds in ../music. Every sound is a real instrument recording (see recordings/CREDITS.md); the tunes are original.
# Run from this folder: python music.py [menu chase_gold chase_night win lose taps]   Needs ffmpeg, about 3 GB of disk and `pip install numpy scipy soundfile`.
# One tune ties it together: HOOK. The chases play it on brass or muted trumpet, the menu plays it slowly, and winning and losing each end it their own way.
import sys
from band import *
OUT='../music/'

class Band:
    def __init__(s):
        v='virtuosity_drums/Samples/'; kit=lambda d,pat,a,b,c: Hit({v+a[0]+d:a[1],v+'oh/'+d:b,v+'room/'+d:c},pat)
        s.kick=kit('kick','snon',('kickmic/',1),.5,.5); s.snare=kit('snare','_center_',('snaremic/',1),.8,.6); s.rim=kit('snare','_rimshot_',('snaremic/',1),.8,.7); s.stick=kit('snare','crossstick',('snaremic/',1),.5,.4)
        oh=lambda d,pat: Hit({v+'oh/'+d:1},pat); s.hat=oh('hh','closed'); s.half=oh('hh','half'); s.open=oh('hh','open'); s.foot=oh('hh','pedal'); s.ride=oh('ride','ride_ride'); s.bell=oh('ride','bell'); s.crash=oh('crash','crash_crash')
        s.tom1=Hit({v+'oh/htom':1,v+'room/htom':.5},'center'); s.tom2=Hit({v+'oh/ltom':1,v+'room/ltom':.5},'center')
        pc=lambda d,pat='': Hit({v+'perc/close/'+d:1},pat); s.conga=pc('conga','HitN'); s.slap=pc('conga','HitHM'); s.tumba=pc('tumba'); s.tamb=pc('tambourine'); s.cabasa=pc('cabasa'); s.shaker=pc('shaker'); s.vibraslap=pc('vibraslap','71_127'); s.cowbell=pc('cowbell'); s.triangle=pc('triangle'); s.claves=pc('claves')
        k='karoryfer.'; s.bass=Tune(k+'black-and-blue-basses/Samples/darkblack/reg/*',r'_(?P<n>[a-g]b?)(?P<o>\d)_(?P<v>p|mp|mf|f)_',-1,['p','mp','mf','f']); s.bstac=Tune(k+'black-and-blue-basses/Samples/darkblack/stac/*',r'_(?P<n>[a-g]b?)(?P<o>\d)_',-1); s.ghost=Tune(k+'black-and-blue-basses/Samples/darkblack/ghost/*',r'_(?P<n>[a-g]b?)(?P<o>\d)_',-1)
        s.gtr=Tune(k+'black-and-green-guitars/Samples/black/ord/*',r'_(?P<n>[a-g]b?)(?P<o>\d)_(?P<v>p|mf|f)_',-1,['p','mf','f']); s.chick=Tune(k+'black-and-green-guitars/Samples/black/stac/*',r'_(?P<n>[a-g]b?)(?P<o>\d)_',-1)
        s.bari=Tune(k+'bear-sax/Samples/*',r'/(?P<n>[a-g]b?)(?P<o>\d)_vl4',1); s.baril=Tune(k+'bear-sax/Samples/*',r'/(?P<n>[a-g]b?)(?P<o>\d)_looped_f',1)
        p=r'_(?P<n>[A-G]#?)(?P<o>\d)_v(?P<v>\d)'; b='VSCO-2-CE/Brass/'; q='VSCO-2-CE/Strings/'
        s.tpt=Tune(b+'Trumpet/stac/*',p,1,['1','2','3']); s.tptl=Tune(b+'Trumpet/sus/*',p,1,['1','3']); s.tptv=Tune(b+'Trumpet/susvib/*',p,1,['1','2']); s.mute=Tune(b+'Trumpet/harmonM-sus/*',p,1,['1','3'])
        s.tbn=Tune(b+'Tenor Trombone/stac/*',p,1,['1','2','3','4']); s.tbnl=Tune(b+'Tenor Trombone/sus/*',p,1,['1','2','3'])
        s.fiddles=Tune(q+'Violin Section/susVib/*',p,1,['1','2'],.25); s.violas=Tune(q+'Viola Section/susvib/*',p,1,['1','2'],.25); s.cellos=Tune(q+'Cello Section/susvib/*',p,1,['1','2'],.2); s.shiver=Tune(q+'Violin Section/Trem/*',p,1,['1','2'],.2)
        s.spic=Tune(q+'Violin Section/Spic/*',p,1,['1','2'],.3); s.vspic=Tune(q+'Viola Section/spic/*',p,1,['1','2'],.3); s.cspic=Tune(q+'Cello Section/spic/*',p,1,['1','2'],.3)

B=Band()
E1,G1,A1,Bb1,B1,C2,D2,E2,G2,A2=28,31,33,34,35,36,38,40,43,45
# the hook in E minor: (bar, sixteenth, length in sixteenths, note, loudness)
HOOK=[(0,0,3,71,.85),(0,3,5,76,1),(0,10,1,74,.7),(0,11,1,76,.8),(0,12,4,79,1),(1,0,3,78,.9),(1,3,3,74,.8),(1,6,2,71,.75),(1,8,7,73,.85),
      (2,0,3,71,.85),(2,3,5,76,1),(2,10,1,74,.7),(2,11,1,76,.8),(2,12,4,81,1),(3,0,3,79,.95),(3,3,3,78,.9),(3,6,2,74,.8),(3,8,8,76,1)]

def drum(s,track,d,bar,line,gain=0,pan=0,cut=None,pitch=0.0,push=1.0):
    for k,v in hits(line): s.put(track,s.at(bar,k),d.play(min(1,v*push*rng.uniform(.92,1.06)),cut,pitch),gain,pan)
def horns(s,track,bar,step,length,notes,vel,gain=0,fall=0.0):  # a tight brass section: trumpets on top, trombones below
    secs=s.secs(length)*.92; short=secs<.34
    for k,m in enumerate(sorted(notes,reverse=True)):
        low=m<62; i=(B.tbn if low else B.tpt) if short else (B.tbnl if low else B.tptl); bend=(lambda t:-fall*np.clip((t-secs*.55)/(secs*.45),0,1)**2) if fall else None
        s.put(track,s.at(bar,step)-.008,i.play(m,vel,secs,.07,bend=bend),gain-1.5*(len(notes)>2),[-.35,.3,-.15,.4,0][k%5],.005)
def line(s,track,inst,notes,bar,gain=0,pan=0,up=0,long=None,rel=.07,hold=.95,vib=0.0):
    for b,k,n,m,v in notes:
        secs=s.secs(n)*hold; i=long if long and secs>.3 else inst; s.put(track,s.at(bar+b,k)-.004,i.play(m+up,v,secs,rel,bend=(lambda t:vib*np.sin(2*np.pi*5.3*t)*np.clip(t-.25,0,.5)*2) if vib else None),gain,pan)
def bassline(s,bar,notes,up=0,gain=0,track='bass'):
    for k,n,m,v in notes: s.put(track,s.at(bar,k),(B.ghost if v<.3 else B.bass).play(m+up,max(v,.4),s.secs(n)*.9,.04),gain-(6 if v<.3 else 0),0,.002)
def scratch(s,bar,pat,chord,gain=0,pan=-.35,track='wah'):  # x = ringing chord, c = choked strum, . = rest
    for k,c in enumerate(pat.replace(' ','')):
        if c=='.': continue
        for j,m in enumerate(chord if k%2==0 else chord[::-1]): s.put(track,s.at(bar,k)+j*.006,B.chick.play(m,.85 if c=='x' else .6,(.16 if c=='x' else .028),.05 if c=='x' else .018),gain-(0 if c=='x' else 5),pan,.002)
def pad(s,track,inst,bar,bars,notes,vel,gain=0,pan=0,early=.12,att=.25):
    for m in notes: s.put(track,s.at(bar,0)-early,inst.play(m,vel,bars*16*s.step+early*.5,.35,att),gain,pan)
def fill(s,bar,kind=0):
    for k,d,v in [[(8,B.snare,.6),(9,B.snare,.5),(10,B.snare,.7),(11,B.tom1,.8),(12,B.tom1,.75),(13,B.tom2,.8),(14,B.tom2,.9),(15,B.tom2,.95)],[(10,B.snare,.8),(12,B.snare,.7),(13,B.snare,.8),(14,B.rim,.9),(15,B.rim,1)],[(6,B.tom1,.8),(8,B.snare,.9),(9,B.snare,.5),(11,B.tom1,.8),(12,B.snare,.9),(14,B.tom2,.9),(15,B.tom2,.8)]][kind]: s.put('drums',s.at(bar,k),d.play(v),-1,0)

def mix(s,parts):  # parts: {track: (effects, loudness)}; every track reaches its effects at the same level and leaves at the one asked for
    out=0
    for t,(f,level) in parts.items(): x=s.tracks[t]; y=f(x*db(-18-loudness(s.done(x)))); out=out+y*db(level-loudness(s.done(y)))
    return out
t_=lambda x:np.arange(len(x))/SR
def d_bus(x): y=squeeze(hp(x,32),-20,3.5,18,4); return drive(bell(bell(y,75,4),380,-3.5),4)*.62+room(x,.55,.006,6500)*.16
def b_bus(x): y=squeeze(hp(x,35),-20,4,35,5); return bell(y,80,1.5)*.55+hp(drive(y,14),240,1)*.24    # the added edge is what a phone speaker can play
def w_bus(s,rate): # the pedal rocks once every half beat, a little differently each bar
    def f(x):
        t=np.arange(len(x))/SR/s.step; p=.5-.5*np.cos(2*np.pi*t/rate); p=.15+.75*p*(.8+.2*np.sin(2*np.pi*t/64)); y=wah(hp(drive(x,6),260),p,480,2500); return squeeze(y,-20,3,20,3)*.85+room(y,.7,.01,4200,3)*.14
    return f
def g_bus(x): y=squeeze(hp(x,110),-20,3,30,3); return drive(bell(y,2400,3),7)*.55+room(y,1.0,.015,4200,4)*.22
def h_bus(x): y=squeeze(hp(x,130),-18,2.5,30,2); return bell(drive(bell(y,1500,2),3),6500,1.5)*.8+room(y,1.25,.022,5200,5)*.30
def s_bus(x): y=hp(x,190); return bell(y,3000,1.5)*.9+room(y,1.7,.02,5500,6)*.42
def p_bus(x): y=hp(x,150); return squeeze(y,-20,2.5,15,2)*.8+room(x,.8,.008,5000,7)*.18
def glue(x,g=0): return lp(drive(x,1.5+g),13500,1)

# ------------------------------------------------------------------ the chase at golden hour: brassy 1970s funk
GOLD_A=[[(0,2,E1,1),(2,1,E1,.2),(3,1,E1,.75),(6,1,D2,.8),(7,2,E2,.95),(10,1,B1,.8),(11,1,D2,.75),(13,1,B1,.2),(14,1,G1,.8),(15,1,G1+1,.75)],
        [(0,2,A1,1),(2,1,A1,.2),(3,1,A1,.75),(6,1,G2,.75),(7,2,A2,.9),(10,1,E2,.8),(11,1,G2-1,.75),(13,1,D2,.7),(14,1,B1,.8),(15,1,D2,.85)]]
def groove(s,bar,k,hot=False):
    drum(s,'drums',B.kick,bar,['X..x..x...x..-..','X..x..x..gX....o'][k%2],0); drum(s,'drums',B.rim if hot else B.snare,bar,['....X..g.g..X..g','....X..g.g..X.o.'][k%2],-1)
    drum(s,'drums',B.hat,bar,['X-o-x-o-X-o-x-..','X-o-x-o-X-o-x-o-'][k%2],-9,.25,.16)
    if k%2==0: drum(s,'drums',B.open,bar,'..............x.',-10,.25,.17)
def hand_drums(s,bar,k,gain=-7):
    drum(s,'perc',B.conga,bar,['..o...xx..o...x.','..o...xx..o.x.x.'][k%2],gain,.45); drum(s,'perc',B.slap,bar,'o...x...o...x...',gain-3,.45); drum(s,'perc',B.tumba,bar,['........xx......','...x....xx......'][k%2],gain,.6)
def chase_gold():
    s=Song(117,32,.535)
    for bar in range(32):
        k=bar%8; part='AABC'[bar//8]; last=k==7
        if part=='C' and k<4:   # the break: drums and hands alone, then everything climbs back in
            drum(s,'drums',B.kick,bar,'X..x......x.....',0); drum(s,'drums',B.snare,bar,'....X..g.g..X..g',-1); drum(s,'drums',B.cowbell,bar,'x...x...x...x...',-15,-.3)
        elif last: drum(s,'drums',B.kick,bar,'X..x..x.........',0); drum(s,'drums',B.snare,bar,'....X...',-1); drum(s,'drums',B.hat,bar,'X-o-x-',-9,.25,.16); fill(s,bar,(bar//8)%3)
        else: groove(s,bar,bar,part=='B')
        hand_drums(s,bar,bar,-5 if part=='C' else -7)
        root=0
        if part=='B': root=[5,5,5,5,8,8,7,7][k] if k<8 else 0
        riff=GOLD_A[bar%2] if part!='B' else [(0,2,E1,1),(2,1,E1,.2),(3,1,E1,.75),(6,1,D2,.8),(7,2,E2,.95),(10,1,B1,.8),(11,1,D2,.75),(14,1,E2,.8),(15,1,D2,.7)]
        if part=='C' and k<4: riff=[(0,2,E1,1),(6,1,D2,.7),(7,2,E2,.9)] if k%2==0 else [(0,2,E1,1),(10,1,G1,.8),(11,1,A1,.8),(12,1,Bb1,.85),(13,1,B1,.9),(14,2,D2,.9)]
        if part=='C' and k>=4: riff=[(q,1,E1+[0,1,3,5][k-4]+(12 if q%4==2 else 0),.95 if q%4==0 else .75) for q in range(0,16,2)]   # climbing
        bassline(s,bar,riff,root)
        # guitars: wah on the left, a low riff on the right that doubles the bass an octave up
        ch=[55,59,62] if part!='B' else [[60,64,67],[60,64,67],[60,64,67],[60,64,67],[58,64,67],[58,64,67],[57,62,63],[57,62,63]][k]
        if bar%2 and part!='B': ch=[55,61,64]
        if not(part=='C' and k<2): scratch(s,bar,['c.xc.cx.c.xxc.xc','c.xc.cx.cxc.x.cc'][bar%2] if part!='C' else 'cccccccccccccxxx',ch)
        if part in 'AC' and not(part=='C' and k<4):
            for q,n,m,v in riff:
                if v>.3: s.put('gtr',s.at(bar,q),B.gtr.play(m+12+root,v*.85,s.secs(n)*.8,.05),-3,.35)
        if bar>=8: drum(s,'tamb',B.tamb,bar,'-.-.x.-.-.-.x.-.',-9,-.5,.12)
        # brass and strings
        if part=='A' and bar<8 and k in(1,3,5,7): horns(s,'horns',bar,6,1,[67,71,74,62],.85); horns(s,'horns',bar,7,3 if k!=7 else 6,[69,73,76,64],1,fall=3 if k==7 else 0)
        if part=='B':
            st=[(0,1,.9),(3,1,.8),(6,2,1)] if k%2==0 else [(4,1,.8),(7,1,.8),(10,4,1)]
            for q,n,v in st: horns(s,'horns',bar,q,n,[[72,67,64,57],[72,67,64,57],[74,69,66,57],[72,67,64,57],[74,70,64,60],[74,70,64,60],[74,69,63,59],[74,69,63,59]][k],v)
        if part=='C' and k>=4:
            for q in(0,3,6,10,12,14): horns(s,'horns',bar,q,1 if q!=14 else 2,[n+[0,1,3,5][k-4] for n in(64,67,71,59)],.75+.06*(k-4))
    for o in(8,12):  # the hook, by trumpets in octaves with trombones, over the second A
        line(s,'horns',B.tpt,HOOK,o,0,-.25,long=B.tptl); line(s,'horns',B.tpt,HOOK,o,-2,.25,-12,long=B.tptl); line(s,'horns',B.tbn,HOOK,o,-2,.1,-12,long=B.tbnl)
    for bar in range(8,16): line(s,'bari',B.bari,[(0,k,n,m+12,v) for k,n,m,v in GOLD_A[bar%2] if v>.3],bar,-4,-.1)
    for bar,notes in((8,[76]),(12,[78]),(16,[76,72]),(18,[78,72]),(20,[79,76]),(22,[75,71])): pad(s,'strings',B.fiddles,bar,4 if bar<16 else 2,notes,.7,-6,-.3); pad(s,'strings',B.violas,bar,4 if bar<16 else 2,[m-12 for m in notes],.7,-7,.35)
    for j,m in enumerate((76,77,79,81)): s.put('strings',s.at(28+j,0)-.1,B.shiver.play(m,.55+.12*j,16*s.step,.2,.1),-5+j,-.2); s.put('strings',s.at(28+j,0)-.1,B.shiver.play(m-5,.55+.12*j,16*s.step,.2,.1),-6+j,.3)
    for b in(0,8,16): s.put('drums',s.at(b,0),B.crash.play(.85),-7,-.3)
    for b in(0,16,24): s.put('perc',s.at(b,8 if b==24 else 0),B.vibraslap.play(.9),-9,.1)
    return s,{'drive':{'drums':(d_bus,-17),'bass':(b_bus,-18.5),'perc':(p_bus,-26)},'riff':{'wah':(w_bus(s,4),-23),'gtr':(g_bus,-25),'tamb':(p_bus,-32)},'brass':{'horns':(h_bus,-18.5),'bari':(h_bus,-25),'strings':(s_bus,-25)}}

# ------------------------------------------------------------------ the chase at night: a cold pulse, low strings, a muted trumpet far away
def chase_night():
    s=Song(124,32,.5)
    D=lambda bar:[0,0,0,0,-2,-2,-4,-4][bar%8] if 8<=bar<24 else [0,0,0,0,3,3,1,1][bar%8] if bar>=24 else 0   # where the harmony sits, from E
    for bar in range(32):
        k=bar%8; part='ABBC'[bar//8]; r=D(bar)
        drum(s,'drums',B.kick,bar,['X.....x...x.....','X.....x..x......'][bar%2],0); drum(s,'drums',B.snare if part!='A' else B.stick,bar,['....X.......X...','....X..g....X..g'][bar%2],-1)
        if k==7: fill(s,bar,(bar//8+1)%3)
        elif part=='A': drum(s,'drums',B.hat,bar,'x-o-x-o-x-o-x-o-',-10,.25,.10)
        else: drum(s,'drums',B.ride,bar,'X.x.X.xoX.x.X.xo',-11,.3); drum(s,'drums',B.foot,bar,'....x.......x...',-12,.25)
        drum(s,'perc',B.tumba,bar,'x..o..x....x..o.',-7,-.45); drum(s,'perc',B.conga,bar,'....-.o...-...xo',-8,-.5); 
        if part!='A': drum(s,'tamb',B.shaker,bar,'x-o-x-o-x-o-x-o-',-13,.5,.11)
        for q in range(16):   # the engine of it: straight sixteenths on one note, breaking off upward at the end of each second bar
            m=E1+r+(12 if q in(3,11) else 0); v=[1,.5,.7,.6][q%4]
            if bar%2 and q>=12: m=[E1,G1,A1,Bb1][q-12]+r
            s.put('bass',s.at(bar,q),B.bstac.play(m,v,s.step*.85,.03),0,0,.002)
        for q,c in enumerate('x.xx.x.xx.xx.x.x'):
            if c=='x': s.put('gtr',s.at(bar,q),B.chick.play(E2+r+(7 if q in(3,10) else 12 if q in(7,13) else 0),.75,.07,.03),-4,.4 if q%2 else -.4)
        # strings: a saw of short notes, a third that will not settle
        ost=[64,67,71,67,65,67,71,67] if part!='C' else [76,71,67,71,75,71,67,71]
        for q in range(16):
            if part!='A' or bar>=4:
                m=ost[q%8]+r; s.put('spic',s.at(bar,q)-.02,(B.vspic if m<67 else B.spic).play(m,.9 if q%4==0 else .55,.16,.06),-5,-.3 if q%2 else .3); 
                if q%2==0: s.put('spic',s.at(bar,q)-.02,B.cspic.play(m-12,.8 if q%4==0 else .5,.18,.06),-6,.15)
        if k in(3,7) and part!='A': horns(s,'horns',bar,10,1,[64+r,59+r,52+r],.8); horns(s,'horns',bar,12,4,[65+r,60+r,53+r],1,fall=2)
        if part=='C': 
            for q in(0,6): horns(s,'horns',bar,q,1,[67+r,64+r,59+r,52+r],.9)
    for o in(8,12): line(s,'mute',B.mute,[(b,q,n,m,v) for b,q,n,m,v in HOOK],o,0,-.1,0,rel=.12,vib=.18) if o==8 else line(s,'mute',B.mute,[(0,0,6,76,.9),(0,6,10,74,.8),(1,0,6,72,.85),(1,6,10,69,.9),(2,0,6,67,.9),(2,6,10,63,.85),(3,0,14,71,.9)],o,0,-.1,0,rel=.15,vib=.2)
    for o in(16,): line(s,'mute',B.mute,HOOK,o,0,-.1,rel=.12,vib=.18); line(s,'horns',B.tbn,HOOK,o,-3,.2,-24,long=B.tbnl)
    for bar,n,notes in((0,8,[52]),(8,4,[59,64]),(12,2,[57,62]),(14,2,[55,60]),(16,4,[59,64]),(20,2,[57,62]),(22,2,[55,60]),(24,4,[64,71]),(28,2,[67,74]),(30,2,[65,72])): pad(s,'strings',B.cellos,bar,n,[notes[0]],.7,-4,.25); pad(s,'strings',B.violas if notes[-1]<66 else B.fiddles,bar,n,[notes[-1]],.7,-6,-.25)
    for j,m in enumerate((76,76,79,77)): s.put('strings',s.at(24+2*j,0)-.1,B.shiver.play(m,.7,32*s.step,.3,.3),-4,-.2)
    for b in(8,16,24): s.put('drums',s.at(b,0),B.crash.play(.8),-8,-.3)
    s.put('perc',s.at(0,0),B.vibraslap.play(.8),-10,.2); s.put('perc',s.at(16,0),B.vibraslap.play(.8),-10,.2)
    return s,{'drive':{'drums':(d_bus,-18),'bass':(b_bus,-18),'perc':(p_bus,-26)},'riff':{'gtr':(lambda x:(lambda y:y+echo(y,s.step*3,.4))(g_bus(x)),-25),'spic':(s_bus,-23),'tamb':(p_bus,-33)},'brass':{'horns':(h_bus,-21),'mute':(lambda x:(lambda y:y*.9+echo(y,s.step*6,.38)*.8)(h_bus(x)),-19.5),'strings':(s_bus,-23.5)}}

# ------------------------------------------------------------------ the menu: parked on the shoulder, engine ticking as it cools
def menu():
    s=Song(88,24,.56); CH=[([55,59,62,66],E1),([55,59,61,66],A1),([55,59,62,66],E1),([55,59,61,66],A1),([55,59,64,67],C2),([54,57,62,66],B1),([55,57,60,64],A1),([57,62,63,67],B1)]
    for bar in range(24):
        ch,r=CH[bar%8]; k=bar%8; full=bar>=8
        drum(s,'drums',B.kick,bar,['X.....-.x.......','X......x..-.....'][bar%2],-1,push=.8); drum(s,'drums',B.stick,bar,['....x.......x...','....x.......x..g'][bar%2],-3)
        drum(s,'drums',B.hat,bar,'o-x-o-x-o-x-o-x-',-13,.25,.12); drum(s,'drums',B.foot,bar,'....o.......o...',-12,.25)
        if full: drum(s,'perc',B.shaker,bar,'x-o-x-o-x-o-x-o-',-14,.5,.13)
        drum(s,'perc',B.conga,bar,['......xo......x.','......xo..o...x.'][bar%2],-8,.45); drum(s,'perc',B.tumba,bar,['........x.......','...o....x.......'][bar%2],-7,.55)
        u=r+12 if r<E1+5 else r
        bassline(s,bar,[(0,5,r,.9),(6,1,r+7 if r<34 else r-5,.6),(7,3,r+12 if r<34 else r,.75),(11,1,r,.25),(14,1,r+10 if r<34 else r-2,.65),(15,1,r+12 if r<34 else r-1,.6)] if bar%2==0 else [(0,4,r,.9),(4,1,r,.2),(7,3,r,.8),(10,2,r+7 if r<34 else r-5,.7),(13,1,r+3,.55),(14,2,r+5,.65)],0,-1)
        for q,ln,v in ([(0,10,.65),(10,5,.5)] if bar%2==0 else [(2,6,.55),(10,2,.5),(13,3,.5)]):   # tremolo guitar
            for j,m in enumerate(ch): s.put('gtr',s.at(bar,q)+j*.016,B.gtr.play(m,v,s.secs(ln)*.95,.25),-6,-.3)
        if k in(1,3,5) and full: scratch(s,bar,'..........c.x.c.',ch[1:],-7,.45)
    line(s,'mute',B.mute,[(b,q,n,m,v*.8) for b,q,n,m,v in HOOK],8,0,.1,rel=.2,vib=.22)
    line(s,'mute',B.mute,[(0,0,6,79,.8),(0,6,2,78,.7),(0,8,8,76,.75),(1,0,6,74,.75),(1,6,10,69,.8),(2,0,3,72,.7),(2,3,3,71,.7),(2,6,10,69,.75),(3,0,3,67,.7),(3,3,3,69,.7),(3,6,8,71,.8)],12,0,.1,rel=.25,vib=.22)
    for b,(ch,r) in enumerate(CH):
        pad(s,'strings',B.cellos,16+b,1,[ch[0]],.5,-8,.3,.15,.35); pad(s,'strings',B.violas,16+b,1,[ch[2]],.5,-9,-.3,.15,.35); pad(s,'strings',B.fiddles,16+b,1,[ch[3]+12],.45,-11,0,.15,.4)
    line(s,'twang',B.gtr,[(0,0,6,52,.9),(0,6,2,55,.7),(0,8,8,57,.8),(1,0,3,55,.8),(1,3,13,49,.85),(2,0,6,52,.9),(2,6,2,55,.7),(2,8,8,59,.9),(3,0,16,57,.85),(4,0,6,60,.9),(4,6,2,59,.7),(4,8,8,55,.8),(5,0,16,54,.85),(6,0,6,57,.85),(6,6,2,55,.7),(6,8,8,52,.8),(7,0,14,51,.9)],16,0,.15,0,rel=.4)
    s.put('perc',s.at(0,0),B.vibraslap.play(.6),-15,-.2); s.put('drums',s.at(8,0),B.crash.play(.35),-12,-.3); s.put('drums',s.at(16,0),B.crash.play(.35),-12,-.3)
    trem=lambda x:x*(.62+.38*np.sin(2*np.pi*t_(x)/(s.step*2)))[:,None]
    return s,{'':{'drums':(d_bus,-20.5),'bass':(b_bus,-19),'perc':(p_bus,-27),'gtr':(lambda x:trem(g_bus(x)),-23),'wah':(w_bus(s,8),-29),'mute':(lambda x:(lambda y:y*.8+echo(y,s.step*6,.35)*.7)(h_bus(x)),-19.5),'strings':(s_bus,-26),'twang':(lambda x:(lambda y:y+echo(y,s.step*4,.3)*.7+room(y,1.9,.03,3800,8)*.25)(trem(g_bus(x))),-20)}}

# ------------------------------------------------------------------ how it ends
def win():
    s=Song(117,3,.53,False,2.6)
    fill(s,0,0); s.tracks['drums'][:]=np.roll(s.tracks['drums'],-int(s.secs(8)*SR),0)   # a half-bar fill leads straight in
    o=.5; B1_=lambda b,k:s.at(0,0)+(8+b*16+k)*s.step
    def brass(b,k,n,notes,v,fall=0.0):
        secs=s.secs(n)*.93
        for j,m in enumerate(sorted(notes,reverse=True)): i=(B.tbn if m<62 else B.tpt) if secs<.34 else (B.tbnl if m<62 else B.tptl); s.put('horns',B1_(b,k)-.008,i.play(m,v,secs,.1 if n<12 else .5,bend=(lambda t:-fall*np.clip((t-secs*.7)/(secs*.3),0,1)**2) if fall else None),0,[-.35,.3,-.1,.4,0][j%5],.005)
    for k,n,ch,v in((0,3,[71,67,62],.9),(3,5,[76,71,67,59],1),(10,1,[74,69,62],.8),(11,1,[76,71,64],.9),(12,4,[79,74,71,62],1)): brass(0,k,n,ch,v)
    for k,n,ch,v in((0,2,[78,74,69,62],.95),(3,2,[78,74,69,62],.95),(6,26,[80,76,71,64,59],1)): brass(1,k,n,ch,v)   # it ends in major
    for b,k,n,m,v in((0,0,2,E1,1),(0,3,3,E2,.9),(0,6,1,D2,.8),(0,7,2,E2,.9),(0,10,1,G1,.8),(0,11,1,A1,.8),(0,12,3,B1,.9),(1,0,2,D2,1),(1,3,2,D2,1),(1,6,24,E1,1)): s.put('bass',B1_(b,k),B.bass.play(m,v,s.secs(n)*.9,.3 if n>9 else .04)); s.put('bari',B1_(b,k),(B.baril if n>4 else B.bari).play(m+12,v*.9,s.secs(n)*.85,.2),-5)
    for b,k,d,v in((0,0,B.crash,.8),(0,0,B.kick,1),(0,3,B.kick,.8),(0,4,B.rim,.9),(0,6,B.kick,.8),(0,10,B.kick,.8),(0,12,B.rim,1),(1,0,B.kick,1),(1,0,B.rim,.9),(1,3,B.kick,1),(1,3,B.rim,1),(1,6,B.crash,1),(1,6,B.kick,1),(1,6,B.tom2,.9)): s.put('drums',B1_(b,k),d.play(v),-6 if d is B.crash else 0)
    for k,v in hits('X-o-x-o-X-o-x-o-'): s.put('drums',B1_(0,k),B.hat.play(v,.15),-9,.25)
    for k in range(6,30): s.put('perc',B1_(1,k),B.tamb.play(.9-.03*(k-6),.12),-11,-.4)
    for j,m in enumerate((52,59,64,68,73,76)): s.put('gtr',B1_(1,6)+j*.018,B.gtr.play(m,.85,2.6,.6),-5,.3)
    for m,i in((88,B.fiddles),(80,B.fiddles),(68,B.violas)): s.put('strings',B1_(1,6)-.15,i.play(m,.8,2.6,.7,.15),-6,-.2)
    s.put('perc',B1_(1,10),B.vibraslap.play(.9),-10,.3)
    return s,{'':{'drums':(d_bus,-18),'bass':(b_bus,-20),'horns':(h_bus,-17.5),'bari':(h_bus,-25),'gtr':(g_bus,-25),'strings':(s_bus,-24),'perc':(p_bus,-30)}}
def lose():
    s=Song(84,3,.5,False,3.2)
    steps=[(0,E2),(4,E2-1),(8,E2-2),(12,E2-3),(16,E2-4)]   # everything slides down the same four steps and lands low
    for k,m in steps:
        n=4 if k<16 else 20; a=s.at(0,k); s.put('bass',a,B.bass.play(m,.9,s.secs(n)*.95,.5 if n>9 else .05)); s.put('bari',a,B.baril.play(m+12,.8,s.secs(min(n,14))*.9,.5),-4,-.2)
        for q,g in((m+12,-3),(m+19,-6)): s.put('gtr',a,B.gtr.play(q,.8,s.secs(n)*.95,.5),g,.3)
        s.put('drums',a,B.kick.play(.8)); s.put('drums',a+s.secs(2),B.stick.play(.7),-4); s.put('drums',a,B.ride.play(.5),-11,.3)
    for a,n,m,v in((0,3,71,.85),(3,5,76,.95),(8,2,75,.8),(10,2,74,.8),(12,4,71,.8),(16,16,67,.85)): s.put('mute',s.at(0,a),B.mute.play(m,v,s.secs(n)*.96,.5 if n>9 else .12,bend=(lambda t:.2*np.sin(2*np.pi*5*t)*np.clip(t-.3,0,.5)*2-(2.5*np.clip((t-s.secs(16)*.55)/(s.secs(16)*.45),0,1)**2 if n>9 else 0))),0,.05)
    for j,m in enumerate((52,55,60,66)): s.put('horns',s.at(1,0),(B.tbnl if m<62 else B.tptl).play(m,.55,s.secs(13),.8,bend=lambda t:-1.0*np.clip((t-1.4)/.9,0,1)**2),-5,[-.3,.3,0,.2][j])
    for m in(48,55,64): s.put('strings',s.at(1,0)-.15,(B.cellos if m<56 else B.violas).play(m,.6,s.secs(17),.9,.3),-5,-.2)
    s.put('drums',s.at(1,0),B.crash.play(.5),-9,-.3); s.put('drums',s.at(1,0),B.tom2.play(.9),-3); s.put('perc',s.at(1,4),B.vibraslap.play(.9),-8,.2)
    return s,{'':{'drums':(d_bus,-20),'bass':(b_bus,-19),'horns':(h_bus,-22),'bari':(h_bus,-24),'mute':(lambda x:(lambda y:y*.9+echo(y,s.step*3,.32)*.6)(h_bus(x)),-18),'gtr':(g_bus,-22),'strings':(s_bus,-25),'perc':(p_bus,-29)}}

# ------------------------------------------------------------------ menu sounds: the same band, tapping along in the same key
def taps():
    def say(name,secs,put,wet=.10,gain=0):
        x=np.zeros((int(secs*SR),2))
        for at,y,g,p in put: y=y*db(g)*np.array([1-max(0,p)*.5,1+min(0,p)*.5]); i=int(at*SR); y=y[:len(x)-i]; x[i:i+len(y)]+=y
        x=hp(x,90); x=x+room(x,.5,.006,5500,11)*wet; n=int(.12*SR); x[-n:]*=np.linspace(1,0,n)[:,None]**2; x*=db(-3+gain)/abs(x).max(); save_wav(name,x)
    c=lambda m,v=.9,t=.05,r=.05:B.chick.play(m,v,t,r)*3; g=lambda m,v=.8,t=.5:B.gtr.play(m,v,t,.25)*3
    say('tap',.28,[(0,B.stick.play(.7),-4,0),(0,c(64),-3,0),(.004,c(71),-8,0)],gain=-5)
    say('back',.30,[(0,B.stick.play(.55),-5,0),(0,c(59),-3,0),(.05,c(52),-3,0)],gain=-5)
    say('pick',.30,[(0,B.claves.play(.5),-12,0),(0,c(67),-3,0),(.045,c(71),-4,0)],gain=-6)
    say('equip',1.1,[(0,B.rim.play(.8),-6,0)]+[(j*.022,g(m,.9,.6),-4,-.3+.15*j) for j,m in enumerate((52,59,62,66,71))]+[(0,B.tamb.play(.9),-10,.4)],.18,-4)
    say('unlock',1.7,[(0,B.tpt.play(71,.9,.10,.05)*3,-5,-.3),(0,B.tpt.play(64,.9,.10,.05)*3,-7,.3),(.13,B.tpt.play(74,.9,.10,.05)*3,-5,-.3),(.13,B.tpt.play(66,.9,.10,.05)*3,-7,.3),(.26,B.tptl.play(80,1,.75,.35)*3,-5,-.3),(.26,B.tptl.play(76,1,.75,.35)*3,-7,.3),(.26,B.tbnl.play(59,1,.75,.35)*3,-7,0),(0,B.snare.play(.5),-10,0),(.13,B.snare.play(.6),-10,0),(.26,B.rim.play(.9),-7,0),(.26,B.kick.play(.9),-7,0),(.26,B.crash.play(.6),-16,.2)]+[(.26+k*.064,B.tamb.play(.8,.05),-14-k,.4) for k in range(10)],.22,-3)
    say('start',1.25,[(0,B.rim.play(.9),-5,0),(0,B.kick.play(1),-3,0),(0,B.vibraslap.play(1),-5,.2)]+[(0,B.bass.play(28,1,.5,.3,bend=lambda t:7*np.clip(t/.35,0,1))*3,-3,0)]+[(j*.008,c(m,1,.14),-5,-.2) for j,m in enumerate((52,59,62,67))],.16,-2)
    say('pause',.5,[(0,B.stick.play(.7),-5,0),(0,B.bass.play(40,.9,.16,.08,bend=lambda t:-5*np.clip(t/.16,0,1))*3,-3,0)],gain=-4)
    say('resume',.5,[(0,B.bass.play(35,.9,.16,.08,bend=lambda t:5*np.clip(t/.16,0,1))*3,-3,0),(.12,B.stick.play(.8),-5,0)],gain=-4)
    say('coin',.35,[(0,B.triangle.play(.6,.18),-4,0),(0,B.cowbell.play(.35,.1),-12,0)],gain=-9)
def save_wav(name,x):
    sf.write(OUT+name+'.wav',x.mean(1) if name in('tap','back','pick','pause','resume','coin') else x,SR,subtype='PCM_16')

# ------------------------------------------------------------------ mixing down
def make(name,f,level=-16.0):
    s,stems=f(); got={k:s.done(glue(mix(s,p))) for k,p in stems.items()}; whole=sum(got.values()); g=db(level-loudness(whole)); pk=abs(whole*g).max()
    print(f'{name}: {len(whole)/SR:.1f} s, {loudness(whole):.1f} LUFS raw, gain {20*np.log10(g):+.1f} dB, peak {20*np.log10(pk):+.1f}; '+', '.join(f'{k or "all"} {loudness(x*g):.1f}' for k,x in got.items())+' | tracks '+', '.join(f'{t} {loudness(s.done(s.tracks[t])):.0f}' for t in s.tracks))
    soft=lambda x:np.where(abs(x)>.7,np.sign(x)*(.7+.27*np.tanh((abs(x)-.7)/.27)),x)
    if not s.loop: x=got['']*g; n=int(.05*SR); q=[i for i in range(0,len(x)-n,n) if np.sqrt((x[i:i+n]**2).mean())>db(-46)][-1]+n; f=int(.25*SR); got={'':got[''][:q]*np.minimum(1,np.arange(q)[::-1]/f)[:,None]}   # no silence before the menu music returns
    for k,x in got.items(): write(OUT+name+('_'+k if k else '')+'.ogg',soft(x*g),3)
if __name__=='__main__':
    fetch()
    os.makedirs(OUT,exist_ok=True); want=[a for a in sys.argv[1:] if a[0]!='-'] or ['menu','chase_gold','chase_night','win','lose','taps']
    for w in want: taps() if w=='taps' else make(w,globals()[w],-17 if w=='menu' else -15 if w in('win','lose') else -16)
