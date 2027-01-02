"""Build a clean, directly extractable BattleCat archive. Standard library only."""
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
import re, struct
root=Path(__file__).resolve().parents[1]
addon=root/'BattleCat'
toc=addon/'BattleCat.toc'
text=toc.read_text(encoding='utf8')
version=re.search(r'^## Version: ([\d.]+)$',text,re.M).group(1)
files=[toc]+[addon/line for line in text.splitlines() if line.endswith(('.lua', '.xml'))]
for name,w,h in [('BattleCat',128,128),('Lock',64,64),('Soft',64,64),
                 ('PartyMode',256,256),('Spin',1024,512),('Float',1024,512)]:
    fn=addon/'Textures'/(name+'.tga')
    data=fn.read_bytes()
    assert data[2]==2 and struct.unpack_from('<HHB',data,12)==(w,h,32),fn
    assert min(data[21:18+w*h*4:4])==0 and max(data[21:18+w*h*4:4])==255
    files.append(fn)
assert set(files)=={f for f in addon.rglob('*') if f.is_file()}
dist=root/'dist'
dist.mkdir(exist_ok=True)
path=dist/('BattleCat-'+version+'.zip')
with ZipFile(path,'w',compression=ZIP_DEFLATED,compresslevel=9) as out:
    for fn in files:out.write(fn,fn.relative_to(root).as_posix())
with ZipFile(path) as z:
    assert z.testzip() is None and 'BattleCat/BattleCat.toc' in z.namelist()
    for fn in files: assert z.read(fn.relative_to(root).as_posix())==fn.read_bytes()
print(path.name,len(files),'files,',path.stat().st_size,'bytes, archive verified')
