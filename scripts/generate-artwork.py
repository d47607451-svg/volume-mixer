"""Generate the original Volume Mixer icon and installer artwork (Pillow on macOS)."""
from pathlib import Path
import subprocess, tempfile
from PIL import Image, ImageDraw, ImageFont
ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / 'assets'
ASSETS.mkdir(exist_ok=True)
# Original rounded app icon: charcoal gradient with three clean mixer faders.
N = 1024
mask = Image.new('L', (N,N)); md = ImageDraw.Draw(mask)
md.rounded_rectangle((62,62,962,962), radius=215, fill=255)
icon = Image.new('RGBA',(N,N)); px=icon.load()
for y in range(62,963):
    t=(y-62)/900
    for x in range(62,963):
        f=(x-62)/900
        px[x,y]=(int(29+14*(1-t)+9*f),int(48+22*(1-t)+11*f),int(75+38*(1-t)+12*f),255)
icon.putalpha(mask)
d=ImageDraw.Draw(icon)
for x,y in [(320,405),(512,620),(704,340)]:
    d.rounded_rectangle((x-20,250,x+20,774), radius=20, fill=(104,138,178,255))
    d.rounded_rectangle((x-20,y,x+20,774), radius=20, fill=(95,194,249,255))
    d.rounded_rectangle((x-72,y-48,x+72,y+48),radius=39,fill=(9,26,45,255))
    d.rounded_rectangle((x-67,y-43,x+67,y+37),radius=34,fill=(238,247,255,255))
    d.rounded_rectangle((x-31,y-4,x+31,y+4),radius=4,fill=(117,155,185,255))
icon.save(ASSETS/'AppIcon.png')
with tempfile.TemporaryDirectory() as td:
    iconset=Path(td)/'AppIcon.iconset'; iconset.mkdir()
    for size in (16,32,128,256,512):
        for scale,suffix in ((1,''),(2,'@2x')):
            icon.resize((size*scale,size*scale),Image.Resampling.LANCZOS).save(iconset/f'icon_{size}x{size}{suffix}.png')
    subprocess.run(['iconutil','-c','icns',str(iconset),'-o',str(ASSETS/'AppIcon.icns')],check=True)
# Installer artwork at @2x: clean pale neutral background and a single obvious arrow.
W,H,S=540,300,2
bg=Image.new('RGB',(W*S,H*S)); p=bg.load()
for y in range(H*S):
    for x in range(W*S):
        f=min(1,(x/(W*S)*0.45+y/(H*S)*0.55))
        p[x,y]=(int(245-15*f),int(249-10*f),int(253-4*f))
d=ImageDraw.Draw(bg)
fontroot=Path('/System/Library/Fonts/Supplemental')
font=lambda size,bold=False: ImageFont.truetype(str(fontroot/('Arial Bold.ttf' if bold else 'Arial.ttf')),size*S)
def text(s,y,size,bold=False,color='#21344D'):
    d.text((W*S/2,y*S),s,font=font(size,bold),fill=color,anchor='mt')
text('Volume Mixer',23,25,True)
text('Drag the app into Applications',57,13,color='#51667F')
# Arrow is intentionally centered between the two Finder icons.
d.rounded_rectangle((247*S,148*S,290*S,155*S),radius=3*S,fill='#447DAD')
d.line([(281*S,139*S),(294*S,151.5*S),(281*S,164*S)],fill='#447DAD',width=6*S,joint='curve')
d.line([(30*S,249*S),(510*S,249*S)],fill='#D4E1ED',width=S)
text('Then open Volume Mixer from Applications.',265,12,color='#51667F')
bg.save(ASSETS/'installer-background@2x.png')
bg.resize((W,H),Image.Resampling.LANCZOS).save(ASSETS/'installer-background.png')
