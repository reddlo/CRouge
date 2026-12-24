"""Rebuild the painted regions with py -3 tools/visual/flow_maps.py (Pillow + numpy).
Coordinates are measured on 400x225 proofs. Each region is an inclusion polygon,
so everything outside it (including the silhouette margin) stays stationary.
"""
import argparse
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

root = Path(__file__).resolve().parents[2]
dest = root/'visual/flow'
# kind, direction, gain, polygon. The final 2-5 proof pixels fade INWARDS.
def water(*points, gain=1, direction=(1,.06)):
    return 1,direction,gain,points

def fire(*points, gain=1):
    return 2,(0,-1),gain,points

def sky(*points, gain=.87, direction=(1,-.34)):
    return 3,direction,gain,points

def grass(*points, gain=.88):
    return 4,(1,-.24),gain,points

def light(x,y,r):
    return 5,(0,0),1,(x-r,y-r,x+r,y+r)

def smoke(*points):
    return sky(*points,gain=.94,direction=(.25,-1))

maps = {
'backroom': [light(35,143,10),fire(27,154,31,133,39,123,44,151,42,155)],
'campfire': [
    fire(109,152,105,134,110,117,115,143,119,151,126,159,123,163,114,153),
    (5,(0,0),.65,(122,151,135,151,143,158,160,166,158,176,129,170,128,158)),
    smoke(106,95,101,69,145,22,177,12,159,54,116,81,109,100)],
'campfire_rock': [fire(98,147,97,132,102,140,106,150,112,155,103,156),
    (5,(0,0),.24,(102,123,84,113,102,87,131,64,164,62,128,93,109,117)),
    sky(175,0,400,0,400,144,219,144,223,94,208,49)],
'campfire_rock_empty': [fire(92,158,94,142,103,130,115,150,113,159),
    (5,(0,0),.24,(102,123,86,119,103,86,140,61,167,55,126,97,112,119)),
    sky(175,0,400,0,400,144,219,144,223,94,208,49)],
'ditch': [sky(0,0,400,0,343,42,166,84,99,74,80,53,56,39,36,23,0,24),
    grass(0,57,0,32,27,24,37,28,11,44,5,60),
    grass(3,74,10,59,32,43,55,46,29,57,22,73),
    grass(22,81,41,66,62,55,75,60,53,69,40,82),grass(3,191,4,153,42,144,74,146,45,157,18,176),
    water(107,116,155,116,190,130,292,159,400,200,400,225,188,225,132,191,70,188,99,158,99,144,134,140,114,130,gain=.46,direction=(-.89,.36))],
'end_deck': [sky(0,0,400,0,400,85,215,87,115,78,0,71),
    water(0,86,70,88,68,105,44,119,45,125,23,126,20,111,0,111),
    water(41,130,47,143,51,154,42,155,gain=.65),
    water(225,99,400,103,400,225,149,225,116,216,75,202,78,193,77,181,83,181,86,196,93,198,104,195,109,177,148,180,208,173,225,132)],
'end_held': [sky(0,0,400,0,400,76,211,64,200,50,169,50,162,61,76,50,0,34),
    water(0,78,63,85,53,105,37,121,34,129,21,129,15,111,0,111),
    water(39,133,41,143,49,155,39,157,gain=.65),
    water(226,91,400,92,400,225,145,225,114,216,76,202,78,193,77,181,83,181,86,197,93,199,104,197,108,183,168,181,212,168,225,130)],
'end_night': [sky(0,0,400,0,400,76,160,83,65,78,0,54),
    water(0,101,78,101,75,113,54,120,38,124,23,121,20,114,0,112),
    water(222,103,400,101,400,225,199,225,112,192,112,178,157,183,209,174,223,125)],
'end_sail': [sky(0,0,400,0,400,109,224,103,164,88,132,51,112,66,107,78,69,68,37,63,0,58),
    grass(0,92,0,74,24,68,39,74,61,74,77,81,88,79,109,87,107,95,75,98,18,102,gain=1),
    water(0,115,106,115,104,142,181,142,175,132,188,129,200,139,175,102,400,105,400,225,164,225,167,171,117,161,111,150,86,151,80,140,65,141,64,158,33,156,28,139,0,139)],
'end_shore': [sky(0,0,400,0,400,100,236,100,165,90,95,90,52,76,51,62,127,66,198,79,213,57,155,23,115,10,77,21,54,8,0,29),
    water(224,114,400,107,400,225,307,225,172,183,147,166,217,158)],
'ferry': [sky(0,0,400,0,400,65,207,73,184,69,163,76,147,45,124,44,106,59,69,73,0,60,gain=.87),
    water(0,98,84,99,77,119,79,144,68,146,46,144,46,126,30,125,29,111,0,109),
    water(224,101,400,87,400,225,171,225,129,205,114,194,115,172,161,173,208,165,222,125)],
'inn': [(5,(0,0),.55,(84,141,119,141,123,149,85,149)),fire(97,139,99,127,104,123,108,131,106,139),
    sky(13,93,22,96,23,105,51,109,54,116,14,110,gain=.35)],
'morning': [sky(0,0,400,0,400,98,233,108,152,98,113,95,92,66,86,34,55,31,49,13,0,4),
    smoke(176,145,174,113,156,87,182,53,212,53,194,86,187,119,185,143),
    grass(0,48,0,24,24,4,51,14,58,33,39,44,17,52),
    grass(36,61,48,40,80,35,94,54,66,68),grass(70,73,89,59,105,71,104,81,87,89),
    grass(197,144,202,125,247,106,227,131,206,143),
    water(14,211,139,185,215,165,120,202,53,225,gain=.45,direction=(-1,.3))],
'road': [sky(0,0,400,0,400,65,253,96,211,54,165,60,154,45,103,39,67,30,62,6,0,0),
    grass(0,44,0,18,26,3,57,4,49,37,26,48),grass(34,51,62,36,92,31,96,46,84,63,56,59),grass(159,87,177,69,226,58,209,81,227,92,187,82),
    grass(121,126,143,108,188,104,142,127)],
'slope': [sky(0,0,400,0,400,151,233,115,180,96,87,62,81,44,31,40,0,39),
    grass(3,126,12,112,19,113,18,125),grass(14,130,26,119,48,114,45,123,27,136),grass(3,174,7,155,32,147,36,152,21,171),
    grass(181,206,187,183,239,170,225,191,200,200)],
'soup': [sky(0,0,400,0,400,93,246,101,168,89,174,14,92,46,72,52,31,43,0,59),
    smoke(36,127,44,104,70,78,84,77,74,98,54,126),
    fire(45,167,44,156,56,150,62,163,61,168),
    grass(124,53,156,44,158,80,127,87,gain=.38),
    water(242,108,400,98,400,200,299,179,207,145,182,143,182,140,239,137)],
'title_bg': [sky(0,0,400,0,400,108,240,106,149,103,48,107,0,97,gain=.94),
    water(0,110,68,112,62,119,40,123,34,136,18,132,0,128),
    water(97,113,133,113,126,118,111,119,107,126,103,126),
    water(233,116,400,116,400,177,289,165,188,159,190,151,225,147),
    grass(0,163,0,129,14,133,26,138,32,140,25,151,22,160,7,166,gain=1),grass(0,177,0,161,11,153,19,163,20,173)],
}

