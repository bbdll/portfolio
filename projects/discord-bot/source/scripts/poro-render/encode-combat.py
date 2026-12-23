from PIL import Image,ImageChops,ImageStat,ImageDraw
from pathlib import Path
import json
root=Path(__file__).parent
out=root.parent.parent/'assets/poro/battle'
out.mkdir(exist_ok=True)
checks={}
for folder in sorted((root/'combat-frames').iterdir()):
 files=sorted(folder.glob('*.jpg'))
 if len(files)!=25:raise RuntimeError(f'Incomplete {folder}: {len(files)}')
 frames=[Image.open(f).convert('RGB').resize((384,302),Image.Resampling.LANCZOS) for f in files]
 seam=max(ImageStat.Stat(ImageChops.difference(frames[0],frames[-1])).mean)
 if seam>1:raise RuntimeError(f'Bad seam {folder.name}: {seam}')
 strip=Image.new('RGB',(384*5,302))
 for n,index in enumerate([0,6,12,18,24]):strip.paste(frames[index],(384*n,0))
 palette=strip.quantize(colors=64,method=Image.Quantize.MEDIANCUT)
 frames=[im.quantize(palette=palette,dither=Image.Dither.NONE) for im in frames]
 loop={'loop':0} if folder.name.endswith('combat-idle') else {}
 dest=out/(folder.name+'.gif')
 frames[0].save(dest,save_all=True,append_images=frames[1:],duration=80,optimize=True,disposal=1,**loop)
 checks[folder.name]={'frames':25,'seamMean':seam,'bytes':dest.stat().st_size,'loop':bool(loop)}
 if dest.stat().st_size>1_000_000:raise RuntimeError('oversized')
(out/'checks.json').write_text(json.dumps(checks,indent=2))
modes=['combat-idle','strike','ice','guard','dodge','heal','hit','victory','defeat']
sheet=Image.new('RGB',(384*3,332*3),(24,26,31))
for n,mode in enumerate(modes):
 im=Image.open(root/'combat-frames'/('yok-'+mode)/'008.jpg').resize((384,302))
 x=n%3*384;y=n//3*332;sheet.paste(im,(x,y));ImageDraw.Draw(sheet).text((x+10,y+309),mode,fill='white')
sheet.save(out/'contact.jpg')
print(len(checks),'animations;',sum(x['bytes'] for x in checks.values()),'bytes')
