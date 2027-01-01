# Repaints the police car for the menu's unlockable skins, on the same model and texture layout.
# usage: python skins.py <skin|all> <outdir>      e.g. python skins.py all ../models/skins
# It runs cars.py with the police livery swapped, so rerun it after changing the police car there.
import os,shutil,subprocess,sys,tempfile
HERE=os.path.dirname(os.path.abspath(__file__))
WHITE='(.74,.73,.69)'
SKINS=dict(  # body, doors, roof, (height, half width, colour) stripes, door text, text colour, boot text colour
 sheriff=dict(body='(.018,.070,.040)',doors='(.70,.64,.48)',roof='(.70,.64,.48)',stripes=[(.56,.016,'(.62,.36,.05)')],text='SHERIFF',ink='(.03,.09,.05)',boot='(.70,.64,.48)'),
 trooper=dict(body='(.016,.036,.085)',doors=None,roof=WHITE,stripes=[(.665,.052,'(.74,.42,.04)'),(.590,.010,'(.74,.73,.69)')],text='STATE TROOPER',ink='(.74,.73,.69)',boot='(.74,.42,.04)'),
 unmarked=dict(body='(.150,.060,.022)',doors=None,roof='(.030,.022,.018)',stripes=[],text=None,ink=None,boot=None),
 bicentennial=dict(body='(.72,.71,.67)',doors=None,roof='(.72,.71,.67)',stripes=[(.700,.034,'(.42,.030,.025)'),(.615,.034,'(.020,.060,.230)')],text='POLICE',ink='(.020,.060,.230)',boot='(.42,.030,.025)'))

def swap(src,old,new):
    assert src.count(old)==1,f'cars.py changed, please update skins.py: {old!r}'
    return src.replace(old,new)

def build(name,out):
    k=SKINS[name]; src=open(f'{HERE}/cars.py').read()
    src=swap(src,'police=V(res=2048,color=(.011,.012,.015))',f"police=V(res=2048,color={k['body']})")
    paint="    m=pm&side&(l>-1.42)&(l<.86)&(z<zb+.005); put(m,white,.34); m=pm&(z>zb+.055); put(m,white,.34)\n"
    new=f"    put(pm&(z>zb+.055),{k['roof']},.34)\n"
    if k['doors']: new+=f"    put(pm&side&(l>-1.42)&(l<.86)&(z<zb+.005),{k['doors']},.34)\n"
    for z,w,c in k['stripes']: new+=f"    put(pm&side&(abs(z-{z})<{w})&(abs(l)<2.62),{c},.34)\n"
    src=swap(src,paint,new)
    door="    for s in(-1,1): decal('POLICE',pm&(nw*s>.6),-l*s,z,.28*s+ (0),.62,1.25,(.03,.035,.06),stretch=1.15)\n"
    wide=1.25 if k['text'] and len(k['text'])<8 else 1.75; low=.62 if k['doors'] else .44
    src=swap(src,door,f"    for s in(-1,1): decal({k['text']!r},pm&(nw*s>.6),-l*s,z,.28*s,{low},{wide if k['doors'] else wide*.8},{k['ink']},stretch=1.15)\n" if k['text'] else '')
    boot="    decal('POLICE',pm&(nz>.6)&(l<rx[0]),w*-1,l,0,-2.38,.78,white); decal('27',pm&(nz>.8)&(z>1.3),-w,l,0,-1.02,.42,(.03,.03,.04))\n"
    src=swap(src,boot,f"    decal({k['text']!r},pm&(nz>.6)&(l<rx[0]),w*-1,l,0,-2.38,.78,{k['boot']})\n" if k['text'] else '    pass\n')
    with tempfile.TemporaryDirectory() as tmp:
        open(f'{tmp}/skin_car.py','w').write(src); subprocess.run([sys.executable,f'{tmp}/skin_car.py','police',tmp],check=True,stdout=subprocess.DEVNULL)
        os.makedirs(out,exist_ok=True); shutil.copy(f'{tmp}/police_albedo.png',f'{out}/{name}.png')
    print(name)

for n in (SKINS if sys.argv[1]=='all' else [sys.argv[1]]): build(n,sys.argv[2])
