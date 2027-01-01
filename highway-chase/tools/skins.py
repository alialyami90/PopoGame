# Paints the player's car for the menu's unlockable skins, on the same model and texture layout as the standard one.
# usage: python skins.py <skin|all> <outdir>      e.g. python skins.py all ../models/skins
# The colours are in LIVERY in hero.py. Rerun this after changing the car in cars.py or hero.py, then run thumbs.gd.
import os,shutil,subprocess,sys,tempfile
from concurrent.futures import ThreadPoolExecutor
HERE=os.path.dirname(os.path.abspath(__file__))
def build(name):
    with tempfile.TemporaryDirectory() as tmp:
        subprocess.run([sys.executable,f'{HERE}/cars.py','hero',tmp,name],check=True,stdout=subprocess.DEVNULL)
        shutil.copy(f'{tmp}/hero_albedo.png',f'{sys.argv[2]}/{name}.png')
    print(name)
os.makedirs(sys.argv[2],exist_ok=True)
with ThreadPoolExecutor(3) as pool: list(pool.map(build,['sheriff','trooper','unmarked','bicentennial'] if sys.argv[1]=='all' else [sys.argv[1]]))
