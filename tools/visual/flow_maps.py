"""Rebuild the painted regions with py -3 tools/visual/flow_maps.py (Pillow + numpy).
Coordinates are measured on 400x225 proofs. Each region is an inclusion polygon,
so everything outside it (including the silhouette margin) stays stationary.
"""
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

def sky(*points, gain=.65, direction=(1,-.22)):
    return 3,direction,gain,points

def grass(*points, gain=.65):
    return 4,(1,-.24),gain,points

def light(x,y,r):
    return 5,(0,0),1,(x-r,y-r,x+r,y+r)

def smoke(*points):
    return sky(*points,gain=.94,direction=(.25,-1))

maps = {
'backroom': [light(35,143,10),fire(27,154,31,133,39,123,44,151,42,155)],
'campfire': [
    fire(110,144,104,134,109,115,115,145,121,151,137,153,141,158,136,164,121,163,114,151),
    (5,(0,0),.44,(116,167,141,164,161,168,155,179,124,176)),
    smoke(106,95,101,69,145,22,177,12,159,54,116,81,109,100)],
'campfire_rock': [fire(98,147,97,132,102,140,106,150,112,155,103,156),
    (5,(0,0),.24,(102,123,84,113,102,87,131,64,164,62,128,93,109,117)),
    sky(175,0,400,0,400,144,219,144,223,94,208,49)],
'campfire_rock_empty': [fire(92,158,94,142,103,130,115,150,113,159),
    (5,(0,0),.24,(102,123,86,119,103,86,140,61,167,55,126,97,112,119)),
    sky(175,0,400,0,400,144,219,144,223,94,208,49)],
'ditch': [sky(0,0,400,0,343,42,166,84,99,77,60,73,0,27),
    grass(0,70,0,19,45,11,78,43,40,52,23,73),grass(3,191,4,153,42,144,74,146,45,157,18,176),
    water(107,116,155,116,190,130,292,159,400,200,400,225,188,225,132,191,70,188,99,158,99,144,134,140,114,130,gain=.46,direction=(-.89,.36))],
'end_deck': [sky(0,0,400,0,400,85,215,87,115,78,0,71),
    water(0,86,70,88,68,105,44,119,45,125,23,126,20,111,0,111),
    water(42,132,48,144,51,154,42,155,gain=.5),
    water(225,99,400,103,400,225,105,225,102,177,148,180,208,173,225,132)],
'end_held': [sky(0,0,400,0,400,76,211,64,200,50,169,50,162,61,76,50,0,34),
    water(0,78,63,85,53,105,37,121,34,129,21,129,15,111,0,111),
    water(226,91,400,92,400,225,104,225,105,181,168,181,212,168,225,130)],
'end_night': [sky(0,0,400,0,400,76,160,83,65,78,0,54),
    water(0,101,78,101,75,113,54,120,38,124,23,121,20,114,0,112),
    water(222,103,400,101,400,225,199,225,112,192,112,178,157,183,209,174,223,125)],
'end_sail': [sky(0,0,400,0,400,109,224,103,164,88,132,51,112,66,107,84,0,62),
    grass(0,91,0,60,57,66,104,92,90,99,24,95),
    water(0,115,106,115,104,142,181,142,175,132,188,129,200,139,175,102,400,105,400,225,164,225,167,171,117,161,111,150,86,151,80,140,65,141,64,158,33,156,28,139,0,139)],
'end_shore': [sky(0,0,400,0,400,100,236,100,165,90,95,90,52,76,51,62,127,66,198,79,213,57,155,23,115,10,77,21,54,8,0,29),
    water(224,114,400,107,400,225,307,225,172,183,147,166,217,158)],
'ferry': [sky(0,0,400,0,400,65,207,73,184,69,163,76,147,45,124,44,106,59,69,73,0,60,gain=.87),
    water(0,98,84,99,77,119,79,144,68,146,46,144,46,126,30,125,29,111,0,109),
    water(224,101,400,87,400,225,171,225,129,205,114,194,115,172,161,173,208,165,222,125)],
'inn': [(5,(0,0),.55,(84,141,119,141,123,149,85,149)),fire(97,139,99,127,104,123,108,131,106,139),
    sky(13,93,22,96,23,105,51,109,54,116,14,110,gain=.35)],
'morning': [sky(0,0,400,0,400,98,233,108,152,98,113,101,82,66,54,37,0,15),
    smoke(176,145,174,113,156,87,182,53,212,53,194,86,187,119,185,143),
    grass(0,40,0,9,53,7,94,29,61,54,82,73,32,53),
    grass(197,144,202,125,247,106,227,131,206,143),
    water(14,211,139,185,215,165,120,202,53,225,gain=.45,direction=(-1,.3))],
'road': [sky(0,0,400,0,400,65,253,96,211,54,165,60,154,45,99,42,63,32,0,17),
    grass(0,33,0,7,72,13,103,29,76,55,42,50),grass(159,87,177,69,226,58,209,81,227,92,187,82),
    grass(121,126,143,108,188,104,142,127)],
'slope': [sky(0,0,400,0,400,151,233,115,180,96,87,62,81,44,31,40,0,39),
    grass(4,124,11,108,47,108,33,118,14,132),grass(5,182,11,149,46,146,58,157,25,174),
    grass(181,206,187,183,239,170,225,191,200,200)],
'soup': [sky(0,0,400,0,400,93,246,101,168,89,174,14,92,46,72,52,31,43,0,59),
    smoke(36,127,44,104,70,78,84,77,74,98,54,126),
    fire(45,167,44,156,56,150,62,163,61,168),
    grass(124,53,156,44,158,80,127,87,gain=.38),
    water(242,108,400,98,400,200,299,179,207,145,182,143,182,140,239,137)],
'title_bg': [sky(0,0,400,0,400,108,240,106,149,103,48,107,0,97,gain=.94),
    water(0,113,69,114,63,120,38,120,32,134,0,128),
    water(97,113,133,113,126,118,111,119,107,126,103,126),
    water(233,116,400,116,400,177,289,165,188,159,190,151,225,147),
    grass(0,170,0,136,23,146,21,151,8,177)],
}

def build(key,regions):
    pixels = np.zeros((450,800,4),np.uint8)
    pixels[:,:,:2] = 128
    original = Image.open(root/"visual/assets/art/scenes"/(key+".png")).convert("RGB").resize((800,450))
    for kind,vec,gain,points in regions:
        shape = Image.new("L",(800,450))
        draw = ImageDraw.Draw(shape)
        (draw.ellipse if kind==5 and len(points)==4 else draw.polygon)([2*v for v in points],fill=255)
        draw.rectangle((0,0,799,449),outline=0,width=6)
        sigma = {1:5,2:2,3:8,4:4,5:5}[kind]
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
        use = alpha*gain > .003
        pixels[use,:2] = np.rint(128+127*np.array(vec))
        pixels[use,2] = np.rint(255*gain*alpha[use])
        pixels[use,3] = kind*40
    Image.fromarray(pixels).save(dest/(key+'.png'))

if __name__=='__main__':
    dest.mkdir(exist_ok=True)
    assets = {p.stem for p in (root/'visual/assets/art/scenes').glob('*.png')}
    assert assets == {k if k=='title_bg' else 'scene_'+k for k in maps}
    for name,regions in maps.items():
        key = name if name=='title_bg' else 'scene_'+name
        build(key,regions)
    print(len(maps),'flow maps')
