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
clips = ['scene_ferry','scene_campfire','title_bg','scene_soup','scene_end_sail']
scenes = sorted(p.stem for p in (root/'visual/assets/art/scenes').glob('*.png'))

# Regression boxes on the 400 x 225 proof: faces, hands, notes, bow,
# tombstone, hulls and the closest silhouettes beside the water and fire.
protected = {
    'title_bg': [(8,175,15,179),(48,124,57,151),(77,119,93,162),(115,122,124,158),(146,134,157,180)],
    'scene_campfire': [(117,91,136,137),(123,142,130,148),(165,84,182,105),(87,112,99,135)],
    'scene_campfire_rock': [(104,130,114,142),(78,130,92,149)],
    'scene_backroom': [(52,102,91,144)],
    'scene_ferry': [(90,84,158,155),(115,138,193,155)],
    'scene_inn': [(76,75,122,120),(127,99,156,157)],
    'scene_slope': [(26,49,74,61),(162,130,182,166)],
    'scene_road': [(91,62,142,84)],
    'scene_end_sail': [(12,102,75,107),(119,122,166,131),(138,88,147,121)],
    'scene_end_held': [(91,149,99,193),(90,95,145,136)],
    'scene_end_deck': [(91,149,99,193),(93,105,148,131)],
    'scene_end_night': [(84,122,184,152)],
    'scene_end_shore': [(74,99,88,165)],
    'scene_morning': [(124,108,144,143),(159,116,170,126)],
    'scene_ditch': [(79,83,92,114),(125,91,147,105)],
    'scene_soup': [(117,126,164,155)],
    'scene_campfire_rock_empty': [(65,149,87,165)],
}

def check_protected(key,change):
    for box in protected[key]:
        x,y,r,b = (round(v*width/400) for v in box)
        assert not np.any(change[y:b,x:r]),(key,box)

def capture(keys,rate):
    log = proof/(keys[0]+'.log')
    isolated(root,[engine,'--audio-driver','Dummy','--resolution',f'{width}x{height}','--borderless',
                   '--log-file',log,'--quit-after',str((8*rate+8)*len(keys)+60),
                   '-s','tools/visual/flow_proof.gd','--',proof,str(rate),str(level),f"{width}x{height}",*keys])
    trace = log.read_text(encoding='utf8')
    if 'ERROR' in trace or trace.count('LOOP_PASS')!=len(keys):
        raise RuntimeError(trace[:1500])
    for key in keys:
        make_sheet(key,rate)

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
    # Light may scale all three channels, but must not tint or displace the ground.
    if key=="scene_campfire":
        k = width/1280
        ground = seq[:,round(490*k):round(526*k),round(413*k):round(450*k)].astype(float)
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
    isolated(root,[engine,'--audio-driver','Dummy','--resolution','320x180','--quit-after','12',
                   '--log-file',proof/'probe.log','-s','tools/visual/probe.gd'])
    videos = '--clips' in sys.argv
    keys = [k for k in sys.argv[1:] if k in scenes] or (clips if videos else scenes)
    for start in range(0,len(keys),4):
        capture(keys[start:start+4],24 if videos else 4 if hd else 8)
