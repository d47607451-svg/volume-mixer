"""Generate the original Volume Mixer icon and installer artwork (Pillow on macOS)."""
from pathlib import Path
import subprocess, tempfile, sys
from PIL import Image, ImageDraw, ImageFont
ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / 'assets'
ASSETS.mkdir(exist_ok=True)
if "--installer-only" not in sys.argv:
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
# Installer artwork at @2x: airy, premium design with clear drag direction.
# Finder renders the two real icons and labels on top of this background.
W,H,S=558,322,2
bg=Image.new('RGB',(W*S,H*S)); pixels=bg.load()
for y in range(H*S):
    for x in range(W*S):
        u,v=x/(W*S),y/(H*S)
        glow=max(0,1-((u-.24)**2+(v-.43)**2)**.5*2.15)
        glow2=max(0,1-((u-.82)**2+(v-.65)**2)**.5*2.5)
        pixels[x,y]=(int(248-15*glow-6*glow2),int(250-5*glow-3*glow2),int(253-1*glow))
d=ImageDraw.Draw(bg)
fontroot=Path('/System/Library/Fonts/Supplemental')
font=lambda size,bold=False: ImageFont.truetype(str(fontroot/('Arial Bold.ttf' if bold else 'Arial.ttf')),size*S)
def centered(value,y,size,bold=False,color='#213449'):
    d.text((W*S/2,y*S),value,font=font(size,bold),fill=color,anchor='mt')
centered('V O L U M E   M I X E R',22,10,True,'#57738D')
centered('Make it yours.',43,26,True,'#192D44')
centered('Drag Volume Mixer into Applications.',77,13,color='#51667F')
# Keep all decorative elements outside the Finder icon and label bounds.
for cx in (150,408):
    d.rounded_rectangle(((cx-78)*S,107*S,(cx+78)*S,239*S),radius=22*S,
                        fill='#EDF4FA',outline='#E0EAF2',width=S)
# A single blue arrow, with ample space between the two real icons.
d.ellipse((253*S,142*S,305*S,194*S),fill='#DCEAF5')
d.line([(267*S,168*S),(290*S,168*S)],fill='#3375AA',width=3*S)
d.line([(282*S,160*S),(290*S,168*S),(282*S,176*S)],fill='#3375AA',width=3*S,joint='curve')
d.line([(35*S,262*S),((W-35)*S,262*S)],fill='#DCE6EE',width=S)
centered('Once installed, open it from Applications.',276,12,color='#546980')
centered('macOS 15+   ·   Apple silicon',295,10,color='#788A9D')
bg.save(ASSETS/'installer-background@2x.png')
bg.resize((W,H),Image.Resampling.LANCZOS).save(ASSETS/'installer-background.png')
