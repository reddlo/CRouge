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

def light(x,y,r,gain=.52):
    return 5,(0,0),gain,(x-r,y-r,x+r,y+r)

def smoke(*points):
    return sky(*points,gain=.72,direction=(.25,-1))

def rain(*points):
    return 6,(-.48,1),1,points

def fog(*points):
    return sky(*points,gain=.46,direction=(1,-.04))

def puddle(*points):
    return water(*points,gain=.28,direction=(-.55,.18))

def lamp(x,y):
    return [light(x,y-6,7),fire(x-2,y,x-2,y-7,x,y-15,x+2,y-6,x+2,y,gain=.72)]

# The two second-night paintings share the same opening, stones and hearth.
rock = [sky(241,0,400,0,400,95,220,103,218,90,205,78,202,72,224,42,234,29),
        fog(219,111,400,98,400,149,350,141,269,131,214,126),
        fire(82,182,96,169,104,151,109,161,117,149,111,169,121,181,112,184,104,179,95,184),
        light(102,181,9),light(155,195,10),
        grass(143,188,165,188,171,198,151,201,145,198),
        grass(86,217,106,206,133,214,151,218,153,225,86,225),
        grass(226,194,255,199,308,218,328,225,236,225)]
maps = {
'backroom': [*lamp(20,184),light(65,143,11,.16),light(119,64,10,.12),light(13,54,16,.28)],
'campfire': [
    sky(0,0,400,0,400,82,327,91,242,92,195,92,181,87,166,91,134,96,112,97,90,86,80,81,66,82,29,71,0,76),
    smoke(107,146,108,125,110,106,100,95,89,85,87,73,95,60,125,45,143,48,118,66,103,80,115,100,117,115,113,130),
    fire(89,181,94,169,101,164,98,151,105,143,110,148,111,165,116,178,112,183,104,180),
    light(130,188,7),light(129,115,7,.17),light(79,97,5,.16),light(176,108,7,.15),
    grass(0,194,24,199,48,201,74,216,93,225,0,225),
    grass(126,219,164,205,211,209,221,225,130,225),
    grass(233,176,256,164,285,178,317,205,259,217,232,203)],
'campfire_rock':rock + [
    smoke(70,137,67,124,71,112,66,101,78,88,110,66,116,74,87,98,78,110,80,128,76,135),
    light(99,111,6,.16),light(141,125,7,.16),light(52,117,6,.13)],
'campfire_rock_empty':rock + [
    smoke(90,171,86,155,61,145,60,130,71,120,64,103,80,85,104,68,116,72,86,99,80,111,81,127,72,138,94,149,96,164),
    fog(160,118,216,112,207,133,158,136)],
'ditch':[
    sky(0,0,400,0,400,97,255,99,172,104,110,106,77,104,63,96,37,79,0,70),
    rain(86,108,400,97,400,114,199,128,140,137,133,122,122,119,116,121,111,115,104,122,96,128,91,115),
    grass(0,86,18,74,34,79,63,100,75,110,64,126,41,140,0,124),
    grass(0,119,37,113,65,130,51,151,37,151,0,143),
    grass(0,144,39,148,60,164,79,178,49,189,0,189),
    grass(0,181,38,175,85,184,112,207,103,225,0,225),
    grass(95,220,128,204,166,190,182,202,228,225,106,225),
    grass(96,147,108,154,119,165,96,169),
    water(143,139,225,126,400,116,400,225,237,225,191,199,161,185,115,189,101,181,131,176,119,159,107,150,143,151,gain=.51)],
'end_deck':[
    sky(0,0,400,0,400,50,188,52,145,49,83,41,60,32,28,24,0,26),
    fog(100,53,400,48,400,71,212,65,123,59),
    water(0,81,62,71,100,64,203,67,400,72,400,225,153,225,146,219,203,211,242,197,258,144,250,124,197,105,147,88,107,78,41,90,22,98,0,90)],
'end_held':[
    sky(0,0,400,0,400,74,220,62,139,48,80,39,57,34,0,24),
    water(0,51,79,62,96,64,87,72,78,84,62,80,54,73,44,78,26,73,22,67,10,67,0,73),
    water(128,70,212,78,400,88,400,225,151,225,141,219,235,203,252,155,224,135,167,107,141,103)],
'end_night':[
    sky(0,0,400,0,400,93,210,97,160,81,141,78,120,74,97,69,78,69,63,65,47,61,36,51,26,53,0,53),
    light(57,83,5,.29),light(114,89,5,.29),light(153,93,4,.29),
    water(0,107,52,105,114,102,155,102,192,105,400,101,400,225,199,225,129,200,129,181,188,172,203,143,194,125,174,124,171,131,98,123,59,128,58,149,54,140,41,137,41,121,27,117,0,121),
    water(133,175,196,171,202,185,177,206,132,196,gain=.63)],
'end_sail':[
    sky(0,0,400,0,400,64,219,65,135,54,66,42,35,41,0,28),
    fog(59,74,139,72,157,73,147,85,88,87,77,84,55,86),
    fog(180,67,400,64,400,91,191,88),
    water(91,93,123,93,128,103,193,108,186,92,400,93,400,225,205,225,197,184,173,179,167,193,146,173,128,171,140,155,119,136,128,127,112,124,115,113,91,110),
    grass(0,85,13,71,32,62,50,60,36,78,53,77,62,85,41,101,34,110,15,111,0,122),
    grass(46,101,82,88,86,95,73,110,108,110,117,128,99,135,93,149,70,136,54,146,46,134),
    grass(94,135,119,127,132,151,148,162,124,162,99,158)],
'end_shore':[
    sky(0,0,400,0,400,91,194,90,177,84,173,69,159,66,155,54,144,55,127,68,107,50,90,37,78,39,71,45,71,24,53,20,39,25,38,46,28,54,20,45,0,45),
    fog(179,97,221,95,400,89,400,122,219,125,196,117),
    water(236,128,400,126,400,225,228,225,187,201,152,189,206,180,225,177),
    grass(0,134,16,138,33,146,37,157,18,155,0,155),
    grass(14,224,20,206,47,201,63,213,65,225)],
'ferry':[
    sky(0,0,400,0,400,94,226,89,210,93,185,92,175,100,170,81,169,63,157,56,141,56,132,68,113,78,103,93,80,88,66,82,55,66,38,71,22,54,0,61),
    water(0,113,45,108,65,104,70,122,67,133,42,139,39,144,36,121,14,119,0,123),
    water(226,102,400,103,400,225,135,225,124,204,126,198,208,195,237,184,253,149,236,139,234,129,218,128),
    water(86,193,140,194,197,200,216,222,133,209,121,200,86,198,gain=.79)],
'inn':[
    rain(31,39,38,42,38,78,67,81,62,89,45,100,40,112,39,129,30,131,29,107),
    rain(31,134,76,130,71,149,64,165,56,155,45,165,31,160),
    puddle(28,157,50,144,72,139,68,147,50,151,29,166),
    light(54,199,8,.8),*lamp(51,173),
    light(136,65,10,.12)],
'morning':[
    sky(0,0,400,0,400,99,274,100,224,96,227,65,211,56,190,64,169,46,166,25,152,15,134,14,120,29,91,32,73,43,63,54,43,51,0,43),
    fog(226,103,400,101,400,123,288,123),
    smoke(31,189,23,168,18,147,22,131,9,119,1,101,5,80,14,109,28,128,26,151,35,174,40,189),
    grass(0,184,0,155,16,140,21,163,10,184),
    grass(71,224,92,194,116,185,124,180,145,199,156,225),
    grass(190,149,218,131,240,142,236,161,207,177,174,178),
    puddle(214,198,278,162,309,152,294,174,235,201),
    puddle(274,211,310,179,323,153,329,176,303,216)],
'road':[
    sky(0,0,50,0,42,27,23,49,22,66,0,61),
    sky(128,0,400,0,400,100,204,102,179,98,194,91,178,80,155,73,155,66,186,59,197,48,184,37,146,44,142,32,123,32,121,52,107,55,110,36),
    grass(128,115,153,103,195,107,208,124,188,137,162,128,129,138),
    grass(112,154,133,149,173,145,201,163,187,173,141,167),
    grass(0,210,27,194,65,191,83,222,24,225),
    grass(320,149,360,146,400,130,400,200,349,189),
    puddle(106,174,122,175,160,201,163,211,122,191),
    puddle(212,185,281,150,311,142,238,185,213,192)],
'slope':[
    sky(0,0,400,0,400,103,228,101,204,60,196,52,183,53,167,66,155,86,147,64,139,66,127,79,116,76,109,66,100,70,98,57,79,62,74,49,55,43,48,37,31,37,25,29,0,33),
    fog(228,105,400,100,400,159,325,153,261,134),
    grass(0,74,27,80,65,93,57,98,13,92),
    grass(0,93,27,105,41,121,15,125,0,119),
    grass(0,125,30,124,56,138,38,145,17,138,0,136),
    grass(81,125,123,136,142,132,140,146,109,142),
    grass(108,157,134,149,162,145,177,160,157,168,129,164),
    grass(114,168,165,176,191,169,215,187,186,198,142,189),
    grass(208,153,226,147,261,166,280,190,217,177),
    grass(0,180,36,188,58,205,41,214,0,210)],
'soup':[
    sky(15,0,400,0,400,90,258,108,213,115,205,110,237,94,245,91,236,77,178,49,117,32,71,19),
    smoke(95,82,90,68,116,70,146,82,142,98,135,102,154,110,159,128,154,134,149,144,144,145,150,119,131,114,121,95),
    smoke(155,148,162,135,170,137,178,149),
    fire(147,190,153,178,162,173,165,183,186,176,181,188,160,192),
    light(161,189,13,.81), light(66,128,5,.12),
    water(223,125,400,128,400,225,352,225,270,177,226,164,268,157,269,142,260,135,222,138),
    grass(227,168,267,175,307,194,307,205,269,192,226,181)],
'title_bg':[
    sky(0,0,400,0,400,83,325,81,286,90,171,90,59,86,0,81),
    water(0,95,85,96,130,95,129,101,94,99,94,109,80,111,74,106,65,108,61,111,0,97),
    water(230,101,400,98,400,142,264,133,225,122),
    water(163,123,195,115,220,119,220,132,178,129),
    grass(0,104,30,107,37,113,19,126,14,160,0,174),
    grass(160,205,172,155,192,148,223,162,209,175,177,216,159,225),
    grass(181,224,202,184,231,174,260,182,279,211,282,225)]
}

def build(key,regions,save=True):
    pixels = np.zeros((450,800,4),np.uint8)
    pixels[:,:,:2] = 128
    original = Image.open(root/"visual/assets/art/scenes"/(key+".png")).convert("RGB").resize((800,450))
    # Fade across open water where the pier ends, with a narrower feather
    # only for tiny strips of reflection between two solid boundaries.
    for kind,vec,gain,points in sorted(regions,key=lambda region: region[0]!=5):
        shape = Image.new("L",(800,450))
        draw = ImageDraw.Draw(shape)
        (draw.ellipse if kind==5 and len(points)==4 else draw.polygon)([2*v for v in points],fill=255)
        draw.rectangle((0,0,799,449),outline=0,width=6)
        sigma = {1:4,2:1,3:5 if vec[1]<-.7 else 9,4:3,5:3,6:3}[kind]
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
    for kind,steps in [(1,14),(2,9),(3,19),(4,6)]:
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
                    horizontal = np.roll(region,i*sign,1)
                    shifted = np.where(pixels[:,:,1]<40,rising,np.where(pixels[:,:,1]>110,horizontal,shifted))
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
        for i,color in enumerate(["cyan","magenta","#599cff","lime","gold","white"],1):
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
