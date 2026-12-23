from PIL import Image, ImageChops, ImageDraw, ImageStat
from pathlib import Path
import json,sys
root=Path(__file__).parent
out=root.parent.parent/'assets'/'poro'
meta=json.loads((root/('frames/sample.json' if '--sample' in sys.argv else 'frames/meta.json')).read_text())
checks={}
for key,data in meta.items():
    frames=[Image.open(f).convert('RGB') for f in sorted((root/'frames'/key).glob('*.png'))]
    # One palette for the entire loop preserves the static backdrop between frames.
    strip=Image.new('RGB',(160*min(12,len(frames)),126))
    for n in range(min(12,len(frames))):
        strip.paste(frames[round(n*(len(frames)-1)/max(1,min(12,len(frames))-1))].resize((160,126)),(n*160,0))
    # Keep horn browns in the palette: the mostly blue scenery otherwise crowds them out.
    training=Image.new('RGB',(strip.width,strip.height+16));training.paste(strip,(0,0))
    for x in range(training.width):
        t=(x//max(1,training.width//12))/11
        color=tuple(round(a+(b-a)*t) for a,b in zip((44,39,29),(142,124,82)))
        training.paste(color,(x,strip.height,x+1,training.height))
    palette=training.quantize(colors=128,method=Image.Quantize.MEDIANCUT)
    # The endpoint is rendered too: any discontinuity is detected before publishing.
    seam=ImageStat.Stat(ImageChops.difference(frames[0],frames[-1])).mean
    if max(seam)>.1: raise RuntimeError(f'{key}: loop seam {seam}')
    checks[key]={'seamMean':seam,'frames':len(frames),'seconds':data['duration']}
    for big in [False,True]:
        # Growth is a modest zoom, leaving room for horns and jumping.
        seq=[im.crop((14,6,546,424)).resize((560,440),Image.Resampling.LANCZOS) if big else im for im in frames]
        seq=[im.quantize(palette=palette,dither=Image.Dither.NONE) for im in seq]
        filename=out/f'{"big-" if big else ""}{key}.gif'
        seq[0].save(filename,save_all=True,append_images=seq[1:],duration=max(30,round(1000*data['duration']/(data['frames']-1))),loop=0,optimize=False,disposal=1)
        if filename.stat().st_size>8_000_000: raise RuntimeError(f'{filename}: exceeds 8 MB')
    print(key,flush=True)
(root/'loop-checks.json').write_text(json.dumps(checks,indent=2))
keys=['yok-idle','yok-eat','yok-play','yok-sleep','atki-idle','tac-idle','gozluk-idle','biyik-idle']
canvas=Image.new('RGB',(1120,480))
for n,key in enumerate(keys):
    files=sorted((root/'frames'/key).glob('*.png'))
    im=Image.open(files[len(files)//2]);im.thumbnail((280,220));x=(n%4)*280;y=(n//4)*240
    canvas.paste(im,(x,y));ImageDraw.Draw(canvas).text((x+8,y+220),key,fill='white')
canvas.save('/tmp/poro-polish-contact.jpg')
print('GIFs:',len(list(out.glob('*.gif'))))
