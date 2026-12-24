"""Generate continuous in-engine proof frames on an isolated Windows desktop."""
import sys, subprocess, os
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from capture import isolated, out, engine, root

hd = '--hd' in sys.argv
level = 3 if '--strong' in sys.argv else 2
width,height = (1920,1080) if hd else (1280,720)
proof = out/('flow-hd' if hd else 'flow')/str(level)
proof.mkdir(exist_ok=True,parents=True)
delivery = Path(os.getenv('CROUGE_PLAY_DIR',root.parents[2]/'play'))/'CRouge-visual-screenshots/flow'
if hd or level!=2:
    delivery = proof
delivery.mkdir(parents=True,exist_ok=True)
scenes = sorted(p.stem for p in (root/'visual/assets/art/scenes').glob('*.png'))

# Regression boxes on the 400 x 225 proof: faces, hands, notes, bow,
# tombstone, hulls and the closest silhouettes beside the water and fire.
protected = {
    'title_bg': [(23,128,45,177),(53,117,81,178),(93,120,110,181),(122,132,136,181),(153,104,220,113),(102,105,123,113)],
    'scene_campfire': [(29,103,50,128),(61,104,91,137),(113,133,145,151),(163,123,199,152),(95,190,108,194)],
    'scene_campfire_rock': [(13,20,159,63),(40,127,60,162),(94,129,117,151),(135,138,157,170),(172,103,189,181),(87,193,115,201)],
    'scene_backroom': [(23,114,40,123),(94,117,110,135),(150,71,175,97),(214,49,232,67),(96,181,116,189),(11,190,26,197)],
    'scene_ferry': [(143,60,162,93),(77,98,86,122),(192,99,199,114),(101,123,110,143),(168,126,176,150),(114,152,208,179),(217,136,232,151),(12,172,46,183)],
    'scene_inn': [(45,54,72,73),(96,59,117,90),(180,60,202,73),(199,99,230,123),(47,177,58,181),(53,104,68,120)],
    'scene_slope': [(13,40,24,50),(40,49,49,57),(62,56,73,65),(96,109,123,126),(134,82,147,124),(175,68,191,145),(52,151,58,167)],
    'scene_road': [(48,27,70,47),(88,62,150,72),(143,48,173,53),(130,81,168,88),(114,108,119,130),(5,156,47,185)],
    'scene_end_sail': [(158,74,170,93),(135,94,179,99),(13,120,37,177),(72,144,85,168),(72,179,140,187)],
    'scene_end_held': [(105,56,125,87),(93,68,104,86),(136,126,150,142),(105,114,122,123),(47,138,69,158),(161,162,201,173),(213,143,225,175),(61,40,63,46)],
    'scene_end_deck': [(63,107,76,124),(105,128,124,135),(114,147,161,158),(205,136,231,168),(9,183,112,189),(8,41,36,51)],
    'scene_end_night': [(10,61,37,80),(50,72,63,76),(79,75,94,87),(108,80,117,82),(147,86,158,87),(71,135,165,148),(15,127,31,171),(173,133,187,161),(62,173,75,182)],
    'scene_end_shore': [(51,78,73,97),(62,105,76,117),(44,125,82,183),(91,140,212,162),(106,62,118,78),(193,164,200,174)],
    'scene_morning': [(141,25,159,48),(81,56,96,64),(195,65,215,78),(47,100,75,141),(60,149,113,164),(155,156,163,186)],
    'scene_ditch': [(81,121,90,132),(72,145,90,162),(108,123,113,135),(122,126,132,145)],
    'scene_soup': [(132,128,136,133),(41,112,61,123),(96,118,110,134),(83,140,117,151),(157,78,168,114),(140,156,178,169),(228,142,259,152),(43,187,72,192)],
    'scene_campfire_rock_empty': [(13,20,159,63),(39,163,63,176),(113,151,148,167),(90,192,115,202),(18,173,26,192)],
}

def check_protected(key,change):
    for box in protected[key]:
        x,y,r,b = (round(v*width/400) for v in box)
        assert not np.any(change[y:b,x:r]),(key,box)

def capture(keys,rate):
    log = proof/(keys[0]+'.log')
    isolated(root,[engine,'--disable-vsync','--audio-driver','Dummy','--resolution',f'{width}x{height}','--borderless',
                   '--log-file',log,'--quit-after',str((8*rate+8)*len(keys)+60),
                   '-s','tools/visual/flow_proof.gd','--',proof,str(rate),str(level),f"{width}x{height}",*keys])
    trace = log.read_text(encoding='utf8')
    if 'ERROR' in trace or trace.count('LOOP_PASS')!=len(keys):
        raise RuntimeError(trace[:1500])
    for key in keys:
        make_sheet(key,rate)