def build(key,regions,save=True):
    pixels = np.zeros((450,800,4),np.uint8)
    pixels[:,:,:2] = 128
    original = Image.open(root/"visual/assets/art/scenes"/(key+".png")).convert("RGB").resize((800,450))
    # Fade across open water where the pier ends, with a narrower feather
    # only for tiny strips of reflection between two solid boundaries.
    for kind,vec,gain,points in regions:
        shape = Image.new("L",(800,450))
        draw = ImageDraw.Draw(shape)
        (draw.ellipse if kind==5 and len(points)==4 else draw.polygon)([2*v for v in points],fill=255)
        draw.rectangle((0,0,799,449),outline=0,width=6)
        sigma = {1:5,2:2,3:11,4:3,5:5}[kind]
        if kind==1 and key in ("title_bg","scene_end_deck","scene_end_held"):
            sigma = 2 if key=="title_bg" or max(points[::2])<100 else 3
        core = shape.filter(ImageFilter.MinFilter(sigma*2+1))
        alpha = np.asarray(core.filter(ImageFilter.GaussianBlur(sigma)),float)/255
        # Clamp the feather inside the artist's boundary. Narrow flames keep a hot core.
        alpha *= np.asarray(shape.filter(ImageFilter.GaussianBlur(1.3)),float)/255
        alpha[np.asarray(shape)==0] = 0
        # Never drag a boot, firewood or the brass bowl with a flame.
        if kind == 2:
            r,g,b = np.asarray(original,dtype=float).transpose(2,0,1)
            hot = np.clip((r-160)/65,0,1)*np.clip((r-b-55)/55,0,1)
            alpha *= hot
        if kind==4 and gain>.4:
            # The tops of a clump move together. Pin the bottom fifth.
            top,bottom = min(points[1::2]),max(points[1::2])
            height = (np.arange(450)[:,None]*.5-top)/(bottom-top)
            alpha *= np.clip((.84-height)/.38,0,1)
        use = alpha*gain > .003
        pixels[use,:2] = np.rint(128+127*np.array(vec))
        pixels[use,2] = np.rint(255*gain*alpha[use])
        pixels[use,3] = kind*40
    # Bound the maximum offset of the strong preset by clearance along the stroke.
    # This keeps the second sample inside the painted region near protected shapes.
    for kind,steps in [(1,10),(2,7),(3,14),(4,6)]:
        region = pixels[:,:,3]==kind*40
        if not region.any():
            continue
        safe = region.copy()
        clearance = np.zeros(region.shape,float)
        for i in range(1,steps+1):
            dx,dy = {1:(i,round(i*.17)),2:(round(.25*i),i),
                     3:(i,-round(i*.34)),4:(i,-round(i*.24))}[kind]
            for sign in [-1,1]:
                shifted = np.roll(region,(dy*sign,dx*sign),(0,1))
                if kind==3:
                    rising = np.roll(region,(i*sign,round(-i*.25)*sign),(0,1))
                    shifted = np.where(pixels[:,:,1]<40,rising,shifted)
                safe &= shifted
            clearance += safe
        pixels[region,2] = np.minimum(pixels[region,2],np.rint(255*clearance[region]/steps))
    if save:
        Image.fromarray(pixels).save(dest/(key+'.png'))
    return pixels