# Sample the warm side of each lit face, separately from the stationary outline.
lit_faces = {
    'scene_inn': [(136,65)], 'scene_backroom': [(65,143),(119,64)],
    'scene_campfire': [(129,115),(79,97),(176,108)],
    'scene_campfire_rock': [(99,111),(141,125),(52,117)], 'scene_soup': [(66,128)]
}

def check_firelight(key,seq):
    for u,v in lit_faces.get(key,[]):
        x,y = round(u*width/400),round(v*width/400)
        patch = seq[:,y-9:y+9,x-9:x+9].astype(float)
        mean = patch.mean(axis=0)
        brightness = patch.sum(axis=-1,keepdims=True)/mean.sum(axis=-1,keepdims=True).clip(min=1)
        residual = np.max(np.abs(patch-mean*brightness))
        swing = np.ptp(patch,axis=0).max()
        assert residual<1.65 and 0<swing<=12,(key,u,v,residual,swing)

def make_sheet(key,rate):
    raw = proof/(key+'.raw')
    seq = np.memmap(raw,mode='r',dtype=np.uint8,shape=(8*rate+1,height,width,3))
    assert np.array_equal(seq[0],seq[-1]),key
    change = np.zeros((height,width),np.uint8)
    jumps = []
    for a,b in zip(seq,seq[1:]):
        diff = np.maximum(a,b)-np.minimum(a,b)
        change = np.maximum(change,np.maximum(np.maximum(diff[:,:,0],diff[:,:,1]),diff[:,:,2]))
        jumps.append(diff.mean())
    assert np.any(change) and not any(np.any(e) for e in (change[:4],change[-4:],change[:,:4],change[:,-4:])),key
    check_protected(key,change)
    check_firelight(key,seq)
    if key=='scene_end_night':
        for u in (57,115,152):
            x = round(u*width/400)
            assert change[round(107*width/400):round(122*width/400),x-7:x+7].max()>10, (key,u)
    # Light may scale all three channels, but must not tint or displace the ground.
    if key=='scene_campfire':
        k = width/1280
        ground = seq[:,round(596*k):round(606*k),round(412*k):round(420*k)].astype(float)
        rgb_ratio = ground / ground.sum(axis=-1,keepdims=True).clip(min=1)
        assert np.ptp(rgb_ratio,axis=0).max()<.025
        assert np.ptp(ground,axis=0).max() > 0
        print("ground chromaticity range",np.ptp(rgb_ratio,axis=0).max())
    print(key,'active %.2f%% peak %.1fx median'%(100*np.mean(change>1),max(jumps)/np.median(jumps)),flush=True)
    heat = np.zeros((height,width,3),np.uint8)
    heat[:,:,0] = np.minimum(255,change.astype(float)*9)
    heat[:,:,1] = np.minimum(255,change.astype(float)*3)
    heat[:,:,2] = np.minimum(255,change)
    Image.fromarray(heat).save(delivery/(key+'_heat.png'))
    sheet = Image.new('RGB',(1600,8*248),'#201f1c')
    draw = ImageDraw.Draw(sheet)
    for i in range(32):
        idx = round(rate*i/4)
        x,y = i%4*400,i//4*248
        sheet.paste(Image.fromarray(seq[idx]).resize((400,225)),(x,y))
        draw.text((x+6,y+229),f'{key}   {idx/rate:.3f}s')
    sheet.save(delivery/(key+'_cycle.jpg'),quality=96)
    if rate==24:
        subprocess.run(['ffmpeg','-loglevel','error','-y','-f','rawvideo','-pix_fmt','rgb24',
                        '-s',f'{width}x{height}','-r','24','-i',raw,'-frames:v','192','-c:v','libx264',
                        '-threads','4','-crf','14','-pix_fmt','yuv420p','-movflags','+faststart',
                        delivery/(key+'.mp4')],check=True)

if __name__=='__main__':
    isolated(root,[engine,'--disable-vsync','--audio-driver','Dummy','--resolution','320x180','--quit-after','12',
                   '--log-file',proof/'probe.log','-s','tools/visual/probe.gd'])
    videos = '--clips' in sys.argv
    keys = [k for k in sys.argv[1:] if not k.startswith('--')] or scenes
    if set(keys)-set(scenes):
        raise ValueError(f"Unknown scene ids: {set(keys)-set(scenes)}")
    for start in range(0,len(keys),4):
        capture(keys[start:start+4],24 if videos else 4 if hd else 8)