def guide(key,output,pixels=None):
    output.mkdir(exist_ok=True,parents=True)
    picture = Image.open(root/"visual/assets/art/scenes"/(key+".png")).convert("RGB").resize((1200,675))
    if pixels is not None:
        for i,color in enumerate(["cyan","magenta","#599cff","lime","gold"],1):
            mask = np.where(pixels[:,:,3]==i*40,np.sqrt(pixels[:,:,2]/255.)*166,0)
            picture.paste(color,(0,0,*picture.size),Image.fromarray(mask.astype("uint8")).resize(picture.size))
    draw = ImageDraw.Draw(picture,"RGBA")
    for x in range(0,400,10):
        draw.line((x*3,0,x*3,675),fill=(255,255,255,48))
        for y in range(0,225,50):
            draw.text((x*3+1,y*3),str(x),stroke_width=1,stroke_fill="black")
    for y in range(0,225,10):
        draw.line((0,y*3,1200,y*3),fill=(255,255,255,48))
        if y%50:
            for x in range(0,400,100):
                draw.text((x*3+1,y*3),str(y),fill="yellow",stroke_width=1,stroke_fill="black")
    picture.save(output/(key+("_grid.png" if pixels is None else "_regions.png")))


if __name__=='__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('keys',nargs='*',help="scene ids, e.g. scene_ferry title_bg")
    parser.add_argument('--guide',action='store_true',help='write reference grid and colored preview only')
    args = parser.parse_args()
    dest.mkdir(exist_ok=True)
    assets = {p.stem for p in (root/'visual/assets/art/scenes').glob('*.png')}
    assert assets == {k if k=='title_bg' else 'scene_'+k for k in maps}
    for key in args.keys or sorted(assets):
        if key not in assets:
            parser.error(key)
        regions = maps[key.removeprefix('scene_')]
        if args.guide:
            output = root/'.visual-check/flow-guides'
            guide(key,output)
            guide(key,output,build(key,regions,save=False))
        else:
            build(key,regions)
        print('guide' if args.guide else 'flow',key)
